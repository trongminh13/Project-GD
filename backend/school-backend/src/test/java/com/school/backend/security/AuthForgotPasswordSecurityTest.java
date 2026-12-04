package com.school.backend.security;

import com.school.backend.config.BlindIndexHelper;
import com.school.backend.controller.AuthController;
import com.school.backend.entity.GuardianStudent;
import com.school.backend.entity.Parent;
import com.school.backend.entity.Student;
import com.school.backend.entity.Teacher;
import com.school.backend.entity.User;
import com.school.backend.enums.Role;
import com.school.backend.payload.request.ForgotPasswordRequest;
import com.school.backend.payload.request.ResetPasswordRequest;
import com.school.backend.repository.GuardianStudentRepository;
import com.school.backend.repository.ParentRepository;
import com.school.backend.repository.StudentRepository;
import com.school.backend.repository.TeacherRepository;
import com.school.backend.repository.UserRepository;
import com.school.backend.service.OtpService;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.InjectMocks;
import org.mockito.Mock;
import org.mockito.Spy;
import org.mockito.junit.jupiter.MockitoExtension;
import org.springframework.http.ResponseEntity;
import org.springframework.security.crypto.bcrypt.BCryptPasswordEncoder;
import org.springframework.security.crypto.password.PasswordEncoder;

import java.time.LocalDateTime;
import java.util.List;
import java.util.Map;
import java.util.Optional;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.*;

@ExtendWith(MockitoExtension.class)
class AuthForgotPasswordSecurityTest {

    @Mock
    private UserRepository userRepository;

    @Mock
    private ParentRepository parentRepository;

    @Mock
    private StudentRepository studentRepository;

    @Mock
    private TeacherRepository teacherRepository;

    @Mock
    private GuardianStudentRepository guardianStudentRepository;

    @Spy
    private OtpService otpService = new OtpService();

    @Spy
    private PasswordEncoder encoder = new BCryptPasswordEncoder();

    @Spy
    private BlindIndexHelper blindIndexHelper = BlindIndexHelper.deriveFromEncryptionKey(
            new javax.crypto.spec.SecretKeySpec(new byte[32], "HmacSHA256"));

    @InjectMocks
    private AuthController authController;

    @Test
    void forgotPassword_unknownUser_returnsNeutral200AndDoesNotSendOtp() {
        when(userRepository.findByUsername("unknown_user_99")).thenReturn(Optional.empty());
        when(parentRepository.findByPhoneHash(blindIndexHelper.hashPhone("unknown_user_99"))).thenReturn(Optional.empty());
        when(studentRepository.findByAdmissionNumber("unknown_user_99")).thenReturn(Optional.empty());

        ForgotPasswordRequest req = new ForgotPasswordRequest();
        req.setUsernameOrPhone("unknown_user_99");

        ResponseEntity<?> res = authController.forgotPassword(req);
        assertEquals(200, res.getStatusCode().value());
        verify(otpService, never()).generateOtp(any());
    }

    @Test
    void forgotPassword_adminUser_returnsNeutral200AndNeverGeneratesOtp() {
        User admin = new User();
        admin.setId(1L);
        admin.setUsername("admin_guard_1");
        admin.setRole(Role.ADMIN);

        when(userRepository.findByUsername("admin_guard_1")).thenReturn(Optional.of(admin));

        ForgotPasswordRequest req = new ForgotPasswordRequest();
        req.setUsernameOrPhone("admin_guard_1");

        ResponseEntity<?> res = authController.forgotPassword(req);
        assertEquals(200, res.getStatusCode().value());
        verify(otpService, never()).generateOtp(any());
    }

    @Test
    void forgotPassword_teacher_sendsOtpAndRateLimitsSecondAttempt() {
        User teacherUser = new User();
        teacherUser.setId(10L);
        teacherUser.setUsername("gv_hoa_01");
        teacherUser.setRole(Role.TEACHER);

        Teacher teacher = new Teacher();
        teacher.setId(20L);
        teacher.setUser(teacherUser);
        teacher.setPhone("0912345678");

        when(userRepository.findByUsername("gv_hoa_01")).thenReturn(Optional.of(teacherUser));
        when(teacherRepository.findByUserId(10L)).thenReturn(Optional.of(teacher));

        ForgotPasswordRequest req = new ForgotPasswordRequest();
        req.setUsernameOrPhone("gv_hoa_01");

        ResponseEntity<?> firstRes = authController.forgotPassword(req);
        assertEquals(200, firstRes.getStatusCode().value());
        verify(otpService, times(1)).generateOtp("0912345678");

        ResponseEntity<?> secondRes = authController.forgotPassword(req);
        assertEquals(429, secondRes.getStatusCode().value());
    }

