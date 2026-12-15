package com.school.backend.service;

import com.google.api.gax.paging.Page;
import com.google.auth.oauth2.GoogleCredentials;
import com.google.cloud.storage.Blob;
import com.google.cloud.storage.BlobId;
import com.google.cloud.storage.BlobInfo;
import com.google.cloud.storage.Bucket;
import com.google.cloud.storage.HttpMethod;
import com.google.cloud.storage.Storage;
import com.google.cloud.storage.StorageOptions;
import com.school.backend.util.MaterialPathUtils;
import jakarta.annotation.PostConstruct;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.stereotype.Service;
import org.springframework.util.StringUtils;

import java.net.URL;
import java.time.Instant;
import java.time.temporal.ChronoUnit;
import java.util.ArrayList;
import java.util.List;
import java.util.Optional;
import java.util.concurrent.TimeUnit;

@Slf4j
@Service
@ConditionalOnProperty(name = "gcp.storage.enabled", havingValue = "true")
public class GcsMaterialBlobStore implements MaterialBlobStore {

    private final Storage storage;
    private final GoogleCredentials credentials;

    @Value("${gcp.storage.project-id:}")
    private String projectId;

    @Value("${gcp.storage.private-bucket}")
    private String privateBucket;

    @Value("${gcp.storage.signed-url-ttl-minutes:120}")
    private long signedUrlTtlMinutes;

    // Cache signer theo block giờ để tránh tạo mới StorageOptions/HTTP pool trên mỗi trang
    private volatile long cachedHourBucket = -1L;
    private volatile Storage cachedHourlySigner;

    public GcsMaterialBlobStore(Storage storage, GoogleCredentials credentials) {
        this.storage = storage;
        this.credentials = credentials;
    }

    @PostConstruct
    public void verifyBucketOnStartup() {
        // Dùng storage.objects.list (có trong Storage Object Admin) thay vì storage.buckets.get
        storage.list(privateBucket, Storage.BlobListOption.pageSize(1));
        log.info("[STORAGE] Active provider = GCS (bucket={})", privateBucket);
    }

    @Override
    public boolean isCloudEnabled() {
        return true;
    }

    @Override
    public void saveRawPdf(Long fileId, String safeFileName, byte[] pdfBytes) {
        String key = rawPdfObjectKey(fileId, safeFileName);
        BlobInfo blobInfo = BlobInfo.newBuilder(BlobId.of(privateBucket, key))
                .setContentType("application/pdf")
                .build();
        storage.create(blobInfo, pdfBytes);
    }

    @Override
    public Optional<byte[]> loadRawPdf(Long fileId, String safeFileName) {
        Optional<String> existingKey = resolveExistingRawPdfKey(fileId, safeFileName);
        if (existingKey.isEmpty()) {
            return Optional.empty();
        }
        Blob blob = storage.get(BlobId.of(privateBucket, existingKey.get()));
        if (blob == null || !blob.exists()) {
            return Optional.empty();
        }
        return Optional.of(blob.getContent());
    }

    @Override
    public boolean rawPdfExists(Long fileId, String safeFileName) {
        return resolveExistingRawPdfKey(fileId, safeFileName).isPresent();
    }

    @Override
    public void saveRenderedPage(Long fileId, int pageNumber, byte[] jpegBytes) {
        String key = pageObjectKey(fileId, pageNumber);
        BlobInfo blobInfo = BlobInfo.newBuilder(BlobId.of(privateBucket, key))
                .setContentType("image/jpeg")
                .setCacheControl("private, max-age=3600")
                .build();
        storage.create(blobInfo, jpegBytes);
    }

    @Override
    public Optional<byte[]> loadRenderedPage(Long fileId, int pageNumber) {
        Optional<String> existingKey = resolveExistingPageKey(fileId, pageNumber);
        if (existingKey.isEmpty()) {
            return Optional.empty();
        }
        Blob blob = storage.get(BlobId.of(privateBucket, existingKey.get()));
        if (blob == null || !blob.exists()) {
            return Optional.empty();
        }
        return Optional.of(blob.getContent());
    }

    @Override
    public boolean renderedPageExists(Long fileId, int pageNumber) {
        return resolveExistingPageKey(fileId, pageNumber).isPresent();
    }

    @Override
    public Optional<String> generatePageSignedUrl(Long fileId, int pageNumber) {
        return resolveExistingPageKey(fileId, pageNumber).map(this::signGetUrl);
    }

    @Override
    public Optional<String> generateRawPdfSignedUrl(Long fileId, String safeFileName) {
        return resolveExistingRawPdfKey(fileId, safeFileName).map(this::signGetUrl);
    }

