package com.school.backend.controller;

import com.school.backend.entity.GuardianStudent;
import com.school.backend.entity.Teacher;
import com.school.backend.entity.User;
import com.school.backend.enums.Role;
import com.school.backend.payload.request.ChangePasswordRequest;
import com.school.backend.payload.request.ForgotPasswordRequest;
import com.school.backend.payload.request.LoginRequest;
import com.school.backend.payload.request.ResetPasswordRequest;
import com.school.backend.payload.response.JwtResponse;
import com.school.backend.payload.response.MessageResponse;
import com.school.backend.repository.GuardianStudentRepository;
import com.school.backend.repository.TeacherRepository;
import com.school.backend.repository.UserRepository;
import com.school.backend.security.jwt.JwtUtils;
import com.school.backend.security.services.UserDetailsImpl;
import com.school.backend.service.AuditLogService;
import com.school.backend.service.OtpService;
import com.school.backend.repository.ParentRepository;
import com.school.backend.payload.request.OtpRequest;
import com.school.backend.entity.Parent;
import com.school.backend.entity.Student;
import com.school.backend.repository.StudentRepository;
import com.school.backend.util.PasswordGeneratorUtil;
import jakarta.validation.Valid;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.authentication.AuthenticationManager;
import org.springframework.security.authentication.BadCredentialsException;
import org.springframework.security.authentication.UsernamePasswordAuthenticationToken;
import org.springframework.security.core.Authentication;
import org.springframework.security.core.AuthenticationException;
import org.springframework.security.core.context.SecurityContextHolder;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.web.bind.annotation.*;

import java.time.Duration;
import java.time.LocalDateTime;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.stream.Collectors;

@CrossOrigin(origins = "*", maxAge = 3600)
@RestController
@RequestMapping("/api/auth")
public class AuthController {
    @Autowired
    AuthenticationManager authenticationManager;

    @Autowired
    UserRepository userRepository;

    @Autowired
    PasswordEncoder encoder;

    @Autowired
    JwtUtils jwtUtils;

    @Autowired
    OtpService otpService;

    @Autowired(required = false)
    AuditLogService auditLogService;

    @Autowired
    ParentRepository parentRepository;

    @Autowired
    StudentRepository studentRepository;

    @Autowired
    TeacherRepository teacherRepository;

    @Autowired
    GuardianStudentRepository guardianStudentRepository;

    @Autowired
    com.school.backend.config.BlindIndexHelper blindIndexHelper;

    // In-memory rate limiting cho OTP: phone -> timestamp gửi lần cuối
    private static final java.util.concurrent.ConcurrentHashMap<String, Long> OTP_LAST_SENT = new java.util.concurrent.ConcurrentHashMap<>();
    private static final java.util.concurrent.ConcurrentHashMap<String, Long> PWD_RESET_LAST_SENT = new java.util.concurrent.ConcurrentHashMap<>();
    private static final java.util.concurrent.ConcurrentHashMap<String, Integer> OTP_HOURLY_COUNT = new java.util.concurrent.ConcurrentHashMap<>();

