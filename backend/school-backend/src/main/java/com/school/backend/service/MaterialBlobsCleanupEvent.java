package com.school.backend.service;

import java.util.List;

/**
 * Sự kiện nội bộ phát ra khi xóa bản ghi học liệu trong DB để dọn blob GCS/local ở nền.
 */
public record MaterialBlobsCleanupEvent(Long materialId, List<FileCleanupTarget> targets) {

    public record FileCleanupTarget(Long fileId, String educationLevel) {
    }
}
