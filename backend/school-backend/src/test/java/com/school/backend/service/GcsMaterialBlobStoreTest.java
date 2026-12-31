package com.school.backend.service;

import com.google.api.gax.paging.Page;
import com.google.auth.oauth2.GoogleCredentials;
import com.google.cloud.storage.Blob;
import com.google.cloud.storage.BlobId;
import com.google.cloud.storage.BlobInfo;
import com.google.cloud.storage.Storage;
import com.google.cloud.storage.StorageException;
import com.school.backend.config.GcsConfig;
import com.school.backend.controller.MaterialPageController;
import com.school.backend.entity.MaterialFile;
import com.school.backend.exception.StorageSigningUnavailableException;
import com.school.backend.exception.StorageUpstreamException;
import com.school.backend.security.SchoolAccessPolicy;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.io.TempDir;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.ArgumentCaptor;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.springframework.security.access.AccessDeniedException;
import org.springframework.security.core.Authentication;
import org.springframework.test.util.ReflectionTestUtils;

import java.nio.file.Files;
import java.nio.file.Path;
import java.time.Instant;
import java.util.List;
import java.util.Map;
import java.util.Optional;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.ArgumentMatchers.*;
import static org.mockito.Mockito.*;

@ExtendWith(MockitoExtension.class)
class GcsMaterialBlobStoreTest {

    @Mock
    private Storage storage;

    @Mock
    private GoogleCredentials credentials;

    @Mock
    private SchoolAccessPolicy accessPolicy;

    @Mock
    private MaterialPageService materialPageService;

    @Mock
    private Authentication auth;

    @Test
    void gcsConfig_rejectsClasspathCredentialsLocation() {
        GcsConfig config = new GcsConfig();
        ReflectionTestUtils.setField(config, "credentialsLocation", "classpath:secrets/gcs-key.json");

        IllegalStateException ex = assertThrows(IllegalStateException.class, config::gcpCredentials);
        assertTrue(ex.getMessage().contains("classpath"));
    }

    @Test
    void gcsMaterialBlobStore_reusesHourlySignerWithinSameHourAndRotatesNextHour() {
        GcsMaterialBlobStore store = new GcsMaterialBlobStore(storage, credentials);
        ReflectionTestUtils.setField(store, "projectId", "qa-project-505105");
        ReflectionTestUtils.setField(store, "privateBucket", "astra-private-materials");

        Storage s1 = store.getOrCreateHourlySigner(Instant.parse("2026-12-14T09:05:00Z"));
        Storage s2 = store.getOrCreateHourlySigner(Instant.parse("2026-12-14T09:55:00Z"));
        Storage s3 = store.getOrCreateHourlySigner(Instant.parse("2026-12-14T10:01:00Z"));

        assertSame(s1, s2, "Phải tái sử dụng cùng Storage signer trong cùng block giờ");
        assertNotSame(s1, s3, "Phải xoay Storage signer khi sang giờ mới");
    }

    @Test
    @SuppressWarnings("unchecked")
    void gcsMaterialBlobStore_deleteFileBlobs_deletesBothRawAndRenderedPages() {
        GcsMaterialBlobStore store = new GcsMaterialBlobStore(storage, credentials);
        ReflectionTestUtils.setField(store, "privateBucket", "astra-private-materials");

        Blob rawBlob = mock(Blob.class);
        BlobId rawBlobId = BlobId.of("astra-private-materials", "materials/raw/42/sach.pdf");
        when(rawBlob.getBlobId()).thenReturn(rawBlobId);

        Blob pageBlob = mock(Blob.class);
        BlobId pageBlobId = BlobId.of("astra-private-materials", "materials/pages/42/p1.jpg");
        when(pageBlob.getBlobId()).thenReturn(pageBlobId);

        Page<Blob> rawPage = mock(Page.class);
        when(rawPage.iterateAll()).thenReturn(List.of(rawBlob));

        Page<Blob> pagesPage = mock(Page.class);
        when(pagesPage.iterateAll()).thenReturn(List.of(pageBlob));

        when(storage.list(eq("astra-private-materials"), eq(Storage.BlobListOption.prefix("materials/raw/42/"))))
                .thenReturn(rawPage);
        when(storage.list(eq("astra-private-materials"), eq(Storage.BlobListOption.prefix("materials/pages/42/"))))
                .thenReturn(pagesPage);

        store.deleteFileBlobs(42L);

        verify(storage, times(1)).delete(List.of(rawBlobId));
        verify(storage, times(1)).delete(List.of(pageBlobId));
    }

