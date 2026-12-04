package com.school.backend.config;

import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;

import javax.crypto.AEADBadTagException;
import javax.crypto.Cipher;
import javax.crypto.SecretKey;
import javax.crypto.spec.GCMParameterSpec;
import javax.crypto.spec.SecretKeySpec;
import java.security.SecureRandom;
import java.util.Base64;

@Configuration
public class EncryptionConfig {

    private static final Logger log = LoggerFactory.getLogger(EncryptionConfig.class);
    private static final String AES_ALGORITHM = "AES";
    private static final String AES_TRANSFORMATION = "AES/GCM/NoPadding";
    private static final int GCM_TAG_LENGTH = 128;
    private static final int GCM_IV_LENGTH = 12;
    private static final int AES_KEY_LENGTH = 256;

    @Value("${school.app.dbEncryptionKey:}")
    private String base64Key;

    @Value("${school.app.dbBlindIndexKey:}")
    private String blindIndexBase64Key;

    @Bean
    public SecretKey secretKey() {
        if (base64Key == null || base64Key.isBlank()) {
            throw new IllegalStateException(
                    "DB_ENCRYPTION_KEY (school.app.dbEncryptionKey) is required and must not be blank.");
        }
        byte[] decodedKey;
        try {
            decodedKey = Base64.getDecoder().decode(base64Key.trim());
        } catch (IllegalArgumentException e) {
            throw new IllegalStateException("DB_ENCRYPTION_KEY must be a valid Base64-encoded string.", e);
        }
        if (decodedKey.length != AES_KEY_LENGTH / 8) {
            throw new IllegalStateException(
                    "DB_ENCRYPTION_KEY must decode to exactly 32 bytes (256 bits), got " + decodedKey.length + " bytes.");
        }
        return new SecretKeySpec(decodedKey, AES_ALGORITHM);
    }

    @Bean
    public StringEncryptor stringEncryptor(SecretKey secretKey) {
        return new StringEncryptor(secretKey);
    }

    @Bean
    public BlindIndexHelper blindIndexHelper(SecretKey secretKey) {
        if (blindIndexBase64Key != null && !blindIndexBase64Key.isBlank()) {
            try {
                return BlindIndexHelper.fromBase64Key(blindIndexBase64Key);
            } catch (IllegalArgumentException e) {
                throw new IllegalStateException("DB_BLIND_INDEX_KEY must be a valid Base64-encoded string.", e);
            }
        }
        return BlindIndexHelper.deriveFromEncryptionKey(secretKey);
    }

    public static class StringEncryptor {

        private final SecretKey secretKey;
        private final SecureRandom secureRandom;

        public StringEncryptor(SecretKey secretKey) {
            this.secretKey = secretKey;
            this.secureRandom = new SecureRandom();
        }

        public String encrypt(String plainText) {
            if (plainText == null || plainText.isEmpty()) {
                return plainText;
            }
            try {
                byte[] iv = new byte[GCM_IV_LENGTH];
                secureRandom.nextBytes(iv);

                Cipher cipher = Cipher.getInstance(AES_TRANSFORMATION);
                GCMParameterSpec parameterSpec = new GCMParameterSpec(GCM_TAG_LENGTH, iv);
                cipher.init(Cipher.ENCRYPT_MODE, secretKey, parameterSpec);

                byte[] encrypted = cipher.doFinal(plainText.getBytes());

                // Combine IV + encrypted data
                byte[] combined = new byte[iv.length + encrypted.length];
                System.arraycopy(iv, 0, combined, 0, iv.length);
                System.arraycopy(encrypted, 0, combined, iv.length, encrypted.length);

                return Base64.getEncoder().encodeToString(combined);
            } catch (Exception e) {
                throw new RuntimeException("Encryption failed", e);
            }
        }

        public String decrypt(String cipherText) {
            if (cipherText == null || cipherText.isEmpty()) {
                return cipherText;
            }
            byte[] combined;
            try {
                combined = Base64.getDecoder().decode(cipherText);
            } catch (IllegalArgumentException e) {
                log.warn("Value is not valid Base64, treating as legacy unencrypted data.");
                return cipherText;
            }

            // AES-GCM minimum payload = 12-byte IV + 16-byte authentication tag
            if (combined.length < GCM_IV_LENGTH + (GCM_TAG_LENGTH / 8)) {
                log.warn("Decoded payload too short for AES-GCM, treating as legacy unencrypted data.");
                return cipherText;
            }

            try {
                byte[] iv = new byte[GCM_IV_LENGTH];
                System.arraycopy(combined, 0, iv, 0, iv.length);

                byte[] encrypted = new byte[combined.length - iv.length];
                System.arraycopy(combined, iv.length, encrypted, 0, encrypted.length);

                Cipher cipher = Cipher.getInstance(AES_TRANSFORMATION);
                GCMParameterSpec parameterSpec = new GCMParameterSpec(GCM_TAG_LENGTH, iv);
                cipher.init(Cipher.DECRYPT_MODE, secretKey, parameterSpec);

                byte[] decrypted = cipher.doFinal(encrypted);
                return new String(decrypted);
            } catch (AEADBadTagException e) {
                throw new IllegalStateException("Decryption failed: invalid DB_ENCRYPTION_KEY or tampered ciphertext.", e);
            } catch (Exception e) {
                throw new IllegalStateException("Decryption failed unexpectedly.", e);
            }
        }
    }
}
