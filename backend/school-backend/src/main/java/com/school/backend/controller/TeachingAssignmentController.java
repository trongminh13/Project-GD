package com.school.backend.controller;

import com.school.backend.entity.AcademicYear;
import com.school.backend.entity.SchoolClass;
import com.school.backend.entity.Subject;
import com.school.backend.entity.Teacher;
import com.school.backend.entity.TeachingAssignment;
import com.school.backend.repository.AcademicYearRepository;
import com.school.backend.repository.SchoolClassRepository;
import com.school.backend.repository.SubjectRepository;
import com.school.backend.repository.TeacherRepository;
import com.school.backend.repository.TeachingAssignmentRepository;
import com.school.backend.service.AuditLogService;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.AccessDeniedException;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.Authentication;
import org.springframework.security.core.context.SecurityContextHolder;
import org.springframework.util.StringUtils;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.server.ResponseStatusException;

import java.util.List;
import java.util.Map;

@CrossOrigin(origins = "*", maxAge = 3600)
@RestController
@RequestMapping("/api/teaching-assignments")
public class TeachingAssignmentController {

    @Autowired
    private TeachingAssignmentRepository teachingAssignmentRepository;

    @Autowired
    private TeacherRepository teacherRepository;

    @Autowired
    private SchoolClassRepository schoolClassRepository;

    @Autowired
    private SubjectRepository subjectRepository;

    @Autowired
    private AcademicYearRepository academicYearRepository;

    @Autowired
    private com.school.backend.security.SchoolAccessPolicy accessPolicy;

    @Autowired(required = false)
    private AuditLogService auditLogService;

    @GetMapping
    @PreAuthorize("hasAuthority('ADMIN')")
    public ResponseEntity<List<TeachingAssignment>> getAllCurrentAssignments() {
        return ResponseEntity.ok(teachingAssignmentRepository.findByAcademicYearIsCurrentTrue());
    }

    @PostMapping
    @PreAuthorize("hasAuthority('ADMIN')")
    public ResponseEntity<TeachingAssignment> createAssignment(@RequestBody Map<String, Object> payload) {
        Long teacherId = toLong(payload != null ? payload.get("teacherId") : null);
        Long classId = toLong(payload != null ? payload.get("classId") : null);
        Long subjectId = toLong(payload != null ? payload.get("subjectId") : null);
        Long academicYearId = toLong(payload != null ? payload.get("academicYearId") : null);
        String assignmentType = payload != null && payload.get("assignmentType") != null
                ? payload.get("assignmentType").toString().trim()
                : "SUBJECT_TEACHER";

        if (teacherId == null || classId == null || subjectId == null) {
            throw new ResponseStatusException(
                    HttpStatus.BAD_REQUEST,
                    "Thiếu teacherId, classId hoặc subjectId."
            );
        }

        Teacher teacher = teacherRepository.findById(teacherId)
                .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "Không tìm thấy giáo viên."));
        SchoolClass schoolClass = schoolClassRepository.findById(classId)
                .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "Không tìm thấy lớp học."));
        Subject subject = subjectRepository.findById(subjectId)
                .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "Không tìm thấy môn học."));

        AcademicYear academicYear = academicYearId != null
                ? academicYearRepository.findById(academicYearId)
                        .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "Không tìm thấy năm học."))
                : academicYearRepository.findByIsCurrentTrue()
                        .orElseThrow(() -> new ResponseStatusException(HttpStatus.BAD_REQUEST, "Chưa thiết lập năm học hiện tại."));

        if (teachingAssignmentRepository.existsByTeacherIdAndSchoolClassIdAndSubjectIdAndAcademicYearId(
                teacherId, classId, subjectId, academicYear.getId())) {
            throw new ResponseStatusException(HttpStatus.CONFLICT, "Phân công giảng dạy này đã tồn tại.");
        }

        TeachingAssignment assignment = new TeachingAssignment();
        assignment.setTeacher(teacher);
        assignment.setSchoolClass(schoolClass);
        assignment.setSubject(subject);
        assignment.setAcademicYear(academicYear);
        assignment.setAssignmentType(StringUtils.hasText(assignmentType) ? assignmentType : "SUBJECT_TEACHER");
        TeachingAssignment saved = teachingAssignmentRepository.save(assignment);
        if (auditLogService != null) {
            auditLogService.record("CREATE_TEACHING_ASSIGNMENT", "TeachingAssignment",
                    String.valueOf(saved.getId()),
                    "Phân công GV #" + teacherId + " dạy môn #" + subjectId + " lớp #" + classId);
        }
        return ResponseEntity.status(HttpStatus.CREATED).body(saved);
    }

    @DeleteMapping("/{id}")
    @PreAuthorize("hasAuthority('ADMIN')")
    public ResponseEntity<Map<String, String>> deleteAssignment(@PathVariable Long id) {
        TeachingAssignment existing = teachingAssignmentRepository.findById(id)
                .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "Không tìm thấy phân công giảng dạy."));
        teachingAssignmentRepository.delete(existing);
        if (auditLogService != null) {
            auditLogService.record("DELETE_TEACHING_ASSIGNMENT", "TeachingAssignment",
                    String.valueOf(id), "Xóa phân công giảng dạy #" + id);
        }
        return ResponseEntity.ok(Map.of("message", "Đã xóa phân công giảng dạy."));
    }

    private Long toLong(Object value) {
        if (value == null) return null;
        if (value instanceof Number num) return num.longValue();
        try {
            return Long.parseLong(value.toString().trim());
        } catch (NumberFormatException e) {
            return null;
        }
    }

    /**
     * Lấy danh sách phân công giảng dạy năm học hiện tại của chính giáo viên đang đăng nhập.
     */
    @GetMapping("/me")
    @PreAuthorize("hasAuthority('TEACHER')")
    public ResponseEntity<List<TeachingAssignment>> getMyAssignments() {
        Authentication auth = SecurityContextHolder.getContext().getAuthentication();
        Teacher currentTeacher = teacherRepository.findByUserUsername(auth.getName())
                .orElseThrow(() -> new AccessDeniedException("Hồ sơ giáo viên không tồn tại."));
        return ResponseEntity.ok(teachingAssignmentRepository
                .findByTeacherIdAndAcademicYearIsCurrentTrue(currentTeacher.getId()));
    }

    @GetMapping("/teacher/{teacherId}")
    @PreAuthorize("hasAuthority('ADMIN') or hasAuthority('TEACHER')")
    public ResponseEntity<List<TeachingAssignment>> getByTeacher(@PathVariable Long teacherId) {
        org.springframework.security.core.Authentication auth = org.springframework.security.core.context.SecurityContextHolder.getContext().getAuthentication();
        accessPolicy.verifyCanAccessTeacherAssignments(auth, teacherId);
        return ResponseEntity.ok(teachingAssignmentRepository.findByTeacherIdAndAcademicYearIsCurrentTrue(teacherId));
    }

    @GetMapping("/class/{classId}")
    @PreAuthorize("hasAuthority('ADMIN') or hasAuthority('TEACHER')")
    public ResponseEntity<List<TeachingAssignment>> getByClass(@PathVariable Long classId) {
        org.springframework.security.core.Authentication auth = org.springframework.security.core.context.SecurityContextHolder.getContext().getAuthentication();
        accessPolicy.verifyTeacherCanManageClassAttendance(auth, classId);
        return ResponseEntity.ok(teachingAssignmentRepository.findBySchoolClassIdAndAcademicYearIsCurrentTrue(classId));
    }
}
