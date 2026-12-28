package com.school.backend.service;

import com.github.benmanes.caffeine.cache.Cache;
import com.github.benmanes.caffeine.cache.Caffeine;
import com.school.backend.entity.MaterialFile;
import jakarta.annotation.PreDestroy;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.apache.pdfbox.Loader;
import org.apache.pdfbox.io.IOUtils;
import org.apache.pdfbox.pdmodel.PDDocument;
import org.apache.pdfbox.rendering.ImageType;
import org.apache.pdfbox.rendering.PDFRenderer;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.beans.factory.annotation.Qualifier;
import org.springframework.beans.factory.annotation.Value;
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
import java.util.concurrent.TimeUnit;

@Slf4j
@Service
@RequiredArgsConstructor
public class MaterialPageService {

    private static final int MIN_DPI = 72;
    private static final long MAX_PAGE_CACHE_BYTES = 16L * 1024L * 1024L;

    @Qualifier("pdfRenderSemaphore")
    private final Semaphore pdfRenderSemaphore;

    @Value("${school.pdf.fallback-max-dpi:115}")
    private int maxFallbackDpi = 115;

    @Value("${school.pdf.render-wait-seconds:10}")
    private long renderWaitSeconds = 10L;

    @Value("${school.pdf.retry-after-seconds:3}")
    private int retryAfterSeconds = 3;

    @Value("${school.pdf.tmp-cache-max-files:2}")
    private int tmpCacheMaxFiles = 2;

    @Autowired(required = false)
    private MaterialBlobStore materialBlobStore;

    private volatile RawPdfTempCache rawPdfTempCache;

    private MaterialBlobStore blobStore() {
        return materialBlobStore != null ? materialBlobStore : new LocalMaterialBlobStore();
    }

    RawPdfTempCache getTempCache() {
        RawPdfTempCache current = rawPdfTempCache;
        if (current != null) {
            return current;
        }
        synchronized (this) {
            if (rawPdfTempCache == null) {
                rawPdfTempCache = new RawPdfTempCache(Math.max(1, Math.min(2, tmpCacheMaxFiles)));
            }
            return rawPdfTempCache;
        }
    }

    @PreDestroy
    public void cleanupTempCache() {
        RawPdfTempCache current = rawPdfTempCache;
        if (current != null) {
            current.cleanupAll();
        }
    }

    /**
     * Xóa ngay cache L1 (pageCache) và /tmp (RawPdfTempCache) cho một fileId sau khi tài liệu bị xóa.
     */
    public void evictFileCaches(Long fileId) {
        if (fileId == null) {
            return;
        }
        String pagePrefix = fileId + "_";
        pageCache.asMap().keySet().removeIf(k -> k.startsWith(pagePrefix));
        RawPdfTempCache cache = rawPdfTempCache;
        if (cache != null) {
            cache.invalidateByPrefix(fileId + "|");
        }
    }

    /**
     * Caffeine In-Memory Cache (L1 Cache) giới hạn theo dung lượng byte (≤ 16MB)
     * để tránh tràn RAM trên Render 512MB khi ảnh trang có độ phức tạp cao.
     */
    private final Cache<String, byte[]> pageCache = Caffeine.newBuilder()
            .maximumWeight(MAX_PAGE_CACHE_BYTES)
            .weigher((String key, byte[] val) -> val.length)
            .expireAfterAccess(Duration.ofMinutes(30))
            .build();

    /**
     * Đếm tổng số trang của tệp PDF từ đĩa (không nạp cả PDF vào Heap).
     */
    public int pageCount(Path pdf) throws IOException {
        if (!Files.exists(pdf)) {
            throw new ResponseStatusException(HttpStatus.NOT_FOUND, "Tệp PDF không tồn tại trên hệ thống");
        }
        try (PDDocument doc = Loader.loadPDF(pdf.toFile(), IOUtils.createTempFileOnlyStreamCache())) {
            return doc.getNumberOfPages();
        }
    }

    /**
     * Phân phối trang PDF sang ảnh JPEG với kiến trúc 3 lớp Cache:
     * - Lớp 1: Caffeine RAM Cache (≤ 16MB)
     * - Lớp 2: Disk / GCS Blob Store (ảnh pre-rendered)
     * - Lớp 3: Fallback On-the-fly Render có Semaphore + kiểm tra lại cache sau khi acquire
     */
    public byte[] renderPage(Path pdf, int pageNumber, int dpi, Long fileId, int version) throws IOException {
        if (!Files.exists(pdf)) {
            throw new ResponseStatusException(HttpStatus.NOT_FOUND, "Tệp PDF không tồn tại trên hệ thống");
        }

        int clampedDpi = clampDpi(dpi);
        String cacheKey = buildCacheKey(fileId, version, pageNumber, clampedDpi);

        byte[] l1 = pageCache.getIfPresent(cacheKey);
        if (l1 != null) {
            return l1;
        }
        if (fileId != null) {
            Optional<byte[]> stored = blobStore().loadRenderedPage(fileId, pageNumber);
            if (stored.isPresent()) {
                byte[] bytes = stored.get();
                pageCache.put(cacheKey, bytes);
                return bytes;
            }
        }

        byte[] rendered;
        acquireRenderPermit();
        try {
            // Double-check L1/L2 sau khi acquire phòng trường hợp luồng khác vừa render xong cùng trang
            byte[] recheckL1 = pageCache.getIfPresent(cacheKey);
            if (recheckL1 != null) {
                return recheckL1;
            }
            if (fileId != null) {
                Optional<byte[]> recheckL2 = blobStore().loadRenderedPage(fileId, pageNumber);
                if (recheckL2.isPresent()) {
                    byte[] bytes = recheckL2.get();
                    pageCache.put(cacheKey, bytes);
                    return bytes;
                }
            }
            rendered = renderFromPdfFile(pdf, pageNumber, clampedDpi, cacheKey);
        } finally {
            pdfRenderSemaphore.release();
        }
        persistRenderedPageQuietly(fileId, null, pageNumber, rendered);
        return rendered;
    }

