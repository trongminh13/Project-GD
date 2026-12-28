package com.school.backend.service;

import com.github.benmanes.caffeine.cache.Cache;
import com.school.backend.config.AsyncConfig;
import com.school.backend.controller.MaterialPageController;
import com.school.backend.entity.MaterialFile;
import com.school.backend.security.SchoolAccessPolicy;
import com.school.backend.security.WebSecurityConfig;
import org.springframework.mock.web.MockHttpServletRequest;
import org.springframework.security.core.Authentication;
import org.springframework.web.cors.CorsConfiguration;
import org.springframework.web.cors.CorsConfigurationSource;
import org.apache.pdfbox.pdmodel.PDDocument;
import org.apache.pdfbox.pdmodel.PDPage;
import org.apache.pdfbox.pdmodel.common.PDRectangle;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.springframework.http.HttpHeaders;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.test.util.ReflectionTestUtils;

import javax.imageio.ImageIO;
import java.awt.image.BufferedImage;
import java.io.ByteArrayInputStream;
import java.io.ByteArrayOutputStream;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.Map;
import java.util.Optional;
import java.util.concurrent.CountDownLatch;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.concurrent.Future;
import java.util.concurrent.Semaphore;
import java.util.concurrent.TimeUnit;
import java.util.concurrent.atomic.AtomicBoolean;
import java.util.concurrent.atomic.AtomicInteger;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.ArgumentMatchers.*;
import static org.mockito.Mockito.*;

@ExtendWith(MockitoExtension.class)
class MaterialPageServiceMemoryTest {

    @Mock
    private MaterialBlobStore materialBlobStore;

    @Mock
    private SchoolAccessPolicy accessPolicy;

    private static byte[] createSinglePagePdfBytes() throws Exception {
        try (PDDocument doc = new PDDocument(); ByteArrayOutputStream out = new ByteArrayOutputStream()) {
            doc.addPage(new PDPage(PDRectangle.LETTER));
            doc.save(out);
            return out.toByteArray();
        }
    }

    @Test
    void renderPage_streamsPdfViaDownloadRawPdfToFileAndNeverLoadsRawBytes() throws Exception {
        byte[] pdfBytes = createSinglePagePdfBytes();
        Semaphore semaphore = new Semaphore(1, true);
        MaterialPageService service = new MaterialPageService(semaphore);
        ReflectionTestUtils.setField(service, "materialBlobStore", materialBlobStore);
        try {
            MaterialFile mf = new MaterialFile();
            mf.setId(1L);
            mf.setVersion(1);
            mf.setEducationLevel("secondary");
            mf.setFileName("sgk.pdf");

            AtomicInteger permitsDuringSave = new AtomicInteger(-1);
            when(materialBlobStore.loadRenderedPage(1L, "secondary", 1)).thenReturn(Optional.empty());
            when(materialBlobStore.downloadRawPdfToFile(eq(1L), eq("secondary"), eq("sgk.pdf"), any(Path.class)))
                    .thenAnswer(inv -> {
                        Files.write(inv.getArgument(3, Path.class), pdfBytes);
                        return true;
                    });
            doAnswer(inv -> {
                permitsDuringSave.set(semaphore.availablePermits());
                return null;
            }).when(materialBlobStore).saveRenderedPage(eq(1L), eq("secondary"), eq(1), any(byte[].class));

            byte[] jpg = service.renderPage(mf, 1, 115);

            assertTrue(jpg.length > 2);
            assertEquals((byte) 0xFF, jpg[0]);
            assertEquals((byte) 0xD8, jpg[1]);
            assertEquals(1, permitsDuringSave.get(), "Phải nhả pdfRenderSemaphore trước khi lưu trang lên GCS/BlobStore");
            verify(materialBlobStore, never()).renderedPageExists(anyLong(), any(), anyInt());
            verify(materialBlobStore, times(1))
                    .downloadRawPdfToFile(eq(1L), eq("secondary"), eq("sgk.pdf"), any(Path.class));
            verify(materialBlobStore, never()).loadRawPdf(anyLong(), any(), anyString());
            verify(materialBlobStore, times(1))
                    .saveRenderedPage(eq(1L), eq("secondary"), eq(1), any(byte[].class));
        } finally {
            service.cleanupTempCache();
        }
    }

