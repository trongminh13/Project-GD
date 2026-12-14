package com.school.backend.controller;

import com.school.backend.entity.ConsultationRequest;
import com.school.backend.entity.NewsletterSubscription;
import com.school.backend.entity.SubscriptionPlan;
import com.school.backend.entity.User;
import com.school.backend.repository.ConsultationRequestRepository;
import com.school.backend.repository.NewsletterSubscriptionRepository;
import com.school.backend.repository.SubscriptionPlanRepository;
import com.school.backend.repository.UserRepository;
import com.school.backend.security.services.UserDetailsImpl;
import com.school.backend.service.AuditLogService;
import jakarta.servlet.http.HttpServletRequest;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.PageRequest;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.Authentication;
import org.springframework.util.StringUtils;
import org.springframework.web.bind.annotation.*;

import java.util.ArrayDeque;
import java.util.Deque;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.concurrent.ConcurrentHashMap;
import java.util.regex.Pattern;

@RestController
@RequestMapping("/api")
public class SupportLeadController {

    private static final Pattern EMAIL_PATTERN = Pattern.compile("^[^@\\s]+@[^@\\s]+\\.[^@\\s]+$");
    private static final Set<String> ALLOWED_STATUSES = Set.of("NEW", "CONTACTED", "CONVERTED", "CLOSED");
    private static final int MAX_REQUESTS_PER_MINUTE = 15;
    private static final long RATE_WINDOW_MS = 60_000L;

    private final ConcurrentHashMap<String, Deque<Long>> publicRateBuckets = new ConcurrentHashMap<>();

    @Autowired
    private SubscriptionPlanRepository subscriptionPlanRepository;

    @Autowired
    private ConsultationRequestRepository consultationRequestRepository;

    @Autowired
    private NewsletterSubscriptionRepository newsletterSubscriptionRepository;

    @Autowired(required = false)
    private UserRepository userRepository;

    @Autowired(required = false)
    private AuditLogService auditLogService;

    @GetMapping("/public/plans")
    public ResponseEntity<List<Map<String, Object>>> getActivePlans() {
        List<Map<String, Object>> plans = subscriptionPlanRepository.findByIsActiveTrueOrderByPriceVndAsc()
                .stream()
                .map(this::toPlanDto)
                .toList();
        return ResponseEntity.ok(plans);
    }

    @PostMapping("/public/consultations")
    public ResponseEntity<?> submitConsultation(
            @RequestBody Map<String, Object> body,
            Authentication authentication,
            HttpServletRequest request) {
        if (isRateLimited(resolveClientIp(request))) {
            return ResponseEntity.status(HttpStatus.TOO_MANY_REQUESTS)
                    .body(Map.of("message", "Quá nhiều yêu cầu, vui lòng thử lại sau."));
        }

        String fullName = trimOrNull(body != null ? body.get("fullName") : null, 150);
        String phone = trimOrNull(body != null ? body.get("phone") : null, 30);
        if (!StringUtils.hasText(fullName) || !StringUtils.hasText(phone)) {
            return ResponseEntity.badRequest().body(Map.of("message", "fullName and phone are required"));
        }
        String digits = phone.replaceAll("[^0-9]", "");
        if (digits.length() < 9 || digits.length() > 15) {
            return ResponseEntity.badRequest().body(Map.of("message", "Invalid phone number"));
        }

        ConsultationRequest req = new ConsultationRequest();
        req.setFullName(fullName);
        req.setPhone(phone);
        req.setEmail(trimOrNull(body.get("email"), 150));
        req.setEducationLevel(trimOrNull(body.get("educationLevel"), 40));
        req.setNote(trimOrNull(body.get("note"), 2000));
        String source = trimOrNull(body.get("source"), 40);
        req.setSource(StringUtils.hasText(source) ? source : "PORTAL_DOCK");
        req.setStatus("NEW");

        if (body.get("planCode") != null) {
            String planCode = String.valueOf(body.get("planCode")).trim();
            SubscriptionPlan plan = subscriptionPlanRepository.findByCode(planCode).orElse(null);
            req.setPlan(plan);
        }

        if (authentication != null && authentication.getPrincipal() instanceof UserDetailsImpl userDetails
                && userRepository != null) {
            User user = userRepository.findById(userDetails.getId()).orElse(null);
            req.setSubmittedByUser(user);
        }

        ConsultationRequest saved = consultationRequestRepository.save(req);
        return ResponseEntity.status(HttpStatus.CREATED).body(Map.of(
                "id", saved.getId(),
                "status", saved.getStatus()));
    }

    @PostMapping("/public/newsletter")
    public ResponseEntity<?> subscribeNewsletter(
            @RequestBody Map<String, Object> body,
            HttpServletRequest request) {
        if (isRateLimited(resolveClientIp(request))) {
            return ResponseEntity.status(HttpStatus.TOO_MANY_REQUESTS)
                    .body(Map.of("message", "Quá nhiều yêu cầu, vui lòng thử lại sau."));
        }

        String email = trimOrNull(body != null ? body.get("email") : null, 180);
        if (!StringUtils.hasText(email) || !EMAIL_PATTERN.matcher(email).matches()) {
            return ResponseEntity.badRequest().body(Map.of("message", "Valid email is required"));
        }
        String normalizedEmail = email.toLowerCase();
        String source = trimOrNull(body != null ? body.get("source") : null, 40);

        NewsletterSubscription subscription = newsletterSubscriptionRepository
                .findByEmailIgnoreCase(normalizedEmail)
                .orElseGet(() -> {
                    NewsletterSubscription sub = new NewsletterSubscription();
                    sub.setEmail(normalizedEmail);
                    return sub;
                });
        subscription.setSource(StringUtils.hasText(source) ? source : "LANDING_FOOTER");
        subscription.setIsActive(true);
        newsletterSubscriptionRepository.save(subscription);

        // Uniform response regardless of prior subscription state.
        return ResponseEntity.ok(Map.of(
                "subscribed", true,
                "message", "Đã ghi nhận đăng ký nhận tin."));
    }

