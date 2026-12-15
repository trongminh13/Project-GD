package com.school.backend.service;

import com.github.benmanes.caffeine.cache.Cache;
import com.github.benmanes.caffeine.cache.Caffeine;
import com.school.backend.entity.MaterialFile;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.apache.pdfbox.Loader;
import org.apache.pdfbox.io.RandomAccessReadBufferedFile;
import org.apache.pdfbox.pdmodel.PDDocument;
import org.apache.pdfbox.rendering.ImageType;
import org.apache.pdfbox.rendering.PDFRenderer;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.beans.factory.annotation.Qualifier;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.web.server.ResponseStatusException;

import javax.imageio.ImageIO;
import java.awt.image.BufferedImage;
import java.io.ByteArrayOutputStream;
import java.io.IOException;
import java.nio.file.Files;
import java.nio.file.Path;
import java.time.Duration;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.concurrent.Semaphore;

@Slf4j
@Service
@RequiredArgsConstructor
public class MaterialPageService {

    private static final int MAX_DPI = 150;
    private static final int DEFAULT_DPI = 110;

    @Qualifier("pdfRenderSemaphore")
    private final Semaphore pdfRenderSemaphore;

    @Autowired(required = false)
    private MaterialBlobStore materialBlobStore;

    private MaterialBlobStore blobStore() {
        return materialBlobStore != null ? materialBlobStore : new LocalMaterialBlobStore();
    }

    /**
     * Caffeine In-Memory Cache (L1 Cache):
     * - Lưu tối đa 300 trang ảnh gần nhất (~30MB RAM)
     * - Tự động dọn dẹp sau 2 giờ không có lượt đọc
     * - Giúp truy xuất tức thì (<1ms) các trang đang được đọc nhiều
     */
    private final Cache<String, byte[]> pageCache = Caffeine.newBuilder()
            .maximumSize(300)
            .expireAfterAccess(Duration.ofHours(2))
            .build();

    /**
     * Đếm tổng số trang của tệp PDF (dùng buffer đọc từ đĩa, tránh OOM)
     */
    public int pageCount(Path pdf) throws IOException {
        if (!Files.exists(pdf)) {
            throw new ResponseStatusException(HttpStatus.NOT_FOUND, "Tệp PDF không tồn tại trên hệ thống");
        }
        try (RandomAccessReadBufferedFile source = new RandomAccessReadBufferedFile(pdf.toFile());
             PDDocument doc = Loader.loadPDF(source)) {
            return doc.getNumberOfPages();
        }
    }

    /**
     * Phân phối trang PDF sang ảnh JPEG với kiến trúc 3 lớp Cache:
     * - Lớp 1: Caffeine RAM Cache (siêu tốc)
     * - Lớp 2: Disk Image Cache (đọc ảnh pre-rendered sẵn từ đĩa)
     * - Lớp 3: Fallback On-the-fly Render có bảo vệ bởi Semaphore toàn cục
     *
     * @param pdf         Đường dẫn tệp PDF vật lý an toàn
     * @param pageNumber  Số trang (bắt đầu từ 1)
     * @param dpi         Độ phân giải mong muốn (khống chế 72 - 150)
     * @param fileId      ID của MaterialFile phục vụ tạo cache key và tìm ảnh đĩa
     * @param version     Phiên bản của MaterialFile
     * @return Mảng byte chứa ảnh JPEG
     */
    public byte[] renderPage(Path pdf, int pageNumber, int dpi, Long fileId, int version) throws IOException {
        if (!Files.exists(pdf)) {
            throw new ResponseStatusException(HttpStatus.NOT_FOUND, "Tệp PDF không tồn tại trên hệ thống");
        }

        int clampedDpi = Math.min(Math.max(dpi, 72), MAX_DPI);
        String cacheKey = (fileId != null ? fileId : "temp") + "_v" + version + "_p" + pageNumber + "_dpi" + clampedDpi;

        // [Lớp 1] Caffeine RAM cache
        byte[] cached = pageCache.getIfPresent(cacheKey);
        if (cached != null) {
            log.debug("[Cache L1 Hit] key: {}", cacheKey);
            return cached;
        }

        // [Lớp 2] Disk / Cloud Blob Store (ảnh pre-rendered)
        if (fileId != null) {
            Optional<byte[]> stored = blobStore().loadRenderedPage(fileId, pageNumber);
            if (stored.isPresent()) {
                byte[] bytes = stored.get();
                pageCache.put(cacheKey, bytes); // Warm-up RAM L1
                log.debug("[Cache L2 Blob Hit] key: {}", cacheKey);
                return bytes;
            }
        }

        // [Lớp 3] On-the-fly fallback render (bảo vệ bởi Semaphore chung)
        return renderAndCacheFromPdfBytes(null, pdf, pageNumber, clampedDpi, cacheKey, fileId, null);
    }

