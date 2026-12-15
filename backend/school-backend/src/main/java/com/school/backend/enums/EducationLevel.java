package com.school.backend.enums;

/**
 * Định nghĩa các cấp bậc học theo hệ thống giáo dục Việt Nam:
 * - PRIMARY: Tiểu học (Lớp 1 đến Lớp 5)
 * - SECONDARY: Trung học cơ sở / THCS (Lớp 6 đến Lớp 9)
 * - HIGH_SCHOOL: Trung học phổ thông / THPT (Lớp 10 đến Lớp 12)
 */
public enum EducationLevel {
    PRIMARY("Tiểu học", "Tiểu học", "Cấp 1", "Trường Tiểu học Đại Việt"),
    SECONDARY("Trung học cơ sở", "THCS", "Cấp 2", "Trường THCS Đại Việt"),
    HIGH_SCHOOL("Trung học phổ thông", "THPT", "Cấp 3", "Trường THPT Đại Việt");

    private final String fullName;
    private final String shortName;
    private final String levelLabel;
    private final String defaultSchoolName;

    EducationLevel(String fullName, String shortName, String levelLabel, String defaultSchoolName) {
        this.fullName = fullName;
        this.shortName = shortName;
        this.levelLabel = levelLabel;
        this.defaultSchoolName = defaultSchoolName;
    }

    public String getDisplayName() {
        return shortName;
    }

    public String getFullName() {
        return fullName;
    }

    public String getShortName() {
        return shortName;
    }

    public String getLevelLabel() {
        return levelLabel;
    }

    public String getDefaultSchoolName() {
        return defaultSchoolName;
    }

    private static final java.util.regex.Pattern FIRST_NUMBER_PATTERN =
            java.util.regex.Pattern.compile("\\d+");

    /**
     * Suy diễn cấp bậc học dựa trên khối lớp (grade).
     * Hỗ trợ các định dạng như: "1", "3", "10", "3A1", "6A1", "10-A1".
     */
    public static EducationLevel fromGrade(String gradeStr) {
        if (gradeStr == null || gradeStr.trim().isEmpty()) {
            return PRIMARY;
        }

        // Chỉ tách cụm chữ số đầu tiên (ví dụ "3A1" -> "3", "6A1" -> "6", "10-A1" -> "10")
        java.util.regex.Matcher matcher = FIRST_NUMBER_PATTERN.matcher(gradeStr);
        if (!matcher.find()) {
            return PRIMARY;
        }

        try {
            int grade = Integer.parseInt(matcher.group());
            if (grade <= 5) {
                return PRIMARY;
            } else if (grade <= 9) {
                return SECONDARY;
            } else {
                return HIGH_SCHOOL;
            }
        } catch (NumberFormatException e) {
            return PRIMARY;
        }
    }

    /**
     * Tên thư mục lưu trữ chuẩn trên GCS / Local (không chứa khoảng trắng).
     */
    public String toStorageFolder() {
        return switch (this) {
            case PRIMARY -> "primary";
            case SECONDARY -> "secondary";
            case HIGH_SCHOOL -> "high_school";
        };
    }

    /**
     * Chuẩn hóa và kiểm tra tên thư mục cấp học hợp lệ (chống path traversal).
     */
    public static String normalizeStorageFolder(String rawLevel) {
        if (rawLevel == null || rawLevel.isBlank()) {
            return null;
        }
        String normalized = rawLevel.trim().toLowerCase(java.util.Locale.ROOT);
        return switch (normalized) {
            case "primary", "secondary", "high_school", "shared" -> normalized;
            default -> null;
        };
    }
}
