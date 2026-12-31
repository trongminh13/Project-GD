package com.school.backend.exception;

import lombok.Getter;

/**
 * Lỗi cấu hình khi credentials hiện tại không hỗ trợ ký V4 Signed URL (không triển khai ServiceAccountSigner).
 */
@Getter
public class StorageSigningUnavailableException extends RuntimeException {
    public static final String ERROR_CODE = "STORAGE_SIGNING_UNAVAILABLE";

    private final String errorCode = ERROR_CODE;
    private final String credentialsType;

    public StorageSigningUnavailableException(String credentialsType, String userMessage) {
        super(userMessage);
        this.credentialsType = credentialsType;
    }
}
