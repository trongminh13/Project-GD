package com.school.backend.service;

import com.google.api.gax.paging.Page;
import com.google.auth.oauth2.GoogleCredentials;
import com.google.cloud.storage.Blob;
import com.google.cloud.storage.BlobId;
import com.google.cloud.storage.Storage;
import com.school.backend.config.GcsConfig;
import com.school.backend.controller.MaterialPageController;
import com.school.backend.entity.MaterialFile;
import com.school.backend.security.SchoolAccessPolicy;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.springframework.security.access.AccessDeniedException;
import org.springframework.security.core.Authentication;
import org.springframework.test.util.ReflectionTestUtils;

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

        verify(storage, times(1)).delete(rawBlobId);
        verify(storage, times(1)).delete(pageBlobId);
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
}
