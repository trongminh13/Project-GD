package com.school.backend.service;

import com.school.backend.enums.EducationLevel;
import com.school.backend.util.MaterialPathUtils;
import jakarta.annotation.PostConstruct;
import lombok.extern.slf4j.Slf4j;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.stereotype.Service;

import java.io.IOException;
import java.nio.file.Files;
import java.nio.file.Path;
import java.nio.file.StandardCopyOption;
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
    public void saveRawPdf(Long fileId, String educationLevel, String safeFileName, byte[] pdfBytes) throws IOException {
        String normalizedLevel = EducationLevel.normalizeStorageFolder(educationLevel);
        if (normalizedLevel != null && fileId != null) {
            Path target = resolveLevelRawPdfPath(fileId, normalizedLevel);
            Files.createDirectories(target.getParent());
            Files.write(target, pdfBytes);
            return;
        }
        Path baseDir = MaterialPathUtils.getMaterialsBaseDir();
        Files.createDirectories(baseDir);
        Path target = MaterialPathUtils.resolveSafeMaterialPath(safeFileName);
        Files.write(target, pdfBytes);
    }

    @Override
    public void saveRawPdfFromFile(Long fileId, String educationLevel, String safeFileName, Path sourceFile) throws IOException {
        String normalizedLevel = EducationLevel.normalizeStorageFolder(educationLevel);
        if (normalizedLevel != null && fileId != null) {
            Path target = resolveLevelRawPdfPath(fileId, normalizedLevel);
            Files.createDirectories(target.getParent());
            Files.copy(sourceFile, target, StandardCopyOption.REPLACE_EXISTING);
            return;
        }
        Path baseDir = MaterialPathUtils.getMaterialsBaseDir();
        Files.createDirectories(baseDir);
        Path target = MaterialPathUtils.resolveSafeMaterialPath(safeFileName);
        Files.copy(sourceFile, target, StandardCopyOption.REPLACE_EXISTING);
    }

    @Override
    public boolean downloadRawPdfToFile(Long fileId, String educationLevel, String safeFileName, Path targetFile) throws IOException {
        Path target = resolveExistingRawPdfPath(fileId, educationLevel, safeFileName);
        if (target == null) {
            return false;
        }
        Files.copy(target, targetFile, StandardCopyOption.REPLACE_EXISTING);
        return true;
    }

    @Override
    public Optional<byte[]> loadRawPdf(Long fileId, String educationLevel, String safeFileName) throws IOException {
        Path target = resolveExistingRawPdfPath(fileId, educationLevel, safeFileName);
        if (target == null) {
            return Optional.empty();
        }
        return Optional.of(Files.readAllBytes(target));
    }

    @Override
    public boolean rawPdfExists(Long fileId, String educationLevel, String safeFileName) {
        try {
            return resolveExistingRawPdfPath(fileId, educationLevel, safeFileName) != null;
        } catch (IllegalArgumentException | SecurityException ex) {
            return false;
        }
    }

    @Override
    public void saveRenderedPage(Long fileId, String educationLevel, int pageNumber, byte[] jpegBytes) throws IOException {
        Path pagePath = resolvePagePath(fileId, educationLevel, pageNumber);
        Files.createDirectories(pagePath.getParent());
        Files.write(pagePath, jpegBytes);
    }

    @Override
    public Optional<byte[]> loadRenderedPage(Long fileId, String educationLevel, int pageNumber) throws IOException {
        Path pagePath = resolveExistingPagePath(fileId, educationLevel, pageNumber);
        if (pagePath == null) {
            return Optional.empty();
        }
        return Optional.of(Files.readAllBytes(pagePath));
    }

    @Override
    public boolean renderedPageExists(Long fileId, String educationLevel, int pageNumber) {
        return resolveExistingPagePath(fileId, educationLevel, pageNumber) != null;
    }

    @Override
    public Optional<String> generatePageSignedUrl(Long fileId, String educationLevel, int pageNumber) {
        return Optional.empty();
    }

    @Override
    public Optional<String> generateRawPdfSignedUrl(Long fileId, String educationLevel, String safeFileName) {
        return Optional.empty();
    }

    @Override
    public void deleteFileBlobs(Long fileId, String educationLevel) {
        if (fileId == null) return;
        String normalizedLevel = EducationLevel.normalizeStorageFolder(educationLevel);
        if (normalizedLevel != null) {
            deleteDirectoryQuietly(MaterialPathUtils.getMaterialsBaseDir()
                    .resolve("raw").resolve(normalizedLevel).resolve(String.valueOf(fileId)).normalize());
            deleteDirectoryQuietly(MaterialPathUtils.getMaterialsBaseDir()
                    .resolve("pages").resolve(normalizedLevel).resolve(String.valueOf(fileId)).normalize());
        }
        deleteDirectoryQuietly(MaterialPathUtils.getMaterialsBaseDir()
                .resolve("pages").resolve(String.valueOf(fileId)).normalize());
    }

    private void deleteDirectoryQuietly(Path dir) {
        if (Files.exists(dir)) {
            try (Stream<Path> walk = Files.walk(dir)) {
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

    private Path resolveLevelRawPdfPath(Long fileId, String normalizedLevel) {
        return MaterialPathUtils.getMaterialsBaseDir()
                .resolve("raw")
                .resolve(normalizedLevel)
                .resolve(String.valueOf(fileId))
                .resolve("source.pdf")
                .normalize();
    }

    private Path resolveExistingRawPdfPath(Long fileId, String educationLevel, String safeFileName) {
        String normalizedLevel = EducationLevel.normalizeStorageFolder(educationLevel);
        if (normalizedLevel != null && fileId != null) {
            Path levelPath = resolveLevelRawPdfPath(fileId, normalizedLevel);
            if (Files.exists(levelPath) && Files.isReadable(levelPath)) {
                return levelPath;
            }
        }
        Path legacy = MaterialPathUtils.resolveSafeMaterialPath(safeFileName);
        if (Files.exists(legacy) && Files.isReadable(legacy)) {
            return legacy;
        }
        return null;
    }

    private Path resolveExistingPagePath(Long fileId, String educationLevel, int pageNumber) {
        String normalizedLevel = EducationLevel.normalizeStorageFolder(educationLevel);
        if (normalizedLevel != null) {
            Path levelPadded = resolvePagePath(fileId, normalizedLevel, pageNumber);
            if (Files.exists(levelPadded) && Files.isReadable(levelPadded)) {
                return levelPadded;
            }
        }
        Path padded = resolvePagePath(fileId, null, pageNumber);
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

    private Path resolvePagePath(Long fileId, String educationLevel, int pageNumber) {
        String normalizedLevel = EducationLevel.normalizeStorageFolder(educationLevel);
        Path base = MaterialPathUtils.getMaterialsBaseDir().resolve("pages");
        if (normalizedLevel != null) {
            base = base.resolve(normalizedLevel);
        }
        return base.resolve(String.valueOf(fileId))
                .resolve(String.format("p%04d.jpg", pageNumber))
                .normalize();
    }
}