    @Test
    void renderPage_clampsDpiTo115ByDefault() throws Exception {
        byte[] pdfBytes = createSinglePagePdfBytes();
        MaterialPageService service = new MaterialPageService(new Semaphore(1, true));
        ReflectionTestUtils.setField(service, "materialBlobStore", materialBlobStore);
        try {
            MaterialFile mf = new MaterialFile();
            mf.setId(2L);
            mf.setVersion(1);
            mf.setEducationLevel("high_school");
            mf.setFileName("toan_10.pdf");

            when(materialBlobStore.loadRenderedPage(2L, "high_school", 1)).thenReturn(Optional.empty());
            when(materialBlobStore.downloadRawPdfToFile(eq(2L), eq("high_school"), eq("toan_10.pdf"), any(Path.class)))
                    .thenAnswer(inv -> {
                        Files.write(inv.getArgument(3, Path.class), pdfBytes);
                        return true;
                    });

            byte[] jpgAt150 = service.renderPage(mf, 1, 150);
            BufferedImage img = ImageIO.read(new ByteArrayInputStream(jpgAt150));
            assertNotNull(img);
            // PDFBox tính chiều rộng ảnh bằng ép kiểu (int) (widthPt * scale): 612 * 115 / 72 = 977.5 -> 977 (khác 1275 ở 150 DPI)
            int expectedWidthAt115 = (int) (PDRectangle.LETTER.getWidth() * 115f / 72f);
            assertEquals(expectedWidthAt115, img.getWidth());

            // Gọi lại với dpi=115 phải trúng ngay L1 cache đã lưu dưới khóa dpi115
            byte[] jpgAt115 = service.renderPage(mf, 1, 115);
            assertSame(jpgAt150, jpgAt115);
            verify(materialBlobStore, times(1))
                    .downloadRawPdfToFile(eq(2L), eq("high_school"), eq("toan_10.pdf"), any(Path.class));
        } finally {
            service.cleanupTempCache();
        }
    }

    @Test
    void renderPage_throwsBusyExceptionOnSemaphoreTimeout_andControllerReturns503WithRetryAfter() throws Exception {
        MaterialPageService service = new MaterialPageService(new Semaphore(0, true));
        ReflectionTestUtils.setField(service, "materialBlobStore", materialBlobStore);
        ReflectionTestUtils.setField(service, "renderWaitSeconds", 0L);
        ReflectionTestUtils.setField(service, "retryAfterSeconds", 4);

        MaterialFile mf = new MaterialFile();
        mf.setId(3L);
        mf.setVersion(1);
        mf.setEducationLevel("primary");
        mf.setFileName("tv1.pdf");

        when(materialBlobStore.loadRenderedPage(3L, "primary", 1)).thenReturn(Optional.empty());

        PdfRenderBusyException ex = assertThrows(PdfRenderBusyException.class, () -> service.renderPage(mf, 1, 115));
        assertEquals(4, ex.getRetryAfterSeconds());

        MaterialPageController controller = new MaterialPageController(accessPolicy, service);
        ResponseEntity<Map<String, Object>> res = controller.handleRenderBusy(ex);
        assertEquals(HttpStatus.SERVICE_UNAVAILABLE, res.getStatusCode());
        assertEquals("4", res.getHeaders().getFirst(HttpHeaders.RETRY_AFTER));
        assertNotNull(res.getBody());
        assertNotNull(res.getBody().get("message"));
    }

    @Test
    void renderPage_doubleChecksL2CacheAfterAcquiringSemaphore() throws Exception {
        byte[] preRenderedJpg = new byte[]{(byte) 0xFF, (byte) 0xD8, 1, 2, 3};
        MaterialPageService service = new MaterialPageService(new Semaphore(1, true));
        ReflectionTestUtils.setField(service, "materialBlobStore", materialBlobStore);
        try {
            MaterialFile mf = new MaterialFile();
            mf.setId(4L);
            mf.setVersion(1);
            mf.setEducationLevel("secondary");
            mf.setFileName("van6.pdf");

            // Lần 1 (trước khi acquire): miss; Lần 2 (sau khi acquire): hit do luồng khác vừa render xong
            when(materialBlobStore.loadRenderedPage(4L, "secondary", 1))
                    .thenReturn(Optional.empty(), Optional.of(preRenderedJpg));

            byte[] result = service.renderPage(mf, 1, 115);

            assertArrayEquals(preRenderedJpg, result);
            verify(materialBlobStore, times(2)).loadRenderedPage(4L, "secondary", 1);
            verify(materialBlobStore, never()).downloadRawPdfToFile(anyLong(), any(), anyString(), any(Path.class));
        } finally {
            service.cleanupTempCache();
        }
    }

