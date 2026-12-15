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

    @Test
    void renderFileInternal_marksFailedWhenRawPdfMissing() throws Exception {
        MaterialFile mf = new MaterialFile();
        mf.setId(501L);
        mf.setFileName("missing.pdf");
        when(materialFileRepository.findById(501L)).thenReturn(java.util.Optional.of(mf));
        MaterialBlobStore emptyStore = mock(MaterialBlobStore.class);
        when(emptyStore.loadRawPdf(501L, null, "missing.pdf")).thenReturn(java.util.Optional.empty());

        PdfPreRenderJob job = new PdfPreRenderJob(
                materialFileRepository, new Semaphore(2), pdfRenderExecutor);
        ReflectionTestUtils.setField(job, "materialBlobStore", emptyStore);

        job.renderFileInternal(501L);

        verify(materialFileRepository).save(argThat(saved ->
                "FAILED".equals(saved.getRenderStatus()) && saved.getErrorMessage() != null));
    }

    @Test
    void renderFileInternal_abortsAndCleansUpWhenMaterialFileDeletedMidRender() throws Exception {
        byte[] pdfBytes;
        try (org.apache.pdfbox.pdmodel.PDDocument doc = new org.apache.pdfbox.pdmodel.PDDocument();
             java.io.ByteArrayOutputStream out = new java.io.ByteArrayOutputStream()) {
            doc.addPage(new org.apache.pdfbox.pdmodel.PDPage());
            doc.addPage(new org.apache.pdfbox.pdmodel.PDPage());
            doc.save(out);
            pdfBytes = out.toByteArray();
        }

        MaterialFile mf = new MaterialFile();
        mf.setId(601L);
        mf.setEducationLevel("secondary");
        mf.setFileName("deleted_mid_render.pdf");
        when(materialFileRepository.findById(601L)).thenReturn(java.util.Optional.of(mf));
        when(materialFileRepository.existsById(601L)).thenReturn(true, false);

        MaterialBlobStore store = mock(MaterialBlobStore.class);
        when(store.loadRawPdf(601L, "secondary", "deleted_mid_render.pdf")).thenReturn(java.util.Optional.of(pdfBytes));

        PdfPreRenderJob job = new PdfPreRenderJob(
                materialFileRepository, new Semaphore(2), pdfRenderExecutor);
        ReflectionTestUtils.setField(job, "materialBlobStore", store);

        job.renderFileInternal(601L);

        verify(store, times(1)).saveRenderedPage(eq(601L), eq("secondary"), anyInt(), any(byte[].class));
        verify(store, times(1)).saveRenderedPage(eq(601L), eq("secondary"), eq(1), any(byte[].class));
        verify(materialFileRepository, never()).save(any());
        verify(store, times(1)).deleteFileBlobs(601L, "secondary");
    }
}
