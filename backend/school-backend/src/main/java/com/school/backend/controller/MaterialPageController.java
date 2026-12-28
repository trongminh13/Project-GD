package com.school.backend.controller;

import com.school.backend.entity.MaterialFile;
import com.school.backend.security.SchoolAccessPolicy;
import com.school.backend.service.MaterialPageService;
import com.school.backend.service.PdfRenderBusyException;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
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
import java.util.List;
import java.util.Map;

@Slf4j
@RestController
@RequestMapping("/api/materials/files/{fileId}")
@RequiredArgsConstructor
public class MaterialPageController {

    private final SchoolAccessPolicy accessPolicy;
    private final MaterialPageService pageService;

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
        String signedUrl = pageService.getPageSignedUrl(mf, page).orElse(null);
        return signedUrl != null
                ? Map.of("signedUrl", signedUrl, "version", mf.getVersion())
                : Map.of("version", mf.getVersion());
    }

    /**
     * Cấp batch V4 Signed URLs cho danh sách trang lân cận trong 1 lần gọi (giảm độ trễ lật trang)
     */
    @PostMapping("/pages/signed-urls")
    @PreAuthorize("hasAuthority('ADMIN') or hasAuthority('TEACHER') or hasAuthority('STUDENT') or hasAuthority('PARENT')")
    public Map<String, Object> getBatchPageSignedUrls(
            @PathVariable Long fileId,
            @RequestBody BatchPagesRequest request,
            Authentication auth) {
        MaterialFile mf = accessPolicy.verifyCanDownloadMaterialFile(auth, fileId);
        validateSafeFileName(mf);
        Map<String, String> urls = pageService.getBatchPageSignedUrls(
                mf, request != null ? request.pages() : List.of());
        return Map.of("urls", urls, "version", mf.getVersion());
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
                .eTag("\"" + mf.getId() + "-" + mf.getVersion() + "-" + page + "-" + effectiveDpi + "\"")
                .body(jpg);
    }

    @ExceptionHandler(PdfRenderBusyException.class)
    public ResponseEntity<Map<String, Object>> handleRenderBusy(PdfRenderBusyException ex) {
        return ResponseEntity.status(HttpStatus.SERVICE_UNAVAILABLE)
                .header(HttpHeaders.RETRY_AFTER, String.valueOf(ex.getRetryAfterSeconds()))
                .body(Map.of("message", ex.getMessage()));
    }

    public record PageInfo(int totalPages) {}

    public record BatchPagesRequest(List<Integer> pages) {}
}
