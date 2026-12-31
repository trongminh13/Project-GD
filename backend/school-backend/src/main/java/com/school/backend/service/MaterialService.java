package com.school.backend.service;

import com.google.cloud.storage.StorageException;
import com.school.backend.entity.*;
import com.school.backend.payload.request.MaterialCreateRequest;
import com.school.backend.repository.*;
import org.apache.pdfbox.Loader;
import org.apache.pdfbox.io.IOUtils;
import org.apache.pdfbox.pdmodel.PDDocument;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.context.ApplicationEventPublisher;
import org.springframework.data.domain.Sort;
import org.springframework.security.access.AccessDeniedException;
import org.springframework.security.core.Authentication;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.transaction.support.TransactionSynchronization;
import org.springframework.transaction.support.TransactionSynchronizationManager;
import org.springframework.web.multipart.MultipartFile;
import org.springframework.web.server.ResponseStatusException;
import org.springframework.http.HttpStatus;

import java.io.FilterInputStream;
import java.io.IOException;
import java.io.InputStream;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.*;

@Service
public class MaterialService {

    private static final org.slf4j.Logger log = org.slf4j.LoggerFactory.getLogger(MaterialService.class);

    @Autowired(required = false)
    private ApplicationEventPublisher applicationEventPublisher;

    @Autowired
    private MaterialRepository materialRepository;

    @Autowired
    private MaterialFileRepository materialFileRepository;

    @Autowired
    private MaterialClassRepository materialClassRepository;

    @Autowired
    private TeacherRepository teacherRepository;

    @Autowired
    private SubjectRepository subjectRepository;

    @Autowired
    private SchoolClassRepository schoolClassRepository;

    @Autowired
    private StudentRepository studentRepository;

    @Autowired
    private UserRepository userRepository;

    @Autowired
    private EnrollmentRepository enrollmentRepository;

    @Autowired
    private com.school.backend.security.SchoolAccessPolicy accessPolicy;

    @Autowired
    private PdfPreRenderJob pdfPreRenderJob;

    @Autowired(required = false)
    private TeachingAssignmentRepository teachingAssignmentRepository;

    @Transactional
    public Material createMaterial(MaterialCreateRequest req, String teacherUsername) {
        return createMaterial(req, teacherUsername, false);
    }

    @Transactional
    public Material createMaterial(MaterialCreateRequest req, String teacherUsername, boolean isAdmin) {
        Teacher teacher = teacherRepository.findByUserUsername(teacherUsername)
                .orElseThrow(() -> new ResponseStatusException(
                        HttpStatus.BAD_REQUEST,
                        "Tài khoản chưa có hồ sơ giáo viên để đứng tên tải tài liệu."));

        Subject subject = subjectRepository.findById(req.getSubjectId())
                .orElseThrow(() -> new IllegalArgumentException("Môn học không tồn tại."));

        List<SchoolClass> authorizedClasses = resolveAndValidateTargetClasses(
                teacher, req.getTargetClassIds(), isAdmin);

        Material m = new Material();
        m.setSubject(subject);
        m.setCreatedByTeacher(teacher);
        m.setTitle(req.getTitle());
        m.setDescription(req.getDescription());
        m.setStatus(req.getStatus() != null ? req.getStatus() : "PUBLISHED");

        Material saved = materialRepository.save(m);

        if (req.getFileName() != null && req.getFileUrl() != null) {
            String safeFileName = com.school.backend.util.MaterialPathUtils.sanitizeFileName(req.getFileName());
            String safeFileUrl = com.school.backend.util.MaterialPathUtils.validateFileUrl(req.getFileUrl());
            MaterialFile file = new MaterialFile();
            file.setMaterial(saved);
            file.setFileName(safeFileName);
            file.setFileUrl(safeFileUrl);
            file.setVersion(1);
            file = materialFileRepository.save(file);

            if ("PUBLISHED".equals(saved.getStatus())) {
                schedulePreRenderAfterCommit(file.getId());
            }
        }

        for (SchoolClass sc : authorizedClasses) {
            MaterialClass mc = new MaterialClass();
            mc.setMaterial(saved);
            mc.setSchoolClass(sc);
            MaterialClass savedMc = materialClassRepository.save(mc);
            if (saved.getTargetClasses() != null) {
                saved.getTargetClasses().add(savedMc);
            }
        }

        return materialRepository.findById(saved.getId()).orElse(saved);
    }