    @GetMapping("/admin/consultations")
    @PreAuthorize("hasAuthority('ADMIN')")
    public ResponseEntity<Page<Map<String, Object>>> listConsultations(
            @RequestParam(required = false) String status,
            @RequestParam(defaultValue = "0") int page,
            @RequestParam(defaultValue = "20") int size) {
        PageRequest pageable = PageRequest.of(Math.max(0, page), Math.min(Math.max(1, size), 100));
        Page<ConsultationRequest> result = StringUtils.hasText(status)
                ? consultationRequestRepository.findByStatusOrderByCreatedAtDesc(status.trim().toUpperCase(), pageable)
                : consultationRequestRepository.findAllByOrderByCreatedAtDesc(pageable);
        return ResponseEntity.ok(result.map(this::toConsultationDto));
    }

    @PatchMapping("/admin/consultations/{id}/status")
    @PreAuthorize("hasAuthority('ADMIN')")
    public ResponseEntity<?> updateConsultationStatus(
            @PathVariable Long id,
            @RequestBody Map<String, Object> body,
            Authentication authentication) {
        String nextStatus = body != null && body.get("status") != null
                ? String.valueOf(body.get("status")).trim().toUpperCase()
                : "";
        if (!ALLOWED_STATUSES.contains(nextStatus)) {
            return ResponseEntity.badRequest().body(Map.of("message", "Invalid consultation status"));
        }
        ConsultationRequest req = consultationRequestRepository.findById(id).orElse(null);
        if (req == null) {
            return ResponseEntity.status(HttpStatus.NOT_FOUND).body(Map.of("message", "Consultation not found"));
        }
        req.setStatus(nextStatus);
        if (authentication != null) {
            req.setHandledByUsername(authentication.getName());
        }
        ConsultationRequest saved = consultationRequestRepository.save(req);
        if (auditLogService != null) {
            auditLogService.record("CONSULTATION_STATUS_UPDATE", "ConsultationRequest",
                    String.valueOf(saved.getId()), "Updated status to " + nextStatus);
        }
        return ResponseEntity.ok(toConsultationDto(saved));
    }

    private boolean isRateLimited(String clientKey) {
        long now = System.currentTimeMillis();
        if (publicRateBuckets.size() > 1000) {
            pruneExpiredBuckets(now);
        }
        Deque<Long> timestamps = publicRateBuckets.computeIfAbsent(clientKey, k -> new ArrayDeque<>());
        synchronized (timestamps) {
            while (!timestamps.isEmpty() && now - timestamps.peekFirst() > RATE_WINDOW_MS) {
                timestamps.pollFirst();
            }
            if (timestamps.size() >= MAX_REQUESTS_PER_MINUTE) {
                return true;
            }
            timestamps.addLast(now);
            return false;
        }
    }

    private void pruneExpiredBuckets(long now) {
        publicRateBuckets.entrySet().removeIf(entry -> {
            Deque<Long> q = entry.getValue();
            synchronized (q) {
                while (!q.isEmpty() && now - q.peekFirst() > RATE_WINDOW_MS) {
                    q.pollFirst();
                }
                return q.isEmpty();
            }
        });
    }

    private static String resolveClientIp(HttpServletRequest request) {
        if (request == null) {
            return "unknown";
        }
        String ip = request.getRemoteAddr();
        return StringUtils.hasText(ip) ? ip : "unknown";
    }

    private static String trimOrNull(Object raw, int maxLen) {
        if (raw == null) {
            return null;
        }
        String s = String.valueOf(raw).trim();
        if (s.isEmpty()) {
            return null;
        }
        return s.length() > maxLen ? s.substring(0, maxLen) : s;
    }

    private Map<String, Object> toPlanDto(SubscriptionPlan plan) {
        Map<String, Object> dto = new LinkedHashMap<>();
        dto.put("id", plan.getId());
        dto.put("code", plan.getCode());
        dto.put("name", plan.getName());
        dto.put("tagline", plan.getTagline());
        dto.put("priceVnd", plan.getPriceVnd());
        dto.put("billingCycle", plan.getBillingCycle());
        dto.put("featuresJson", plan.getFeaturesJson());
        dto.put("isFeatured", plan.getIsFeatured());
        return dto;
    }

    private Map<String, Object> toConsultationDto(ConsultationRequest req) {
        Map<String, Object> dto = new LinkedHashMap<>();
        dto.put("id", req.getId());
        dto.put("fullName", req.getFullName());
        dto.put("phone", req.getPhone());
        dto.put("email", req.getEmail());
        dto.put("educationLevel", req.getEducationLevel());
        dto.put("note", req.getNote());
        dto.put("planCode", req.getPlan() != null ? req.getPlan().getCode() : null);
        dto.put("source", req.getSource());
        dto.put("status", req.getStatus());
        dto.put("handledByUsername", req.getHandledByUsername());
        dto.put("createdAt", req.getCreatedAt() != null ? req.getCreatedAt().toString() : null);
        return dto;
    }
}
