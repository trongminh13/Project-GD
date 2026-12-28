package com.school.backend.service;

import com.school.backend.enums.EducationLevel;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.scheduling.annotation.Async;
import org.springframework.stereotype.Component;
import org.springframework.transaction.event.TransactionPhase;
import org.springframework.transaction.event.TransactionalEventListener;

/**
 * Lắng nghe sự kiện xóa học liệu sau khi transaction DB commit thành công
 * để thực hiện dọn blob GCS/local bất đồng bộ trên gcsCleanupExecutor.
 */
@Slf4j
@Component
public class MaterialBlobCleanupListener {

    private static final int MAX_RETRIES = 2;

    private final MaterialBlobStore materialBlobStore;
    @Autowired(required = false)
    private MaterialPageService materialPageService;
    long retryDelayMs = 1500L;

    public MaterialBlobCleanupListener(MaterialBlobStore materialBlobStore) {
        this.materialBlobStore = materialBlobStore;
    }

    @Async("gcsCleanupExecutor")
    @TransactionalEventListener(phase = TransactionPhase.AFTER_COMMIT, fallbackExecution = true)
    public void handleMaterialBlobsCleanup(MaterialBlobsCleanupEvent event) {
        if (event == null || event.targets() == null || event.targets().isEmpty()) {
            return;
        }
        for (MaterialBlobsCleanupEvent.FileCleanupTarget target : event.targets()) {
            if (target == null || target.fileId() == null) {
                continue;
            }
            deleteWithRetry(event.materialId(), target.fileId(), target.educationLevel());
            if (materialPageService != null) {
                try {
                    materialPageService.evictFileCaches(target.fileId());
                } catch (Exception ex) {
                    log.warn("[GcsCleanup] Không thể dọn cache nội bộ cho fileId={}: {}", target.fileId(), ex.getMessage());
                }
            }
        }
    }

    private void deleteWithRetry(Long materialId, Long fileId, String educationLevel) {
        String normalizedLevel = EducationLevel.normalizeStorageFolder(educationLevel);
        String rawPrefix = normalizedLevel != null
                ? "materials/raw/" + normalizedLevel + "/" + fileId + "/"
                : "materials/raw/" + fileId + "/";
        String pagesPrefix = normalizedLevel != null
                ? "materials/pages/" + normalizedLevel + "/" + fileId + "/"
                : "materials/pages/" + fileId + "/";

        int maxAttempts = MAX_RETRIES + 1;
        for (int attempt = 1; attempt <= maxAttempts; attempt++) {
            try {
                materialBlobStore.deleteFileBlobs(fileId, normalizedLevel);
                return;
            } catch (Exception ex) {
                if (attempt < maxAttempts) {
                    log.warn("[GcsCleanup] Lần {}/{} xóa blob thất bại cho materialId={}, fileId={}, level={}: {}. Thử lại sau {}ms...",
                            attempt, maxAttempts, materialId, fileId, normalizedLevel, ex.getMessage(), retryDelayMs);
                    if (retryDelayMs > 0) {
                        try {
                            Thread.sleep(retryDelayMs);
                        } catch (InterruptedException ie) {
                            Thread.currentThread().interrupt();
                            log.error("[GcsCleanup] Bị ngắt khi chờ retry cho materialId={}, fileId={}, prefixes=[{}, {}]",
                                    materialId, fileId, rawPrefix, pagesPrefix);
                            return;
                        }
                    }
                } else {
                    log.error("[GcsCleanup] Dọn kho lưu trữ thất bại sau {} lần thử cho materialId={}, fileId={}, prefixes=[{}, {}]: {}",
                            maxAttempts, materialId, fileId, rawPrefix, pagesPrefix, ex.getMessage(), ex);
                }
            }
        }
    }
}
