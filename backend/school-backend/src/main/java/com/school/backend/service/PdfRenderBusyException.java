package com.school.backend.service;

/**
 * Ném ra khi hàng đợi render PDF đang bận quá thời gian chờ,
 * để controller trả HTTP 503 kèm header Retry-After.
 */
public class PdfRenderBusyException extends RuntimeException {

    private final int retryAfterSeconds;

    public PdfRenderBusyException(String message, int retryAfterSeconds) {
        super(message);
        this.retryAfterSeconds = Math.max(1, retryAfterSeconds);
    }

    public int getRetryAfterSeconds() {
        return retryAfterSeconds;
    }
}
