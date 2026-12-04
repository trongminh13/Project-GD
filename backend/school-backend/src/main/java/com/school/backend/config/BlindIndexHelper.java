package com.school.backend.config;

import javax.crypto.Mac;
import javax.crypto.SecretKey;
import javax.crypto.spec.SecretKeySpec;
import java.nio.charset.StandardCharsets;
import java.security.GeneralSecurityException;
import java.util.Base64;
import java.util.HexFormat;
import java.util.Locale;

/**
 * Tạo Blind Index xác định bằng HMAC-SHA256 cho các cột PII mã hóa AES-GCM (Random IV),
 * cho phép tra cứu O(1) và ép ràng buộc UNIQUE trên DB mà không làm lộ dữ liệu gốc.
 */
public class BlindIndexHelper {

    private static final String HMAC_ALGORITHM = "HmacSHA256";
    private static final byte[] DOMAIN_DERIVATION_LABEL = "BLIND_INDEX_KEY_V1".getBytes(StandardCharsets.UTF_8);
    private static final HexFormat HEX_FORMAT = HexFormat.of();

    private static volatile BlindIndexHelper staticInstance;

    private final SecretKey hmacKey;

    public BlindIndexHelper(SecretKey hmacKey) {
        if (hmacKey == null) {
            throw new IllegalArgumentException("hmacKey must not be null");
        }
        this.hmacKey = hmacKey;
    }

    /**
     * Dẫn xuất khóa HMAC riêng biệt miền từ AES SecretKey khi chưa cấu hình DB_BLIND_INDEX_KEY riêng.
     */
    public static BlindIndexHelper deriveFromEncryptionKey(SecretKey encryptionKey) {
        try {
            Mac mac = Mac.getInstance(HMAC_ALGORITHM);
            mac.init(new SecretKeySpec(encryptionKey.getEncoded(), HMAC_ALGORITHM));
            byte[] derived = mac.doFinal(DOMAIN_DERIVATION_LABEL);
            return new BlindIndexHelper(new SecretKeySpec(derived, HMAC_ALGORITHM));
        } catch (GeneralSecurityException e) {
            throw new IllegalStateException("Failed to derive blind index key", e);
        }
    }

    public static BlindIndexHelper fromBase64Key(String base64Key) {
        byte[] decoded = Base64.getDecoder().decode(base64Key.trim());
        if (decoded.length < 32) {
            throw new IllegalStateException(
                    "DB_BLIND_INDEX_KEY must decode to at least 32 bytes (256 bits), got " + decoded.length + " bytes.");
        }
        return new BlindIndexHelper(new SecretKeySpec(decoded, HMAC_ALGORITHM));
    }

    public static void setStaticInstance(BlindIndexHelper instance) {
        staticInstance = instance;
    }

    public static String hashPhoneStatic(String phone) {
        return staticInstance != null ? staticInstance.hashPhone(phone) : null;
    }

    public static String hashEmailStatic(String email) {
        return staticInstance != null ? staticInstance.hashEmail(email) : null;
    }

    public String normalizePhone(String phone) {
        if (phone == null) {
            return null;
        }
        String trimmed = phone.trim();
        return trimmed.isEmpty() ? null : trimmed;
    }

    public String normalizeEmail(String email) {
        if (email == null) {
            return null;
        }
        String normalized = email.trim().toLowerCase(Locale.ROOT);
        return normalized.isEmpty() ? null : normalized;
    }

    public String hashPhone(String phone) {
        String normalized = normalizePhone(phone);
        return normalized != null ? computeHmac("phone:" + normalized) : null;
    }

    public String hashEmail(String email) {
        String normalized = normalizeEmail(email);
        return normalized != null ? computeHmac("email:" + normalized) : null;
    }

    private String computeHmac(String canonicalInput) {
        try {
            Mac mac = Mac.getInstance(HMAC_ALGORITHM);
            mac.init(hmacKey);
            byte[] digest = mac.doFinal(canonicalInput.getBytes(StandardCharsets.UTF_8));
            return HEX_FORMAT.formatHex(digest);
        } catch (GeneralSecurityException e) {
            throw new IllegalStateException("Blind index computation failed", e);
        }
    }
}
