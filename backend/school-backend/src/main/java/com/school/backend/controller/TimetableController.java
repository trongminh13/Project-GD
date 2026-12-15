package com.school.backend.controller;

import com.school.backend.entity.*;
import com.school.backend.repository.*;
import com.school.backend.security.SchoolAccessPolicy;
import com.school.backend.security.services.UserDetailsImpl;
import com.school.backend.service.AuditLogService;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.AccessDeniedException;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.Authentication;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.util.StringUtils;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.server.ResponseStatusException;

import java.util.*;

@CrossOrigin(origins = "*", maxAge = 3600)
@RestController
@RequestMapping("/api/timetable")
public class TimetableController {

    @Autowired
    private TimetableSlotRepository timetableSlotRepository;

    @Autowired
    private SchoolClassRepository schoolClassRepository;

    @Autowired
    private AcademicYearRepository academicYearRepository;

    @Autowired
    private SubjectRepository subjectRepository;

    @Autowired
    private TeacherRepository teacherRepository;

    @Autowired
    private StudentRepository studentRepository;

    @Autowired
    private ParentRepository parentRepository;

    @Autowired
    private GuardianStudentRepository guardianStudentRepository;

    @Autowired
    private SchoolAccessPolicy accessPolicy;

    @Autowired(required = false)
    private AuditLogService auditLogService;

    @GetMapping("/class/{classId}")
    @PreAuthorize("hasAuthority('ADMIN') or hasAuthority('TEACHER') or hasAuthority('STUDENT') or hasAuthority('PARENT')")
    public ResponseEntity<List<Map<String, Object>>> getClassTimetable(
            @PathVariable Long classId,
            Authentication auth) {
        verifyCanViewClassTimetable(auth, classId);
        List<Map<String, Object>> result = timetableSlotRepository
                .findBySchoolClassIdAndAcademicYearIsCurrentTrueOrderByDayOfWeekAscPeriodNumberAsc(classId)
                .stream()
                .map(this::toSlotDto)
                .toList();
        return ResponseEntity.ok(result);
    }

    @GetMapping("/student/{studentId}")
    @PreAuthorize("hasAuthority('ADMIN') or hasAuthority('TEACHER') or hasAuthority('PARENT')")
    public ResponseEntity<List<Map<String, Object>>> getStudentTimetable(
            @PathVariable Long studentId,
            Authentication auth) {
        Student student = accessPolicy.verifyCanAccessStudent(auth, studentId);
        if (student.getSchoolClass() == null) {
            return ResponseEntity.ok(List.of());
        }
        List<Map<String, Object>> result = timetableSlotRepository
                .findBySchoolClassIdAndAcademicYearIsCurrentTrueOrderByDayOfWeekAscPeriodNumberAsc(
                        student.getSchoolClass().getId())
                .stream()
                .map(this::toSlotDto)
                .toList();
        return ResponseEntity.ok(result);
    }

    @GetMapping("/teacher/me")
    @PreAuthorize("hasAuthority('TEACHER')")
    public ResponseEntity<List<Map<String, Object>>> getMyTeacherTimetable(Authentication auth) {
        Teacher teacher = teacherRepository.findByUserUsername(auth.getName())
                .orElseThrow(() -> new AccessDeniedException("Hồ sơ giáo viên không tồn tại."));
        List<Map<String, Object>> result = timetableSlotRepository
                .findByTeacherIdAndAcademicYearIsCurrentTrueOrderByDayOfWeekAscPeriodNumberAsc(teacher.getId())
                .stream()
                .map(this::toSlotDto)
                .toList();
        return ResponseEntity.ok(result);
    }

