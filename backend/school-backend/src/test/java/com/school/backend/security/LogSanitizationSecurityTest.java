package com.school.backend.security;

import ch.qos.logback.classic.Logger;
import ch.qos.logback.classic.spi.ILoggingEvent;
import ch.qos.logback.core.read.ListAppender;
import com.school.backend.security.jwt.AuthTokenFilter;
import com.school.backend.security.jwt.JwtUtils;
import com.school.backend.service.OtpService;
import jakarta.servlet.FilterChain;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.slf4j.LoggerFactory;
import org.springframework.mock.web.MockHttpServletRequest;
import org.springframework.mock.web.MockHttpServletResponse;
import org.springframework.test.util.ReflectionTestUtils;

import java.io.ByteArrayOutputStream;
import java.io.PrintStream;
import java.util.List;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.when;

@DisplayName("SECURITY: Log Sanitization Tests (C3)")
class LogSanitizationSecurityTest {

    @Test
    @DisplayName("AuthTokenFilter: không in JWT Bearer token ra System.out hoặc logs")
    void authTokenFilter_shouldNotLogJwtToken() throws Exception {
        AuthTokenFilter filter = new AuthTokenFilter();
        JwtUtils jwtUtils = mock(JwtUtils.class);
        when(jwtUtils.validateJwtToken("secret-jwt-token-value")).thenReturn(false);
        ReflectionTestUtils.setField(filter, "jwtUtils", jwtUtils);

        Logger filterLogger = (Logger) LoggerFactory.getLogger(AuthTokenFilter.class);
        ListAppender<ILoggingEvent> appender = new ListAppender<>();
        appender.start();
        filterLogger.addAppender(appender);

        PrintStream originalOut = System.out;
        ByteArrayOutputStream capturedOut = new ByteArrayOutputStream();
        try {
            System.setOut(new PrintStream(capturedOut));

            MockHttpServletRequest request = new MockHttpServletRequest();
            request.addHeader("Authorization", "Bearer secret-jwt-token-value");
            MockHttpServletResponse response = new MockHttpServletResponse();
            FilterChain chain = mock(FilterChain.class);

            filter.doFilter(request, response, chain);
        } finally {
            System.setOut(originalOut);
            filterLogger.detachAppender(appender);
        }

        String stdout = capturedOut.toString();
        assertFalse(stdout.contains("secret-jwt-token-value"), "JWT token bị in ra stdout!");
        assertFalse(stdout.contains("AUTH DEBUG"), "Debug auth header vẫn còn in ra stdout!");

        for (ILoggingEvent event : appender.list) {
            assertFalse(event.getFormattedMessage().contains("secret-jwt-token-value"),
                    "JWT token bị ghi vào logger!");
        }
    }

    @Test
    @DisplayName("OtpService: không log SĐT đầy đủ hoặc mã OTP plaintext")
    void otpService_shouldNotLogPlaintextPhoneOrOtp() {
        OtpService otpService = new OtpService();
        ReflectionTestUtils.setField(otpService, "apiKey", "");

        Logger otpLogger = (Logger) LoggerFactory.getLogger(OtpService.class);
        ListAppender<ILoggingEvent> appender = new ListAppender<>();
        appender.start();
        otpLogger.addAppender(appender);

        String otp;
        try {
            otp = otpService.generateOtp("0901234567");
        } finally {
            otpLogger.detachAppender(appender);
        }

        assertNotNull(otp);
        assertEquals(6, otp.length());

        List<String> messages = appender.list.stream()
                .map(ILoggingEvent::getFormattedMessage)
                .toList();

        assertFalse(messages.isEmpty());
        for (String msg : messages) {
            assertFalse(msg.contains("0901234567"), "SĐT đầy đủ bị ghi vào log: " + msg);
            assertFalse(msg.contains(otp), "Mã OTP plaintext bị ghi vào log: " + msg);
        }
        assertTrue(messages.stream().anyMatch(m -> m.contains("****4567")),
                "Log phải dùng SĐT đã mask (****4567)");
    }
}
