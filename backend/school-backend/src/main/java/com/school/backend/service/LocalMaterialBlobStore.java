package com.school.backend.service;

import com.school.backend.util.MaterialPathUtils;
import jakarta.annotation.PostConstruct;
import lombok.extern.slf4j.Slf4j;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.stereotype.Service;

import java.io.IOException;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.Comparator;
import java.util.Optional;
import java.util.stream.Stream;

@Slf4j
@Service
@ConditionalOnProperty(name = "gcp.storage.enabled", havingValue = "false", matchIfMissing = true)
public class LocalMaterialBlobStore implements MaterialBlobStore {

    @PostConstruct
    public void logActiveProvider() {
        log.info("[STORAGE] Active provider = LOCAL");
    }

    @Override
    public boolean isCloudEnabled() {
        return false;
    }

    @Override
    public void saveRawPdf(Long fileId, String safeFileName, byte[] pdfBytes) throws IOException {
        Path baseDir = MaterialPathUtils.getMaterialsBaseDir();
        Files.createDirectories(baseDir);
        Path target = MaterialPathUtils.resolveSafeMaterialPath(safeFileName);
        Files.write(target, pdfBytes);
    }

    @Override
    public Optional<byte[]> loadRawPdf(Long fileId, String safeFileName) throws IOException {
        Path target = MaterialPathUtils.resolveSafeMaterialPath(safeFileName);
        if (!Files.exists(target) || !Files.isReadable(target)) {
            return Optional.empty();
        }
        return Optional.of(Files.readAllBytes(target));
    }

    @Override
    public boolean rawPdfExists(Long fileId, String safeFileName) {
        try {
            Path target = MaterialPathUtils.resolveSafeMaterialPath(safeFileName);
            return Files.exists(target) && Files.isReadable(target);
        } catch (IllegalArgumentException | SecurityException ex) {
            return false;
        }
    }

    @Override
    public void saveRenderedPage(Long fileId, int pageNumber, byte[] jpegBytes) throws IOException {
        Path pagePath = resolvePagePath(fileId, pageNumber);
        Files.createDirectories(pagePath.getParent());
        Files.write(pagePath, jpegBytes);
    }

    @Override
    public Optional<byte[]> loadRenderedPage(Long fileId, int pageNumber) throws IOException {
        Path pagePath = resolveExistingPagePath(fileId, pageNumber);
        if (pagePath == null) {
            return Optional.empty();
        }
        return Optional.of(Files.readAllBytes(pagePath));
    }

    @Override
    public boolean renderedPageExists(Long fileId, int pageNumber) {
        return resolveExistingPagePath(fileId, pageNumber) != null;
    }

    @Override
    public Optional<String> generatePageSignedUrl(Long fileId, int pageNumber) {
        return Optional.empty();
    }

    @Override
    public Optional<String> generateRawPdfSignedUrl(Long fileId, String safeFileName) {
        return Optional.empty();
    }

    @Override
    public void deleteFileBlobs(Long fileId) {
        if (fileId == null) return;
        Path pagesDir = MaterialPathUtils.getMaterialsBaseDir().resolve("pages").resolve(String.valueOf(fileId)).normalize();
        if (Files.exists(pagesDir)) {
            try (Stream<Path> walk = Files.walk(pagesDir)) {
                walk.sorted(Comparator.reverseOrder())
                        .forEach(p -> {
                            try {
                                Files.deleteIfExists(p);
                            } catch (IOException ignored) {
                            }
                        });
            } catch (IOException ignored) {
            }
        }
    }

    private Path resolveExistingPagePath(Long fileId, int pageNumber) {
        Path padded = resolvePagePath(fileId, pageNumber);
        if (Files.exists(padded) && Files.isReadable(padded)) {
            return padded;
        }
        Path legacy = MaterialPathUtils.getMaterialsBaseDir()
                .resolve("pages")
                .resolve(String.valueOf(fileId))
                .resolve("p" + pageNumber + ".jpg")
                .normalize();
        if (Files.exists(legacy) && Files.isReadable(legacy)) {
            return legacy;
        }
        return null;
    }

    private Path resolvePagePath(Long fileId, int pageNumber) {
        return MaterialPathUtils.getMaterialsBaseDir()
                .resolve("pages")
                .resolve(String.valueOf(fileId))
                .resolve(String.format("p%04d.jpg", pageNumber))
                .normalize();
    }
}
