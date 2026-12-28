package com.school.backend.service;

import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.springframework.test.util.ReflectionTestUtils;

import java.util.List;

import static org.junit.jupiter.api.Assertions.assertDoesNotThrow;
import static org.mockito.Mockito.*;

@ExtendWith(MockitoExtension.class)
class MaterialBlobCleanupListenerTest {

    @Mock
    private MaterialBlobStore materialBlobStore;

    @Test
    void handleMaterialBlobsCleanup_retriesTwiceThenSucceeds() {
        MaterialBlobCleanupListener listener = new MaterialBlobCleanupListener(materialBlobStore);
        listener.retryDelayMs = 0L;

        doThrow(new RuntimeException("transient gcs error 1"))
                .doThrow(new RuntimeException("transient gcs error 2"))
                .doNothing()
                .when(materialBlobStore).deleteFileBlobs(101L, "primary");

        listener.handleMaterialBlobsCleanup(new MaterialBlobsCleanupEvent(
                10L, List.of(new MaterialBlobsCleanupEvent.FileCleanupTarget(101L, "primary"))));

        verify(materialBlobStore, times(3)).deleteFileBlobs(101L, "primary");
    }

    @Test
    void handleMaterialBlobsCleanup_logsAndDoesNotThrowWhenAllRetriesFail() {
        MaterialBlobCleanupListener listener = new MaterialBlobCleanupListener(materialBlobStore);
        listener.retryDelayMs = 0L;

        doThrow(new RuntimeException("persistent gcs error"))
                .when(materialBlobStore).deleteFileBlobs(202L, "secondary");

        assertDoesNotThrow(() ->
                listener.handleMaterialBlobsCleanup(new MaterialBlobsCleanupEvent(
                        20L, List.of(new MaterialBlobsCleanupEvent.FileCleanupTarget(202L, "secondary")))));

        verify(materialBlobStore, times(3)).deleteFileBlobs(202L, "secondary");
    }

    @Test
    void handleMaterialBlobsCleanup_evictsInternalPageAndTempCaches() {
        MaterialBlobCleanupListener listener = new MaterialBlobCleanupListener(materialBlobStore);
        MaterialPageService pageService = mock(MaterialPageService.class);
        ReflectionTestUtils.setField(listener, "materialPageService", pageService);

        listener.handleMaterialBlobsCleanup(new MaterialBlobsCleanupEvent(
                30L, List.of(new MaterialBlobsCleanupEvent.FileCleanupTarget(303L, "high_school"))));

        verify(materialBlobStore, times(1)).deleteFileBlobs(303L, "high_school");
        verify(pageService, times(1)).evictFileCaches(303L);
    }
}
