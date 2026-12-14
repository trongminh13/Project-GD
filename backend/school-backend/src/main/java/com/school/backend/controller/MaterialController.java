package com.school.backend.controller;

import com.school.backend.entity.Material;
import com.school.backend.payload.request.MaterialCreateRequest;
import com.school.backend.service.MaterialService;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.Authentication;
import org.springframework.security.core.context.SecurityContextHolder;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.multipart.MultipartFile;

import java.io.IOException;
import java.util.List;
import java.util.Map;

@CrossOrigin(origins = "*", maxAge = 3600)
@RestController
@RequestMapping("/api")
public class MaterialController {

    @Autowired
    private MaterialService materialService;

    @PostMapping("/teacher/materials")
    @PreAuthorize("hasAuthority('TEACHER') or hasAuthority('ADMIN')")
    public ResponseEntity<Material> createMaterial(@RequestBody MaterialCreateRequest req) {
        Authentication auth = SecurityContextHolder.getContext().getAuthentication();
        return ResponseEntity.ok(materialService.createMaterial(req, auth.getName()));
    }

    @PostMapping(value = "/teacher/materials/upload", consumes = MediaType.MULTIPART_FORM_DATA_VALUE)
    @PreAuthorize("hasAuthority('TEACHER') or hasAuthority('ADMIN')")
    public ResponseEntity<Material> uploadMaterialPdf(
            @RequestParam("title") String title,
            @RequestParam(value = "description", required = false) String description,
            @RequestParam("subjectId") Long subjectId,
            @RequestParam(value = "classIds", required = false) List<Long> classIds,
            @RequestParam("file") MultipartFile file) throws IOException {
        Authentication auth = SecurityContextHolder.getContext().getAuthentication();
        return ResponseEntity.ok(materialService.uploadMaterialPdf(
                auth.getName(), title, description, subjectId, classIds, file));
    }

    @DeleteMapping("/teacher/materials/{id}")
    @PreAuthorize("hasAuthority('TEACHER') or hasAuthority('ADMIN')")
    public ResponseEntity<?> deleteMaterial(@PathVariable Long id) {
        Authentication auth = SecurityContextHolder.getContext().getAuthentication();
        materialService.deleteMaterial(id, auth);
        return ResponseEntity.ok(Map.of("message", "Đã xóa tài liệu và dọn sạch tệp lưu trữ."));
    }

    @GetMapping("/teacher/materials")
    @PreAuthorize("hasAuthority('TEACHER') or hasAuthority('ADMIN')")
    public ResponseEntity<List<Material>> getMyMaterials() {
        Authentication auth = SecurityContextHolder.getContext().getAuthentication();
        return ResponseEntity.ok(materialService.getMyMaterials(auth.getName()));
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