    @Test
    void rawPdfTempCache_reusesCachedFileAndEvictsOldestWhenExceedingMaxFiles() throws Exception {
        RawPdfTempCache cache = new RawPdfTempCache(2);
        AtomicInteger downloads = new AtomicInteger();

        Path p1;
        try (RawPdfTempCache.Lease l1 = cache.acquire("k1", target -> {
            downloads.incrementAndGet();
            Files.writeString(target, "pdf-1");
            return true;
        }).orElseThrow()) {
            p1 = l1.path();
            assertTrue(Files.exists(p1));
        }

        // Cache hit: không tải lại
        try (RawPdfTempCache.Lease l1Hit = cache.acquire("k1", target -> {
            downloads.incrementAndGet();
            return true;
        }).orElseThrow()) {
            assertEquals(p1, l1Hit.path());
            assertEquals(1, downloads.get());
        }

        Path p2;
        try (RawPdfTempCache.Lease l2 = cache.acquire("k2", target -> {
            downloads.incrementAndGet();
            Files.writeString(target, "pdf-2");
            return true;
        }).orElseThrow()) {
            p2 = l2.path();
        }

        Path p3;
        try (RawPdfTempCache.Lease l3 = cache.acquire("k3", target -> {
            downloads.incrementAndGet();
            Files.writeString(target, "pdf-3");
            return true;
        }).orElseThrow()) {
            p3 = l3.path();
        }

        assertEquals(3, downloads.get());
        assertEquals(2, cache.cachedEntryCount());
        assertTrue(Files.notExists(p1), "Phải xóa entry cũ nhất (k1) khi vượt quá maxFiles=2");
        assertTrue(Files.exists(p2));
        assertTrue(Files.exists(p3));

        cache.cleanupAll();
        assertEquals(0, cache.cachedEntryCount());
        assertTrue(Files.notExists(p2));
        assertTrue(Files.notExists(p3));
    }

    @Test
    @SuppressWarnings("unchecked")
    void pageCache_boundsResidentWeightAt16MB_andAsyncConfigDefaultsToSinglePermit() {
        AsyncConfig asyncConfig = new AsyncConfig();
        assertEquals(1, asyncConfig.pdfRenderSemaphore().availablePermits());

        MaterialPageService service = new MaterialPageService(new Semaphore(1, true));
        Cache<String, byte[]> cache = (Cache<String, byte[]>) ReflectionTestUtils.getField(service, "pageCache");
        assertNotNull(cache);

        for (int i = 0; i < 20; i++) {
            cache.put("k_" + i, new byte[1024 * 1024]);
        }
        cache.cleanUp();

        assertTrue(cache.estimatedSize() <= 16L,
                "pageCache phải giới hạn tối đa 16MB, thực tế số entry 1MB còn lại: " + cache.estimatedSize());
    }

    @Test
    void renderPage_tempCacheKeyIncludesVersionAndReloadsWhenVersionBumps() throws Exception {
        byte[] pdfBytes = createSinglePagePdfBytes();
        MaterialPageService service = new MaterialPageService(new Semaphore(1, true));
        ReflectionTestUtils.setField(service, "materialBlobStore", materialBlobStore);
        try {
            MaterialFile v1 = new MaterialFile();
            v1.setId(50L);
            v1.setVersion(1);
            v1.setEducationLevel("secondary");
            v1.setFileName("sgk.pdf");

            MaterialFile v2 = new MaterialFile();
            v2.setId(50L);
            v2.setVersion(2);
            v2.setEducationLevel("secondary");
            v2.setFileName("sgk.pdf");

            when(materialBlobStore.loadRenderedPage(50L, "secondary", 1)).thenReturn(Optional.empty());
            when(materialBlobStore.downloadRawPdfToFile(eq(50L), eq("secondary"), eq("sgk.pdf"), any(Path.class)))
                    .thenAnswer(inv -> {
                        Files.write(inv.getArgument(3, Path.class), pdfBytes);
                        return true;
                    });

            service.renderPage(v1, 1, 115);
            service.renderPage(v2, 1, 115);

            verify(materialBlobStore, times(2))
                    .downloadRawPdfToFile(eq(50L), eq("secondary"), eq("sgk.pdf"), any(Path.class));
        } finally {
            service.cleanupTempCache();
        }
    }

