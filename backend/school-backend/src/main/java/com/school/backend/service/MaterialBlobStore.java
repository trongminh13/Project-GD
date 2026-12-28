package com.school.backend.service;

import java.io.IOException;
import java.nio.file.Files;
import java.nio.file.Path;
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

    /**
     * Lưu tệp PDF gốc từ file tạm trên đĩa để tránh nạp toàn bộ tệp vào Java Heap.
     */
    default void saveRawPdfFromFile(Long fileId, String educationLevel, String safeFileName, Path sourceFile) throws IOException {
        saveRawPdf(fileId, educationLevel, safeFileName, Files.readAllBytes(sourceFile));
    }

    Optional<byte[]> loadRawPdf(Long fileId, String educationLevel, String safeFileName) throws IOException;

    /**
     * Tải trực tiếp tệp PDF gốc xuống targetFile để tránh nạp toàn bộ tệp vào Java Heap.
     * Trả về false nếu tệp không tồn tại trên kho lưu trữ.
     */
    default boolean downloadRawPdfToFile(Long fileId, String educationLevel, String safeFileName, Path targetFile) throws IOException {
        Optional<byte[]> bytes = loadRawPdf(fileId, educationLevel, safeFileName);
        if (bytes.isEmpty()) {
            return false;
        }
        Files.write(targetFile, bytes.get());
        return true;
    }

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
     * Ký V4 Signed PUT URL cho phép client đẩy tệp PDF gốc trực tiếp lên kho lưu trữ (GCS).
     */
    default Optional<String> generateRawPdfUploadSignedUrl(
            Long fileId, String educationLevel, String contentType, long ttlMinutes) {
        return Optional.empty();
    }

    /**
     * Đọc tối đa maxBytes byte đầu tiên của tệp PDF gốc để xác thực magic bytes (%PDF-) mà không tải cả tệp vào RAM.
     */
    default Optional<byte[]> readRawPdfHeaderBytes(
            Long fileId, String educationLevel, String safeFileName, int maxBytes) throws IOException {
        Optional<byte[]> all = loadRawPdf(fileId, educationLevel, safeFileName);
        if (all.isEmpty()) return Optional.empty();
        byte[] bytes = all.get();
        int len = Math.min(bytes.length, Math.max(0, maxBytes));
        byte[] head = new byte[len];
        System.arraycopy(bytes, 0, head, 0, len);
        return Optional.of(head);
    }

    /**
     * Xóa toàn bộ blob liên quan tới một MaterialFile (raw/{level}/{fileId}/ và pages/{level}/{fileId}/).
     */
    void deleteFileBlobs(Long fileId, String educationLevel);

    default void deleteFileBlobs(Long fileId) {
        deleteFileBlobs(fileId, null);
    }
}
