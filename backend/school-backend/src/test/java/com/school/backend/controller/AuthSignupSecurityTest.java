package com.school.backend.controller;

import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.AutoConfigureMockMvc;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.http.MediaType;
import org.springframework.test.web.servlet.MockMvc;

import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

/**
 * TC-SEC: Kiểm tra các lỗ hổng Account Takeover đã được vá trong AuthController.
 *
 * SĐT phụ huynh được seed bởi DataSeeder: "9910157611"
 */
@SpringBootTest
@AutoConfigureMockMvc
@DisplayName("SECURITY: Account Takeover Prevention Tests")
class AuthSignupSecurityTest {

    @Autowired
    private MockMvc mockMvc;

    // SĐT phụ huynh được DataSeeder tạo sẵn trong mọi test run
    private static final String SEEDED_PARENT_PHONE = "9910157611";

    // ── TC-SEC-01 ──────────────────────────────────────────────────────────────
    @Test
    @DisplayName("TC-SEC-01: /signup phải trả về 410 Gone — endpoint đã bị vô hiệu hóa")
    void signup_endpoint_shouldReturn410Gone() throws Exception {
        String body = """
                {
                  "username": "attacker@evil.com",
                  "email": "attacker@evil.com",
                  "password": "hacker123!",
                  "role": ["PARENT"]
                }
                """;

        mockMvc.perform(post("/api/auth/signup")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(body))
                .andExpect(status().isGone())   // 410 Gone
                .andExpect(jsonPath("$.message").value(
                        "Endpoint này đã bị vô hiệu hóa. Phụ huynh vui lòng đăng nhập bằng mã OTP."));
    }

    // ── TC-SEC-02 ──────────────────────────────────────────────────────────────
    @Test
    @DisplayName("TC-SEC-02: /send-otp với SĐT KHÔNG tồn tại phải trả về 200 (không lộ enumeration)")
    void sendOtp_withUnknownPhone_shouldReturn200NotRevealInfo() throws Exception {
        String body = "{\"phone\": \"0000000000\"}";  // SĐT chắc chắn không có trong DB

        mockMvc.perform(post("/api/auth/send-otp")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(body))
                .andExpect(status().isOk())  // Phải 200, không phải 400
                .andExpect(jsonPath("$.message").value(
                        "Nếu số điện thoại này đã đăng ký với trường, bạn sẽ nhận được mã OTP trong vài giây."));
    }

    // ── TC-SEC-03 ──────────────────────────────────────────────────────────────
    @Test
    @DisplayName("TC-SEC-03: /send-otp với SĐT hợp lệ và không hợp lệ phải trả về cùng message (200) và rate-limit đồng nhất (429)")
    void sendOtp_withValidAndInvalidPhone_shouldBehaveIdentically() throws Exception {
        String bodyInvalid = "{\"phone\": \"0000000001\"}";
        String bodyValid   = "{\"phone\": \"" + SEEDED_PARENT_PHONE + "\"}";
        String expectedMsg = "Nếu số điện thoại này đã đăng ký với trường, bạn sẽ nhận được mã OTP trong vài giây.";

        // Lần 1: Cả hai SĐT đều trả về 200 với cùng message
        mockMvc.perform(post("/api/auth/send-otp")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(bodyValid))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.message").value(expectedMsg));

        mockMvc.perform(post("/api/auth/send-otp")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(bodyInvalid))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.message").value(expectedMsg));

        // Lần 2 liên tiếp: Cả hai SĐT đều bị rate-limit 429 giống nhau (chống side-channel enumeration)
        mockMvc.perform(post("/api/auth/send-otp")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(bodyValid))
                .andExpect(status().isTooManyRequests());

        mockMvc.perform(post("/api/auth/send-otp")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(bodyInvalid))
                .andExpect(status().isTooManyRequests());
    }

    // ── TC-SEC-04 ──────────────────────────────────────────────────────────────
    @Test
    @DisplayName("TC-SEC-04: /send-otp với phone rỗng hoặc null phải trả về 400 Bad Request (không NPE 500)")
    void sendOtp_withEmptyOrNullPhone_shouldReturn400() throws Exception {
        mockMvc.perform(post("/api/auth/send-otp")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"phone\": \"\"}"))
                .andExpect(status().isBadRequest());

        mockMvc.perform(post("/api/auth/send-otp")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{}"))
                .andExpect(status().isBadRequest());
    }
}