    @Test
    void forgotPassword_student_sendsOtpToPrimaryGuardianPhone() {
        User studentUser = new User();
        studentUser.setId(30L);
        studentUser.setUsername("HS2026001");
        studentUser.setRole(Role.STUDENT);

        Student student = new Student();
        student.setId(300L);
        student.setAdmissionNumber("HS2026001");
        student.setUser(studentUser);

        Parent guardian = new Parent();
        guardian.setId(400L);
        guardian.setPhone("0988777666");

        GuardianStudent link = new GuardianStudent();
        link.setGuardian(guardian);
        link.setStudent(student);
        link.setIsPrimary(true);

        when(userRepository.findByUsername("HS2026001")).thenReturn(Optional.of(studentUser));
        when(studentRepository.findByUserId(30L)).thenReturn(Optional.of(student));
        when(guardianStudentRepository.findByStudentId(300L)).thenReturn(List.of(link));

        ForgotPasswordRequest req = new ForgotPasswordRequest();
        req.setUsernameOrPhone("HS2026001");

        ResponseEntity<?> res = authController.forgotPassword(req);
        assertEquals(200, res.getStatusCode().value());
        verify(otpService, times(1)).generateOtp("0988777666");
    }

    @Test
    void resetPassword_validOtp_updatesPasswordClearsLockAndPreventsOtpReuse() {
        User user = new User();
        user.setId(50L);
        user.setUsername("gv_reset_50");
        user.setPassword(encoder.encode("OldPass123"));
        user.setRole(Role.TEACHER);
        user.setMustChangePassword(true);
        user.setFailedAttempts(5);
        user.setLockTime(LocalDateTime.now());

        Teacher teacher = new Teacher();
        teacher.setId(500L);
        teacher.setUser(user);
        teacher.setPhone("0901112223");

        when(userRepository.findByUsername("gv_reset_50")).thenReturn(Optional.of(user));
        when(teacherRepository.findByUserId(50L)).thenReturn(Optional.of(teacher));

        String realOtp = otpService.generateOtp("0901112223");

        ResetPasswordRequest req = new ResetPasswordRequest();
        req.setUsernameOrPhone("gv_reset_50");
        req.setOtp(realOtp);
        req.setNewPassword("NewPass2026");

        ResponseEntity<?> res = authController.resetPassword(req);
        assertEquals(200, res.getStatusCode().value());
        assertTrue(encoder.matches("NewPass2026", user.getPassword()));
        assertFalse(Boolean.TRUE.equals(user.getMustChangePassword()));
        assertEquals(0, user.getFailedAttempts());
        assertNull(user.getLockTime());
        verify(userRepository, times(1)).save(user);

        // OTP không thể dùng lại lần thứ 2
        req.setNewPassword("AnotherPass2026");
        ResponseEntity<?> reuseRes = authController.resetPassword(req);
        assertEquals(400, reuseRes.getStatusCode().value());
    }

    @Test
    void resetPassword_weakPassword_returns400AndDoesNotSave() {
        User user = new User();
        user.setId(60L);
        user.setUsername("gv_weak_60");
        user.setPassword(encoder.encode("OldPass123"));
        user.setRole(Role.TEACHER);

        Teacher teacher = new Teacher();
        teacher.setId(600L);
        teacher.setUser(user);
        teacher.setPhone("0903334445");

        when(userRepository.findByUsername("gv_weak_60")).thenReturn(Optional.of(user));
        when(teacherRepository.findByUserId(60L)).thenReturn(Optional.of(teacher));

        String realOtp = otpService.generateOtp("0903334445");

        ResetPasswordRequest req = new ResetPasswordRequest();
        req.setUsernameOrPhone("gv_weak_60");
        req.setOtp(realOtp);
        req.setNewPassword("123456"); // Quá ngắn và thiếu chữ cái

        ResponseEntity<?> res = authController.resetPassword(req);
        assertEquals(400, res.getStatusCode().value());
        verify(userRepository, never()).save(any());
    }

    @Test
    @SuppressWarnings("unchecked")
    void adminResetUserPassword_andUnlock_resetLockoutAndForceChangePassword() {
        User target = new User();
        target.setId(70L);
        target.setUsername("hs_locked_70");
        target.setPassword(encoder.encode("OldPass123"));
        target.setRole(Role.STUDENT);
        target.setFailedAttempts(5);
        target.setLockTime(LocalDateTime.now());
        target.setMustChangePassword(false);

        when(userRepository.findById(70L)).thenReturn(Optional.of(target));

        ResponseEntity<?> resetRes = authController.adminResetUserPassword(70L);
        assertEquals(200, resetRes.getStatusCode().value());
        Map<String, Object> body = (Map<String, Object>) resetRes.getBody();
        assertNotNull(body);
        assertNotNull(body.get("temporaryPassword"));
        assertTrue(Boolean.TRUE.equals(target.getMustChangePassword()));
        assertEquals(0, target.getFailedAttempts());
        assertNull(target.getLockTime());

        target.setFailedAttempts(5);
        target.setLockTime(LocalDateTime.now());
        ResponseEntity<?> unlockRes = authController.adminUnlockUser(70L);
        assertEquals(200, unlockRes.getStatusCode().value());
        assertEquals(0, target.getFailedAttempts());
        assertNull(target.getLockTime());
    }
}
