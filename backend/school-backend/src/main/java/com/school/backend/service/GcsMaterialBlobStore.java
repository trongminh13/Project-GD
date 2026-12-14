package com.school.backend.service;

import com.google.api.gax.paging.Page;
import com.google.auth.oauth2.GoogleCredentials;
import com.google.cloud.storage.Blob;
import com.google.cloud.storage.BlobId;
import com.google.cloud.storage.BlobInfo;
import com.google.cloud.storage.HttpMethod;
import com.google.cloud.storage.Storage;
import com.google.cloud.storage.StorageOptions;
import com.school.backend.util.MaterialPathUtils;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.stereotype.Service;
import org.springframework.util.StringUtils;

import java.net.URL;
import java.time.Instant;
import java.time.temporal.ChronoUnit;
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
        String key = rawPdfObjectKey(fileId, safeFileName);
        Blob blob = storage.get(BlobId.of(privateBucket, key));
        if (blob == null || !blob.exists()) {
            return Optional.empty();
        }
        return Optional.of(blob.getContent());
    }

    @Override
    public boolean rawPdfExists(Long fileId, String safeFileName) {
        String key = rawPdfObjectKey(fileId, safeFileName);
        Blob blob = storage.get(BlobId.of(privateBucket, key));
        return blob != null && blob.exists();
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
        String key = pageObjectKey(fileId, pageNumber);
        Blob blob = storage.get(BlobId.of(privateBucket, key));
        if (blob == null || !blob.exists()) {
            return Optional.empty();
        }
        return Optional.of(blob.getContent());
    }

    @Override
    public boolean renderedPageExists(Long fileId, int pageNumber) {
        String key = pageObjectKey(fileId, pageNumber);
        Blob blob = storage.get(BlobId.of(privateBucket, key));
        return blob != null && blob.exists();
    }

    @Override
    public Optional<String> generatePageSignedUrl(Long fileId, int pageNumber) {
        if (!renderedPageExists(fileId, pageNumber)) {
            return Optional.empty();
        }
        return Optional.of(signGetUrl(pageObjectKey(fileId, pageNumber)));
    }

    @Override
    public Optional<String> generateRawPdfSignedUrl(Long fileId, String safeFileName) {
        if (!rawPdfExists(fileId, safeFileName)) {
            return Optional.empty();
        }
        return Optional.of(signGetUrl(rawPdfObjectKey(fileId, safeFileName)));
    }

    @Override
    public void deleteFileBlobs(Long fileId) {
        if (fileId == null) return;
        deleteByPrefix("materials/raw/" + fileId + "/");
        deleteByPrefix("materials/pages/" + fileId + "/");
    }

    private void deleteByPrefix(String prefix) {
        Page<Blob> blobs = storage.list(privateBucket, Storage.BlobListOption.prefix(prefix));
        for (Blob blob : blobs.iterateAll()) {
            storage.delete(blob.getBlobId());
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
        String sanitized = MaterialPathUtils.sanitizeFileName(safeFileName);
        return "materials/raw/" + fileId + "/" + sanitized;
    }

    String pageObjectKey(Long fileId, int pageNumber) {
        return "materials/pages/" + fileId + "/p" + pageNumber + ".jpg";
    }
}
