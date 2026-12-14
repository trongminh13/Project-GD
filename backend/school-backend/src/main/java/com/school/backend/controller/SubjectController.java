package com.school.backend.controller;

import com.school.backend.entity.Subject;
import com.school.backend.repository.SubjectRepository;
import com.school.backend.repository.TeachingAssignmentRepository;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.http.CacheControl;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.util.StringUtils;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.server.ResponseStatusException;

import java.util.List;
import java.util.Map;
import java.util.concurrent.TimeUnit;

@CrossOrigin(origins = "*", maxAge = 3600)
@RestController
@RequestMapping("/api/subjects")
public class SubjectController {

    @Autowired
    private SubjectRepository subjectRepository;

    @Autowired
    private TeachingAssignmentRepository teachingAssignmentRepository;

    @GetMapping
    @PreAuthorize("hasAuthority('ADMIN') or hasAuthority('TEACHER')")
    public ResponseEntity<List<Subject>> getAllSubjects() {
        List<Subject> subjects = subjectRepository.findAll();
        return ResponseEntity.ok()
                .cacheControl(CacheControl.maxAge(1, TimeUnit.HOURS).cachePublic())
                .body(subjects);
    }

    @GetMapping("/{id}")
    @PreAuthorize("hasAuthority('ADMIN') or hasAuthority('TEACHER')")
    public ResponseEntity<Subject> getSubjectById(@PathVariable Long id) {
        return subjectRepository.findById(id)
                .map(s -> ResponseEntity.ok()
                        .cacheControl(CacheControl.maxAge(1, TimeUnit.HOURS).cachePublic())
                        .body(s))
                .orElse(ResponseEntity.notFound().build());
    }

    @PostMapping
    @PreAuthorize("hasAuthority('ADMIN')")
    public ResponseEntity<Subject> createSubject(@RequestBody Map<String, String> payload) {
        String name = payload != null && payload.get("name") != null ? payload.get("name").trim() : "";
        String code = payload != null && payload.get("code") != null ? payload.get("code").trim() : null;
        if (!StringUtils.hasText(name)) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Tên môn học không được để trống.");
        }
        if (subjectRepository.findByName(name).isPresent()) {
            throw new ResponseStatusException(HttpStatus.CONFLICT, "Tên môn học đã tồn tại.");
        }
        if (StringUtils.hasText(code) && subjectRepository.findByCode(code).isPresent()) {
            throw new ResponseStatusException(HttpStatus.CONFLICT, "Mã môn học đã tồn tại.");
        }
        Subject subject = new Subject();
        subject.setName(name);
        subject.setCode(StringUtils.hasText(code) ? code : null);
        return ResponseEntity.status(HttpStatus.CREATED).body(subjectRepository.save(subject));
    }

    @PutMapping("/{id}")
    @PreAuthorize("hasAuthority('ADMIN')")
    public ResponseEntity<Subject> updateSubject(@PathVariable Long id, @RequestBody Map<String, String> payload) {
        Subject existing = subjectRepository.findById(id)
                .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "Không tìm thấy môn học."));
        String name = payload != null && payload.get("name") != null ? payload.get("name").trim() : "";
        String code = payload != null && payload.get("code") != null ? payload.get("code").trim() : null;
        if (!StringUtils.hasText(name)) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Tên môn học không được để trống.");
        }
        subjectRepository.findByName(name)
                .filter(other -> !other.getId().equals(id))
                .ifPresent(other -> {
                    throw new ResponseStatusException(HttpStatus.CONFLICT, "Tên môn học đã tồn tại.");
                });
        if (StringUtils.hasText(code)) {
            subjectRepository.findByCode(code)
                    .filter(other -> !other.getId().equals(id))
                    .ifPresent(other -> {
                        throw new ResponseStatusException(HttpStatus.CONFLICT, "Mã môn học đã tồn tại.");
                    });
        }
        existing.setName(name);
        existing.setCode(StringUtils.hasText(code) ? code : null);
        return ResponseEntity.ok(subjectRepository.save(existing));
    }

    @DeleteMapping("/{id}")
    @PreAuthorize("hasAuthority('ADMIN')")
    public ResponseEntity<Map<String, String>> deleteSubject(@PathVariable Long id) {
        Subject existing = subjectRepository.findById(id)
                .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "Không tìm thấy môn học."));
        if (teachingAssignmentRepository.existsBySubjectId(id)) {
            throw new ResponseStatusException(
                    HttpStatus.CONFLICT,
                    "Không thể xóa môn học đang có phân công giảng dạy."
            );
        }
        subjectRepository.delete(existing);
        return ResponseEntity.ok(Map.of("message", "Đã xóa môn học."));
    }
}