    @PostMapping({"/signin", "/login"})
    public ResponseEntity<?> authenticateUser(@Valid @RequestBody LoginRequest loginRequest) {
        String username = loginRequest.getUsername();
        Optional<User> userOpt = userRepository.findByUsername(username)
                .or(() -> parentRepository.findByPhoneHash(blindIndexHelper.hashPhone(username)).map(Parent::getUser))
                .or(() -> studentRepository.findByAdmissionNumber(username).map(Student::getUser));

        // 1. Kiểm tra trạng thái khóa tài khoản (Miễn trừ khóa cứng cho ADMIN chống DoS)
        if (userOpt.isPresent()) {
            User user = userOpt.get();
            if (user.getRole() != Role.ADMIN && user.getLockTime() != null) {
                if (user.getLockTime().plusMinutes(15).isBefore(LocalDateTime.now())) {
                    // Khóa đã hết hạn: Reset tự động
                    user.setFailedAttempts(0);
                    user.setLockTime(null);
                    userRepository.save(user);
                } else {
                    long minutesLeft = Duration.between(LocalDateTime.now(), user.getLockTime().plusMinutes(15)).toMinutes() + 1;
                    return ResponseEntity.status(423).body(new MessageResponse(
                            "Tài khoản đang bị tạm khóa. Vui lòng thử lại sau " + minutesLeft + " phút."));
                }
            }
        }

        try {
            String authUsername = userOpt.map(User::getUsername).orElse(loginRequest.getUsername());
            Authentication authentication = authenticationManager.authenticate(
                    new UsernamePasswordAuthenticationToken(authUsername, loginRequest.getPassword()));

            SecurityContextHolder.getContext().setAuthentication(authentication);
            String jwt = jwtUtils.generateJwtToken(authentication);

            UserDetailsImpl userDetails = (UserDetailsImpl) authentication.getPrincipal();
            List<String> roles = userDetails.getAuthorities().stream()
                    .map(item -> item.getAuthority())
                    .collect(Collectors.toList());

            // Đăng nhập thành công: Reset số lần sai và thời gian khóa
            if (userOpt.isPresent()) {
                User user = userOpt.get();
                user.setFailedAttempts(0);
                user.setLockTime(null);
                userRepository.save(user);
            }

            return ResponseEntity.ok(new JwtResponse(jwt,
                    userDetails.getId(),
                    userDetails.getUsername(),
                    roles,
                    userDetails.isMustChangePassword()));
        } catch (BadCredentialsException e) {
            if (userOpt.isPresent() && userOpt.get().getRole() != Role.ADMIN) {
                User user = userOpt.get();
                int currentAttempts = (user.getFailedAttempts() != null ? user.getFailedAttempts() : 0) + 1;
                user.setFailedAttempts(currentAttempts);
                if (currentAttempts >= 5) {
                    user.setLockTime(LocalDateTime.now());
                    userRepository.save(user);
                    return ResponseEntity.status(423).body(new MessageResponse(
                            "Tài khoản đã bị tạm khóa 15 phút do nhập sai mật khẩu 5 lần liên tiếp."));
                } else {
                    userRepository.save(user);
                }
            }
            return ResponseEntity.status(401).body(new MessageResponse("Tên đăng nhập hoặc mật khẩu không chính xác."));
        } catch (AuthenticationException e) {
            return ResponseEntity.status(401).body(new MessageResponse("Xác thực không thành công: " + e.getMessage()));
        }
    }

    @PostMapping("/change-password")
    public ResponseEntity<?> changePassword(@Valid @RequestBody ChangePasswordRequest request) {
        Authentication auth = SecurityContextHolder.getContext().getAuthentication();
        if (auth == null || !auth.isAuthenticated()) {
            return ResponseEntity.status(401).body(new MessageResponse("Chưa xác thực."));
        }

        String username = auth.getName();
        User user = userRepository.findByUsername(username)
                .orElseThrow(() -> new RuntimeException("User not found: " + username));

        // Kiểm tra lockout nếu tài khoản đang bị khóa
        if (user.getRole() != Role.ADMIN && user.getLockTime() != null) {
            if (user.getLockTime().plusMinutes(15).isBefore(LocalDateTime.now())) {
                user.setFailedAttempts(0);
                user.setLockTime(null);
                userRepository.save(user);
            } else {
                long minutesLeft = Duration.between(LocalDateTime.now(), user.getLockTime().plusMinutes(15)).toMinutes() + 1;
                return ResponseEntity.status(423).body(new MessageResponse(
                        "Tài khoản đang bị tạm khóa. Vui lòng thử lại sau " + minutesLeft + " phút."));
            }
        }

        // Kiểm tra mật khẩu cũ; nếu sai thì tăng failedAttempts để chống brute-force qua change-password
        if (!encoder.matches(request.getOldPassword(), user.getPassword())) {
            if (user.getRole() != Role.ADMIN) {
                int attempts = (user.getFailedAttempts() != null ? user.getFailedAttempts() : 0) + 1;
                user.setFailedAttempts(attempts);
                if (attempts >= 5) {
                    user.setLockTime(LocalDateTime.now());
                    userRepository.save(user);
                    return ResponseEntity.status(423).body(new MessageResponse(
                            "Tài khoản đã bị tạm khóa 15 phút do nhập sai mật khẩu 5 lần liên tiếp."));
                } else {
                    userRepository.save(user);
                }
            }
            return ResponseEntity.badRequest().body(new MessageResponse("Mật khẩu hiện tại không chính xác."));
        }

        if (encoder.matches(request.getNewPassword(), user.getPassword())) {
            return ResponseEntity.badRequest().body(new MessageResponse("Mật khẩu mới không được trùng với mật khẩu cũ."));
        }

        ResponseEntity<?> strengthError = validateNewPasswordStrength(request.getNewPassword());
        if (strengthError != null) {
            return strengthError;
        }

        user.setPassword(encoder.encode(request.getNewPassword()));
        user.setMustChangePassword(false);
        user.setFailedAttempts(0);
        user.setLockTime(null);
        userRepository.save(user);
        if (auditLogService != null) {
            auditLogService.record("CHANGE_PASSWORD", "User", String.valueOf(user.getId()),
                    "Người dùng " + username + " đã đổi mật khẩu.");
        }

        return ResponseEntity.ok(new MessageResponse("Đổi mật khẩu thành công!"));
    }

