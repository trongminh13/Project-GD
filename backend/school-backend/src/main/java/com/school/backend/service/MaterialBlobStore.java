package com.school.backend.service;

import java.io.IOException;
import java.util.Optional;

/**
 * Lớp trừu tượng lưu trữ tệp PDF gốc và ảnh trang đã pre-render (Local Disk hoặc GCS Private Bucket).
 */
public interface MaterialBlobStore {

    boolean isCloudEnabled();

    void saveRawPdf(Long fileId, String safeFileName, byte[] pdfBytes) throws IOException;

    Optional<byte[]> loadRawPdf(Long fileId, String safeFileName) throws IOException;

    boolean rawPdfExists(Long fileId, String safeFileName);

    void saveRenderedPage(Long fileId, int pageNumber, byte[] jpegBytes) throws IOException;

    Optional<byte[]> loadRenderedPage(Long fileId, int pageNumber) throws IOException;

    boolean renderedPageExists(Long fileId, int pageNumber);

    Optional<String> generatePageSignedUrl(Long fileId, int pageNumber);

    Optional<String> generateRawPdfSignedUrl(Long fileId, String safeFileName);

    /**
     * Xóa toàn bộ blob liên quan tới một MaterialFile (raw/{fileId}/ và pages/{fileId}/) để tránh rác dung lượng.
     */
    void deleteFileBlobs(Long fileId);
}
