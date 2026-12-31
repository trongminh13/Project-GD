package com.school.backend.controller;

import com.school.backend.exception.GlobalExceptionHandler;
import com.school.backend.service.MaterialService;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.InjectMocks;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.springframework.http.MediaType;
import org.springframework.security.authentication.UsernamePasswordAuthenticationToken;
import org.springframework.security.core.authority.SimpleGrantedAuthority;
import org.springframework.security.core.context.SecurityContextHolder;
import org.springframework.test.util.ReflectionTestUtils;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.setup.MockMvcBuilders;

import java.util.List;
import java.util.Map;

import static org.mockito.ArgumentMatchers.*;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

@ExtendWith(MockitoExtension.class)
class MaterialControllerInitUploadTest {

    @Mock
    private MaterialService materialService;

    @InjectMocks
    private MaterialController materialController;

    private MockMvc mockMvc;

    @BeforeEach
    void setUp() {
        ReflectionTestUtils.setField(materialController, "maxFileSizeConfig", "150MB");
        mockMvc = MockMvcBuilders.standaloneSetup(materialController)
                .setControllerAdvice(new GlobalExceptionHandler())
                .build();
        SecurityContextHolder.getContext().setAuthentication(
                new UsernamePasswordAuthenticationToken(
                        "gv_lan", "pw", List.of(new SimpleGrantedAuthority("TEACHER"))));
    }

    @AfterEach
    void tearDown() {
        SecurityContextHolder.clearContext();
    }

    @Test
    void initDirectUpload_bindsExactFrontendJsonKeysIncludingFileSize() throws Exception {
        when(materialService.initDirectPdfUpload(
                eq("gv_lan"),
                eq("SGK Toán 3"),
                eq("Tập 1"),
                eq(1L),
                eq(List.of(5L)),
                eq("primary"),
                eq("toan3.pdf"),
                eq(2048000L),
                eq(150L * 1024L * 1024L),
                eq(false)))
                .thenReturn(Map.of(
                        "materialId", 12L,
                        "fileId", 22L,
                        "uploadUrl", "https://storage.googleapis.com/bucket/signed-put",
                        "requiredHeaders", Map.of("Content-Type", "application/pdf"),
                        "expiresInMinutes", 15L));

        String fePayload = """
                {
                  "title": "SGK Toán 3",
                  "description": "Tập 1",
                  "subjectId": 1,
                  "classIds": [5],
                  "educationLevel": "primary",
                  "fileName": "toan3.pdf",
                  "fileSize": 2048000
                }
                """;

        mockMvc.perform(post("/api/teacher/materials/upload/init")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(fePayload))
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.materialId").value(12))
                .andExpect(jsonPath("$.fileId").value(22));

        verify(materialService).initDirectPdfUpload(
                "gv_lan", "SGK Toán 3", "Tập 1", 1L, List.of(5L),
                "primary", "toan3.pdf", 2048000L, 150L * 1024L * 1024L, false);
    }
}