    public int pageCount(MaterialFile mf) throws IOException {
        if (mf != null && mf.getPageCount() != null && mf.getPageCount() > 0) {
            return mf.getPageCount();
        }
        byte[] pdfBytes = blobStore().loadRawPdf(mf.getId(), mf.getEducationLevel(), mf.getFileName())
                .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "Tệp PDF không tồn tại trên hệ thống"));
        try (PDDocument doc = Loader.loadPDF(pdfBytes)) {
            return doc.getNumberOfPages();
        }
    }

    public byte[] renderPage(MaterialFile mf, int pageNumber, int dpi) throws IOException {
        int clampedDpi = Math.min(Math.max(dpi, 72), MAX_DPI);
        String cacheKey = mf.getId() + "_v" + mf.getVersion() + "_p" + pageNumber + "_dpi" + clampedDpi;

        byte[] cached = pageCache.getIfPresent(cacheKey);
        if (cached != null) {
            return cached;
        }

        Optional<byte[]> stored = blobStore().loadRenderedPage(mf.getId(), mf.getEducationLevel(), pageNumber);
        if (stored.isPresent()) {
            byte[] bytes = stored.get();
            pageCache.put(cacheKey, bytes);
            return bytes;
        }

        byte[] pdfBytes = blobStore().loadRawPdf(mf.getId(), mf.getEducationLevel(), mf.getFileName())
                .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "Tệp PDF không tồn tại trên hệ thống"));
        return renderAndCacheFromPdfBytes(pdfBytes, null, pageNumber, clampedDpi, cacheKey, mf.getId(), mf.getEducationLevel());
    }

    public Optional<String> getPageSignedUrl(MaterialFile mf, int pageNumber) {
        if (mf == null || mf.getId() == null || pageNumber < 1) {
            return Optional.empty();
        }
        return blobStore().generatePageSignedUrl(mf.getId(), mf.getEducationLevel(), pageNumber);
    }

    public Map<String, String> getBatchPageSignedUrls(MaterialFile mf, List<Integer> pages) {
        Map<String, String> result = new LinkedHashMap<>();
        if (mf == null || mf.getId() == null || pages == null || !blobStore().isCloudEnabled()) {
            return result;
        }
        for (Integer page : pages) {
            if (page != null && page >= 1) {
                blobStore().generatePageSignedUrl(mf.getId(), mf.getEducationLevel(), page)
                        .ifPresent(url -> result.put(String.valueOf(page), url));
            }
        }
        return result;
    }

    private byte[] renderAndCacheFromPdfBytes(
            byte[] pdfBytes,
            Path pdfPath,
            int pageNumber,
            int clampedDpi,
            String cacheKey,
            Long fileId,
            String educationLevel) throws IOException {
        try {
            pdfRenderSemaphore.acquire();
        } catch (InterruptedException e) {
            Thread.currentThread().interrupt();
            throw new ResponseStatusException(HttpStatus.SERVICE_UNAVAILABLE, "Hệ thống đang bận render, vui lòng thử lại.");
        }

        try (PDDocument doc = (pdfBytes != null)
                ? Loader.loadPDF(pdfBytes)
                : Loader.loadPDF(new RandomAccessReadBufferedFile(pdfPath.toFile()))) {

            int index = pageNumber - 1;
            if (index < 0 || index >= doc.getNumberOfPages()) {
                throw new ResponseStatusException(HttpStatus.NOT_FOUND, "Trang không tồn tại: " + pageNumber);
            }

            BufferedImage img = new PDFRenderer(doc)
                    .renderImageWithDPI(index, clampedDpi, ImageType.RGB);

            ByteArrayOutputStream out = new ByteArrayOutputStream();
            ImageIO.write(img, "jpg", out);
            byte[] bytes = out.toByteArray();

            pageCache.put(cacheKey, bytes);
            if (fileId != null && !blobStore().renderedPageExists(fileId, educationLevel, pageNumber)) {
                try {
                    blobStore().saveRenderedPage(fileId, educationLevel, pageNumber, bytes);
                } catch (Exception ex) {
                    log.warn("[BlobStore] Không thể lưu cache trang p{} cho fileId={}: {}", pageNumber, fileId, ex.getMessage());
                }
            }
            log.debug("[Cache L3 Rendered Fallback] key: {} ({} bytes)", cacheKey, bytes.length);
            return bytes;
        } finally {
            pdfRenderSemaphore.release();
        }
    }
}