    @Test
    void pageCount_streamsViaDownloadRawPdfToFileWithoutLoadRawPdf() throws Exception {
        byte[] pdfBytes = createSinglePagePdfBytes();
        MaterialPageService service = new MaterialPageService(new Semaphore(1, true));
        ReflectionTestUtils.setField(service, "materialBlobStore", materialBlobStore);
        try {
            MaterialFile mf = new MaterialFile();
            mf.setId(60L);
            mf.setVersion(1);
            mf.setEducationLevel("primary");
            mf.setFileName("tv1.pdf");
            mf.setPageCount(null);

            when(materialBlobStore.downloadRawPdfToFile(eq(60L), eq("primary"), eq("tv1.pdf"), any(Path.class)))
                    .thenAnswer(inv -> {
                        Files.write(inv.getArgument(3, Path.class), pdfBytes);
                        return true;
                    });

            assertEquals(1, service.pageCount(mf));
            verify(materialBlobStore, times(1))
                    .downloadRawPdfToFile(eq(60L), eq("primary"), eq("tv1.pdf"), any(Path.class));
            verify(materialBlobStore, never()).loadRawPdf(anyLong(), any(), anyString());
        } finally {
            service.cleanupTempCache();
        }
    }

    @Test
    void rawPdfTempCache_concurrentLeasesDeferEvictionUntilRelease() throws Exception {
        RawPdfTempCache cache = new RawPdfTempCache(2);
        RawPdfTempCache.Lease l1 = cache.acquire("k1", target -> {
            Files.writeString(target, "pdf-1");
            return true;
        }).orElseThrow();
        RawPdfTempCache.Lease l2 = cache.acquire("k2", target -> {
            Files.writeString(target, "pdf-2");
            return true;
        }).orElseThrow();

        RawPdfTempCache.Lease l3 = cache.acquire("k3", target -> {
            Files.writeString(target, "pdf-3");
            return true;
        }).orElseThrow();
        try {
            // k1 và k2 đang mở nên không được phép xóa ngay lúc acquire k3
            assertTrue(Files.exists(l1.path()));
            assertTrue(Files.exists(l2.path()));
            assertTrue(Files.exists(l3.path()));
            assertEquals(3, cache.cachedEntryCount());

            // Vừa nhả l1 về refCount=0 (trong khi l2 và l3 vẫn mở), evictIfNeeded() phải đẩy k1 ra ngay
            l1.close();
            assertEquals(2, cache.cachedEntryCount());
            assertTrue(Files.notExists(l1.path()));
            assertTrue(Files.exists(l2.path()));
            assertTrue(Files.exists(l3.path()));
        } finally {
            l1.close();
            l2.close();
            l3.close();
            cache.cleanupAll();
        }
    }

    @Test
    void rawPdfTempCache_redownloadsWhenCachedFileDeletedExternally() throws Exception {
        RawPdfTempCache cache = new RawPdfTempCache(2);
        AtomicInteger downloads = new AtomicInteger();

        Path p1;
        try (RawPdfTempCache.Lease l1 = cache.acquire("k1", target -> {
            downloads.incrementAndGet();
            Files.writeString(target, "pdf-1");
            return true;
        }).orElseThrow()) {
            p1 = l1.path();
        }

        Files.deleteIfExists(p1);

        try (RawPdfTempCache.Lease l2 = cache.acquire("k1", target -> {
            downloads.incrementAndGet();
            Files.writeString(target, "pdf-1-reloaded");
            return true;
        }).orElseThrow()) {
            assertEquals(2, downloads.get());
            assertTrue(Files.exists(l2.path()));
        } finally {
            cache.cleanupAll();
        }
    }

    @Test
    void rawPdfTempCache_singleflightDeduplicatesConcurrentDownloadsForSameKey() throws Exception {
        RawPdfTempCache cache = new RawPdfTempCache(2);
        AtomicInteger downloads = new AtomicInteger();
        AtomicBoolean firstEntered = new AtomicBoolean(false);
        CountDownLatch entered = new CountDownLatch(1);
        CountDownLatch allowFinish = new CountDownLatch(1);
        ExecutorService pool = Executors.newFixedThreadPool(2);
        try {
            Future<Path> f1 = pool.submit(() -> {
                try (RawPdfTempCache.Lease lease = cache.acquire("same-key", target -> {
                    downloads.incrementAndGet();
                    firstEntered.set(true);
                    entered.countDown();
                    try {
                        allowFinish.await(5, TimeUnit.SECONDS);
                    } catch (InterruptedException e) {
                        Thread.currentThread().interrupt();
                    }
                    Files.writeString(target, "shared-pdf");
                    return true;
                }).orElseThrow()) {
                    return lease.path();
                }
            });

            assertTrue(entered.await(5, TimeUnit.SECONDS));
            assertTrue(firstEntered.get());

            Future<Path> f2 = pool.submit(() -> {
                try (RawPdfTempCache.Lease lease = cache.acquire("same-key", target -> {
                    downloads.incrementAndGet();
                    Files.writeString(target, "duplicate-pdf");
                    return true;
                }).orElseThrow()) {
                    return lease.path();
                }
            });

            Thread.sleep(100L);
            allowFinish.countDown();

            Path p1 = f1.get(5, TimeUnit.SECONDS);
            Path p2 = f2.get(5, TimeUnit.SECONDS);
            assertEquals(1, downloads.get(), "2 luồng cùng key chỉ được phép tải PDF 1 lần");
            assertEquals(p1, p2);
        } finally {
            pool.shutdownNow();
            cache.cleanupAll();
        }
    }

