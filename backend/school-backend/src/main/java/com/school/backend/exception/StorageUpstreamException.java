package com.school.backend.exception;

import lombok.Getter;

/**
 * Lỗi giao tiếp với kho lưu trữ đối tượng (GCS). Không mang bucket, object path hay signed URL trong message công khai.
 */
@Getter
public class StorageUpstreamException extends RuntimeException {
    public static final String ERROR_CODE = "STORAGE_UNAVAILABLE";

    private final String errorCode = ERROR_CODE;
    private final int httpCode;
    private final String category;
    private final String exceptionType;
    private final String sanitizedMessage;

    public StorageUpstreamException(
            int httpCode,
            String category,
            String exceptionType,
            String sanitizedMessage,
            String userMessage,
            Throwable cause) {
        super(userMessage, cause);
        this.httpCode = httpCode;
        this.category = category;
        this.exceptionType = exceptionType;
        this.sanitizedMessage = sanitizedMessage;
    }
}
