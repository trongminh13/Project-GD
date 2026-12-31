package com.school.backend.controller;

import com.google.cloud.storage.StorageException;
import com.school.backend.entity.MaterialFile;
import com.school.backend.exception.StorageUpstreamException;
import com.school.backend.security.SchoolAccessPolicy;
import com.school.backend.service.MaterialPageService;
import com.school.backend.service.PdfRenderBusyException;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.http.CacheControl;
import org.springframework.http.HttpHeaders;
import org.springframework.http.HttpStatus;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.Authentication;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.server.ResponseStatusException;

import java.io.IOException;
import java.time.Duration;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.TreeSet;

@Slf4j
@RestController
@RequestMapping("/api/materials/files/{fileId}")
@RequiredArgsConstructor
public class MaterialPageController {

    static final int DEFAULT_MAX_BATCH_SIGNED_URL_PAGES = 8;

    private final SchoolAccessPolicy accessPolicy;
    private final MaterialPageService pageService;

    @Value("${school.materials.max-batch-signed-url-pages:8}")
    private int maxBatchSignedUrlPages = DEFAULT_MAX_BATCH_SIGNED_URL_PAGES;

    private static int resolveVersion(MaterialFile mf) {
        return mf != null && mf.getVersion() != null ? mf.getVersion() : 1;
    }

    private static Integer resolveKnownPageCount(MaterialFile mf) {
        return (mf != null && mf.getPageCount() != null && mf.getPageCount() > 0)
                ? mf.getPageCount()
                : null;
    }

