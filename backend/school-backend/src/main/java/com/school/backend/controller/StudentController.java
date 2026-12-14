package com.school.backend.controller;

import com.school.backend.entity.GuardianStudent;
import com.school.backend.entity.Parent;
import com.school.backend.entity.Student;
import com.school.backend.payload.request.StudentCreateRequest;
import com.school.backend.repository.GuardianStudentRepository;
import com.school.backend.repository.ParentRepository;
import com.school.backend.repository.StudentRepository;
import com.school.backend.security.SchoolAccessPolicy;
import com.school.backend.service.AuditLogService;
import com.school.backend.service.StudentService;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.PageRequest;
import org.springframework.data.domain.Pageable;
import org.springframework.data.domain.Sort;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.util.StringUtils;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.server.ResponseStatusException;

import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;

import org.springframework.security.core.Authentication;
import org.springframework.security.core.context.SecurityContextHolder;

@CrossOrigin(origins = "*", maxAge = 3600)
@RestController
@RequestMapping("/api/students")
public class StudentController {

    @Autowired
    private StudentService studentService;

    @Autowired
    private SchoolAccessPolicy accessPolicy;

    @Autowired
    private GuardianStudentRepository guardianStudentRepository;

    @Autowired
    private ParentRepository parentRepository;

    @Autowired
    private StudentRepository studentRepository;

    @Autowired(required = false)
    private AuditLogService auditLogService;

    @GetMapping
    @PreAuthorize("hasAuthority('ADMIN') or hasAuthority('TEACHER')")
    public Page<Student> getAllStudents(
            @RequestParam(defaultValue = "0") int page,
            @RequestParam(defaultValue = "20") int size,
            @RequestParam(defaultValue = "id") String sortBy,
            @RequestParam(defaultValue = "asc") String sortDir) {

        Sort sort = sortDir.equalsIgnoreCase("desc")
                ? Sort.by(sortBy).descending()
                : Sort.by(sortBy).ascending();
        Pageable pageable = PageRequest.of(page, size, sort);
        return studentService.getAllStudents(pageable);
    }

    @GetMapping("/my-wards")
    @PreAuthorize("hasAuthority('PARENT')")
    public ResponseEntity<List<Student>> getMyWards() {
        Authentication auth = SecurityContextHolder.getContext().getAuthentication();
        List<Student> wards = studentService.getMyWards(auth.getName());
        return ResponseEntity.ok(wards);
    }

    // IDOR Protection: PARENT chỉ dùng /my-wards; TEACHER chỉ xem được học sinh thuộc lớp mình chủ nhiệm/giảng dạy.
    @GetMapping("/{id}")
    @PreAuthorize("hasAuthority('ADMIN') or hasAuthority('TEACHER')")
    public ResponseEntity<Student> getStudentById(@PathVariable Long id, Authentication auth) {
        Student student = accessPolicy.verifyCanAccessStudent(auth, id);
        return ResponseEntity.ok(student);
    }

    @PostMapping
    @PreAuthorize("hasAuthority('ADMIN')")
    public ResponseEntity<Student> createStudent(@RequestBody StudentCreateRequest request) {
        Student created = studentService.createStudentFromRequest(request);
        return ResponseEntity.ok(created);
    }

    @DeleteMapping("/cleanup-duplicates")
    @PreAuthorize("hasAuthority('ADMIN')")
    public ResponseEntity<Map<String, Object>> cleanupDuplicates() {
        int deleted = studentService.cleanupDuplicates();
        Map<String, Object> result = new java.util.HashMap<>();
        result.put("deletedCount", deleted);
        result.put("message", "Removed " + deleted + " duplicate student records.");
        return ResponseEntity.ok(result);
    }

    @DeleteMapping("/{id}")
    @PreAuthorize("hasAuthority('ADMIN')")
    public ResponseEntity<Void> deleteStudent(@PathVariable Long id) {
        studentService.deleteStudent(id);
        return ResponseEntity.ok().build();
    }

    @GetMapping("/{studentId}/guardians")
    @PreAuthorize("hasAuthority('ADMIN') or hasAuthority('TEACHER')")
    public ResponseEntity<List<Map<String, Object>>> getStudentGuardians(
            @PathVariable Long studentId,
            Authentication auth) {
        accessPolicy.verifyCanAccessStudent(auth, studentId);
        List<Map<String, Object>> result = guardianStudentRepository.findByStudentId(studentId)
                .stream()
                .map(this::toGuardianDto)
                .toList();
        return ResponseEntity.ok(result);
    }

