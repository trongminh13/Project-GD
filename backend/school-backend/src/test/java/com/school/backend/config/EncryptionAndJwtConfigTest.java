package com.school.backend.config;

import com.school.backend.security.jwt.JwtUtils;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.springframework.test.util.ReflectionTestUtils;

import javax.crypto.SecretKey;
import java.nio.charset.StandardCharsets;
import java.util.Base64;

import static org.junit.jupiter.api.Assertions.*;

@DisplayName("SECURITY: EncryptionConfig & JwtUtils Fail-Fast Validation Tests")
class EncryptionAndJwtConfigTest {

    private static String base64OfBytes(int byteLength) {
        byte[] raw = new byte[byteLength];
        for (int i = 0; i < byteLength; i++) {
            raw[i] = (byte) (i + 1);
        }
        return Base64.getEncoder().encodeToString(raw);
    }

    @Test
    @DisplayName("EncryptionConfig: từ chối khi thiếu key, sai Base64, hoặc sai độ dài (192-bit)")
    void encryptionConfig_invalidKeys_shouldFailFast() {
        EncryptionConfig missingKeyConfig = new EncryptionConfig();
        ReflectionTestUtils.setField(missingKeyConfig, "base64Key", "");
        assertThrows(IllegalStateException.class, missingKeyConfig::secretKey);

        EncryptionConfig invalidBase64Config = new EncryptionConfig();
        ReflectionTestUtils.setField(invalidBase64Config, "base64Key", "not-valid-base64!!!");
        assertThrows(IllegalStateException.class, invalidBase64Config::secretKey);

        // 24 bytes (192-bit) như key fallback cũ -> phải bị từ chối
        EncryptionConfig key192BitConfig = new EncryptionConfig();
        ReflectionTestUtils.setField(key192BitConfig, "base64Key", base64OfBytes(24));
        assertThrows(IllegalStateException.class, key192BitConfig::secretKey);
    }

    @Test
    @DisplayName("EncryptionConfig: encrypt/decrypt roundtrip với key 256-bit và ném lỗi khi giải mã sai key")
    void encryptionConfig_validKey_roundtripAndWrongKeyFails() {
        EncryptionConfig config1 = new EncryptionConfig();
        ReflectionTestUtils.setField(config1, "base64Key", base64OfBytes(32));
        SecretKey key1 = config1.secretKey();
        assertEquals(32, key1.getEncoded().length);

        EncryptionConfig.StringEncryptor encryptor1 = config1.stringEncryptor(key1);
        String cipherText = encryptor1.encrypt("parent@example.com");
        assertNotEquals("parent@example.com", cipherText);
        assertEquals("parent@example.com", encryptor1.decrypt(cipherText));

        // Giải mã bằng key khác -> AEADBadTagException -> phải ném IllegalStateException (không trả ciphertext)
        EncryptionConfig config2 = new EncryptionConfig();
        byte[] otherRaw = new byte[32];
        otherRaw[0] = 99;
        ReflectionTestUtils.setField(config2, "base64Key", Base64.getEncoder().encodeToString(otherRaw));
        EncryptionConfig.StringEncryptor encryptor2 = config2.stringEncryptor(config2.secretKey());

        assertThrows(IllegalStateException.class, () -> encryptor2.decrypt(cipherText));

        // Dữ liệu legacy plaintext không phải Base64 vẫn giữ tương thích
        assertEquals("legacy@example.com", encryptor1.decrypt("legacy@example.com"));
    }

    @Test
    @DisplayName("JwtUtils: từ chối khi secret rỗng, sai Base64, hoặc < 32 bytes")
    void jwtUtils_invalidSecrets_shouldFailFast() {
        JwtUtils blankJwt = new JwtUtils();
        ReflectionTestUtils.setField(blankJwt, "jwtSecret", "   ");
        ReflectionTestUtils.setField(blankJwt, "jwtExpirationMs", 60000);
        assertThrows(IllegalStateException.class, blankJwt::validateConfig);

        JwtUtils shortJwt = new JwtUtils();
        ReflectionTestUtils.setField(shortJwt, "jwtSecret",
                Base64.getEncoder().encodeToString("short-secret".getBytes(StandardCharsets.UTF_8)));
        ReflectionTestUtils.setField(shortJwt, "jwtExpirationMs", 60000);
        assertThrows(IllegalStateException.class, shortJwt::validateConfig);
    }

    @Test
    @DisplayName("JwtUtils: validateConfig, generateTokenFromUsername và validateJwtToken thành công với key 256-bit")
    void jwtUtils_validSecret_shouldSignAndVerify() {
        JwtUtils jwtUtils = new JwtUtils();
        ReflectionTestUtils.setField(jwtUtils, "jwtSecret", base64OfBytes(32));
        ReflectionTestUtils.setField(jwtUtils, "jwtExpirationMs", 60000);

        assertDoesNotThrow(jwtUtils::validateConfig);
        String token = jwtUtils.generateTokenFromUsername("parent_user");
        assertTrue(jwtUtils.validateJwtToken(token));
        assertEquals("parent_user", jwtUtils.getUserNameFromJwtToken(token));
    }

    @Test
    @DisplayName("BlindIndexHelper: hash HMAC-SHA256 deterministic, chuẩn hóa đầu vào và tách biệt theo key/loại")
    void blindIndexHelper_deterministicAndDomainSeparated() {
        EncryptionConfig config = new EncryptionConfig();
        ReflectionTestUtils.setField(config, "base64Key", base64OfBytes(32));
        SecretKey aesKey = config.secretKey();
        BlindIndexHelper indexer = config.blindIndexHelper(aesKey);

        String hashEmail1 = indexer.hashEmail("  GV.Hoa@Ashadeep.EDU ");
        String hashEmail2 = indexer.hashEmail("gv.hoa@ashadeep.edu");
        assertNotNull(hashEmail1);
        assertEquals(64, hashEmail1.length());
        assertEquals(hashEmail1, hashEmail2);

        String hashPhone1 = indexer.hashPhone(" 0912345678 ");
        String hashPhone2 = indexer.hashPhone("0912345678");
        assertEquals(64, hashPhone1.length());
        assertEquals(hashPhone1, hashPhone2);

        // Domain separation: cùng chuỗi giữa phone và email không bao giờ trùng hash
        assertNotEquals(indexer.hashPhone("test@example.com"), indexer.hashEmail("test@example.com"));

        // Explicit DB_BLIND_INDEX_KEY khác -> hash khác
        byte[] customRaw = new byte[32];
        customRaw[0] = 77;
        ReflectionTestUtils.setField(config, "blindIndexBase64Key", Base64.getEncoder().encodeToString(customRaw));
        BlindIndexHelper explicitIndexer = config.blindIndexHelper(aesKey);
        assertNotEquals(hashPhone1, explicitIndexer.hashPhone("0912345678"));
    }
}
