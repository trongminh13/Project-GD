package com.school.backend.controller;

import com.school.backend.entity.Teacher;
import com.school.backend.entity.TeachingAssignment;
import com.school.backend.repository.TeacherRepository;
import com.school.backend.repository.TeachingAssignmentRepository;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.AccessDeniedException;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.Authentication;
import org.springframework.security.core.context.SecurityContextHolder;
import org.springframework.web.bind.annotation.*;

import java.util.List;

@CrossOrigin(origins = "*", maxAge = 3600)
@RestController
@RequestMapping("/api/teaching-assignments")
public class TeachingAssignmentController {

    @Autowired
    private TeachingAssignmentRepository teachingAssignmentRepository;

    @Autowired
    private TeacherRepository teacherRepository;

    @Autowired
    private com.school.backend.security.SchoolAccessPolicy accessPolicy;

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
