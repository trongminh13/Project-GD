package com.school.backend.service;

import com.school.backend.entity.AuditLog;
import com.school.backend.repository.AuditLogRepository;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.security.core.Authentication;
import org.springframework.security.core.GrantedAuthority;
import org.springframework.security.core.context.SecurityContextHolder;
import org.springframework.stereotype.Service;
import org.springframework.util.StringUtils;

@Service
public class AuditLogService {

    private static final Logger log = LoggerFactory.getLogger(AuditLogService.class);

    @Autowired
    private AuditLogRepository auditLogRepository;

    public void record(String action, String targetType, String targetId, String details) {
        String actorUsername = "SYSTEM";
        String actorRole = "SYSTEM";
        Authentication auth = SecurityContextHolder.getContext().getAuthentication();
        if (auth != null && auth.isAuthenticated() && StringUtils.hasText(auth.getName())) {
            actorUsername = auth.getName();
            actorRole = auth.getAuthorities().stream()
                    .map(GrantedAuthority::getAuthority)
                    .findFirst()
                    .orElse("USER");
        }
        record(actorUsername, actorRole, action, targetType, targetId, details);
    }

    public void record(
            String actorUsername,
            String actorRole,
            String action,
            String targetType,
            String targetId,
            String details) {
        try {
            AuditLog entry = new AuditLog();
            entry.setActorUsername(StringUtils.hasText(actorUsername) ? actorUsername : "SYSTEM");
            entry.setActorRole(actorRole);
            entry.setAction(action);
            entry.setTargetType(targetType);
            entry.setTargetId(targetId);
            entry.setDetails(details);
            auditLogRepository.save(entry);
        } catch (Exception ex) {
            log.warn("Không thể ghi AuditLog [{}]: {}", action, ex.getMessage());
        }
    }

    public Page<AuditLog> getAuditLogs(String action, Pageable pageable) {
        if (StringUtils.hasText(action)) {
            return auditLogRepository.findByActionOrderByCreatedAtDesc(action.trim(), pageable);
        }
        return auditLogRepository.findAllByOrderByCreatedAtDesc(pageable);
    }
}
