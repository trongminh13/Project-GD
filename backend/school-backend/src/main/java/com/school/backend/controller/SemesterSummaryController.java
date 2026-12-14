package com.school.backend.controller;

import com.school.backend.entity.*;
import com.school.backend.repository.*;
import com.school.backend.security.services.UserDetailsImpl;
import com.school.backend.service.AuditLogService;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.Authentication;
import org.springframework.web.bind.annotation.*;

import java.math.BigDecimal;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Set;

@RestController
@RequestMapping("/api")
public class SemesterSummaryController {

    private static final Set<String> ALLOWED_SCOPES = Set.of("HK1", "HK2", "CA_NAM");

    @Autowired
    private SemesterSummaryRepository summaryRepository;

    @Autowired
    private StudentRepository studentRepository;

    @Autowired
    private ParentRepository parentRepository;

    @Autowired
    private GuardianStudentRepository guardianStudentRepository;

    @Autowired
    private TeacherRepository teacherRepository;

    @Autowired
    private SchoolClassRepository schoolClassRepository;

    @Autowired
    private AcademicYearRepository academicYearRepository;

    @Autowired
    private SemesterRepository semesterRepository;

    @Autowired(required = false)
    private AuditLogService auditLogService;

    @GetMapping("/student/summaries")
    @PreAuthorize("hasAuthority('STUDENT')")
    public ResponseEntity<?> getMySummaries(Authentication authentication) {
        if (authentication == null || !(authentication.getPrincipal() instanceof UserDetailsImpl user)) {
            return ResponseEntity.status(HttpStatus.UNAUTHORIZED).build();
        }
        Student student = studentRepository.findByUserId(user.getId()).orElse(null);
        if (student == null) {
            return ResponseEntity.status(HttpStatus.NOT_FOUND).body(Map.of("message", "Student profile not found"));
        }
        List<Map<String, Object>> result = summaryRepository
                .findByStudentIdOrderByAcademicYearIdDescTermScopeAsc(student.getId())
                .stream()
                .map(this::toDto)
                .toList();
        return ResponseEntity.ok(result);
    }

    @GetMapping("/parent/children/{studentId}/summaries")
    @PreAuthorize("hasAuthority('PARENT')")
    public ResponseEntity<?> getChildSummaries(
            @PathVariable Long studentId,
            Authentication authentication) {
        if (authentication == null || !(authentication.getPrincipal() instanceof UserDetailsImpl user)) {
            return ResponseEntity.status(HttpStatus.UNAUTHORIZED).build();
        }
        Parent parent = parentRepository.findByUserId(user.getId()).orElse(null);
        if (parent == null) {
            return ResponseEntity.status(HttpStatus.NOT_FOUND).body(Map.of("message", "Parent profile not found"));
        }
        if (guardianStudentRepository.findByGuardianIdAndStudentId(parent.getId(), studentId).isEmpty()) {
            return ResponseEntity.status(HttpStatus.FORBIDDEN)
                    .body(Map.of("message", "Bạn không có quyền xem tổng kết của học sinh này."));
        }
        List<Map<String, Object>> result = summaryRepository
                .findByStudentIdOrderByAcademicYearIdDescTermScopeAsc(studentId)
                .stream()
                .map(this::toDto)
                .toList();
        return ResponseEntity.ok(result);
    }

