package com.school.backend.service;

import lombok.extern.slf4j.Slf4j;

import java.io.IOException;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.HashMap;
import java.util.Iterator;
import java.util.LinkedHashMap;
import java.util.Map;
import java.util.Optional;

/**
 * Cache LRU 1–2 tệp PDF gốc trên thư mục tạm (/tmp) để tránh tải lặp lại từ GCS
 * khi học sinh lật liên tiếp các trang chưa pre-render, có reference counting
 * để không xóa file đang được luồng khác mở đọc.
 */
@Slf4j
class RawPdfTempCache {

    @FunctionalInterface
    interface TempFileDownloader {
        boolean downloadTo(Path targetFile) throws IOException;
    }

    static final class Lease implements AutoCloseable {
        private final RawPdfTempCache owner;
        private final Entry entry;
        private boolean closed = false;

        private Lease(RawPdfTempCache owner, Entry entry) {
            this.owner = owner;
            this.entry = entry;
        }

        Path path() {
            return entry.path;
        }

        @Override
        public void close() {
            if (closed) return;
            closed = true;
            owner.release(entry);
        }
    }

    private static final class Entry {
        final String key;
        final Path path;
        int refCount = 0;
        boolean evicted = false;

        Entry(String key, Path path) {
            this.key = key;
            this.path = path;
        }
    }

    private static final class LockSlot {
        int waiters = 0;
    }

    private final int maxFiles;
    private final Map<String, Entry> entries = new LinkedHashMap<>(4, 0.75f, true);
    private final Map<String, LockSlot> downloadLocks = new HashMap<>();

    RawPdfTempCache(int maxFiles) {
        this.maxFiles = Math.max(1, maxFiles);
    }

    Optional<Lease> acquire(String key, TempFileDownloader downloader) throws IOException {
        LockSlot slot;
        synchronized (this) {
            Entry hit = getUsableEntryLocked(key);
            if (hit != null) {
                hit.refCount++;
                return Optional.of(new Lease(this, hit));
            }
            slot = downloadLocks.computeIfAbsent(key, k -> new LockSlot());
            slot.waiters++;
        }

        // Singleflight theo key: tải file ngoài global lock để key khác không bị chặn
        try {
            synchronized (slot) {
                synchronized (this) {
                    Entry hit = getUsableEntryLocked(key);
                    if (hit != null) {
                        hit.refCount++;
                        return Optional.of(new Lease(this, hit));
                    }
                }

                Path tmpFile = Files.createTempFile("astra-pdf-cache-", ".pdf");
                boolean downloaded;
                try {
                    downloaded = downloader.downloadTo(tmpFile);
                    if (!downloaded) {
                        deleteQuietly(tmpFile);
                        return Optional.empty();
                    }
                } catch (IOException | RuntimeException ex) {
                    deleteQuietly(tmpFile);
                    throw ex;
                }

                synchronized (this) {
                    Entry existing = getUsableEntryLocked(key);
                    if (existing != null) {
                        deleteQuietly(tmpFile);
                        existing.refCount++;
                        return Optional.of(new Lease(this, existing));
                    }
                    Entry created = new Entry(key, tmpFile);
                    created.refCount = 1;
                    entries.put(key, created);
                    evictIfNeeded();
                    return Optional.of(new Lease(this, created));
                }
            }
        } finally {
            synchronized (this) {
                slot.waiters--;
                if (slot.waiters == 0) {
                    downloadLocks.remove(key, slot);
                }
            }
        }
    }

    private Entry getUsableEntryLocked(String key) {
        Entry hit = entries.get(key);
        if (hit == null) {
            return null;
        }
        if (Files.exists(hit.path) && Files.isReadable(hit.path)) {
            return hit;
        }
        entries.remove(key);
        hit.evicted = true;
        if (hit.refCount == 0) {
            deleteQuietly(hit.path);
        }
        return null;
    }

    private synchronized void release(Entry entry) {
        if (entry.refCount > 0) {
            entry.refCount--;
        }
        if (entry.evicted && entry.refCount == 0) {
            deleteQuietly(entry.path);
        } else if (entry.refCount == 0 && entries.size() > maxFiles) {
            evictIfNeeded();
        }
    }

    private void evictIfNeeded() {
        if (entries.size() <= maxFiles) {
            return;
        }
        Iterator<Map.Entry<String, Entry>> it = entries.entrySet().iterator();
        while (entries.size() > maxFiles && it.hasNext()) {
            Entry candidate = it.next().getValue();
            if (candidate.refCount == 0) {
                it.remove();
                candidate.evicted = true;
                deleteQuietly(candidate.path);
            }
        }
    }

    synchronized int cachedEntryCount() {
        return entries.size();
    }

    synchronized void invalidateByPrefix(String keyPrefix) {
        if (keyPrefix == null || keyPrefix.isEmpty()) {
            return;
        }
        Iterator<Map.Entry<String, Entry>> it = entries.entrySet().iterator();
        while (it.hasNext()) {
            Map.Entry<String, Entry> pair = it.next();
            if (pair.getKey().startsWith(keyPrefix)) {
                Entry entry = pair.getValue();
                it.remove();
                entry.evicted = true;
                if (entry.refCount == 0) {
                    deleteQuietly(entry.path);
                }
            }
        }
    }

    synchronized void cleanupAll() {
        for (Entry entry : entries.values()) {
            entry.evicted = true;
            if (entry.refCount == 0) {
                deleteQuietly(entry.path);
            }
        }
        entries.clear();
    }

    private static void deleteQuietly(Path path) {
        if (path == null) return;
        try {
            Files.deleteIfExists(path);
        } catch (IOException ex) {
            log.warn("[RawPdfTempCache] Không thể xóa file tạm {}: {}", path, ex.getMessage());
        }
    }
}