    @Test
    void materialPageController_verifiesRebacBeforeReturningBatchSignedUrls() {
        MaterialPageController controller = new MaterialPageController(accessPolicy, materialPageService);
        MaterialFile mf = new MaterialFile();
        mf.setId(7L);
        mf.setFileName("toan_lop_5.pdf");
        mf.setVersion(2);

        when(accessPolicy.verifyCanDownloadMaterialFile(auth, 7L)).thenReturn(mf);
        when(materialPageService.getBatchPageSignedUrls(mf, List.of(1, 2)))
                .thenReturn(Map.of("1", "https://storage.googleapis.com/signed-1", "2", "https://storage.googleapis.com/signed-2"));
        when(materialPageService.getPageSignedUrl(mf, 1))
                .thenReturn(Optional.of("https://storage.googleapis.com/signed-1"));

        Map<String, Object> accessRes = controller.getPageAccess(7L, 1, auth);
        assertEquals("https://storage.googleapis.com/signed-1", accessRes.get("signedUrl"));

        Map<String, Object> batchRes = controller.getBatchPageSignedUrls(
                7L, new MaterialPageController.BatchPagesRequest(List.of(1, 2)), auth);
        assertEquals(2, ((Map<?, ?>) batchRes.get("urls")).size());

        // Nếu ReBAC từ chối -> phải ném AccessDeniedException và không gọi ký URL
        when(accessPolicy.verifyCanDownloadMaterialFile(auth, 99L))
                .thenThrow(new AccessDeniedException("Không có quyền"));
        assertThrows(AccessDeniedException.class, () -> controller.getPageAccess(99L, 1, auth));
        verify(materialPageService, never()).getPageSignedUrl(argThat(f -> f != null && Long.valueOf(99L).equals(f.getId())), anyInt());
    }

    @Test
    void gcsMaterialBlobStore_verifyBucketOnStartup_failsFastWhenBucketMissing() {
        GcsMaterialBlobStore store = new GcsMaterialBlobStore(storage, credentials);
        ReflectionTestUtils.setField(store, "privateBucket", "missing-bucket");
        when(storage.list(eq("missing-bucket"), any(Storage.BlobListOption.class)))
                .thenThrow(new IllegalStateException("403/404 missing-bucket"));

        IllegalStateException ex = assertThrows(IllegalStateException.class, store::verifyBucketOnStartup);
        assertTrue(ex.getMessage().contains("missing-bucket"));
    }

    @Test
    void gcsMaterialBlobStore_saveRawPdfAndRenderedPage_usesStandardSourcePdfAndZeroPaddedPage() throws Exception {
        GcsMaterialBlobStore store = new GcsMaterialBlobStore(storage, credentials);
        ReflectionTestUtils.setField(store, "privateBucket", "astra-private-materials");

        byte[] pdfBytes = new byte[]{1, 2, 3};
        byte[] jpgBytes = new byte[]{4, 5};
        store.saveRawPdf(42L, "Sách Toán Lớp 5 (Bản mới).pdf", pdfBytes);
        store.saveRenderedPage(42L, 1, jpgBytes);

        ArgumentCaptor<BlobInfo> infoCaptor = ArgumentCaptor.forClass(BlobInfo.class);
        verify(storage, times(2)).create(infoCaptor.capture(), any(byte[].class));

        List<BlobInfo> captured = infoCaptor.getAllValues();
        assertEquals(BlobId.of("astra-private-materials", "materials/raw/42/source.pdf"), captured.get(0).getBlobId());
        assertEquals("application/pdf", captured.get(0).getContentType());
        assertEquals(BlobId.of("astra-private-materials", "materials/pages/42/p0001.jpg"), captured.get(1).getBlobId());
        assertEquals("image/jpeg", captured.get(1).getContentType());
    }