    @PostMapping("/{studentId}/guardians")
    @PreAuthorize("hasAuthority('ADMIN')")
    public ResponseEntity<Map<String, Object>> linkGuardian(
            @PathVariable Long studentId,
            @RequestBody Map<String, Object> payload) {
        Student student = studentRepository.findById(studentId)
                .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "Không tìm thấy học sinh."));

        Long guardianId = null;
        if (payload != null && payload.get("guardianId") instanceof Number num) {
            guardianId = num.longValue();
        }
        String guardianPhone = payload != null && payload.get("guardianPhone") != null
                ? payload.get("guardianPhone").toString().trim()
                : null;

        Parent guardian;
        if (guardianId != null) {
            guardian = parentRepository.findById(guardianId)
                    .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "Không tìm thấy phụ huynh."));
        } else if (StringUtils.hasText(guardianPhone)) {
            guardian = parentRepository.findByPhone(guardianPhone)
                    .orElseThrow(() -> new ResponseStatusException(
                            HttpStatus.NOT_FOUND,
                            "Không tìm thấy tài khoản phụ huynh với SĐT này."
                    ));
        } else {
            throw new ResponseStatusException(
                    HttpStatus.BAD_REQUEST,
                    "Cần cung cấp guardianId hoặc guardianPhone."
            );
        }

        if (guardianStudentRepository.findByGuardianIdAndStudentId(guardian.getId(), studentId).isPresent()) {
            throw new ResponseStatusException(HttpStatus.CONFLICT, "Phụ huynh này đã được liên kết với học sinh.");
        }

        String relationship = payload != null && payload.get("relationship") != null
                && StringUtils.hasText(payload.get("relationship").toString())
                ? payload.get("relationship").toString().trim()
                : "GUARDIAN";
        boolean isPrimary = payload != null && Boolean.TRUE.equals(payload.get("isPrimary"));

        GuardianStudent link = new GuardianStudent();
        link.setGuardian(guardian);
        link.setStudent(student);
        link.setRelationship(relationship);
        link.setIsPrimary(isPrimary);

        GuardianStudent saved = guardianStudentRepository.save(link);
        if (auditLogService != null) {
            auditLogService.record("LINK_GUARDIAN", "Student", String.valueOf(studentId),
                    "Gắn phụ huynh #" + guardian.getId() + " (" + relationship + ") vào học sinh #" + studentId);
        }
        return ResponseEntity.status(HttpStatus.CREATED).body(toGuardianDto(saved));
    }

    @DeleteMapping("/{studentId}/guardians/{guardianId}")
    @PreAuthorize("hasAuthority('ADMIN')")
    public ResponseEntity<Map<String, String>> unlinkGuardian(
            @PathVariable Long studentId,
            @PathVariable Long guardianId) {
        GuardianStudent link = guardianStudentRepository.findByGuardianIdAndStudentId(guardianId, studentId)
                .orElseThrow(() -> new ResponseStatusException(
                        HttpStatus.NOT_FOUND,
                        "Không tìm thấy liên kết phụ huynh – học sinh."
                ));
        guardianStudentRepository.delete(link);
        if (auditLogService != null) {
            auditLogService.record("UNLINK_GUARDIAN", "Student", String.valueOf(studentId),
                    "Gỡ phụ huynh #" + guardianId + " khỏi học sinh #" + studentId);
        }
        return ResponseEntity.ok(Map.of("message", "Đã gỡ liên kết phụ huynh."));
    }

    private Map<String, Object> toGuardianDto(GuardianStudent gs) {
        Map<String, Object> dto = new LinkedHashMap<>();
        dto.put("id", gs.getId());
        dto.put("guardianId", gs.getGuardian().getId());
        dto.put("fullName", gs.getGuardian().getName());
        dto.put("phone", gs.getGuardian().getPhone());
        dto.put("relationship", gs.getRelationship());
        dto.put("isPrimary", Boolean.TRUE.equals(gs.getIsPrimary()));
        return dto;
    }
}