    // [SECURITY] Endpoint /signup đã bị xóa.
    // Phụ huynh đăng nhập duy nhất qua luồng OTP: POST /api/auth/send-otp → POST /api/auth/verify-otp.
    // Tài khoản ADMIN/TEACHER/STUDENT do Quản trị viên tạo nội bộ — không có self-registration.
    @PostMapping("/signup")
    public ResponseEntity<?> registerUser(@RequestBody(required = false) Object ignored) {
        return ResponseEntity.status(410).body(new MessageResponse(
                "Endpoint này đã bị vô hiệu hóa. Phụ huynh vui lòng đăng nhập bằng mã OTP."));
    }

    @PostMapping("/send-otp")
    public ResponseEntity<?> sendOtp(@Valid @RequestBody OtpRequest request) {
        String phone = request.getPhone().trim();
        // [SECURITY] Không log phone ra console (PII leak)

        // Rate limit: Tối thiểu cách nhau 60 giây giữa 2 lần gửi cho 1 SĐT
        Long lastSent = OTP_LAST_SENT.get(phone);
        long now = System.currentTimeMillis();
        if (lastSent != null && (now - lastSent) < 60000) {
            long waitSeconds = (60000 - (now - lastSent)) / 1000;
            return ResponseEntity.status(429).body(new MessageResponse(
                    "Vui lòng đợi " + waitSeconds + " giây trước khi yêu cầu lại mã OTP."));
        }

        // [SECURITY] Ghi nhận rate limit cho cả SĐT tồn tại và không tồn tại
        // để ngăn chặn side-channel enumeration qua mã lỗi 429 ở lần gọi thứ 2.
        OTP_LAST_SENT.put(phone, now);

        // [SECURITY] Luôn trả về cùng response 200 dù SĐT có tồn tại hay không.
        // Mục đích: chống phone enumeration — kẻ tấn công không thể phân biệt SĐT hợp lệ vs. không hợp lệ.
        if (parentRepository.findByPhoneHash(blindIndexHelper.hashPhone(phone)).isPresent()) {
            otpService.generateOtp(phone);
        }
        return ResponseEntity.ok(new MessageResponse(
                "Nếu số điện thoại này đã đăng ký với trường, bạn sẽ nhận được mã OTP trong vài giây."));
    }

    @PostMapping("/verify-otp")
    public ResponseEntity<?> verifyOtp(@RequestBody OtpRequest request) {
        String phone = request.getPhone();
        String otp = request.getOtp();

        if (otpService.validateOtp(phone, otp)) {
            Parent parent = parentRepository.findByPhoneHash(blindIndexHelper.hashPhone(phone))
                    .orElseThrow(() -> new RuntimeException("Error: Parent not found."));

            User user = parent.getUser();

            if (user == null) {
                user = new User();
                user.setUsername(phone);
                // [SECURITY] Dùng random UUID thay vì phone làm password.
                // Phụ huynh xác thực qua OTP — không cần biết password này.
                user.setPassword(encoder.encode(java.util.UUID.randomUUID().toString()));
                user.setRole(Role.PARENT);
                user = userRepository.save(user);

                parent.setUser(user);
                parentRepository.save(parent);
                // [SECURITY] Không log phone (PII leak)
            }

            String token = jwtUtils.generateTokenFromUsername(user.getUsername());

            return ResponseEntity.ok(new JwtResponse(token,
                    user.getId(),
                    user.getUsername(),
                    List.of("ROLE_PARENT")));
        } else {
            return ResponseEntity.badRequest().body(new MessageResponse("Error: Invalid OTP"));
        }
    }

