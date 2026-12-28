package com.school.backend.service;

import com.school.backend.util.MaterialPathUtils;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.io.TempDir;

import java.nio.file.Files;
import java.nio.file.Path;
import java.util.Optional;

import static org.junit.jupiter.api.Assertions.*;

class LocalMaterialBlobStoreTest {

    private static final long TEST_FILE_ID = 998877L;
    private final LocalMaterialBlobStore store = new LocalMaterialBlobStore();

    @AfterEach
    void cleanup() {
        store.deleteFileBlobs(TEST_FILE_ID, "secondary");
        store.deleteFileBlobs(TEST_FILE_ID, "high_school");
        store.deleteFileBlobs(TEST_FILE_ID, null);
    }

    @Test
    void saveLoadAndDeleteByEducationLevel_worksAndCleansUp() throws Exception {
        byte[] pdfBytes = "%PDF-1.4\ntest".getBytes();
        byte[] pageBytes = new byte[]{1, 2, 3, 4};

        store.saveRawPdf(TEST_FILE_ID, "secondary", "toan_6.pdf", pdfBytes);
        store.saveRenderedPage(TEST_FILE_ID, "secondary", 1, pageBytes);

        Path expectedRaw = MaterialPathUtils.getMaterialsBaseDir()
                .resolve("raw").resolve("secondary").resolve(String.valueOf(TEST_FILE_ID)).resolve("source.pdf");
        Path expectedPage = MaterialPathUtils.getMaterialsBaseDir()
                .resolve("pages").resolve("secondary").resolve(String.valueOf(TEST_FILE_ID)).resolve("p0001.jpg");

        assertTrue(Files.exists(expectedRaw));
        assertTrue(Files.exists(expectedPage));
        assertTrue(store.rawPdfExists(TEST_FILE_ID, "secondary", "toan_6.pdf"));
        assertTrue(store.renderedPageExists(TEST_FILE_ID, "secondary", 1));

        Optional<byte[]> loadedPdf = store.loadRawPdf(TEST_FILE_ID, "secondary", "toan_6.pdf");
        Optional<byte[]> loadedPage = store.loadRenderedPage(TEST_FILE_ID, "secondary", 1);
        assertArrayEquals(pdfBytes, loadedPdf.orElseThrow());
        assertArrayEquals(pageBytes, loadedPage.orElseThrow());

        store.deleteFileBlobs(TEST_FILE_ID, "secondary");
        assertFalse(Files.exists(expectedRaw));
        assertFalse(Files.exists(expectedPage));
    }

    @Test
    void loadRenderedPage_fallsBackToLegacyUnlevelledPaddedAndUnpadded() throws Exception {
        byte[] legacyBytes = new byte[]{9, 8, 7};
        Path legacyPage = MaterialPathUtils.getMaterialsBaseDir()
                .resolve("pages").resolve(String.valueOf(TEST_FILE_ID)).resolve("p1.jpg");
        Files.createDirectories(legacyPage.getParent());
        Files.write(legacyPage, legacyBytes);

        Optional<byte[]> loaded = store.loadRenderedPage(TEST_FILE_ID, "high_school", 1);
        assertTrue(loaded.isPresent());
        assertArrayEquals(legacyBytes, loaded.orElseThrow());
    }

    @Test
    void saveRawPdfFromFileAndDownloadRawPdfToFile_streamsViaFilesCopy(@TempDir Path tempDir) throws Exception {
        byte[] pdfBytes = "%PDF-1.4\nstream-local-test".getBytes();
        Path source = tempDir.resolve("src.pdf");
        Files.write(source, pdfBytes);

        store.saveRawPdfFromFile(TEST_FILE_ID, "secondary", "toan_6.pdf", source);

        Path target = tempDir.resolve("dst.pdf");
        assertTrue(store.downloadRawPdfToFile(TEST_FILE_ID, "secondary", "toan_6.pdf", target));
        assertArrayEquals(pdfBytes, Files.readAllBytes(target));

        Path missingTarget = tempDir.resolve("missing.pdf");
        assertFalse(store.downloadRawPdfToFile(TEST_FILE_ID, "high_school", "khong_ton_tai.pdf", missingTarget));
        assertTrue(Files.notExists(missingTarget));
    }
}
