package com.school.backend.service;

import com.school.backend.entity.MaterialFile;
import com.school.backend.repository.MaterialFileRepository;
import lombok.extern.slf4j.Slf4j;
import org.apache.pdfbox.Loader;
import org.apache.pdfbox.pdmodel.PDDocument;
import org.apache.pdfbox.rendering.ImageType;
import org.apache.pdfbox.rendering.PDFRenderer;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.beans.factory.annotation.Qualifier;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.boot.context.event.ApplicationReadyEvent;
import org.springframework.context.event.EventListener;
import org.springframework.scheduling.annotation.Async;
import org.springframework.stereotype.Service;

import javax.imageio.IIOImage;
import javax.imageio.ImageIO;
import javax.imageio.ImageWriteParam;
import javax.imageio.ImageWriter;
import javax.imageio.stream.ImageOutputStream;
import java.awt.image.BufferedImage;
import java.io.IOException;
import java.time.LocalDateTime;
import java.util.Iterator;
import java.util.List;
import java.util.concurrent.CompletableFuture;
import java.util.concurrent.Executor;
import java.util.concurrent.Semaphore;

@Slf4j
@Service
public class PdfPreRenderJob {

    private static final int RENDER_DPI   = 120; // Độ phân giải tối ưu cho màn hình di động
    private static final int MAX_FILE_MB  = 200; // Giới hạn kích thước file an toàn
    private static final int MAX_PAGES    = 400; // Giới hạn số trang xử lý
    private static final int JPEG_QUALITY = 80;  // 80% chất lượng cân bằng dung lượng và độ sắc nét

    private final MaterialFileRepository materialFileRepository;
    private final Semaphore pdfRenderSemaphore;
    private final Executor pdfRenderExecutor;

    @Value("${school.pdf.prerender-on-startup:true}")
    private boolean prerenderOnStartup = true;

    public PdfPreRenderJob(
            MaterialFileRepository materialFileRepository,
            @Qualifier("pdfRenderSemaphore") Semaphore pdfRenderSemaphore,
            @Qualifier("pdfRenderExecutor") Executor pdfRenderExecutor) {
        this.materialFileRepository = materialFileRepository;
        this.pdfRenderSemaphore = pdfRenderSemaphore;
        this.pdfRenderExecutor = pdfRenderExecutor;
    }

    /**
     * Tự động quét và kích hoạt render bất đồng bộ cho các tài liệu chưa hoàn thành pre-render khi hệ thống khởi động.
     */
    @EventListener(ApplicationReadyEvent.class)
    public void backfillUnrenderedMaterials() {
        if (!prerenderOnStartup) {
            log.info("[PreRender] Bỏ qua quét backfill lúc khởi động (school.pdf.prerender-on-startup=false)");
            return;
        }
        log.info("[PreRender] Bắt đầu quét backfill tài liệu chưa hoàn thành pre-render...");
        List<MaterialFile> unrendered = materialFileRepository.findByRenderedAtIsNull();
        for (MaterialFile mf : unrendered) {
            if (mf.getMaterial() != null && "PUBLISHED".equals(mf.getMaterial().getStatus())) {
                Long fileId = mf.getId();
                log.info("[PreRender-Backfill] Đẩy tác vụ render nền lên pdfRenderExecutor cho fileId={}", fileId);
                pdfRenderExecutor.execute(() -> renderFileInternal(fileId));
            }
        }
    }

    /**
     * Render toàn bộ các trang của tài liệu bất đồng bộ.
     */
    @Async("pdfRenderExecutor")
    public CompletableFuture<Void> preRenderAllPages(Long materialFileId) {
        renderFileInternal(materialFileId);
        return CompletableFuture.completedFuture(null);
    }

    @Autowired(required = false)
    private MaterialBlobStore materialBlobStore;

    private MaterialBlobStore blobStore() {
        return materialBlobStore != null ? materialBlobStore : new LocalMaterialBlobStore();
    }