    @PutMapping("/class/{classId}")
    @PreAuthorize("hasAuthority('ADMIN')")
    @Transactional
    public ResponseEntity<List<Map<String, Object>>> saveClassDayTimetable(
            @PathVariable Long classId,
            @RequestBody Map<String, Object> payload) {
        SchoolClass schoolClass = schoolClassRepository.findById(classId)
                .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "Không tìm thấy lớp học."));
        AcademicYear currentYear = academicYearRepository.findByIsCurrentTrue()
                .orElseThrow(() -> new ResponseStatusException(
                        HttpStatus.BAD_REQUEST,
                        "Chưa thiết lập năm học hiện tại."
                ));

        String rawDay = payload != null && payload.get("dayOfWeek") != null
                ? payload.get("dayOfWeek").toString().trim().toUpperCase(Locale.ROOT)
                : "";
        if (!StringUtils.hasText(rawDay)) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Thiếu dayOfWeek.");
        }

        timetableSlotRepository.deleteBySchoolClassIdAndAcademicYearIdAndDayOfWeek(
                classId, currentYear.getId(), rawDay);

        Object rawSlots = payload != null ? payload.get("slots") : null;
        List<TimetableSlot> toSave = new ArrayList<>();
        if (rawSlots instanceof List<?> list) {
            for (Object item : list) {
                if (!(item instanceof Map<?, ?> map)) continue;
                Integer period = toInt(map.get("periodNumber"));
                if (period == null || period < 1 || period > 10) continue;

                Long subjectId = toLong(map.get("subjectId"));
                String subjectName = map.get("subjectName") != null
                        ? map.get("subjectName").toString().trim()
                        : "";
                if (subjectId == null && (!StringUtils.hasText(subjectName)
                        || "Free Period".equalsIgnoreCase(subjectName)
                        || "Tiết trống".equalsIgnoreCase(subjectName))) {
                    continue;
                }

                Subject subject = null;
                if (subjectId != null) {
                    subject = subjectRepository.findById(subjectId).orElse(null);
                } else if (StringUtils.hasText(subjectName)) {
                    subject = subjectRepository.findByName(subjectName).orElse(null);
                }
                if (subject == null) continue;

                Long teacherId = toLong(map.get("teacherId"));
                Teacher teacher = teacherId != null
                        ? teacherRepository.findById(teacherId).orElse(null)
                        : null;

                TimetableSlot slot = new TimetableSlot();
                slot.setSchoolClass(schoolClass);
                slot.setAcademicYear(currentYear);
                slot.setDayOfWeek(rawDay);
                slot.setPeriodNumber(period);
                slot.setSubject(subject);
                slot.setTeacher(teacher);
                slot.setRoom(map.get("room") != null ? map.get("room").toString().trim() : null);
                toSave.add(slot);
            }
        }

        List<TimetableSlot> saved = timetableSlotRepository.saveAll(toSave);
        if (auditLogService != null) {
            auditLogService.record(
                    "UPDATE_TIMETABLE",
                    "SchoolClass",
                    String.valueOf(classId),
                    "Cập nhật thời khóa biểu lớp " + schoolClass.getName() + " ngày " + rawDay
                            + " (" + saved.size() + " tiết)"
            );
        }

        return ResponseEntity.ok(saved.stream().map(this::toSlotDto).toList());
    }

    private void verifyCanViewClassTimetable(Authentication auth, Long classId) {
        if (auth == null) throw new AccessDeniedException("Chưa xác thực.");
        boolean isAdminOrTeacher = auth.getAuthorities().stream().anyMatch(a ->
                "ADMIN".equals(a.getAuthority()) || "TEACHER".equals(a.getAuthority()));
        if (isAdminOrTeacher) return;

        boolean isStudent = auth.getAuthorities().stream()
                .anyMatch(a -> "STUDENT".equals(a.getAuthority()));
        if (isStudent) {
            Student student = (auth.getPrincipal() instanceof UserDetailsImpl ud
                    ? studentRepository.findByUserId(ud.getId())
                    : studentRepository.findByAdmissionNumber(auth.getName()))
                    .orElseThrow(() -> new AccessDeniedException("Không tìm thấy hồ sơ học sinh."));
            if (student.getSchoolClass() != null && classId.equals(student.getSchoolClass().getId())) {
                return;
            }
            throw new AccessDeniedException("Học sinh chỉ được xem thời khóa biểu lớp mình.");
        }

        boolean isParent = auth.getAuthorities().stream()
                .anyMatch(a -> "PARENT".equals(a.getAuthority()));
        if (isParent) {
            Parent parent = parentRepository.findByPhone(auth.getName())
                    .orElseThrow(() -> new AccessDeniedException("Không tìm thấy hồ sơ phụ huynh."));
            boolean hasChildInClass = guardianStudentRepository.findByGuardianId(parent.getId()).stream()
                    .anyMatch(gs -> gs.getStudent() != null
                            && gs.getStudent().getSchoolClass() != null
                            && classId.equals(gs.getStudent().getSchoolClass().getId()));
            if (hasChildInClass) return;
            throw new AccessDeniedException("Phụ huynh chỉ được xem thời khóa biểu lớp của con mình.");
        }

        throw new AccessDeniedException("Không có quyền xem thời khóa biểu.");
    }

    private Map<String, Object> toSlotDto(TimetableSlot slot) {
        Map<String, Object> dto = new LinkedHashMap<>();
        dto.put("id", slot.getId());
        dto.put("classId", slot.getSchoolClass().getId());
        dto.put("className", slot.getSchoolClass().getName());
        dto.put("dayOfWeek", slot.getDayOfWeek());
        dto.put("periodNumber", slot.getPeriodNumber());
        dto.put("subjectId", slot.getSubject() != null ? slot.getSubject().getId() : null);
        dto.put("subjectName", slot.getSubject() != null ? slot.getSubject().getName() : "Tiết trống");
        dto.put("teacherId", slot.getTeacher() != null ? slot.getTeacher().getId() : null);
        dto.put("teacherName", slot.getTeacher() != null ? slot.getTeacher().getName() : null);
        dto.put("room", slot.getRoom());
        return dto;
    }

    private Integer toInt(Object val) {
        if (val == null) return null;
        if (val instanceof Number n) return n.intValue();
        try {
            return Integer.parseInt(val.toString().trim());
        } catch (NumberFormatException e) {
            return null;
        }
    }

    private Long toLong(Object val) {
        if (val == null) return null;
        if (val instanceof Number n) return n.longValue();
        try {
            return Long.parseLong(val.toString().trim());
        } catch (NumberFormatException e) {
            return null;
        }
    }
}
