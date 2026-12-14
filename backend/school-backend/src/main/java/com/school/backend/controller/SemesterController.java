package com.school.backend.controller;

import com.school.backend.entity.AcademicYear;
import com.school.backend.entity.Semester;
import com.school.backend.repository.AcademicYearRepository;
import com.school.backend.repository.SemesterRepository;
import com.school.backend.service.AuditLogService;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.Authentication;
import org.springframework.util.StringUtils;
import org.springframework.web.bind.annotation.*;

import java.time.LocalDate;
import java.time.LocalDateTime;
import java.time.format.DateTimeParseException;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;

@RestController
@RequestMapping("/api")
public class SemesterController {

    @Autowired
    private SemesterRepository semesterRepository;

    @Autowired
    private AcademicYearRepository academicYearRepository;

    @Autowired(required = false)
    private AuditLogService auditLogService;

    @GetMapping("/academic/semesters")
    @PreAuthorize("isAuthenticated()")
    public ResponseEntity<List<Map<String, Object>>> listSemesters(@RequestParam(required = false) Long academicYearId) {
        List<Semester> list = academicYearId != null
                ? semesterRepository.findByAcademicYearIdOrderByTermNumberAsc(academicYearId)
                : semesterRepository.findAll();
        return ResponseEntity.ok(list.stream().map(this::toDto).toList());
    }

    @PostMapping("/admin/semesters")
    @PreAuthorize("hasAuthority('ADMIN')")
    public ResponseEntity<?> createOrUpdateSemester(@RequestBody Map<String, Object> body) {
        Long yearId = body != null && body.get("academicYearId") instanceof Number n ? n.longValue() : null;
        Integer termNumber = body != null && body.get("termNumber") instanceof Number n ? n.intValue() : null;
        String name = body != null && body.get("name") != null ? String.valueOf(body.get("name")).trim() : "";
        String startRaw = body != null && body.get("startDate") != null ? String.valueOf(body.get("startDate")) : "";
        String endRaw = body != null && body.get("endDate") != null ? String.valueOf(body.get("endDate")) : "";

        if (yearId == null || termNumber == null || (termNumber != 1 && termNumber != 2)
                || !StringUtils.hasText(name) || !StringUtils.hasText(startRaw) || !StringUtils.hasText(endRaw)) {
            return ResponseEntity.badRequest().body(Map.of("message", "Invalid semester payload"));
        }

        AcademicYear year = academicYearRepository.findById(yearId).orElse(null);
        if (year == null) {
            return ResponseEntity.status(HttpStatus.NOT_FOUND).body(Map.of("message", "AcademicYear not found"));
        }

        LocalDate startDate;
        LocalDate endDate;
        try {
            startDate = LocalDate.parse(startRaw);
            endDate = LocalDate.parse(endRaw);
        } catch (DateTimeParseException ex) {
            return ResponseEntity.badRequest().body(Map.of("message", "Invalid date format, expected YYYY-MM-DD"));
        }
        if (endDate.isBefore(startDate)) {
            return ResponseEntity.badRequest().body(Map.of("message", "endDate must be >= startDate"));
        }

        Semester semester = semesterRepository
                .findByAcademicYearIdAndTermNumber(yearId, termNumber)
                .orElseGet(Semester::new);
        semester.setAcademicYear(year);
        semester.setTermNumber(termNumber);
        semester.setName(name);
        semester.setStartDate(startDate);
        semester.setEndDate(endDate);
        if (body.get("isCurrent") instanceof Boolean b) {
            if (Boolean.TRUE.equals(b)) {
                List<Semester> allSemesters = semesterRepository.findAll();
                for (Semester other : allSemesters) {
                    if (Boolean.TRUE.equals(other.getIsCurrent())
                            && (semester.getId() == null || !other.getId().equals(semester.getId()))) {
                        other.setIsCurrent(false);
                        semesterRepository.save(other);
                    }
                }
            }
            semester.setIsCurrent(b);
        }

        Semester saved = semesterRepository.save(semester);
        if (auditLogService != null) {
            auditLogService.record("SEMESTER_UPSERT", "Semester", String.valueOf(saved.getId()),
                    "Saved semester " + saved.getName());
        }
        return ResponseEntity.status(HttpStatus.CREATED).body(toDto(saved));
    }

    @PatchMapping("/admin/semesters/{id}/lock")
    @PreAuthorize("hasAuthority('ADMIN')")
    public ResponseEntity<?> setGradebookLock(
            @PathVariable Long id,
            @RequestBody Map<String, Object> body,
            Authentication authentication) {
        if (body == null || !(body.get("locked") instanceof Boolean locked)) {
            return ResponseEntity.badRequest().body(Map.of("message", "Boolean 'locked' field is required"));
        }
        Semester semester = semesterRepository.findById(id).orElse(null);
        if (semester == null) {
            return ResponseEntity.status(HttpStatus.NOT_FOUND).body(Map.of("message", "Semester not found"));
        }
        semester.setIsGradebookLocked(locked);
        semester.setLockedAt(locked ? LocalDateTime.now() : null);
        semester.setLockedByUsername(locked && authentication != null ? authentication.getName() : null);
        Semester saved = semesterRepository.save(semester);

        if (auditLogService != null) {
            auditLogService.record(locked ? "SEMESTER_LOCK" : "SEMESTER_UNLOCK",
                    "Semester", String.valueOf(saved.getId()),
                    "Gradebook locked=" + locked);
        }
        return ResponseEntity.ok(toDto(saved));
    }

    private Map<String, Object> toDto(Semester s) {
        Map<String, Object> dto = new LinkedHashMap<>();
        dto.put("id", s.getId());
        dto.put("academicYearId", s.getAcademicYear() != null ? s.getAcademicYear().getId() : null);
        dto.put("termNumber", s.getTermNumber());
        dto.put("name", s.getName());
        dto.put("startDate", s.getStartDate() != null ? s.getStartDate().toString() : null);
        dto.put("endDate", s.getEndDate() != null ? s.getEndDate().toString() : null);
        dto.put("isCurrent", s.getIsCurrent());
        dto.put("isGradebookLocked", s.getIsGradebookLocked());
        return dto;
    }
}