    @PostMapping("/forgot-password")
    public ResponseEntity<?> forgotPassword(@Valid @RequestBody ForgotPasswordRequest request) {
        String rawInput = request.getUsernameOrPhone().trim();
        String rateLimitKey = rawInput.toLowerCase();

        Long lastSent = PWD_RESET_LAST_SENT.get(rateLimitKey);
        long now = System.currentTimeMillis();
        if (lastSent != null && (now - lastSent) < 60000) {
            long waitSeconds = Math.max(1, (60000 - (now - lastSent)) / 1000);
            return ResponseEntity.status(429).body(new MessageResponse(
                    "Vui lòng đợi " + waitSeconds + " giây trước khi yêu cầu lại mã xác nhận."));
        }

        // Ghi nhận rate-limit cho cả input tồn tại và không tồn tại để chống side-channel enumeration
        PWD_RESET_LAST_SENT.put(rateLimitKey, now);

        resolveUserForPasswordReset(rawInput)
                .flatMap(this::resolveRecoveryPhone)
                .ifPresent(phone -> otpService.generateOtp(phone));

        return ResponseEntity.ok(new MessageResponse(
                "Nếu tài khoản hợp lệ và có số điện thoại liên kết, mã OTP đặt lại mật khẩu đã được gửi."));
    }

    @PostMapping("/reset-password")
    public ResponseEntity<?> resetPassword(@Valid @RequestBody ResetPasswordRequest request) {
        String rawInput = request.getUsernameOrPhone().trim();

        Optional<User> userOpt = resolveUserForPasswordReset(rawInput);
        Optional<String> phoneOpt = userOpt.flatMap(this::resolveRecoveryPhone);

        if (userOpt.isEmpty() || phoneOpt.isEmpty() || !otpService.validateOtp(phoneOpt.get(), request.getOtp().trim())) {
            return ResponseEntity.badRequest().body(new MessageResponse(
                    "Mã OTP không hợp lệ hoặc đã hết hạn."));
        }

        User user = userOpt.get();
        if (encoder.matches(request.getNewPassword(), user.getPassword())) {
            return ResponseEntity.badRequest().body(new MessageResponse(
                    "Mật khẩu mới không được trùng với mật khẩu cũ."));
        }

        ResponseEntity<?> strengthError = validateNewPasswordStrength(request.getNewPassword());
        if (strengthError != null) {
            return strengthError;
        }

        user.setPassword(encoder.encode(request.getNewPassword()));
        user.setMustChangePassword(false);
        user.setFailedAttempts(0);
        user.setLockTime(null);
        userRepository.save(user);
        if (auditLogService != null) {
            auditLogService.record(user.getUsername(), user.getRole().name(),
                    "RESET_PASSWORD_OTP", "User", String.valueOf(user.getId()),
                    "Đặt lại mật khẩu qua OTP cho tài khoản " + user.getUsername());
        }

        return ResponseEntity.ok(new MessageResponse(
                "Đặt lại mật khẩu thành công! Vui lòng đăng nhập bằng mật khẩu mới."));
    }

    @PostMapping("/admin/users/{userId}/reset-password")
    @PreAuthorize("hasAuthority('ADMIN')")
    public ResponseEntity<?> adminResetUserPassword(@PathVariable Long userId) {
        Optional<User> userOpt = userRepository.findById(userId);
        if (userOpt.isEmpty()) {
            return ResponseEntity.notFound().build();
        }
        User target = userOpt.get();
        String tempPassword = PasswordGeneratorUtil.generateRandomPassword();
        target.setPassword(encoder.encode(tempPassword));
        target.setMustChangePassword(true);
        target.setFailedAttempts(0);
        target.setLockTime(null);
        userRepository.save(target);
        if (auditLogService != null) {
            auditLogService.record("ADMIN_RESET_PASSWORD", "User", String.valueOf(target.getId()),
                    "Admin cấp lại mật khẩu tạm cho tài khoản " + target.getUsername());
        }

        return ResponseEntity.ok(Map.of(
                "message", "Đã cấp lại mật khẩu tạm thời và mở khóa tài khoản.",
                "username", target.getUsername(),
                "temporaryPassword", tempPassword,
                "mustChangePassword", true
        ));
    }

