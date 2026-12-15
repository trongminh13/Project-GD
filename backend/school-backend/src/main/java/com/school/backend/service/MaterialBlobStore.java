package com.school.backend.service;

import java.io.IOException;
import java.util.Optional;

/**
 * Lớp trừu tượng lưu trữ tệp PDF gốc và ảnh trang đã pre-render (Local Disk hoặc GCS Private Bucket).
 */
public interface MaterialBlobStore {

    boolean isCloudEnabled();

    void saveRawPdf(Long fileId, String educationLevel, String safeFileName, byte[] pdfBytes) throws IOException;

    default void saveRawPdf(Long fileId, String safeFileName, byte[] pdfBytes) throws IOException {
        saveRawPdf(fileId, null, safeFileName, pdfBytes);
    }

    Optional<byte[]> loadRawPdf(Long fileId, String educationLevel, String safeFileName) throws IOException;

    default Optional<byte[]> loadRawPdf(Long fileId, String safeFileName) throws IOException {
        return loadRawPdf(fileId, null, safeFileName);
    }

    boolean rawPdfExists(Long fileId, String educationLevel, String safeFileName);

    default boolean rawPdfExists(Long fileId, String safeFileName) {
        return rawPdfExists(fileId, null, safeFileName);
    }

    void saveRenderedPage(Long fileId, String educationLevel, int pageNumber, byte[] jpegBytes) throws IOException;

    default void saveRenderedPage(Long fileId, int pageNumber, byte[] jpegBytes) throws IOException {
        saveRenderedPage(fileId, null, pageNumber, jpegBytes);
    }

    Optional<byte[]> loadRenderedPage(Long fileId, String educationLevel, int pageNumber) throws IOException;

    default Optional<byte[]> loadRenderedPage(Long fileId, int pageNumber) throws IOException {
        return loadRenderedPage(fileId, null, pageNumber);
    }

    boolean renderedPageExists(Long fileId, String educationLevel, int pageNumber);

    default boolean renderedPageExists(Long fileId, int pageNumber) {
        return renderedPageExists(fileId, null, pageNumber);
    }

    Optional<String> generatePageSignedUrl(Long fileId, String educationLevel, int pageNumber);

    default Optional<String> generatePageSignedUrl(Long fileId, int pageNumber) {
        return generatePageSignedUrl(fileId, null, pageNumber);
    }

    Optional<String> generateRawPdfSignedUrl(Long fileId, String educationLevel, String safeFileName);

    default Optional<String> generateRawPdfSignedUrl(Long fileId, String safeFileName) {
        return generateRawPdfSignedUrl(fileId, null, safeFileName);
    }

    /**
     * Xóa toàn bộ blob liên quan tới một MaterialFile (raw/{level}/{fileId}/ và pages/{level}/{fileId}/).
     */
    void deleteFileBlobs(Long fileId, String educationLevel);

    default void deleteFileBlobs(Long fileId) {
        deleteFileBlobs(fileId, null);
    }
}
