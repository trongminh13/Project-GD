package com.school.backend.controller;

import com.google.cloud.storage.StorageException;
import com.school.backend.entity.MaterialFile;
import com.school.backend.exception.GlobalExceptionHandler;
import com.school.backend.exception.StorageSigningUnavailableException;
import com.school.backend.exception.StorageUpstreamException;
import com.school.backend.security.SchoolAccessPolicy;
import com.school.backend.service.MaterialPageService;
import com.school.backend.service.PdfRenderBusyException;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.springframework.http.MediaType;
import org.springframework.security.core.Authentication;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.setup.MockMvcBuilders;
import org.springframework.web.cors.CorsConfiguration;
import org.springframework.web.cors.UrlBasedCorsConfigurationSource;
import org.springframework.web.filter.CorsFilter;

import java.util.List;
import java.util.Map;
import java.util.Optional;

import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.*;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.*;

@ExtendWith(MockitoExtension.class)
class MaterialPageControllerValidationTest {

    private static final String TEST_ORIGIN = "https://astra-edu.vercel.app";

    @Mock
    private SchoolAccessPolicy accessPolicy;

    @Mock
    private MaterialPageService pageService;

    @Mock
    private Authentication auth;

    private MockMvc mockMvc;

    @BeforeEach
    void setUp() {
        MaterialPageController controller = new MaterialPageController(accessPolicy, pageService);

        // Dùng đúng cấu hình CORS tương đương WebSecurityConfig.corsConfigurationSource()
        CorsConfiguration cors = new CorsConfiguration();
        cors.setAllowedOriginPatterns(List.of("*"));
        cors.setAllowedMethods(List.of("GET", "POST", "PUT", "DELETE", "OPTIONS", "PATCH"));
        cors.setAllowedHeaders(List.of("*"));
        cors.setExposedHeaders(List.of("Retry-After"));
        cors.setAllowCredentials(true);
        UrlBasedCorsConfigurationSource source = new UrlBasedCorsConfigurationSource();
        source.registerCorsConfiguration("/**", cors);

        mockMvc = MockMvcBuilders.standaloneSetup(controller)
                .setControllerAdvice(new GlobalExceptionHandler())
                .addFilters(new CorsFilter(source))
                .build();
    }

    private MaterialFile makeFile(Long id, Integer pageCount, Integer version) {
        MaterialFile mf = new MaterialFile();
        mf.setId(id);
        mf.setFileName("toan_10.pdf");
        mf.setPageCount(pageCount);
        mf.setVersion(version);
        return mf;
    }

    @Test
    void batchSignedUrls_filtersLowerBoundAndReturnsPages1To3() throws Exception {
        MaterialFile mf = makeFile(10L, 10, 2);
        when(accessPolicy.verifyCanDownloadMaterialFile(any(), eq(10L))).thenReturn(mf);
        when(pageService.getBatchPageSignedUrls(mf, List.of(1, 2, 3)))
                .thenReturn(Map.of(
                        "1", "https://storage.googleapis.com/p1",
                        "2", "https://storage.googleapis.com/p2",
                        "3", "https://storage.googleapis.com/p3"));

        mockMvc.perform(post("/api/materials/files/10/pages/signed-urls")
                        .principal(auth)
                        .header("Origin", TEST_ORIGIN)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"pages\":[0,1,2,3]}"))
                .andExpect(status().isOk())
                .andExpect(header().string("Access-Control-Allow-Origin", TEST_ORIGIN))
                .andExpect(jsonPath("$.version").value(2))
                .andExpect(jsonPath("$.urls.1").exists())
                .andExpect(jsonPath("$.urls.2").exists())
                .andExpect(jsonPath("$.urls.3").exists())
                .andExpect(jsonPath("$.urls.0").doesNotExist());