    @PostMapping("/admin/users/{userId}/unlock")
    @PreAuthorize("hasAuthority('ADMIN')")
    public ResponseEntity<?> adminUnlockUser(@PathVariable Long userId) {
        Optional<User> userOpt = userRepository.findById(userId);
        if (userOpt.isEmpty()) {
            return ResponseEntity.notFound().build();
        }
        User target = userOpt.get();
        target.setFailedAttempts(0);
        target.setLockTime(null);
        userRepository.save(target);
        if (auditLogService != null) {
            auditLogService.record("ADMIN_RESET_PASSWORD", "User", String.valueOf(target.getId()),
                    "Admin cấp lại mật khẩu tạm cho tài khoản " + target.getUsername());
        }

        return ResponseEntity.ok(new MessageResponse("Đã mở khóa tài khoản " + target.getUsername() + "."));
    }

    private ResponseEntity<?> validateNewPasswordStrength(String newPass) {
        if (newPass == null || newPass.length() < 8 || !newPass.matches(".*[a-zA-Z].*") || !newPass.matches(".*[0-9].*")) {
            return ResponseEntity.badRequest().body(new MessageResponse(
                    "Mật khẩu mới phải có ít nhất 8 ký tự, bao gồm cả chữ cái và chữ số."));
        }
        return null;
    }

    private Optional<User> resolveUserForPasswordReset(String rawInput) {
        return userRepository.findByUsername(rawInput)
                .or(() -> parentRepository.findByPhoneHash(blindIndexHelper.hashPhone(rawInput)).map(Parent::getUser))
                .or(() -> studentRepository.findByAdmissionNumber(rawInput).map(Student::getUser));
    }

    private Optional<String> resolveRecoveryPhone(User user) {
        if (user == null || user.getRole() == null || user.getRole() == Role.ADMIN) {
            // Tài khoản ADMIN không cho phép tự reset qua API công khai để chống chiếm quyền quản trị
            return Optional.empty();
        }
        if (user.getRole() == Role.PARENT) {
            return parentRepository.findByUserId(user.getId())
                    .map(Parent::getPhone)
                    .filter(p -> p != null && !p.isBlank())
                    .or(() -> Optional.ofNullable(user.getUsername()).filter(u -> u.matches("\\d{9,12}")));
        }
        if (user.getRole() == Role.TEACHER) {
            return teacherRepository.findByUserId(user.getId())
                    .map(Teacher::getPhone)
                    .filter(p -> p != null && !p.isBlank());
        }
        if (user.getRole() == Role.STUDENT) {
            return studentRepository.findByUserId(user.getId()).flatMap(student -> {
                List<GuardianStudent> links = guardianStudentRepository.findByStudentId(student.getId());
                Optional<String> primaryGuardianPhone = links.stream()
                        .filter(gs -> Boolean.TRUE.equals(gs.getIsPrimary()) && gs.getGuardian() != null)
                        .map(gs -> gs.getGuardian().getPhone())
                        .filter(p -> p != null && !p.isBlank())
                        .findFirst();
                if (primaryGuardianPhone.isPresent()) {
                    return primaryGuardianPhone;
                }
                Optional<String> anyGuardianPhone = links.stream()
                        .filter(gs -> gs.getGuardian() != null)
                        .map(gs -> gs.getGuardian().getPhone())
                        .filter(p -> p != null && !p.isBlank())
                        .findFirst();
                if (anyGuardianPhone.isPresent()) {
                    return anyGuardianPhone;
                }
                return Optional.ofNullable(student.getParent())
                        .map(Parent::getPhone)
                        .filter(p -> p != null && !p.isBlank());
            });
        }
        return Optional.empty();
    }
}