    @Test
    void gcsMaterialBlobStore_loadRawPdfAndPage_fallsBackToLegacyKeysWhenStandardMissing() throws Exception {
        GcsMaterialBlobStore store = new GcsMaterialBlobStore(storage, credentials);
        ReflectionTestUtils.setField(store, "privateBucket", "astra-private-materials");

        byte[] expectedRaw = new byte[]{10, 20};
        Blob legacyRawBlob = mock(Blob.class);
        when(legacyRawBlob.exists()).thenReturn(true);
        when(legacyRawBlob.getContent()).thenReturn(expectedRaw);
        when(storage.get(BlobId.of("astra-private-materials", "materials/raw/42/source.pdf"))).thenReturn(null);
        when(storage.get(BlobId.of("astra-private-materials", "materials/raw/42/sach_cu.pdf"))).thenReturn(legacyRawBlob);

        Optional<byte[]> rawResult = store.loadRawPdf(42L, "sach_cu.pdf");
        assertTrue(rawResult.isPresent());
        assertArrayEquals(expectedRaw, rawResult.orElseThrow());

        byte[] expectedPage = new byte[]{30, 40};
        Blob legacyPageBlob = mock(Blob.class);
        when(legacyPageBlob.exists()).thenReturn(true);
        when(legacyPageBlob.getContent()).thenReturn(expectedPage);
        when(storage.get(BlobId.of("astra-private-materials", "materials/pages/42/p0001.jpg"))).thenReturn(null);
        when(storage.get(BlobId.of("astra-private-materials", "materials/pages/42/p1.jpg"))).thenReturn(legacyPageBlob);

        Optional<byte[]> pageResult = store.loadRenderedPage(42L, 1);
        assertTrue(pageResult.isPresent());
        assertArrayEquals(expectedPage, pageResult.orElseThrow());
    }

    @Test
    @SuppressWarnings("unchecked")
    void gcsMaterialBlobStore_deleteFileBlobs_batchesDeletesBy100() {
        GcsMaterialBlobStore store = new GcsMaterialBlobStore(storage, credentials);
        ReflectionTestUtils.setField(store, "privateBucket", "astra-private-materials");

        Page<Blob> rawPage = mock(Page.class);
        when(rawPage.iterateAll()).thenReturn(List.of());

        List<Blob> pageBlobs = new java.util.ArrayList<>();
        for (int i = 1; i <= 150; i++) {
            Blob b = mock(Blob.class);
            when(b.getBlobId()).thenReturn(BlobId.of("astra-private-materials", String.format("materials/pages/42/p%04d.jpg", i)));
            pageBlobs.add(b);
        }
        Page<Blob> pagesPage = mock(Page.class);
        when(pagesPage.iterateAll()).thenReturn(pageBlobs);

        when(storage.list(eq("astra-private-materials"), eq(Storage.BlobListOption.prefix("materials/raw/42/"))))
                .thenReturn(rawPage);
        when(storage.list(eq("astra-private-materials"), eq(Storage.BlobListOption.prefix("materials/pages/42/"))))
                .thenReturn(pagesPage);

        store.deleteFileBlobs(42L);

        ArgumentCaptor<List<BlobId>> batchCaptor = ArgumentCaptor.forClass(List.class);
        verify(storage, times(2)).delete(batchCaptor.capture());
        List<List<BlobId>> batches = batchCaptor.getAllValues();
        assertEquals(100, batches.get(0).size());
        assertEquals(50, batches.get(1).size());
    }

    @Test
    @SuppressWarnings("unchecked")
    void gcsMaterialBlobStore_splitsPathsByEducationLevelAndDeletesBothLevelAndLegacyPrefixes() {
        GcsMaterialBlobStore store = new GcsMaterialBlobStore(storage, credentials);
        ReflectionTestUtils.setField(store, "privateBucket", "astra-private-materials");

        store.saveRawPdf(42L, "secondary", "toan_6.pdf", new byte[]{1, 2});
        store.saveRenderedPage(42L, "high_school", 1, new byte[]{3, 4});

        ArgumentCaptor<BlobInfo> infoCaptor = ArgumentCaptor.forClass(BlobInfo.class);
        verify(storage, times(2)).create(infoCaptor.capture(), any(byte[].class));
        assertEquals(
                BlobId.of("astra-private-materials", "materials/raw/secondary/42/source.pdf"),
                infoCaptor.getAllValues().get(0).getBlobId());
        assertEquals(
                BlobId.of("astra-private-materials", "materials/pages/high_school/42/p0001.jpg"),
                infoCaptor.getAllValues().get(1).getBlobId());

        Page<Blob> emptyPage = mock(Page.class);
        when(emptyPage.iterateAll()).thenReturn(List.of());
        when(storage.list(eq("astra-private-materials"), any(Storage.BlobListOption.class))).thenReturn(emptyPage);

        store.deleteFileBlobs(42L, "primary");

        verify(storage).list("astra-private-materials", Storage.BlobListOption.prefix("materials/raw/primary/42/"));
        verify(storage).list("astra-private-materials", Storage.BlobListOption.prefix("materials/pages/primary/42/"));
        verify(storage).list("astra-private-materials", Storage.BlobListOption.prefix("materials/raw/42/"));
        verify(storage).list("astra-private-materials", Storage.BlobListOption.prefix("materials/pages/42/"));
    }