    private Optional<String> resolveExistingRawPdfKey(Long fileId, String safeFileName) {
        String canonicalKey = rawPdfObjectKey(fileId, safeFileName);
        Blob canonicalBlob = storage.get(BlobId.of(privateBucket, canonicalKey));
        if (canonicalBlob != null && canonicalBlob.exists()) {
            return Optional.of(canonicalKey);
        }
        if (StringUtils.hasText(safeFileName)) {
            String legacyKey = legacyRawPdfObjectKey(fileId, safeFileName);
            if (!legacyKey.equals(canonicalKey)) {
                Blob legacyBlob = storage.get(BlobId.of(privateBucket, legacyKey));
                if (legacyBlob != null && legacyBlob.exists()) {
                    return Optional.of(legacyKey);
                }
            }
        }
        return Optional.empty();
    }

    private Optional<String> resolveExistingPageKey(Long fileId, int pageNumber) {
        String paddedKey = pageObjectKey(fileId, pageNumber);
        Blob paddedBlob = storage.get(BlobId.of(privateBucket, paddedKey));
        if (paddedBlob != null && paddedBlob.exists()) {
            return Optional.of(paddedKey);
        }
        String legacyKey = legacyPageObjectKey(fileId, pageNumber);
        if (!legacyKey.equals(paddedKey)) {
            Blob legacyBlob = storage.get(BlobId.of(privateBucket, legacyKey));
            if (legacyBlob != null && legacyBlob.exists()) {
                return Optional.of(legacyKey);
            }
        }
        return Optional.empty();
    }

    @Override
    public void deleteFileBlobs(Long fileId) {
        if (fileId == null) return;
        deleteByPrefix("materials/raw/" + fileId + "/");
        deleteByPrefix("materials/pages/" + fileId + "/");
    }

    private void deleteByPrefix(String prefix) {
        List<BlobId> blobIds = new ArrayList<>();
        Page<Blob> blobs = storage.list(privateBucket, Storage.BlobListOption.prefix(prefix));
        for (Blob blob : blobs.iterateAll()) {
            blobIds.add(blob.getBlobId());
        }
        if (blobIds.isEmpty()) {
            return;
        }
        for (int i = 0; i < blobIds.size(); i += 100) {
            List<BlobId> batch = blobIds.subList(i, Math.min(i + 100, blobIds.size()));
            storage.delete(batch);
        }
    }

    String signGetUrl(String objectKey) {
        Storage signer = getOrCreateHourlySigner(Instant.now());
        BlobInfo blobInfo = BlobInfo.newBuilder(BlobId.of(privateBucket, objectKey)).build();
        URL signedUrl = signer.signUrl(
                blobInfo,
                signedUrlTtlMinutes,
                TimeUnit.MINUTES,
                Storage.SignUrlOption.withV4Signature(),
                Storage.SignUrlOption.httpMethod(HttpMethod.GET)
        );
        return signedUrl.toString();
    }

    Storage getOrCreateHourlySigner(Instant now) {
        long hourBucket = now.truncatedTo(ChronoUnit.HOURS).toEpochMilli();
        Storage current = cachedHourlySigner;
        if (current != null && cachedHourBucket == hourBucket) {
            return current;
        }
        synchronized (this) {
            if (cachedHourlySigner != null && cachedHourBucket == hourBucket) {
                return cachedHourlySigner;
            }
            StorageOptions.Builder builder = StorageOptions.newBuilder()
                    .setCredentials(credentials)
                    .setClock(new com.google.api.core.ApiClock() {
                        @Override
                        public long nanoTime() {
                            return hourBucket * 1_000_000L;
                        }

                        @Override
                        public long millisTime() {
                            return hourBucket;
                        }
                    });
            if (StringUtils.hasText(projectId)) {
                builder.setProjectId(projectId.trim());
            }
            cachedHourlySigner = builder.build().getService();
            cachedHourBucket = hourBucket;
            return cachedHourlySigner;
        }
    }

    String rawPdfObjectKey(Long fileId, String safeFileName) {
        return "materials/raw/" + fileId + "/source.pdf";
    }

    String legacyRawPdfObjectKey(Long fileId, String safeFileName) {
        String sanitized = MaterialPathUtils.sanitizeFileName(safeFileName);
        return "materials/raw/" + fileId + "/" + sanitized;
    }

    String pageObjectKey(Long fileId, int pageNumber) {
        return String.format("materials/pages/%d/p%04d.jpg", fileId, pageNumber);
    }

    String legacyPageObjectKey(Long fileId, int pageNumber) {
        return "materials/pages/" + fileId + "/p" + pageNumber + ".jpg";
    }
}
