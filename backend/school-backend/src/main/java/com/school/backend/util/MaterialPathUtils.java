package com.school.backend.util;

import java.nio.file.Path;
import java.nio.file.Paths;
import java.util.Locale;

/**
 * Tiện ích chuẩn hóa và xác thực đường dẫn tệp học liệu số để phòng chống Path Traversal và Header Injection.
 */
public final class MaterialPathUtils {

    private static final String MATERIALS_DIR = "uploads/materials";

    private MaterialPathUtils() {
    }

    public static Path getMaterialsBaseDir() {
        return Paths.get(MATERIALS_DIR).toAbsolutePath().normalize();
    }

    /**
     * Chỉ cho phép tên tệp phẳng, không chứa ký tự chuyển hướng thư mục hoặc ký tự điều khiển.
     */
    public static String sanitizeFileName(String rawFileName) {
        if (rawFileName == null || rawFileName.trim().isEmpty()) {
            throw new IllegalArgumentException("Tên tệp không được để trống.");
        }
        String trimmed = rawFileName.trim();
        if (trimmed.contains("..")
                || trimmed.contains("/")
                || trimmed.contains("\\")
                || trimmed.indexOf('\0') >= 0
                || trimmed.indexOf('\r') >= 0
                || trimmed.indexOf('\n') >= 0) {
            throw new IllegalArgumentException("Tên tệp chứa ký tự đường dẫn hoặc ký tự điều khiển không hợp lệ.");
        }
        String cleaned = trimmed.replace("\"", "");
        if (cleaned.isEmpty() || ".".equals(cleaned)) {
            throw new IllegalArgumentException("Tên tệp không hợp lệ.");
        }
        return cleaned;
    }

    /**
     * Giải quyết đường dẫn vật lý bên trong uploads/materials và xác nhận không thoát khỏi thư mục gốc.
     */
    public static Path resolveSafeMaterialPath(String fileName) {
        String safeName = sanitizeFileName(fileName);
        Path baseDir = getMaterialsBaseDir();
        Path resolved = baseDir.resolve(safeName).normalize();
        if (!resolved.startsWith(baseDir) || !resolved.getParent().equals(baseDir)) {
            throw new SecurityException("Phát hiện hành vi Path Traversal bất hợp pháp.");
        }
        return resolved;
    }

    /**
     * Chỉ chấp nhận URL HTTP/HTTPS hoặc đường dẫn tương đối nội bộ bắt đầu bằng '/'.
     */
    public static String validateFileUrl(String fileUrl) {
        if (fileUrl == null || fileUrl.trim().isEmpty()) {
            return fileUrl;
        }
        String trimmed = fileUrl.trim();
        String lower = trimmed.toLowerCase(Locale.ROOT);
        if (lower.startsWith("http://") || lower.startsWith("https://") || trimmed.startsWith("/")) {
            return trimmed;
        }
        throw new IllegalArgumentException("Đường dẫn tệp (fileUrl) không hợp lệ.");
    }
}