    public int pageCount(MaterialFile mf) throws IOException {
        if (mf != null && mf.getPageCount() != null && mf.getPageCount() > 0) {
            return mf.getPageCount();
        }
        if (mf == null) {
            throw new ResponseStatusException(HttpStatus.NOT_FOUND, "Tệp PDF không tồn tại trên hệ thống");
        }
        try (RawPdfTempCache.Lease lease = acquireCachedRawPdf(mf)) {
            try (PDDocument doc = Loader.loadPDF(lease.path().toFile(), IOUtils.createTempFileOnlyStreamCache())) {
                return doc.getNumberOfPages();
            }
        }
    }

    public byte[] renderPage(MaterialFile mf, int pageNumber, int dpi) throws IOException {
        int clampedDpi = clampDpi(dpi);
        String cacheKey = buildCacheKey(mf.getId(), mf.getVersion(), pageNumber, clampedDpi);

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

        byte[] rendered;
        acquireRenderPermit();
        try {
            // Double-check L1 & L2 sau khi acquire semaphore để tránh tải/render trùng
            byte[] recheckL1 = pageCache.getIfPresent(cacheKey);
            if (recheckL1 != null) {
                return recheckL1;
            }
            Optional<byte[]> recheckL2 = blobStore().loadRenderedPage(mf.getId(), mf.getEducationLevel(), pageNumber);
            if (recheckL2.isPresent()) {
                byte[] bytes = recheckL2.get();
                pageCache.put(cacheKey, bytes);
                return bytes;
            }

            try (RawPdfTempCache.Lease lease = acquireCachedRawPdf(mf)) {
                rendered = renderFromPdfFile(lease.path(), pageNumber, clampedDpi, cacheKey);
            }
        } finally {
            pdfRenderSemaphore.release();
        }
        persistRenderedPageQuietly(mf.getId(), mf.getEducationLevel(), pageNumber, rendered);
        return rendered;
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

    public int resolveEffectiveDpi(int dpi) {
        return clampDpi(dpi);
    }

    private int clampDpi(int dpi) {
        int maxDpi = Math.max(MIN_DPI, maxFallbackDpi);
        return Math.min(Math.max(dpi, MIN_DPI), maxDpi);
    }

    private String buildCacheKey(Long fileId, int version, int pageNumber, int clampedDpi) {
        return (fileId != null ? fileId : "temp") + "_v" + version + "_p" + pageNumber + "_dpi" + clampedDpi;
    }

    private void acquireRenderPermit() {
        try {
            boolean acquired = pdfRenderSemaphore.tryAcquire(Math.max(0L, renderWaitSeconds), TimeUnit.SECONDS);
            if (!acquired) {
                throw new PdfRenderBusyException(
                        "Hệ thống đang bận render trang PDF khác, vui lòng thử lại sau giây lát.",
                        retryAfterSeconds);
            }
        } catch (InterruptedException e) {
            Thread.currentThread().interrupt();
            throw new PdfRenderBusyException(
                    "Yêu cầu render bị gián đoạn, vui lòng thử lại.",
                    retryAfterSeconds);
        }
    }

    private RawPdfTempCache.Lease acquireCachedRawPdf(MaterialFile mf) throws IOException {
        String key = mf.getId()
                + "|v" + mf.getVersion()
                + "|" + (mf.getEducationLevel() != null ? mf.getEducationLevel() : "")
                + "|" + mf.getFileName();
        return getTempCache()
                .acquire(key, target -> blobStore().downloadRawPdfToFile(
                        mf.getId(), mf.getEducationLevel(), mf.getFileName(), target))
                .orElseThrow(() -> new ResponseStatusException(
                        HttpStatus.NOT_FOUND, "Tệp PDF không tồn tại trên hệ thống"));
    }

    private byte[] renderFromPdfFile(
            Path pdfPath,
            int pageNumber,
            int clampedDpi,
            String cacheKey) throws IOException {
        try (PDDocument doc = Loader.loadPDF(pdfPath.toFile(), IOUtils.createTempFileOnlyStreamCache())) {
            int index = pageNumber - 1;
            if (index < 0 || index >= doc.getNumberOfPages()) {
                throw new ResponseStatusException(HttpStatus.NOT_FOUND, "Trang không tồn tại: " + pageNumber);
            }

            PDFRenderer renderer = new PDFRenderer(doc);
            renderer.setSubsamplingAllowed(true);
            BufferedImage img = renderer.renderImageWithDPI(index, clampedDpi, ImageType.RGB);
            byte[] bytes;
            try (ByteArrayOutputStream out = new ByteArrayOutputStream()) {
                ImageIO.write(img, "jpg", out);
                bytes = out.toByteArray();
            } finally {
                img.flush();
            }

            // Đặt vào L1 trước khi nhả semaphore để luồng khác chờ cùng trang trúng ngay L1
            pageCache.put(cacheKey, bytes);
            log.debug("[Cache L3 Rendered Fallback] key: {} ({} bytes)", cacheKey, bytes.length);
            return bytes;
        }
    }

    private void persistRenderedPageQuietly(Long fileId, String educationLevel, int pageNumber, byte[] bytes) {
        if (fileId == null) {
            return;
        }
        try {
            blobStore().saveRenderedPage(fileId, educationLevel, pageNumber, bytes);
        } catch (Exception ex) {
            log.warn("[BlobStore] Không thể lưu cache trang p{} cho fileId={}: {}", pageNumber, fileId, ex.getMessage());
        }
    }
}
