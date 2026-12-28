package com.school.backend.service;

import com.school.backend.entity.Material;
import com.school.backend.entity.MaterialFile;
import com.school.backend.repository.MaterialFileRepository;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.springframework.test.util.ReflectionTestUtils;

import java.nio.file.Files;
import java.nio.file.Path;
import java.util.List;
import java.util.concurrent.Executor;
import java.util.concurrent.Semaphore;
import java.util.concurrent.atomic.AtomicReference;

import static org.junit.jupiter.api.Assertions.*;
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
        ReflectionTestUtils.setField(job, "prerenderOnStartup", true);

        job.backfillUnrenderedMaterials();

        // Chỉ 1 tác vụ PUBLISHED được đẩy vào pdfRenderExecutor, không chạy đồng bộ trên luồng gọi
        verify(pdfRenderExecutor, times(1)).execute(any(Runnable.class));
        verify(materialFileRepository, never()).findById(any());
    }

    @Test
    void backfillUnrenderedMaterials_defaultsToDisabled() {
        PdfPreRenderJob job = new PdfPreRenderJob(
                materialFileRepository, new Semaphore(2), pdfRenderExecutor);

        job.backfillUnrenderedMaterials();

        verifyNoInteractions(materialFileRepository);
        verifyNoInteractions(pdfRenderExecutor);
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
        AtomicReference<Path> tempRef = new AtomicReference<>();
        when(emptyStore.downloadRawPdfToFile(eq(501L), isNull(), eq("missing.pdf"), any(Path.class)))
                .thenAnswer(inv -> {
                    tempRef.set(inv.getArgument(3, Path.class));
                    return false;
                });

        PdfPreRenderJob job = new PdfPreRenderJob(
                materialFileRepository, new Semaphore(2), pdfRenderExecutor);
        ReflectionTestUtils.setField(job, "materialBlobStore", emptyStore);

        job.renderFileInternal(501L);

        assertNotNull(tempRef.get());
        assertTrue(Files.notExists(tempRef.get()), "Phải xóa file tạm khi PDF gốc không tồn tại");
        verify(emptyStore, never()).loadRawPdf(anyLong(), any(), anyString());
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
        AtomicReference<Path> tempRef = new AtomicReference<>();
        when(store.downloadRawPdfToFile(eq(601L), eq("secondary"), eq("deleted_mid_render.pdf"), any(Path.class)))
                .thenAnswer(inv -> {
                    Path target = inv.getArgument(3, Path.class);
                    tempRef.set(target);
                    Files.write(target, pdfBytes);
                    return true;
                });

        PdfPreRenderJob job = new PdfPreRenderJob(
                materialFileRepository, new Semaphore(2), pdfRenderExecutor);
        ReflectionTestUtils.setField(job, "materialBlobStore", store);

        job.renderFileInternal(601L);

        assertNotNull(tempRef.get());
        assertTrue(Files.notExists(tempRef.get()), "Phải xóa file tạm sau khi dừng pre-render giữa chừng");
        verify(store, never()).loadRawPdf(anyLong(), any(), anyString());
        verify(store, times(1)).saveRenderedPage(eq(601L), eq("secondary"), anyInt(), any(byte[].class));
        verify(store, times(1)).saveRenderedPage(eq(601L), eq("secondary"), eq(1), any(byte[].class));
        verify(materialFileRepository, never()).save(any());
        verify(store, times(1)).deleteFileBlobs(601L, "secondary");
    }

    @Test
    void renderFileInternal_clampsRenderDpiToConfiguredMaxRenderDpi() throws Exception {
        byte[] pdfBytes;
        try (org.apache.pdfbox.pdmodel.PDDocument doc = new org.apache.pdfbox.pdmodel.PDDocument();
             java.io.ByteArrayOutputStream out = new java.io.ByteArrayOutputStream()) {
            doc.addPage(new org.apache.pdfbox.pdmodel.PDPage(
                    org.apache.pdfbox.pdmodel.common.PDRectangle.LETTER));
            doc.save(out);
            pdfBytes = out.toByteArray();
        }

        MaterialFile mf = new MaterialFile();
        mf.setId(701L);
        mf.setEducationLevel("secondary");
        mf.setFileName("clamp_dpi.pdf");
        when(materialFileRepository.findById(701L)).thenReturn(java.util.Optional.of(mf));
        when(materialFileRepository.existsById(701L)).thenReturn(true);

        MaterialBlobStore store = mock(MaterialBlobStore.class);
        AtomicReference<byte[]> savedJpeg = new AtomicReference<>();
        when(store.downloadRawPdfToFile(eq(701L), eq("secondary"), eq("clamp_dpi.pdf"), any(Path.class)))
                .thenAnswer(inv -> {
                    Files.write(inv.getArgument(3, Path.class), pdfBytes);
                    return true;
                });
        doAnswer(inv -> {
            savedJpeg.set(inv.getArgument(3, byte[].class));
            return null;
        }).when(store).saveRenderedPage(eq(701L), eq("secondary"), eq(1), any(byte[].class));

        PdfPreRenderJob job = new PdfPreRenderJob(
                materialFileRepository, new Semaphore(1), pdfRenderExecutor);
        ReflectionTestUtils.setField(job, "materialBlobStore", store);
        ReflectionTestUtils.setField(job, "renderDpi", 150);
        ReflectionTestUtils.setField(job, "maxRenderDpi", 115);

        job.renderFileInternal(701L);

        assertNotNull(savedJpeg.get());
        java.awt.image.BufferedImage img = javax.imageio.ImageIO.read(
                new java.io.ByteArrayInputStream(savedJpeg.get()));
        assertNotNull(img);
        int expectedWidthAt115 = (int) (org.apache.pdfbox.pdmodel.common.PDRectangle.LETTER.getWidth() * 115f / 72f);
        assertEquals(expectedWidthAt115, img.getWidth());
    }
}
