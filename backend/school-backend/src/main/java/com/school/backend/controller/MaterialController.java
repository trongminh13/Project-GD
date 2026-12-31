package com.school.backend.controller;

import com.school.backend.entity.Material;
import com.school.backend.payload.request.MaterialCreateRequest;
import com.school.backend.service.MaterialService;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.http.HttpStatus;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.Authentication;
import org.springframework.security.core.context.SecurityContextHolder;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.multipart.MaxUploadSizeExceededException;
import org.springframework.web.multipart.MultipartFile;

import java.io.IOException;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;

@CrossOrigin(origins = "*", maxAge = 3600)
@RestController
@RequestMapping("/api")
public class MaterialController {

    @Autowired
    private MaterialService materialService;

    @Value("${spring.servlet.multipart.max-file-size:150MB}")
    private String maxFileSizeConfig = "150MB";

    @GetMapping("/teacher/materials/storage-status")
    @PreAuthorize("hasAuthority('TEACHER') or hasAuthority('ADMIN')")
    public ResponseEntity<Map<String, Object>> getStorageStatus() {
        Map<String, Object> status = new LinkedHashMap<>(materialService.getStorageStatus());
        status.put("maxUploadMb", parseMaxUploadMb(maxFileSizeConfig));
        return ResponseEntity.ok(status);
    }

    @GetMapping("/teacher/materials/classes")
    @PreAuthorize("hasAuthority('TEACHER') or hasAuthority('ADMIN')")
    public ResponseEntity<List<Map<String, Object>>> getAuthorizedClasses() {
        Authentication auth = SecurityContextHolder.getContext().getAuthentication();
        return ResponseEntity.ok(materialService.getAuthorizedClassesForTeacher(auth));
    }

    @ExceptionHandler(MaxUploadSizeExceededException.class)
    public ResponseEntity<Map<String, Object>> handleMaxUploadSize(MaxUploadSizeExceededException ex) {
        int maxMb = parseMaxUploadMb(maxFileSizeConfig);
        return ResponseEntity.status(HttpStatus.PAYLOAD_TOO_LARGE).body(Map.of(
                "message", "Tệp PDF vượt quá dung lượng tối đa cho phép (" + maxMb + "MB)."));
    }

    private static int parseMaxUploadMb(String raw) {
        if (raw == null || raw.isBlank()) return 150;
        String digits = raw.replaceAll("[^0-9]", "");
        if (digits.isEmpty()) return 150;
        try {
            return Math.max(1, Integer.parseInt(digits));
        } catch (NumberFormatException e) {
            return 150;
        }
    }

    private static boolean hasAdminAuthority(Authentication auth) {
        return auth != null && auth.getAuthorities().stream()
                .anyMatch(a -> "ADMIN".equals(a.getAuthority()));
    }

    @PostMapping("/teacher/materials")
    @PreAuthorize("hasAuthority('TEACHER') or hasAuthority('ADMIN')")
    public ResponseEntity<Material> createMaterial(@RequestBody MaterialCreateRequest req) {
        Authentication auth = SecurityContextHolder.getContext().getAuthentication();
        return ResponseEntity.ok(materialService.createMaterial(req, auth.getName(), hasAdminAuthority(auth)));
    }

    @PostMapping(value = "/teacher/materials/upload", consumes = MediaType.MULTIPART_FORM_DATA_VALUE)
    @PreAuthorize("hasAuthority('TEACHER') or hasAuthority('ADMIN')")
    public ResponseEntity<Material> uploadMaterialPdf(
            @RequestParam("title") String title,
            @RequestParam(value = "description", required = false) String description,
            @RequestParam("subjectId") Long subjectId,
            @RequestParam(value = "classIds", required = false) List<Long> classIds,
            @RequestParam(value = "educationLevel", required = false) String educationLevel,
            @RequestParam("file") MultipartFile file) throws IOException {
        Authentication auth = SecurityContextHolder.getContext().getAuthentication();
        return ResponseEntity.status(HttpStatus.CREATED).body(materialService.uploadMaterialPdf(
                auth.getName(), title, description, subjectId, classIds, educationLevel, file,
                hasAdminAuthority(auth)));
    }

    @PostMapping("/teacher/materials/upload/init")
    @PreAuthorize("hasAuthority('TEACHER') or hasAuthority('ADMIN')")
    public ResponseEntity<Map<String, Object>> initDirectUpload(@RequestBody DirectUploadInitRequest req) {
        Authentication auth = SecurityContextHolder.getContext().getAuthentication();
        long maxBytes = parseMaxUploadMb(maxFileSizeConfig) * 1024L * 1024L;
        Map<String, Object> response = materialService.initDirectPdfUpload(
                auth.getName(),
                req != null ? req.title() : null,
                req != null ? req.description() : null,
                req != null ? req.subjectId() : null,
                req != null ? req.classIds() : null,
                req != null ? req.educationLevel() : null,
                req != null ? req.fileName() : null,
                req != null ? req.fileSize() : null,
                maxBytes,
                hasAdminAuthority(auth));
        return ResponseEntity.status(HttpStatus.CREATED).body(response);
    }

    @PostMapping("/teacher/materials/{id}/upload/confirm")
    @PreAuthorize("hasAuthority('TEACHER') or hasAuthority('ADMIN')")
    public ResponseEntity<Material> confirmDirectUpload(@PathVariable Long id) throws IOException {
        Authentication auth = SecurityContextHolder.getContext().getAuthentication();
        return ResponseEntity.ok(materialService.confirmDirectPdfUpload(id, auth));
    }

    public record DirectUploadInitRequest(
            String title,
            String description,
            Long subjectId,
            List<Long> classIds,
            String educationLevel,
            String fileName,
            Long fileSize) {}

    @DeleteMapping("/teacher/materials/{id}")
    @PreAuthorize("hasAuthority('TEACHER') or hasAuthority('ADMIN')")
    public ResponseEntity<?> deleteMaterial(@PathVariable Long id) {
        Authentication auth = SecurityContextHolder.getContext().getAuthentication();
        materialService.deleteMaterial(id, auth);
        return ResponseEntity.ok(Map.of("message", "Đã xóa tài liệu. Tệp lưu trữ đang được dọn nền."));
    }

    @GetMapping("/teacher/materials")
    @PreAuthorize("hasAuthority('TEACHER') or hasAuthority('ADMIN')")
    public ResponseEntity<List<Material>> getMyMaterials() {
        Authentication auth = SecurityContextHolder.getContext().getAuthentication();
        return ResponseEntity.ok(materialService.getMyMaterials(auth));
    }

    @GetMapping("/student-portal/materials")
    @PreAuthorize("hasAuthority('STUDENT')")
    public ResponseEntity<List<Map<String, Object>>> getMaterialsForStudent() {
        Authentication auth = SecurityContextHolder.getContext().getAuthentication();
        return ResponseEntity.ok(materialService.getMaterialsForStudent(auth.getName()));
    }

    @GetMapping("/materials/files/{fileId}/download")
    @PreAuthorize("hasAuthority('ADMIN') or hasAuthority('TEACHER') or hasAuthority('STUDENT') or hasAuthority('PARENT')")
    public ResponseEntity<?> downloadMaterialFile(@PathVariable Long fileId) {
        Authentication auth = SecurityContextHolder.getContext().getAuthentication();
        return materialService.downloadFile(fileId, auth);
    }
}