    @Test
    void gcsMaterialBlobStore_downloadRawPdfToFile_streamsViaDownloadToWithoutGetContent(@TempDir Path tempDir) {
        GcsMaterialBlobStore store = new GcsMaterialBlobStore(storage, credentials);
        ReflectionTestUtils.setField(store, "privateBucket", "astra-private-materials");

        Blob rawBlob = mock(Blob.class);
        when(rawBlob.exists()).thenReturn(true);
        when(storage.get(BlobId.of("astra-private-materials", "materials/raw/secondary/42/source.pdf")))
                .thenReturn(rawBlob);

        Path targetFile = tempDir.resolve("downloaded.pdf");
        boolean found = store.downloadRawPdfToFile(42L, "secondary", "toan_6.pdf", targetFile);

        assertTrue(found);
        verify(rawBlob, times(1)).downloadTo(targetFile);
        verify(rawBlob, never()).getContent();
    }

    @Test
    void gcsMaterialBlobStore_saveRawPdfFromFile_streamsViaCreateFrom(@TempDir Path tempDir) throws Exception {
        GcsMaterialBlobStore store = new GcsMaterialBlobStore(storage, credentials);
        ReflectionTestUtils.setField(store, "privateBucket", "astra-private-materials");

        Path sourceFile = tempDir.resolve("upload.pdf");
        Files.write(sourceFile, new byte[]{1, 2, 3, 4});

        store.saveRawPdfFromFile(42L, "primary", "toan_5.pdf", sourceFile);

        ArgumentCaptor<BlobInfo> infoCaptor = ArgumentCaptor.forClass(BlobInfo.class);
        verify(storage, times(1)).createFrom(infoCaptor.capture(), eq(sourceFile));
        verify(storage, never()).create(any(BlobInfo.class), any(byte[].class));
        assertEquals(
                BlobId.of("astra-private-materials", "materials/raw/primary/42/source.pdf"),
                infoCaptor.getValue().getBlobId());
        assertEquals("application/pdf", infoCaptor.getValue().getContentType());
    }

    @Test
    void gcsMaterialBlobStore_generatePageSignedUrl_wrapsStorageExceptionAndClassifiesCode() {
        GcsMaterialBlobStore store = new GcsMaterialBlobStore(storage, credentials);
        ReflectionTestUtils.setField(store, "privateBucket", "astra-private-materials");

        when(storage.get(any(BlobId.class)))
                .thenThrow(new StorageException(403, "Access denied for https://storage.googleapis.com/b/o?X-Goog-Signature=SECRET123"));

        StorageUpstreamException ex = assertThrows(
                StorageUpstreamException.class,
                () -> store.generatePageSignedUrl(42L, "secondary", 1));
        assertEquals(403, ex.getHttpCode());
        assertEquals("AUTH_PERMISSION", ex.getCategory());
        assertEquals("STORAGE_UNAVAILABLE", ex.getErrorCode());
        assertFalse(ex.getSanitizedMessage().contains("SECRET123"), "Không được giữ query string chứa chữ ký trong log detail");
        assertFalse(ex.getMessage().contains("astra-private-materials"), "Không lộ tên bucket trong thông điệp người dùng");

        reset(storage);
        when(storage.get(any(BlobId.class))).thenThrow(new StorageException(404, "Not found"));
        assertEquals("NOT_FOUND", assertThrows(
                StorageUpstreamException.class,
                () -> store.generatePageSignedUrl(42L, "secondary", 1)).getCategory());

        reset(storage);
        when(storage.get(any(BlobId.class))).thenThrow(new StorageException(0, "Connection timed out"));
        assertEquals("NETWORK_OR_SERVER", assertThrows(
                StorageUpstreamException.class,
                () -> store.generatePageSignedUrl(42L, "secondary", 1)).getCategory());

        reset(storage);
        when(storage.get(any(BlobId.class))).thenThrow(new StorageException(503, "Backend unavailable"));
        assertEquals("NETWORK_OR_SERVER", assertThrows(
                StorageUpstreamException.class,
                () -> store.generatePageSignedUrl(42L, "secondary", 1)).getCategory());
    }