    @Test
    void corsConfig_exposesRetryAfterHeader_andControllerUsesClampedDpiInEtag() throws Exception {
        WebSecurityConfig securityConfig = new WebSecurityConfig();
        CorsConfigurationSource source = securityConfig.corsConfigurationSource();
        CorsConfiguration cors = source.getCorsConfiguration(new MockHttpServletRequest("GET", "/api/materials/files/1/pages/1"));
        assertNotNull(cors);
        assertNotNull(cors.getExposedHeaders());
        assertTrue(cors.getExposedHeaders().contains("Retry-After"));

        byte[] pdfBytes = createSinglePagePdfBytes();
        MaterialPageService service = new MaterialPageService(new Semaphore(1, true));
        ReflectionTestUtils.setField(service, "materialBlobStore", materialBlobStore);
        try {
            MaterialFile mf = new MaterialFile();
            mf.setId(77L);
            mf.setVersion(3);
            mf.setEducationLevel("secondary");
            mf.setFileName("toan.pdf");

            Authentication auth = mock(Authentication.class);
            when(accessPolicy.verifyCanDownloadMaterialFile(auth, 77L)).thenReturn(mf);
            when(materialBlobStore.loadRenderedPage(77L, "secondary", 1)).thenReturn(Optional.empty());
            when(materialBlobStore.downloadRawPdfToFile(eq(77L), eq("secondary"), eq("toan.pdf"), any(Path.class)))
                    .thenAnswer(inv -> {
                        Files.write(inv.getArgument(3, Path.class), pdfBytes);
                        return true;
                    });

            MaterialPageController controller = new MaterialPageController(accessPolicy, service);
            ResponseEntity<byte[]> res = controller.getPage(77L, 1, 150, auth);
            assertEquals(HttpStatus.OK, res.getStatusCode());
            assertEquals("\"77-3-1-115\"", res.getHeaders().getETag());
        } finally {
            service.cleanupTempCache();
        }
    }

    @Test
    @SuppressWarnings("unchecked")
    void evictFileCaches_removesOnlyTargetFileFromL1AndTempCache() throws Exception {
        byte[] pdfBytes = createSinglePagePdfBytes();
        MaterialPageService service = new MaterialPageService(new Semaphore(1, true));
        ReflectionTestUtils.setField(service, "materialBlobStore", materialBlobStore);
        try {
            MaterialFile f1 = new MaterialFile();
            f1.setId(81L);
            f1.setVersion(1);
            f1.setEducationLevel("secondary");
            f1.setFileName("a.pdf");

            MaterialFile f2 = new MaterialFile();
            f2.setId(82L);
            f2.setVersion(1);
            f2.setEducationLevel("secondary");
            f2.setFileName("b.pdf");

            when(materialBlobStore.loadRenderedPage(anyLong(), eq("secondary"), eq(1)))
                    .thenReturn(Optional.empty());
            when(materialBlobStore.downloadRawPdfToFile(anyLong(), eq("secondary"), anyString(), any(Path.class)))
                    .thenAnswer(inv -> {
                        Files.write(inv.getArgument(3, Path.class), pdfBytes);
                        return true;
                    });

            service.renderPage(f1, 1, 115);
            service.renderPage(f2, 1, 115);

            Cache<String, byte[]> l1 = (Cache<String, byte[]>) ReflectionTestUtils.getField(service, "pageCache");
            assertNotNull(l1);
            assertNotNull(l1.getIfPresent("81_v1_p1_dpi115"));
            assertNotNull(l1.getIfPresent("82_v1_p1_dpi115"));
            assertEquals(2, service.getTempCache().cachedEntryCount());

            service.evictFileCaches(81L);

            assertNull(l1.getIfPresent("81_v1_p1_dpi115"));
            assertNotNull(l1.getIfPresent("82_v1_p1_dpi115"));
            assertEquals(1, service.getTempCache().cachedEntryCount());
        } finally {
            service.cleanupTempCache();
        }
    }
}
