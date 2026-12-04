package com.school.backend.security;

import com.school.backend.entity.Teacher;
import com.school.backend.entity.User;
import com.school.backend.enums.Role;
import com.school.backend.repository.TeacherRepository;
import com.school.backend.repository.UserRepository;
import com.school.backend.security.jwt.JwtUtils;
import com.school.backend.service.OtpService;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.AutoConfigureMockMvc;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.http.MediaType;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.test.web.servlet.MockMvc;

import java.time.LocalDateTime;

import static org.hamcrest.Matchers.is;
import static org.hamcrest.Matchers.notNullValue;
import static org.junit.jupiter.api.Assertions.*;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

@SpringBootTest
@AutoConfigureMockMvc
@DisplayName("SECURITY FILTER CHAIN: Auth Admin RBAC & MustChangePasswordFilter Tests")
class AuthSecurityFilterChainTest {

    private static final String PREFIX = "FC_AUTH_TEST_";

    @Autowired
    private MockMvc mockMvc;

    @Autowired
    private UserRepository userRepository;

    @Autowired
    private TeacherRepository teacherRepository;

    @Autowired
    private PasswordEncoder passwordEncoder;

    @Autowired
    private JwtUtils jwtUtils;

    @Autowired
    private OtpService otpService;

    private User adminUser;
    private User teacherUser;
    private User studentUser;
    private String teacherPhone;

    @BeforeEach
    void setUp() {
        cleanUp();

        adminUser = new User();
        adminUser.setUsername(PREFIX + "ADMIN");
        adminUser.setPassword(passwordEncoder.encode("AdminPass123"));
        adminUser.setRole(Role.ADMIN);
        adminUser.setMustChangePassword(false);
        adminUser = userRepository.save(adminUser);

        teacherUser = new User();
        teacherUser.setUsername(PREFIX + "TEACHER");
        teacherUser.setPassword(passwordEncoder.encode("TeacherPass123"));
        teacherUser.setRole(Role.TEACHER);
        teacherUser.setMustChangePassword(true);
        teacherUser = userRepository.save(teacherUser);

        teacherPhone = "0987654399";
        Teacher teacher = new Teacher();
        teacher.setUser(teacherUser);
        teacher.setName(PREFIX + "Teacher");
        teacher.setEmail(PREFIX.toLowerCase() + "teacher@ashadeep.edu");
        teacher.setPhone(teacherPhone);
        teacherRepository.save(teacher);

        studentUser = new User();
        studentUser.setUsername(PREFIX + "STUDENT");
        studentUser.setPassword(passwordEncoder.encode("StudentPass123"));
        studentUser.setRole(Role.STUDENT);
        studentUser.setMustChangePassword(true);
        studentUser.setFailedAttempts(5);
        studentUser.setLockTime(LocalDateTime.now());
        studentUser = userRepository.save(studentUser);
    }

    @AfterEach
    void cleanUp() {
        teacherRepository.findByUserUsername(PREFIX + "TEACHER").ifPresent(teacherRepository::delete);
        teacherRepository.flush();
        userRepository.findByUsername(PREFIX + "ADMIN").ifPresent(userRepository::delete);
        userRepository.findByUsername(PREFIX + "TEACHER").ifPresent(userRepository::delete);
        userRepository.findByUsername(PREFIX + "STUDENT").ifPresent(userRepository::delete);
        userRepository.flush();
    }

    @Test
    @DisplayName("FilterChain: /api/auth/admin/users/** chặn 401 khi ẩn danh, 403 với non-ADMIN, 200 với ADMIN")
    void adminAuthRoutes_enforceAdminRoleThroughFilterChain() throws Exception {
        String studentToken = jwtUtils.generateTokenFromUsername(studentUser.getUsername());
        String teacherToken = jwtUtils.generateTokenFromUsername(teacherUser.getUsername());
        String adminToken = jwtUtils.generateTokenFromUsername(adminUser.getUsername());

        // 1. Ẩn danh -> 401 Unauthorized
        mockMvc.perform(post("/api/auth/admin/users/" + studentUser.getId() + "/reset-password"))
                .andExpect(status().isUnauthorized());

        mockMvc.perform(post("/api/auth/admin/users/" + studentUser.getId() + "/unlock"))
                .andExpect(status().isUnauthorized());

        // 2. STUDENT & TEACHER -> 403 Forbidden tại SecurityFilterChain trước khi vào Controller
        mockMvc.perform(post("/api/auth/admin/users/" + studentUser.getId() + "/reset-password")
                        .header("Authorization", "Bearer " + studentToken))
                .andExpect(status().isForbidden());

        mockMvc.perform(post("/api/auth/admin/users/" + studentUser.getId() + "/unlock")
                        .header("Authorization", "Bearer " + teacherToken))
                .andExpect(status().isForbidden());

        // 3. ADMIN -> 200 OK
        mockMvc.perform(post("/api/auth/admin/users/" + studentUser.getId() + "/unlock")
                        .header("Authorization", "Bearer " + adminToken))
                .andExpect(status().isOk());

        mockMvc.perform(post("/api/auth/admin/users/" + studentUser.getId() + "/reset-password")
                        .header("Authorization", "Bearer " + adminToken))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.temporaryPassword", notNullValue()))
                .andExpect(jsonPath("$.mustChangePassword", is(true)));
    }

    @Test
    @DisplayName("MustChangePasswordFilter: chặn /api/classes khi mustChangePassword=true nhưng cho phép /forgot-password và /reset-password")
    void mustChangePasswordFilter_allowsForgotAndResetPasswordWhileBlockingAppApis() throws Exception {
        String forcedChangeToken = jwtUtils.generateTokenFromUsername(teacherUser.getUsername());

        // 1. Endpoint nghiệp vụ thông thường bị MustChangePasswordFilter chặn 403 PASSWORD_CHANGE_REQUIRED
        mockMvc.perform(get("/api/classes")
                        .header("Authorization", "Bearer " + forcedChangeToken))
                .andExpect(status().isForbidden())
                .andExpect(jsonPath("$.error", is("PASSWORD_CHANGE_REQUIRED")));

        // 2. /api/auth/forgot-password KHÔNG bị chặn 403 dù gửi kèm Bearer token mustChangePassword=true
        mockMvc.perform(post("/api/auth/forgot-password")
                        .header("Authorization", "Bearer " + forcedChangeToken)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {"usernameOrPhone": "%s"}
                                """.formatted(teacherUser.getUsername())))
                .andExpect(status().isOk());

        // 3. /api/auth/reset-password KHÔNG bị chặn 403 và đặt lại mật khẩu thành công
        String otp = otpService.generateOtp(teacherPhone);
        mockMvc.perform(post("/api/auth/reset-password")
                        .header("Authorization", "Bearer " + forcedChangeToken)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {
                                  "usernameOrPhone": "%s",
                                  "otp": "%s",
                                  "newPassword": "NewValidPass2026"
                                }
                                """.formatted(teacherUser.getUsername(), otp)))
                .andExpect(status().isOk());

        User updated = userRepository.findById(teacherUser.getId()).orElseThrow();
        assertFalse(Boolean.TRUE.equals(updated.getMustChangePassword()));
        assertTrue(passwordEncoder.matches("NewValidPass2026", updated.getPassword()));
    }
}