    private List<Integer> normalizeAndValidateBatchPages(BatchPagesRequest request, MaterialFile mf) {
        if (request == null || request.pages() == null || request.pages().isEmpty()) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Danh sách trang không được để trống.");
        }
        int limit = maxBatchSignedUrlPages > 0 ? maxBatchSignedUrlPages : DEFAULT_MAX_BATCH_SIGNED_URL_PAGES;
        if (request.pages().size() > limit * 4) {
            throw new ResponseStatusException(
                    HttpStatus.BAD_REQUEST,
                    "Số lượng phần tử trang gửi lên vượt quá giới hạn cho phép.");
        }
        Integer maxPage = resolveKnownPageCount(mf);
        TreeSet<Integer> validPages = new TreeSet<>();
        for (Integer page : request.pages()) {
            if (page == null) {
                throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Danh sách trang chứa giá trị không hợp lệ.");
            }
            if (page < 1) {
                continue;
            }
            if (maxPage != null && page > maxPage) {
                continue;
            }
            validPages.add(page);
        }
        if (validPages.isEmpty()) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Không có trang nào hợp lệ trong phạm vi tài liệu.");
        }
        if (validPages.size() > limit) {
            throw new ResponseStatusException(
                    HttpStatus.BAD_REQUEST,
                    "Số trang yêu cầu vượt quá giới hạn tối đa (" + limit + " trang).");
        }
        return List.copyOf(validPages);
    }

    private StorageUpstreamException wrapRawStorageException(
            String operation, Long fileId, Object pagesContext, StorageException ex) {
        log.error("[MaterialPages] Lỗi GCS chưa được bọc khi {} (fileId={}, pages={}, httpCode={}, type={})",
                operation, fileId, pagesContext, ex.getCode(), ex.getClass().getSimpleName(), ex);
        return new StorageUpstreamException(
                ex.getCode(),
                ex.getCode() == 401 || ex.getCode() == 403 ? "AUTH_PERMISSION"
                        : (ex.getCode() == 404 ? "NOT_FOUND"
                        : (ex.getCode() == 0 || ex.getCode() >= 500 ? "NETWORK_OR_SERVER" : "STORAGE_HTTP_" + ex.getCode())),
                ex.getClass().getSimpleName(),
                "",
                "Không thể truy cập kho lưu trữ tài liệu lúc này. Vui lòng thử lại sau.",
                ex);
    }

    /**
     * Xác thực an toàn đường dẫn tên tệp, chống Path Traversal.
     */
    private void validateSafeFileName(MaterialFile mf) {
        try {
            com.school.backend.util.MaterialPathUtils.resolveSafeMaterialPath(mf.getFileName());
        } catch (IllegalArgumentException | SecurityException ex) {
            log.error("Cảnh báo bảo mật: Phát hiện Path Traversal cố gắng truy cập: {}", ex.getMessage());
            throw new ResponseStatusException(HttpStatus.FORBIDDEN, "Phát hiện hành vi Path Traversal bất hợp pháp.");
        }
    }

    /**
     * Lấy thông tin tổng số trang của cuốn sách
     */
    @GetMapping("/pages")
    @PreAuthorize("hasAuthority('ADMIN') or hasAuthority('TEACHER') or hasAuthority('STUDENT') or hasAuthority('PARENT')")
    public PageInfo getPageInfo(@PathVariable Long fileId, Authentication auth) throws IOException {
        MaterialFile mf = accessPolicy.verifyCanDownloadMaterialFile(auth, fileId);
        validateSafeFileName(mf);
        int total = pageService.pageCount(mf);
        return new PageInfo(total);
    }

    /**
     * Trả về V4 Signed URL (nếu GCS bật và trang đã pre-render) hoặc null để client fallback về /pages/{page}
     */
    @GetMapping("/pages/{page}/access")
    @PreAuthorize("hasAuthority('ADMIN') or hasAuthority('TEACHER') or hasAuthority('STUDENT') or hasAuthority('PARENT')")
    public Map<String, Object> getPageAccess(
            @PathVariable Long fileId,
            @PathVariable int page,
            Authentication auth) {
        MaterialFile mf = accessPolicy.verifyCanDownloadMaterialFile(auth, fileId);
        validateSafeFileName(mf);
        Integer maxPage = resolveKnownPageCount(mf);
        if (page < 1 || (maxPage != null && page > maxPage)) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Số trang nằm ngoài phạm vi tài liệu.");
        }
        String signedUrl;
        try {
            signedUrl = pageService.getPageSignedUrl(mf, page).orElse(null);
        } catch (StorageException ex) {
            throw wrapRawStorageException("getPageAccess", fileId, page, ex);
        }
        Map<String, Object> body = new LinkedHashMap<>();
        if (signedUrl != null) {
            body.put("signedUrl", signedUrl);
        }
        body.put("version", resolveVersion(mf));
        return body;
    }

    /**
     * Cấp batch V4 Signed URLs cho danh sách trang lân cận trong 1 lần gọi (giảm độ trễ lật trang)
     */
    @PostMapping("/pages/signed-urls")
    @PreAuthorize("hasAuthority('ADMIN') or hasAuthority('TEACHER') or hasAuthority('STUDENT') or hasAuthority('PARENT')")
    public Map<String, Object> getBatchPageSignedUrls(
            @PathVariable Long fileId,
            @RequestBody(required = false) BatchPagesRequest request,
            Authentication auth) {
        MaterialFile mf = accessPolicy.verifyCanDownloadMaterialFile(auth, fileId);
        validateSafeFileName(mf);
        List<Integer> normalizedPages = normalizeAndValidateBatchPages(request, mf);
        Map<String, String> urls;
        try {
            urls = pageService.getBatchPageSignedUrls(mf, normalizedPages);
        } catch (StorageException ex) {
            throw wrapRawStorageException("getBatchPageSignedUrls", fileId, normalizedPages, ex);
        }
        Map<String, Object> body = new LinkedHashMap<>();
        body.put("urls", urls);
        body.put("version", resolveVersion(mf));
        return body;
    }

    /**
     * Render và truyền tải ảnh của một trang cụ thể (JPEG Streaming)
     */
    @GetMapping("/pages/{page}")
    @PreAuthorize("hasAuthority('ADMIN') or hasAuthority('TEACHER') or hasAuthority('STUDENT') or hasAuthority('PARENT')")
    public ResponseEntity<byte[]> getPage(
            @PathVariable Long fileId,
            @PathVariable int page,
            @RequestParam(defaultValue = "110") int dpi,
            Authentication auth) throws IOException {

        MaterialFile mf = accessPolicy.verifyCanDownloadMaterialFile(auth, fileId);
        validateSafeFileName(mf);
        int effectiveDpi = pageService.resolveEffectiveDpi(dpi);
        byte[] jpg = pageService.renderPage(mf, page, dpi);

        return ResponseEntity.ok()
                .contentType(MediaType.IMAGE_JPEG)
                .cacheControl(CacheControl.maxAge(Duration.ofMinutes(15)).cachePrivate())
                .header("X-Content-Type-Options", "nosniff")
                .eTag("\"" + mf.getId() + "-" + resolveVersion(mf) + "-" + page + "-" + effectiveDpi + "\"")
                .body(jpg);
    }

    @ExceptionHandler(PdfRenderBusyException.class)
    public ResponseEntity<Map<String, Object>> handleRenderBusy(PdfRenderBusyException ex) {
        Map<String, Object> body = new LinkedHashMap<>();
        body.put("success", false);
        body.put("message", ex.getMessage() != null && !ex.getMessage().isBlank()
                ? ex.getMessage()
                : "Hệ thống đang bận render trang PDF, vui lòng thử lại sau.");
        return ResponseEntity.status(HttpStatus.SERVICE_UNAVAILABLE)
                .header(HttpHeaders.RETRY_AFTER, String.valueOf(ex.getRetryAfterSeconds()))
                .body(body);
    }

    public record PageInfo(int totalPages) {}

    public record BatchPagesRequest(List<Integer> pages) {}
}
