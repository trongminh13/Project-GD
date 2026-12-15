package com.school.backend.service;

import lombok.extern.slf4j.Slf4j;
import org.springframework.scheduling.annotation.Async;
import org.springframework.stereotype.Component;
import org.springframework.transaction.event.TransactionPhase;
import org.springframework.transaction.event.TransactionalEventListener;

import java.util.List;

/**
 * Lắng nghe sự kiện xóa học liệu sau khi transaction DB commit thành công
 * để thực hiện dọn blob GCS/local bất đồng bộ trên gcsCleanupExecutor.
 */
@Slf4j
@Component
public class MaterialBlobCleanupListener {

    private static final int MAX_RETRIES = 2;

    private final MaterialBlobStore materialBlobStore;
    long retryDelayMs = 1500L;

    public MaterialBlobCleanupListener(MaterialBlobStore materialBlobStore) {
        this.materialBlobStore = materialBlobStore;
    }

    @Async("gcsCleanupExecutor")
    @TransactionalEventListener(phase = TransactionPhase.AFTER_COMMIT, fallbackExecution = true)
    public void handleMaterialBlobsCleanup(MaterialBlobsCleanupEvent event) {
        if (event == null || event.fileIds() == null || event.fileIds().isEmpty()) {
            return;
        }
        List<Long> fileIds = event.fileIds();
        for (Long fileId : fileIds) {
            if (fileId == null) {
                continue;
            }
            deleteWithRetry(event.materialId(), fileId);
        }
    }

    private void deleteWithRetry(Long materialId, Long fileId) {
        int maxAttempts = MAX_RETRIES + 1;
        for (int attempt = 1; attempt <= maxAttempts; attempt++) {
            try {
                materialBlobStore.deleteFileBlobs(fileId);
                return;
            } catch (Exception ex) {
                if (attempt < maxAttempts) {
                    log.warn("[GcsCleanup] Lần {}/{} xóa blob thất bại cho materialId={}, fileId={}: {}. Thử lại sau {}ms...",
                            attempt, maxAttempts, materialId, fileId, ex.getMessage(), retryDelayMs);
                    if (retryDelayMs > 0) {
                        try {
                            Thread.sleep(retryDelayMs);
                        } catch (InterruptedException ie) {
                            Thread.currentThread().interrupt();
                            log.error("[GcsCleanup] Bị ngắt khi chờ retry cho materialId={}, fileId={}, prefixes=[materials/raw/{}/, materials/pages/{}/]",
                                    materialId, fileId, fileId, fileId);
                            return;
                        }
                    }
                } else {
                    log.error("[GcsCleanup] Dọn kho lưu trữ thất bại sau {} lần thử cho materialId={}, fileId={}, prefixes=[materials/raw/{}/, materials/pages/{}/]: {}",
                            maxAttempts, materialId, fileId, fileId, fileId, ex.getMessage(), ex);
                }
            }
        }
    }
}