    @PutMapping("/teacher/classes/{classId}/summaries/{studentId}")
    @PreAuthorize("hasAnyAuthority('TEACHER','ADMIN')")
    public ResponseEntity<?> upsertStudentSummary(
            @PathVariable Long classId,
            @PathVariable Long studentId,
            @RequestBody Map<String, Object> body,
            Authentication authentication) {
        if (authentication == null || !(authentication.getPrincipal() instanceof UserDetailsImpl user)) {
            return ResponseEntity.status(HttpStatus.UNAUTHORIZED).build();
        }
        boolean isAdmin = authentication.getAuthorities().stream()
                .anyMatch(a -> "ADMIN".equals(a.getAuthority()));

        SchoolClass schoolClass = schoolClassRepository.findById(classId).orElse(null);
        Student student = studentRepository.findById(studentId).orElse(null);
        if (schoolClass == null || student == null || student.getSchoolClass() == null
                || !classId.equals(student.getSchoolClass().getId())) {
            return ResponseEntity.status(HttpStatus.NOT_FOUND).body(Map.of("message", "Class or student not found"));
        }

        Teacher actingTeacher = null;
        if (!isAdmin) {
            actingTeacher = teacherRepository.findByUserId(user.getId()).orElse(null);
            Teacher effectiveHomeroom = schoolClass.getEffectiveHomeroomTeacher();
            if (actingTeacher == null || effectiveHomeroom == null
                    || !actingTeacher.getId().equals(effectiveHomeroom.getId())) {
                return ResponseEntity.status(HttpStatus.FORBIDDEN)
                        .body(Map.of("message", "Chỉ GVCN lớp hoặc Admin mới được cập nhật tổng kết."));
            }
        }

        Long yearId = body != null && body.get("academicYearId") instanceof Number n ? n.longValue() : null;
        String termScope = body != null && body.get("termScope") != null
                ? String.valueOf(body.get("termScope")).trim().toUpperCase()
                : "";
        if (yearId == null || !ALLOWED_SCOPES.contains(termScope)) {
            return ResponseEntity.badRequest().body(Map.of("message", "academicYearId and valid termScope are required"));
        }

        AcademicYear year = academicYearRepository.findById(yearId).orElse(null);
        if (year == null) {
            return ResponseEntity.status(HttpStatus.NOT_FOUND).body(Map.of("message", "AcademicYear not found"));
        }

        if (!isAdmin && ("HK1".equals(termScope) || "HK2".equals(termScope))) {
            int termNum = "HK1".equals(termScope) ? 1 : 2;
            boolean locked = semesterRepository.findByAcademicYearIdAndTermNumber(yearId, termNum)
                    .map(s -> Boolean.TRUE.equals(s.getIsGradebookLocked()))
                    .orElse(false);
            if (locked) {
                return ResponseEntity.status(HttpStatus.LOCKED)
                        .body(Map.of("message", "Học kỳ đã khóa sổ điểm, không thể chỉnh sửa tổng kết."));
            }
        }

        SemesterSummary summary = summaryRepository
                .findByStudentIdAndAcademicYearIdAndTermScope(studentId, yearId, termScope)
                .orElseGet(() -> {
                    SemesterSummary s = new SemesterSummary();
                    s.setStudent(student);
                    s.setAcademicYear(year);
                    s.setTermScope(termScope);
                    return s;
                });

        if (body.containsKey("conductRating")) {
            summary.setConductRating(body.get("conductRating") != null
                    ? String.valueOf(body.get("conductRating")).trim()
                    : null);
        }
        if (body.containsKey("academicRating")) {
            summary.setAcademicRating(body.get("academicRating") != null
                    ? String.valueOf(body.get("academicRating")).trim()
                    : null);
        }
        if (body.get("gpa") instanceof Number g) {
            BigDecimal gpa = BigDecimal.valueOf(g.doubleValue());
            if (gpa.compareTo(BigDecimal.ZERO) < 0 || gpa.compareTo(BigDecimal.TEN) > 0) {
                return ResponseEntity.badRequest().body(Map.of("message", "gpa must be between 0 and 10"));
            }
            summary.setGpa(gpa);
        }
        if (body.containsKey("awardTitle")) {
            summary.setAwardTitle(body.get("awardTitle") != null
                    ? String.valueOf(body.get("awardTitle")).trim()
                    : null);
        }
        if (body.get("promoted") instanceof Boolean p) {
            summary.setPromoted(p);
        }
        if (body.containsKey("homeroomComment")) {
            summary.setHomeroomComment(body.get("homeroomComment") != null
                    ? String.valueOf(body.get("homeroomComment")).trim()
                    : null);
        }
        if (actingTeacher != null) {
            summary.setEvaluatedByTeacher(actingTeacher);
        }

        SemesterSummary saved = summaryRepository.save(summary);
        if (auditLogService != null) {
            auditLogService.record("SEMESTER_SUMMARY_UPSERT", "SemesterSummary",
                    String.valueOf(saved.getId()),
                    "Updated summary for studentId=" + studentId + " scope=" + termScope);
        }
        return ResponseEntity.ok(toDto(saved));
    }

    private Map<String, Object> toDto(SemesterSummary s) {
        Map<String, Object> dto = new LinkedHashMap<>();
        dto.put("id", s.getId());
        dto.put("studentId", s.getStudent() != null ? s.getStudent().getId() : null);
        dto.put("academicYearId", s.getAcademicYear() != null ? s.getAcademicYear().getId() : null);
        dto.put("termScope", s.getTermScope());
        dto.put("conductRating", s.getConductRating());
        dto.put("academicRating", s.getAcademicRating());
        dto.put("gpa", s.getGpa());
        dto.put("awardTitle", s.getAwardTitle());
        dto.put("promoted", s.getPromoted());
        dto.put("homeroomComment", s.getHomeroomComment());
        return dto;
    }
}