    /**
     * Thực thi render từng trang PDF sang JPEG; dùng chung cho cả backfill lẫn gọi @Async từ ngoài.
     */
    void renderFileInternal(Long materialFileId) {
        MaterialFile mf = materialFileRepository.findById(materialFileId).orElse(null);
        if (mf == null || mf.getRenderedAt() != null) {
            return;
        }

        MaterialBlobStore store = blobStore();
        byte[] pdfBytes;
        try {
            pdfBytes = store.loadRawPdf(materialFileId, mf.getFileName()).orElse(null);
        } catch (Exception ex) {
            log.warn("[PreRender] Từ chối đường dẫn tệp không hợp lệ cho materialFileId={}: {}", materialFileId, ex.getMessage());
            return;
        }

        if (pdfBytes == null || pdfBytes.length == 0) {
            log.warn("[PreRender] Tệp PDF không tồn tại cho materialFileId={}", materialFileId);
            return;
        }

        try {
            long fileMb = pdfBytes.length / (1024L * 1024L);
            if (fileMb > MAX_FILE_MB) {
                log.warn("[PreRender] File {} dung lượng {}MB vượt ngưỡng cho phép {}MB", materialFileId, fileMb, MAX_FILE_MB);
                return;
            }

            try (PDDocument doc = Loader.loadPDF(pdfBytes)) {
                int totalPages = doc.getNumberOfPages();
                if (totalPages > MAX_PAGES) {
                    log.warn("[PreRender] File {} có {} trang vượt giới hạn {} trang", materialFileId, totalPages, MAX_PAGES);
                    return;
                }

                PDFRenderer renderer = new PDFRenderer(doc);
                int renderedSuccessCount = 0;
                for (int i = 0; i < totalPages; i++) {
                    int pageNum = i + 1;
                    if (store.renderedPageExists(materialFileId, pageNum)) {
                        renderedSuccessCount++;
                        continue; // Bỏ qua nếu đã render từ trước
                    }

                    try {
                        pdfRenderSemaphore.acquire();
                        try {
                            BufferedImage img = renderer.renderImageWithDPI(i, RENDER_DPI, ImageType.RGB);
                            byte[] jpegBytes = encodeJpegBytes(img, JPEG_QUALITY);
                            store.saveRenderedPage(materialFileId, pageNum, jpegBytes);
                            renderedSuccessCount++;
                        } finally {
                            pdfRenderSemaphore.release();
                        }
                    } catch (Exception pageEx) {
                        log.warn("[PreRender] Bỏ qua trang {} của fileId={} do lỗi render: {}", pageNum, materialFileId, pageEx.getMessage());
                    }
                }

                if (renderedSuccessCount > 0) {
                    mf.setRenderedAt(LocalDateTime.now());
                    materialFileRepository.save(mf);
                    log.info("[PreRender] Hoàn thành pre-render {}/{} trang cho fileId={} (cloud={})",
                            renderedSuccessCount, totalPages, materialFileId, store.isCloudEnabled());
                }
            }

        } catch (Exception e) {
            log.error("[PreRender] Lỗi trong quá trình pre-render fileId={}: {}", materialFileId, e.getMessage(), e);
        }
    }

    private byte[] encodeJpegBytes(BufferedImage img, int quality) throws IOException {
        Iterator<ImageWriter> writers = ImageIO.getImageWritersByFormatName("jpeg");
        if (!writers.hasNext()) {
            throw new IllegalStateException("Không tìm thấy JPEG ImageWriter trong JVM");
        }
        ImageWriter writer = writers.next();
        ImageWriteParam param = writer.getDefaultWriteParam();
        param.setCompressionMode(ImageWriteParam.MODE_EXPLICIT);
        param.setCompressionQuality(quality / 100f);

        try (java.io.ByteArrayOutputStream baos = new java.io.ByteArrayOutputStream();
             ImageOutputStream ios = ImageIO.createImageOutputStream(baos)) {
            writer.setOutput(ios);
            writer.write(null, new IIOImage(img, null, null), param);
            writer.dispose();
            ios.flush();
            return baos.toByteArray();
        }
    }
}