        verify(pageService).getBatchPageSignedUrls(mf, List.of(1, 2, 3));
    }

    @Test
    void batchSignedUrls_filtersUpperBoundAndReturnsPages9To10() throws Exception {
        MaterialFile mf = makeFile(10L, 10, 1);
        when(accessPolicy.verifyCanDownloadMaterialFile(any(), eq(10L))).thenReturn(mf);
        when(pageService.getBatchPageSignedUrls(mf, List.of(9, 10)))
                .thenReturn(Map.of(
                        "9", "https://storage.googleapis.com/p9",
                        "10", "https://storage.googleapis.com/p10"));

        mockMvc.perform(post("/api/materials/files/10/pages/signed-urls")
                        .principal(auth)
                        .header("Origin", TEST_ORIGIN)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"pages\":[9,10,11,12]}"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.urls.9").exists())
                .andExpect(jsonPath("$.urls.10").exists())
                .andExpect(jsonPath("$.urls.11").doesNotExist())
                .andExpect(jsonPath("$.urls.12").doesNotExist());

        verify(pageService).getBatchPageSignedUrls(mf, List.of(9, 10));
    }

    @Test
    void batchSignedUrls_deduplicatesAndSortsBeforeCheckingLimit() throws Exception {
        MaterialFile mf = makeFile(10L, 20, 1);
        when(accessPolicy.verifyCanDownloadMaterialFile(any(), eq(10L))).thenReturn(mf);
        when(pageService.getBatchPageSignedUrls(mf, List.of(2)))
                .thenReturn(Map.of("2", "https://storage.googleapis.com/p2"));

        mockMvc.perform(post("/api/materials/files/10/pages/signed-urls")
                        .principal(auth)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"pages\":[2,2,2,2,2,2,2,2,2]}"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.urls.2").exists());

        verify(pageService).getBatchPageSignedUrls(mf, List.of(2));
    }

    @Test
    void batchSignedUrls_rejectsEmptyOrAllOutOfRangeOrMoreThan8OrNullElementOrNonInteger() throws Exception {
        MaterialFile mf = makeFile(10L, 10, 1);
        when(accessPolicy.verifyCanDownloadMaterialFile(any(), eq(10L))).thenReturn(mf);

        // Rỗng
        mockMvc.perform(post("/api/materials/files/10/pages/signed-urls")
                        .principal(auth)
                        .header("Origin", TEST_ORIGIN)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"pages\":[]}"))
                .andExpect(status().isBadRequest())
                .andExpect(header().string("Access-Control-Allow-Origin", TEST_ORIGIN))
                .andExpect(jsonPath("$.success").value(false));

        // Sau lọc ngoài biên còn rỗng
        mockMvc.perform(post("/api/materials/files/10/pages/signed-urls")
                        .principal(auth)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"pages\":[-2,0,11,12]}"))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.success").value(false));

        // 9 trang hợp lệ khác nhau -> 400
        mockMvc.perform(post("/api/materials/files/10/pages/signed-urls")
                        .principal(auth)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"pages\":[1,2,3,4,5,6,7,8,9]}"))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.success").value(false));

        // Mảng thô vượt quá limit * 4 (33 phần tử trùng nhau) -> 400 sớm trước khi dedupe
        String tooManyDuplicates = "{\"pages\":[" + "2,".repeat(32) + "2]}";
        mockMvc.perform(post("/api/materials/files/10/pages/signed-urls")
                        .principal(auth)
                        .header("Origin", TEST_ORIGIN)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(tooManyDuplicates))
                .andExpect(status().isBadRequest())
                .andExpect(header().string("Access-Control-Allow-Origin", TEST_ORIGIN))
                .andExpect(jsonPath("$.success").value(false));

        // Phần tử null -> 400
        mockMvc.perform(post("/api/materials/files/10/pages/signed-urls")
                        .principal(auth)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"pages\":[1,null,2]}"))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.success").value(false));

        // Phần tử không phải số nguyên -> 400 (không rơi thành 500)
        mockMvc.perform(post("/api/materials/files/10/pages/signed-urls")
                        .principal(auth)
                        .header("Origin", TEST_ORIGIN)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"pages\":[\"abc\"]}"))
                .andExpect(status().isBadRequest())
                .andExpect(header().string("Access-Control-Allow-Origin", TEST_ORIGIN))
                .andExpect(jsonPath("$.success").value(false));

        verifyNoInteractions(pageService);
    }

    @Test
    void batchSignedUrls_whenPageCountNull_skipsUpperBoundCheckAndUsesDefaultVersion1() throws Exception {
        MaterialFile mf = makeFile(10L, null, null);
        when(accessPolicy.verifyCanDownloadMaterialFile(any(), eq(10L))).thenReturn(mf);
        when(pageService.getBatchPageSignedUrls(mf, List.of(1, 2))).thenReturn(Map.of());

        mockMvc.perform(post("/api/materials/files/10/pages/signed-urls")
                        .principal(auth)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"pages\":[0,1,2]}"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.version").value(1));

        verify(pageService).getBatchPageSignedUrls(mf, List.of(1, 2));
    }

    @Test
    void getPageAccess_validatesBoundsAndHandlesNullVersion() throws Exception {
        MaterialFile mf = makeFile(10L, 10, null);
        when(accessPolicy.verifyCanDownloadMaterialFile(any(), eq(10L))).thenReturn(mf);
        when(pageService.getPageSignedUrl(mf, 3)).thenReturn(Optional.empty());

        mockMvc.perform(get("/api/materials/files/10/pages/0/access")
                        .principal(auth)
                        .header("Origin", TEST_ORIGIN))
                .andExpect(status().isBadRequest())
                .andExpect(header().string("Access-Control-Allow-Origin", TEST_ORIGIN));

        mockMvc.perform(get("/api/materials/files/10/pages/11/access")
                        .principal(auth))
                .andExpect(status().isBadRequest());

        mockMvc.perform(get("/api/materials/files/10/pages/3/access")
                        .principal(auth))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.version").value(1))
                .andExpect(jsonPath("$.signedUrl").doesNotExist());
    }

    @Test
    void batchSignedUrls_whenStorageUpstreamFails_returns502WithErrorCodeAndCors() throws Exception {
        MaterialFile mf = makeFile(10L, 10, 1);
        when(accessPolicy.verifyCanDownloadMaterialFile(any(), eq(10L))).thenReturn(mf);
        when(pageService.getBatchPageSignedUrls(mf, List.of(1, 2)))
                .thenThrow(new StorageUpstreamException(
                        403, "AUTH_PERMISSION", "StorageException", "Forbidden",
                        "Không thể truy cập kho lưu trữ tài liệu lúc này. Vui lòng thử lại sau.",
                        new StorageException(403, "Forbidden")));

        mockMvc.perform(post("/api/materials/files/10/pages/signed-urls")
                        .principal(auth)
                        .header("Origin", TEST_ORIGIN)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"pages\":[1,2]}"))
                .andExpect(status().isBadGateway())
                .andExpect(header().string("Access-Control-Allow-Origin", TEST_ORIGIN))
                .andExpect(header().string("Access-Control-Allow-Credentials", "true"))
                .andExpect(jsonPath("$.success").value(false))
                .andExpect(jsonPath("$.errorCode").value("STORAGE_UNAVAILABLE"));
    }

    @Test
    void getPageAccess_whenRawStorageExceptionThrown_returns502WithErrorCodeAndCors() throws Exception {
        MaterialFile mf = makeFile(10L, 10, 1);
        when(accessPolicy.verifyCanDownloadMaterialFile(any(), eq(10L))).thenReturn(mf);
        when(pageService.getPageSignedUrl(mf, 1))
                .thenThrow(new StorageException(500, "backend error"));

        mockMvc.perform(get("/api/materials/files/10/pages/1/access")
                        .principal(auth)
                        .header("Origin", TEST_ORIGIN))
                .andExpect(status().isBadGateway())
                .andExpect(header().string("Access-Control-Allow-Origin", TEST_ORIGIN))
                .andExpect(jsonPath("$.success").value(false))
                .andExpect(jsonPath("$.errorCode").value("STORAGE_UNAVAILABLE"));
    }

    @Test
    void batchSignedUrls_whenSigningUnavailable_returns500WithErrorCodeAndCors() throws Exception {
        MaterialFile mf = makeFile(10L, 10, 1);
        when(accessPolicy.verifyCanDownloadMaterialFile(any(), eq(10L))).thenReturn(mf);
        when(pageService.getBatchPageSignedUrls(mf, List.of(1)))
                .thenThrow(new StorageSigningUnavailableException(
                        "UserCredentials",
                        "Cấu hình ký liên kết lưu trữ chưa sẵn sàng."));

        mockMvc.perform(post("/api/materials/files/10/pages/signed-urls")
                        .principal(auth)
                        .header("Origin", TEST_ORIGIN)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"pages\":[1]}"))
                .andExpect(status().isInternalServerError())
                .andExpect(header().string("Access-Control-Allow-Origin", TEST_ORIGIN))
                .andExpect(header().string("Access-Control-Allow-Credentials", "true"))
                .andExpect(jsonPath("$.success").value(false))
                .andExpect(jsonPath("$.errorCode").value("STORAGE_SIGNING_UNAVAILABLE"));
    }

    @Test
    void getPage_whenVersionNull_usesDefaultVersion1InEtagAndHandlesNullBusyMessage() throws Exception {
        MaterialFile mf = makeFile(10L, 10, null);
        when(accessPolicy.verifyCanDownloadMaterialFile(any(), eq(10L))).thenReturn(mf);
        when(pageService.resolveEffectiveDpi(110)).thenReturn(110);
        when(pageService.renderPage(mf, 1, 110)).thenReturn(new byte[]{1, 2, 3});

        mockMvc.perform(get("/api/materials/files/10/pages/1").principal(auth))
                .andExpect(status().isOk())
                .andExpect(header().string("ETag", "\"10-1-1-110\""));

        when(pageService.renderPage(mf, 2, 110)).thenThrow(new PdfRenderBusyException(null, 3));
        mockMvc.perform(get("/api/materials/files/10/pages/2")
                        .principal(auth)
                        .header("Origin", TEST_ORIGIN))
                .andExpect(status().isServiceUnavailable())
                .andExpect(header().string("Retry-After", "3"))
                .andExpect(header().string("Access-Control-Allow-Origin", TEST_ORIGIN))
                .andExpect(jsonPath("$.success").value(false))
                .andExpect(jsonPath("$.message").isNotEmpty());
    }
}
