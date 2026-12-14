package com.school.backend.service;

import com.school.backend.entity.*;
import com.school.backend.payload.request.MaterialCreateRequest;
import com.school.backend.repository.*;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.security.access.AccessDeniedException;
import org.springframework.security.core.Authentication;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.transaction.support.TransactionSynchronization;
import org.springframework.transaction.support.TransactionSynchronizationManager;
import org.springframework.web.multipart.MultipartFile;
import org.springframework.web.server.ResponseStatusException;
import org.springframework.http.HttpStatus;

import java.io.IOException;
import java.util.*;

@Service
public class MaterialService {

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

    @Transactional
    public Material createMaterial(MaterialCreateRequest req, String teacherUsername) {
        Teacher teacher = teacherRepository.findByUserUsername(teacherUsername)
                .orElseThrow(() -> new AccessDeniedException("Hồ sơ giáo viên không tồn tại."));

        Subject subject = subjectRepository.findById(req.getSubjectId())
                .orElseThrow(() -> new IllegalArgumentException("Môn học không tồn tại."));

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

        saveTargetClasses(saved, req.getTargetClassIds());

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
        if (file == null || file.isEmpty()) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Vui lòng chọn tệp PDF để tải lên.");
        }
        String originalName = file.getOriginalFilename() != null ? file.getOriginalFilename() : "document.pdf";
        if (!originalName.toLowerCase(Locale.ROOT).endsWith(".pdf")) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Chỉ hỗ trợ định dạng tệp PDF (.pdf).");
        }
        byte[] pdfBytes = file.getBytes();
        if (pdfBytes.length < 5
                || pdfBytes[0] != '%'
                || pdfBytes[1] != 'P'
                || pdfBytes[2] != 'D'
                || pdfBytes[3] != 'F'
                || pdfBytes[4] != '-') {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Nội dung tệp không phải định dạng PDF hợp lệ.");
        }

        Teacher teacher = teacherRepository.findByUserUsername(teacherUsername)
                .orElseThrow(() -> new AccessDeniedException("Hồ sơ giáo viên không tồn tại."));
        Subject subject = subjectRepository.findById(subjectId)
                .orElseThrow(() -> new ResponseStatusException(HttpStatus.BAD_REQUEST, "Môn học không tồn tại."));

        Material m = new Material();
        m.setSubject(subject);
        m.setCreatedByTeacher(teacher);
        m.setTitle(title != null ? title.trim() : originalName);
        m.setDescription(description);
        m.setStatus("PUBLISHED");
        Material saved = materialRepository.save(m);

        String safeFileName = com.school.backend.util.MaterialPathUtils.sanitizeFileName(originalName);
        MaterialFile mf = new MaterialFile();
        mf.setMaterial(saved);
        mf.setFileName(safeFileName);
        mf.setFileUrl("blob://materials/raw/" + safeFileName);
        mf.setVersion(1);
        mf = materialFileRepository.save(mf);

        blobStore().saveRawPdf(mf.getId(), safeFileName, pdfBytes);
        saveTargetClasses(saved, classIds);
        schedulePreRenderAfterCommit(mf.getId());

        return materialRepository.findById(saved.getId()).orElse(saved);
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
        for (MaterialFile mf : files) {
            deleteMaterialFileBlobs(mf.getId());
        }
        materialFileRepository.deleteAll(files);

        List<MaterialClass> classLinks = materialClassRepository.findByMaterialId(materialId);
        materialClassRepository.deleteAll(classLinks);
        materialRepository.delete(material);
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
                .orElseThrow(() -> new AccessDeniedException("Hồ sơ giáo viên không tồn tại."));
        return materialRepository.findByCreatedByTeacherIdOrderByCreatedAtDesc(teacher.getId());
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

    public org.springframework.http.ResponseEntity<?> downloadFile(Long fileId, org.springframework.security.core.Authentication auth) {
        MaterialFile mf = accessPolicy.verifyCanDownloadMaterialFile(auth, fileId);
        String fileUrl = mf.getFileUrl();
        if (fileUrl != null && (fileUrl.startsWith("http://") || fileUrl.startsWith("https://"))) {
            return org.springframework.http.ResponseEntity.status(org.springframework.http.HttpStatus.FOUND)
                    .location(java.net.URI.create(fileUrl))
                    .build();
        }

        // Nếu đang bật GCS và file PDF gốc có trên GCS, chuyển hướng sang V4 Signed URL
        java.util.Optional<String> signedPdfUrl = blobStore().generateRawPdfSignedUrl(mf.getId(), mf.getFileName());
        if (signedPdfUrl.isPresent()) {
            return org.springframework.http.ResponseEntity.status(org.springframework.http.HttpStatus.FOUND)
                    .location(java.net.URI.create(signedPdfUrl.get()))
                    .build();
        }

        try {
            java.nio.file.Path baseDir = com.school.backend.util.MaterialPathUtils.getMaterialsBaseDir();
            java.nio.file.Files.createDirectories(baseDir);
            java.nio.file.Path resolvedPath = com.school.backend.util.MaterialPathUtils.resolveSafeMaterialPath(mf.getFileName());

            if (!java.nio.file.Files.exists(resolvedPath) || !java.nio.file.Files.isReadable(resolvedPath)) {
                return org.springframework.http.ResponseEntity.notFound().build();
            }

            String safeDownloadName = resolvedPath.getFileName().toString();
            org.springframework.core.io.Resource resource = new org.springframework.core.io.UrlResource(resolvedPath.toUri());
            return org.springframework.http.ResponseEntity.ok()
                    .contentType(org.springframework.http.MediaType.APPLICATION_OCTET_STREAM)
                    .header(org.springframework.http.HttpHeaders.CONTENT_DISPOSITION, "attachment; filename=\"" + safeDownloadName + "\"")
                    .body(resource);
        } catch (java.io.IOException e) {
            throw new RuntimeException("Không thể đọc tệp tin: " + e.getMessage());
        }
    }
}
