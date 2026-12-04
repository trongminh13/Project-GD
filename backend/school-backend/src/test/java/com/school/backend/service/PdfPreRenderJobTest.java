package com.school.backend.service;

import com.school.backend.entity.Material;
import com.school.backend.entity.MaterialFile;
import com.school.backend.repository.MaterialFileRepository;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.springframework.test.util.ReflectionTestUtils;

import java.util.List;
import java.util.concurrent.Executor;
import java.util.concurrent.Semaphore;

import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.*;

@ExtendWith(MockitoExtension.class)
class PdfPreRenderJobTest {

    @Mock
    private MaterialFileRepository materialFileRepository;

    @Mock
    private Executor pdfRenderExecutor;

    @Test
    void backfillUnrenderedMaterials_dispatchesOnlyPublishedToExecutor() {
        Material published = new Material();
        published.setStatus("PUBLISHED");
        MaterialFile mfPublished = new MaterialFile();
        mfPublished.setId(101L);
        mfPublished.setMaterial(published);

        Material draft = new Material();
        draft.setStatus("DRAFT");
        MaterialFile mfDraft = new MaterialFile();
        mfDraft.setId(102L);
        mfDraft.setMaterial(draft);

        when(materialFileRepository.findByRenderedAtIsNull())
                .thenReturn(List.of(mfPublished, mfDraft));

        PdfPreRenderJob job = new PdfPreRenderJob(
                materialFileRepository, new Semaphore(2), pdfRenderExecutor);

        job.backfillUnrenderedMaterials();

        // Chỉ 1 tác vụ PUBLISHED được đẩy vào pdfRenderExecutor, không chạy đồng bộ trên luồng gọi
        verify(pdfRenderExecutor, times(1)).execute(any(Runnable.class));
        verify(materialFileRepository, never()).findById(any());
    }

    @Test
    void backfillUnrenderedMaterials_skipsWhenStartupFlagDisabled() {
        PdfPreRenderJob job = new PdfPreRenderJob(
                materialFileRepository, new Semaphore(2), pdfRenderExecutor);
        ReflectionTestUtils.setField(job, "prerenderOnStartup", false);

        job.backfillUnrenderedMaterials();

        verifyNoInteractions(materialFileRepository);
        verifyNoInteractions(pdfRenderExecutor);
    }
}