    @Test
    void gcsMaterialBlobStore_signGetUrlAndUploadUrl_rejectNonServiceAccountSignerCredentials() {
        GcsMaterialBlobStore store = new GcsMaterialBlobStore(storage, credentials);
        ReflectionTestUtils.setField(store, "privateBucket", "astra-private-materials");

        StorageSigningUnavailableException getEx = assertThrows(
                StorageSigningUnavailableException.class,
                () -> store.signGetUrl("materials/pages/secondary/42/p0001.jpg"));
        assertEquals("STORAGE_SIGNING_UNAVAILABLE", getEx.getErrorCode());
        assertNotNull(getEx.getCredentialsType());

        StorageSigningUnavailableException putEx = assertThrows(
                StorageSigningUnavailableException.class,
                () -> store.generateRawPdfUploadSignedUrl(42L, "secondary", "application/pdf", 15L));
        assertEquals("STORAGE_SIGNING_UNAVAILABLE", putEx.getErrorCode());
        verify(storage, never()).signUrl(any(BlobInfo.class), anyLong(), any(), any(Storage.SignUrlOption[].class));
    }

    @Test
    void gcsMaterialBlobStore_verifyBucketOnStartup_warnsOnlyWhenCredentialsCannotSign() {
        GcsMaterialBlobStore store = new GcsMaterialBlobStore(storage, credentials);
        ReflectionTestUtils.setField(store, "privateBucket", "astra-private-materials");
        when(storage.list(eq("astra-private-materials"), any(Storage.BlobListOption.class)))
                .thenReturn(mock(Page.class));

        // Credentials mock không triển khai ServiceAccountSigner -> chỉ cảnh báo, KHÔNG fail-fast
        assertDoesNotThrow(store::verifyBucketOnStartup);
    }

    @Test
    void gcsMaterialBlobStore_verifyBucketOnStartup_failsFastWithClassifiedStorageException() {
        GcsMaterialBlobStore store = new GcsMaterialBlobStore(storage, credentials);
        ReflectionTestUtils.setField(store, "privateBucket", "denied-bucket");
        when(storage.list(eq("denied-bucket"), any(Storage.BlobListOption.class)))
                .thenThrow(new StorageException(403, "Caller does not have storage.objects.list"));

        IllegalStateException ex = assertThrows(IllegalStateException.class, store::verifyBucketOnStartup);
        assertTrue(ex.getMessage().contains("denied-bucket"));
        assertTrue(ex.getMessage().contains("AUTH_PERMISSION"));

        reset(storage);
        when(storage.list(eq("denied-bucket"), any(Storage.BlobListOption.class)))
                .thenThrow(new StorageException(404, "Bucket not found"));
        IllegalStateException notFoundEx = assertThrows(IllegalStateException.class, store::verifyBucketOnStartup);
        assertTrue(notFoundEx.getMessage().contains("NOT_FOUND"));
    }

    @Test
    void gcsMaterialBlobStore_verifyBucketOnStartup_warnsOnlyOnNetworkOrTimeout() {
        GcsMaterialBlobStore store = new GcsMaterialBlobStore(storage, credentials);
        ReflectionTestUtils.setField(store, "privateBucket", "astra-private-materials");

        when(storage.list(eq("astra-private-materials"), any(Storage.BlobListOption.class)))
                .thenThrow(new StorageException(503, "Temporary backend outage"));
        assertDoesNotThrow(store::verifyBucketOnStartup);

        reset(storage);
        store.startupBucketCheckTimeoutMs = 50L;
        when(storage.list(eq("astra-private-materials"), any(Storage.BlobListOption.class)))
                .thenAnswer(inv -> {
                    Thread.sleep(300L);
                    return mock(Page.class);
                });
        assertDoesNotThrow(store::verifyBucketOnStartup);
    }
}