    @Transactional(rollbackFor = Exception.class)
    public Material uploadMaterialPdf(
            String teacherUsername,
            String title,
            String description,
            Long subjectId,
            List<Long> classIds,
            MultipartFile file) throws IOException {
        return uploadMaterialPdf(teacherUsername, title, description, subjectId, classIds, null, file);
    }

    @Transactional(rollbackFor = Exception.class)
    public Material uploadMaterialPdf(
            String teacherUsername,
            String title,
            String description,
            Long subjectId,
            List<Long> classIds,
            String requestedEducationLevel,
            MultipartFile file) throws IOException {
        return uploadMaterialPdf(
                teacherUsername, title, description, subjectId, classIds, requestedEducationLevel, file, false);
    }

    @Transactional(rollbackFor = Exception.class)
    public Material uploadMaterialPdf(
            String teacherUsername,
            String title,
            String description,
            Long subjectId,
            List<Long> classIds,
            String requestedEducationLevel,
            MultipartFile file,
            boolean isAdmin) throws IOException {
        if (file == null || file.isEmpty()) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Vui lòng chọn tệp PDF để tải lên.");
        }
        String originalName = file.getOriginalFilename() != null ? file.getOriginalFilename() : "document.pdf";
        if (!originalName.toLowerCase(Locale.ROOT).endsWith(".pdf")) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Chỉ hỗ trợ định dạng tệp PDF (.pdf).");
        }
        // Kiểm tra quyền trước khi ghi file tạm để tránh tốn I/O đĩa cho request không hợp lệ
        Teacher teacher = teacherRepository.findByUserUsername(teacherUsername)
                .orElseThrow(() -> new ResponseStatusException(
                        HttpStatus.BAD_REQUEST,
                        "Tài khoản chưa có hồ sơ giáo viên để đứng tên tải tài liệu."));
        Subject subject = subjectRepository.findById(subjectId)
                .orElseThrow(() -> new ResponseStatusException(HttpStatus.BAD_REQUEST, "Môn học không tồn tại."));

        List<SchoolClass> authorizedClasses = resolveAndValidateTargetClasses(teacher, classIds, isAdmin);
        if (authorizedClasses.size() > 1) {
            long distinctLevelCount = authorizedClasses.stream()
                    .map(sc -> com.school.backend.enums.EducationLevel.fromGrade(sc.getGrade()).toStorageFolder())
                    .distinct()
                    .count();
            if (distinctLevelCount > 1) {
                throw new ResponseStatusException(
                        HttpStatus.BAD_REQUEST,
                        "Không thể gán cùng một tài liệu cho các lớp thuộc nhiều cấp học khác nhau.");
            }
        }

        // Stream MultipartFile ra file tạm để không nạp nguyên PDF 30–150MB vào Java Heap
        Path tmpFile = Files.createTempFile("astra-upload-", ".pdf");
        try {
            file.transferTo(tmpFile);
            byte[] header = new byte[5];
            int readHeader;
            try (InputStream in = Files.newInputStream(tmpFile)) {
                readHeader = in.readNBytes(header, 0, 5);
            }
            if (readHeader < 5
                    || header[0] != '%'
                    || header[1] != 'P'
                    || header[2] != 'D'
                    || header[3] != 'F'
                    || header[4] != '-') {
                throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Nội dung tệp không phải định dạng PDF hợp lệ.");
            }

            int totalPages;
            try (PDDocument doc = Loader.loadPDF(tmpFile.toFile(), IOUtils.createTempFileOnlyStreamCache())) {
                totalPages = doc.getNumberOfPages();
                if (totalPages <= 0) {
                    throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Tệp PDF không có trang hợp lệ.");
                }
            } catch (ResponseStatusException ex) {
                throw ex;
            } catch (Exception ex) {
                throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Tệp PDF bị hỏng hoặc không thể đọc cấu trúc.");
            }

            Material m = new Material();
            m.setSubject(subject);
            m.setCreatedByTeacher(teacher);
            m.setTitle(title != null ? title.trim() : originalName);
            m.setDescription(description);
            m.setStatus("PUBLISHED");
            Material saved = materialRepository.save(m);

            String levelFolder = resolveStorageLevelFolder(authorizedClasses, requestedEducationLevel);
            String safeFileName = com.school.backend.util.MaterialPathUtils.sanitizeFileName(originalName);
            MaterialFile mf = new MaterialFile();
            mf.setMaterial(saved);
            mf.setFileName(safeFileName);
            mf.setEducationLevel(levelFolder);
            mf.setFileUrl("blob://materials/raw/" + levelFolder + "/" + safeFileName);
            mf.setPageCount(totalPages);
            mf.setRenderStatus("PROCESSING");
            mf.setVersion(1);
            mf = materialFileRepository.save(mf);
            if (saved.getFiles() != null) {
                saved.getFiles().add(mf);
            }

            final Long uploadedFileId = mf.getId();
            try {
                blobStore().saveRawPdfFromFile(uploadedFileId, levelFolder, safeFileName, tmpFile);
            } catch (StorageException ex) {
                throw new ResponseStatusException(
                        HttpStatus.BAD_GATEWAY,
                        "Không thể lưu tệp PDF lên Google Cloud Storage. Vui lòng kiểm tra cấu hình quyền bucket.");
            }

            registerRollbackBlobCleanup(uploadedFileId, levelFolder);
            for (SchoolClass sc : authorizedClasses) {
                MaterialClass mc = new MaterialClass();
                mc.setMaterial(saved);
                mc.setSchoolClass(sc);
                MaterialClass savedMc = materialClassRepository.save(mc);
                if (saved.getTargetClasses() != null) {
                    saved.getTargetClasses().add(savedMc);
                }
            }
            schedulePreRenderAfterCommit(uploadedFileId);

            return materialRepository.findById(saved.getId()).orElse(saved);
        } finally {
            Files.deleteIfExists(tmpFile);
        }
    }

    /**
     * Bước 1 (Direct-to-GCS): Tạo bản ghi DRAFT + UPLOADING và cấp V4 Signed PUT URL (TTL 15 phút)
     * để trình duyệt đẩy thẳng PDF lên Google Cloud Storage, không đi qua Cloudflare Tunnel / RAM backend.
     */
    @Transactional(rollbackFor = Exception.class)
    public Map<String, Object> initDirectPdfUpload(
            String teacherUsername,
            String title,
            String description,
            Long subjectId,
            List<Long> classIds,
            String requestedEducationLevel,
            String originalFileName,
            Long fileSizeBytes,
            long maxUploadBytes) {
        return initDirectPdfUpload(
                teacherUsername, title, description, subjectId, classIds,
                requestedEducationLevel, originalFileName, fileSizeBytes, maxUploadBytes, false);
    }

    @Transactional(rollbackFor = Exception.class)
    public Map<String, Object> initDirectPdfUpload(
            String teacherUsername,
            String title,
            String description,
            Long subjectId,
            List<Long> classIds,
            String requestedEducationLevel,
            String originalFileName,
            Long fileSizeBytes,
            long maxUploadBytes,
            boolean isAdmin) {
        if (!blobStore().isCloudEnabled()) {
            throw new ResponseStatusException(
                    HttpStatus.BAD_REQUEST,
                    "Direct Upload chỉ khả dụng khi bật Google Cloud Storage. Vui lòng dùng /teacher/materials/upload.");
        }
        String fileName = originalFileName != null && !originalFileName.isBlank()
                ? originalFileName.trim()
                : "document.pdf";
        if (!fileName.toLowerCase(Locale.ROOT).endsWith(".pdf")) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Chỉ hỗ trợ định dạng tệp PDF (.pdf).");
        }
        if (fileSizeBytes != null && fileSizeBytes <= 0) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Tệp PDF rỗng không hợp lệ.");
        }
        if (fileSizeBytes != null && maxUploadBytes > 0 && fileSizeBytes > maxUploadBytes) {
            long maxMb = Math.max(1L, maxUploadBytes / (1024L * 1024L));
            throw new ResponseStatusException(
                    HttpStatus.PAYLOAD_TOO_LARGE,
                    "Tệp PDF vượt quá dung lượng tối đa cho phép (" + maxMb + "MB).");
        }

        Teacher teacher = teacherRepository.findByUserUsername(teacherUsername)
                .orElseThrow(() -> new ResponseStatusException(
                        HttpStatus.BAD_REQUEST,
                        "Tài khoản chưa có hồ sơ giáo viên để đứng tên tải tài liệu."));
        Subject subject = subjectRepository.findById(subjectId)
                .orElseThrow(() -> new ResponseStatusException(HttpStatus.BAD_REQUEST, "Môn học không tồn tại."));

        List<SchoolClass> authorizedClasses = resolveAndValidateTargetClasses(teacher, classIds, isAdmin);
        if (authorizedClasses.size() > 1) {
            long distinctLevelCount = authorizedClasses.stream()
                    .map(sc -> com.school.backend.enums.EducationLevel.fromGrade(sc.getGrade()).toStorageFolder())
                    .distinct()
                    .count();
            if (distinctLevelCount > 1) {
                throw new ResponseStatusException(
                        HttpStatus.BAD_REQUEST,
                        "Không thể gán cùng một tài liệu cho các lớp thuộc nhiều cấp học khác nhau.");
            }
        }

        Material m = new Material();
        m.setSubject(subject);
        m.setCreatedByTeacher(teacher);
        m.setTitle(title != null && !title.isBlank() ? title.trim() : fileName);
        m.setDescription(description);
        m.setStatus("DRAFT");
        Material saved = materialRepository.save(m);

        String levelFolder = resolveStorageLevelFolder(authorizedClasses, requestedEducationLevel);
        String safeFileName = com.school.backend.util.MaterialPathUtils.sanitizeFileName(fileName);
        MaterialFile mf = new MaterialFile();
        mf.setMaterial(saved);
        mf.setFileName(safeFileName);
        mf.setEducationLevel(levelFolder);
        mf.setFileUrl("blob://materials/raw/" + levelFolder + "/" + safeFileName);
        mf.setRenderStatus("UPLOADING");
        mf.setVersion(1);
        mf = materialFileRepository.save(mf);
        if (saved.getFiles() != null) {
            saved.getFiles().add(mf);
        }

        for (SchoolClass sc : authorizedClasses) {
            MaterialClass mc = new MaterialClass();
            mc.setMaterial(saved);
            mc.setSchoolClass(sc);
            MaterialClass savedMc = materialClassRepository.save(mc);
            if (saved.getTargetClasses() != null) {
                saved.getTargetClasses().add(savedMc);
            }
        }

        long ttlMinutes = 15L;
        String uploadUrl = blobStore()
                .generateRawPdfUploadSignedUrl(mf.getId(), levelFolder, "application/pdf", ttlMinutes)
                .orElseThrow(() -> new ResponseStatusException(
                        HttpStatus.BAD_GATEWAY,
                        "Không thể tạo liên kết tải lên Google Cloud Storage."));

        Map<String, Object> result = new LinkedHashMap<>();
        result.put("materialId", saved.getId());
        result.put("fileId", mf.getId());
        result.put("uploadUrl", uploadUrl);
        result.put("requiredHeaders", Map.of("Content-Type", "application/pdf"));
        result.put("expiresInMinutes", ttlMinutes);
        return result;
    }

    /**
     * Bước 3 (Direct-to-GCS): Xác nhận tệp đã lên GCS, kiểm tra magic bytes %PDF-,
     * xuất bản tài liệu (PUBLISHED) và khởi chạy tách trang bất đồng bộ.
     */
    @Transactional(rollbackFor = Exception.class)
    public Material confirmDirectPdfUpload(Long materialId, Authentication auth) throws IOException {
        Material material = materialRepository.findById(materialId)
                .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "Tài liệu không tồn tại."));

        boolean isAdmin = auth != null && auth.getAuthorities().stream()
                .anyMatch(a -> "ADMIN".equals(a.getAuthority()));
        if (!isAdmin) {
            String ownerUsername = material.getCreatedByTeacher() != null
                    && material.getCreatedByTeacher().getUser() != null
                    ? material.getCreatedByTeacher().getUser().getUsername()
                    : null;
            if (auth == null || ownerUsername == null || !ownerUsername.equals(auth.getName())) {
                throw new AccessDeniedException("Bạn không có quyền xác nhận tài liệu của giáo viên khác.");
            }
        }

        List<MaterialFile> files = materialFileRepository.findByMaterialIdOrderByVersionDesc(materialId);
        if (files.isEmpty()) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Tài liệu chưa có tệp đính kèm.");
        }
        MaterialFile mf = files.get(0);

        byte[] header = blobStore()
                .readRawPdfHeaderBytes(mf.getId(), mf.getEducationLevel(), mf.getFileName(), 5)
                .orElseThrow(() -> new ResponseStatusException(
                        HttpStatus.BAD_REQUEST,
                        "Không tìm thấy tệp PDF trên Google Cloud Storage. Vui lòng thử tải lên lại."));
        if (header.length < 5
                || header[0] != '%'
                || header[1] != 'P'
                || header[2] != 'D'
                || header[3] != 'F'
                || header[4] != '-') {
            try {
                deleteMaterialFileBlobs(mf.getId(), mf.getEducationLevel());
            } catch (Exception ignored) {
            }
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Nội dung tệp tải lên không phải định dạng PDF hợp lệ.");
        }

        material.setStatus("PUBLISHED");
        materialRepository.save(material);
        mf.setRenderStatus("PROCESSING");
        mf.setErrorMessage(null);
        materialFileRepository.save(mf);

        schedulePreRenderAfterCommit(mf.getId());
        return materialRepository.findById(material.getId()).orElse(material);
    }

    @Transactional(rollbackFor = Exception.class)
    public void deleteMaterial(Long materialId, Authentication auth) {
        Material material = materialRepository.findById(materialId)
                .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "Tài liệu không tồn tại."));

        boolean isAdmin = auth != null && auth.getAuthorities().stream()
                .anyMatch(a -> "ADMIN".equals(a.getAuthority()));
        if (!isAdmin) {
            String ownerUsername = material.getCreatedByTeacher() != null
                    && material.getCreatedByTeacher().getUser() != null
                    ? material.getCreatedByTeacher().getUser().getUsername()
                    : null;
            if (auth == null || ownerUsername == null || !ownerUsername.equals(auth.getName())) {
                throw new AccessDeniedException("Bạn không có quyền xóa tài liệu của giáo viên khác.");
            }
        }

        List<MaterialFile> files = materialFileRepository.findByMaterialId(materialId);
        List<MaterialBlobsCleanupEvent.FileCleanupTarget> cleanupTargets = files.stream()
                .filter(f -> f.getId() != null)
                .map(f -> new MaterialBlobsCleanupEvent.FileCleanupTarget(f.getId(), f.getEducationLevel()))
                .toList();
        materialFileRepository.deleteAll(files);

        List<MaterialClass> classLinks = materialClassRepository.findByMaterialId(materialId);
        materialClassRepository.deleteAll(classLinks);
        materialRepository.delete(material);

        if (!cleanupTargets.isEmpty()) {
            if (applicationEventPublisher != null) {
                applicationEventPublisher.publishEvent(new MaterialBlobsCleanupEvent(materialId, cleanupTargets));
            } else {
                for (MaterialBlobsCleanupEvent.FileCleanupTarget target : cleanupTargets) {
                    try {
                        deleteMaterialFileBlobs(target.fileId(), target.educationLevel());
                    } catch (Exception ex) {
                        log.warn("[MaterialDelete] Không thể dọn blob trên kho lưu trữ cho fileId={}: {}", target.fileId(), ex.getMessage());
                    }
                }
            }
        }
    }

    private String resolveStorageLevelFolder(List<SchoolClass> authorizedClasses, String requestedEducationLevel) {
        if (authorizedClasses != null && !authorizedClasses.isEmpty()) {
            return com.school.backend.enums.EducationLevel
                    .fromGrade(authorizedClasses.get(0).getGrade())
                    .toStorageFolder();
        }
        String normalized = com.school.backend.enums.EducationLevel.normalizeStorageFolder(requestedEducationLevel);
        return normalized != null ? normalized : "shared";
    }

    private List<SchoolClass> resolveAndValidateTargetClasses(Teacher teacher, List<Long> classIds, boolean isAdmin) {
        if (classIds == null || classIds.isEmpty()) {
            return List.of();
        }
        List<SchoolClass> result = new ArrayList<>();
        for (Long classId : classIds) {
            if (classId == null) continue;
            SchoolClass sc = schoolClassRepository.findById(classId)
                    .orElseThrow(() -> new ResponseStatusException(HttpStatus.BAD_REQUEST, "Lớp học không tồn tại."));
            if (!isAdmin && !isTeacherAuthorizedForClass(teacher, sc)) {
                throw new AccessDeniedException("Bạn không có quyền gắn tài liệu cho lớp này.");
            }
            result.add(sc);
        }
        return result;
    }

    private boolean isTeacherAuthorizedForClass(Teacher teacher, SchoolClass sc) {
        if (teacher == null || teacher.getId() == null || sc == null) {
            return false;
        }
        Teacher homeroom = sc.getEffectiveHomeroomTeacher();
        if (homeroom != null && teacher.getId().equals(homeroom.getId())) {
            return true;
        }
        if (teachingAssignmentRepository != null) {
            return !teachingAssignmentRepository
                    .findByTeacherIdAndSchoolClassIdAndAcademicYearIsCurrentTrue(teacher.getId(), sc.getId())
                    .isEmpty();
        }
        return false;
    }

    private void registerRollbackBlobCleanup(Long fileId, String educationLevel) {
        if (TransactionSynchronizationManager.isSynchronizationActive()) {
            TransactionSynchronizationManager.registerSynchronization(new TransactionSynchronization() {
                @Override
                public void afterCompletion(int status) {
                    if (status != STATUS_COMMITTED) {
                        try {
                            deleteMaterialFileBlobs(fileId, educationLevel);
                        } catch (Exception ignored) {
                        }
                    }
                }
            });
        }
    }

    public Map<String, Object> getStorageStatus() {
        boolean cloudEnabled = blobStore().isCloudEnabled();
        return Map.of(
                "cloudEnabled", cloudEnabled,
                "storageMode", cloudEnabled ? "GCS" : "LOCAL");
    }

    public List<Map<String, Object>> getAuthorizedClassesForTeacher(Authentication auth) {
        if (auth != null && auth.getAuthorities().stream().anyMatch(a -> "ADMIN".equals(a.getAuthority()))) {
            return schoolClassRepository.findAll().stream()
                    .map(this::toAuthorizedClassDto)
                    .toList();
        }
        return getAuthorizedClassesForTeacher(auth != null ? auth.getName() : null);
    }

    public List<Map<String, Object>> getAuthorizedClassesForTeacher(String teacherUsername) {
        Teacher teacher = teacherRepository.findByUserUsername(teacherUsername)
                .orElseThrow(() -> new ResponseStatusException(
                        HttpStatus.BAD_REQUEST,
                        "Tài khoản chưa có hồ sơ giáo viên để đứng tên tải tài liệu."));
        Map<Long, SchoolClass> uniqueClasses = new LinkedHashMap<>();
        for (SchoolClass sc : schoolClassRepository.findByClassTeacherId(teacher.getId())) {
            uniqueClasses.put(sc.getId(), sc);
        }
        for (SchoolClass sc : schoolClassRepository.findAll()) {
            Teacher effective = sc.getEffectiveHomeroomTeacher();
            if (effective != null && teacher.getId().equals(effective.getId())) {
                uniqueClasses.put(sc.getId(), sc);
            }
        }
        if (teachingAssignmentRepository != null) {
            for (TeachingAssignment ta : teachingAssignmentRepository
                    .findByTeacherIdAndAcademicYearIsCurrentTrue(teacher.getId())) {
                if (ta.getSchoolClass() != null) {
                    uniqueClasses.put(ta.getSchoolClass().getId(), ta.getSchoolClass());
                }
            }
        }
        return uniqueClasses.values().stream()
                .map(this::toAuthorizedClassDto)
                .toList();
    }

    private Map<String, Object> toAuthorizedClassDto(SchoolClass sc) {
        Map<String, Object> dto = new LinkedHashMap<>();
        dto.put("id", sc.getId());
        dto.put("name", "Lớp " + sc.getName());
        dto.put("grade", sc.getGrade());
        dto.put("educationLevel", com.school.backend.enums.EducationLevel
                .fromGrade(sc.getGrade())
                .toStorageFolder());
        return dto;
    }

    private void saveTargetClasses(Material saved, List<Long> classIds) {
        if (classIds == null) return;
        for (Long classId : classIds) {
            if (classId == null) continue;
            schoolClassRepository.findById(classId).ifPresent(sc -> {
                MaterialClass mc = new MaterialClass();
                mc.setMaterial(saved);
                mc.setSchoolClass(sc);
                materialClassRepository.save(mc);
            });
        }
    }

    private void schedulePreRenderAfterCommit(Long fileId) {
        if (TransactionSynchronizationManager.isSynchronizationActive()) {
            TransactionSynchronizationManager.registerSynchronization(new TransactionSynchronization() {
                @Override
                public void afterCommit() {
                    pdfPreRenderJob.preRenderAllPages(fileId);
                }
            });
        } else {
            pdfPreRenderJob.preRenderAllPages(fileId);
        }
    }

    public List<Material> getMyMaterials(String teacherUsername) {
        Teacher teacher = teacherRepository.findByUserUsername(teacherUsername)
                .orElseThrow(() -> new ResponseStatusException(
                        HttpStatus.BAD_REQUEST,
                        "Tài khoản chưa có hồ sơ giáo viên để đứng tên tải tài liệu."));
        return materialRepository.findByCreatedByTeacherIdOrderByCreatedAtDesc(teacher.getId());
    }

    public List<Material> getMyMaterials(Authentication auth) {
        if (auth != null && auth.getAuthorities().stream().anyMatch(a -> "ADMIN".equals(a.getAuthority()))) {
            return materialRepository.findAll(
                    Sort.by(Sort.Order.desc("createdAt"), Sort.Order.desc("id")));
        }
        return getMyMaterials(auth != null ? auth.getName() : null);
    }

    public List<Map<String, Object>> getMaterialsForStudent(String studentUsername) {
        User user = userRepository.findByUsername(studentUsername)
                .orElseThrow(() -> new AccessDeniedException("Người dùng không tồn tại."));
        Student student = studentRepository.findByUserId(user.getId())
                .orElseThrow(() -> new AccessDeniedException("Hồ sơ học sinh không tồn tại."));

        SchoolClass studentClass = enrollmentRepository.findByStudentIdAndAcademicYearIsCurrentTrue(student.getId())
                .map(Enrollment::getSchoolClass)
                .orElse(student.getSchoolClass());

        if (studentClass == null) {
            return Collections.emptyList();
        }

        List<MaterialClass> mcList = materialClassRepository.findBySchoolClassId(studentClass.getId());
        List<Map<String, Object>> result = new ArrayList<>();
        for (MaterialClass mc : mcList) {
            Material m = mc.getMaterial();
            if ("PUBLISHED".equals(m.getStatus())) {
                Map<String, Object> map = new LinkedHashMap<>();
                map.put("id", m.getId());
                map.put("title", m.getTitle());
                map.put("description", m.getDescription());
                map.put("subjectName", m.getSubject().getName());
                map.put("teacherName", m.getCreatedByTeacher().getName());
                map.put("createdAt", m.getCreatedAt());

                List<MaterialFile> files = materialFileRepository.findByMaterialIdOrderByVersionDesc(m.getId());
                List<Map<String, Object>> fileList = new ArrayList<>();
                for (MaterialFile f : files) {
                    Map<String, Object> fMap = new LinkedHashMap<>();
                    fMap.put("id", f.getId());
                    fMap.put("fileName", f.getFileName());
                    fMap.put("fileUrl", f.getFileUrl());
                    fMap.put("pageCount", f.getPageCount());
                    fMap.put("version", f.getVersion());
                    fileList.add(fMap);
                }
                map.put("files", fileList);
                if (!fileList.isEmpty()) {
                    map.put("fileId", fileList.get(0).get("id"));
                    map.put("pageCount", fileList.get(0).get("pageCount"));
                }
                result.add(map);
            }
        }
        return result;
    }

    @Autowired(required = false)
    private MaterialBlobStore materialBlobStore;

    private MaterialBlobStore blobStore() {
        return materialBlobStore != null ? materialBlobStore : new LocalMaterialBlobStore();
    }

    /**
     * Xóa toàn bộ blob (PDF gốc + trang pre-render) của một MaterialFile khi xóa hoặc cập nhật phiên bản.
     */
    public void deleteMaterialFileBlobs(Long fileId) {
        blobStore().deleteFileBlobs(fileId);
    }

    public void deleteMaterialFileBlobs(Long fileId, String educationLevel) {
        blobStore().deleteFileBlobs(fileId, educationLevel);
    }

    public org.springframework.http.ResponseEntity<?> downloadFile(Long fileId, org.springframework.security.core.Authentication auth) {
        MaterialFile mf = accessPolicy.verifyCanDownloadMaterialFile(auth, fileId);
        String fileUrl = mf.getFileUrl();
        if (fileUrl != null && (fileUrl.startsWith("http://") || fileUrl.startsWith("https://"))) {
            return org.springframework.http.ResponseEntity.status(org.springframework.http.HttpStatus.FOUND)
                    .location(java.net.URI.create(fileUrl))
                    .build();
        }

        // Nếu đang bật GCS và file PDF gốc có trên GCS, chuyển hướng sang V4 Signed URL
        java.util.Optional<String> signedPdfUrl = blobStore().generateRawPdfSignedUrl(
                mf.getId(), mf.getEducationLevel(), mf.getFileName());
        if (signedPdfUrl.isPresent()) {
            return org.springframework.http.ResponseEntity.status(org.springframework.http.HttpStatus.FOUND)
                    .location(java.net.URI.create(signedPdfUrl.get()))
                    .build();
        }

        Path tmpFile = null;
        try {
            tmpFile = Files.createTempFile("astra-download-", ".pdf");
            boolean found = blobStore().downloadRawPdfToFile(
                    mf.getId(), mf.getEducationLevel(), mf.getFileName(), tmpFile);
            if (!found || !Files.exists(tmpFile)) {
                Files.deleteIfExists(tmpFile);
                return org.springframework.http.ResponseEntity.notFound().build();
            }

            long contentLength = Files.size(tmpFile);
            final Path fileToDelete = tmpFile;
            InputStream fileStream = Files.newInputStream(tmpFile);
            InputStream deletingStream = new FilterInputStream(fileStream) {
                @Override
                public void close() throws IOException {
                    try {
                        super.close();
                    } finally {
                        Files.deleteIfExists(fileToDelete);
                    }
                }
            };
            String safeDownloadName = com.school.backend.util.MaterialPathUtils.sanitizeFileName(mf.getFileName());
            org.springframework.core.io.Resource resource =
                    new org.springframework.core.io.InputStreamResource(deletingStream);
            return org.springframework.http.ResponseEntity.ok()
                    .contentType(org.springframework.http.MediaType.APPLICATION_PDF)
                    .contentLength(contentLength)
                    .header(org.springframework.http.HttpHeaders.CONTENT_DISPOSITION, "attachment; filename=\"" + safeDownloadName + "\"")
                    .body(resource);
        } catch (java.io.IOException e) {
            if (tmpFile != null) {
                try {
                    Files.deleteIfExists(tmpFile);
                } catch (IOException ignored) {
                }
            }
            throw new RuntimeException("Không thể đọc tệp tin: " + e.getMessage());
        }
    }
}
