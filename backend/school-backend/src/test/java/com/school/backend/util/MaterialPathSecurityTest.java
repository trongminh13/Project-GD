package com.school.backend.util;

import org.junit.jupiter.api.Test;

import java.nio.file.Path;

import static org.junit.jupiter.api.Assertions.*;

class MaterialPathSecurityTest {

    @Test
    void sanitizeFileName_acceptsPlainSafeNamesAndStripsQuotes() {
        assertEquals("lecture_01.pdf", MaterialPathUtils.sanitizeFileName("  lecture_01.pdf  "));
        assertEquals("chuong1.pdf", MaterialPathUtils.sanitizeFileName("chuong\"1.pdf"));
    }

    @Test
    void sanitizeFileName_rejectsTraversalAndControlCharacters() {
        assertThrows(IllegalArgumentException.class, () -> MaterialPathUtils.sanitizeFileName("../secret.pdf"));
        assertThrows(IllegalArgumentException.class, () -> MaterialPathUtils.sanitizeFileName("..\\secret.pdf"));
        assertThrows(IllegalArgumentException.class, () -> MaterialPathUtils.sanitizeFileName("sub/file.pdf"));
        assertThrows(IllegalArgumentException.class, () -> MaterialPathUtils.sanitizeFileName("file\r\nSet-Cookie: evil"));
        assertThrows(IllegalArgumentException.class, () -> MaterialPathUtils.sanitizeFileName("file\0.pdf"));
        assertThrows(IllegalArgumentException.class, () -> MaterialPathUtils.sanitizeFileName("   "));
    }

    @Test
    void resolveSafeMaterialPath_alwaysStaysInsideBaseDir() {
        Path baseDir = MaterialPathUtils.getMaterialsBaseDir();
        Path resolved = MaterialPathUtils.resolveSafeMaterialPath("toan_1a.pdf");

        assertTrue(resolved.startsWith(baseDir));
        assertEquals(baseDir, resolved.getParent());
        assertEquals("toan_1a.pdf", resolved.getFileName().toString());
    }

    @Test
    void validateFileUrl_acceptsHttpHttpsRelativeAndRejectsDangerousSchemes() {
        assertEquals("https://cdn.example.com/a.pdf", MaterialPathUtils.validateFileUrl("https://cdn.example.com/a.pdf"));
        assertEquals("/api/materials/1", MaterialPathUtils.validateFileUrl("/api/materials/1"));
        assertNull(MaterialPathUtils.validateFileUrl(null));

        assertThrows(IllegalArgumentException.class, () -> MaterialPathUtils.validateFileUrl("javascript:alert(1)"));
        assertThrows(IllegalArgumentException.class, () -> MaterialPathUtils.validateFileUrl("file:///etc/passwd"));
    }
}
