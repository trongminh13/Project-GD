package com.school.backend.security;

import com.school.backend.controller.AttendanceController;
import com.school.backend.entity.Attendance;
import com.school.backend.entity.Student;
import com.school.backend.enums.AttendanceStatus;
import com.school.backend.payload.request.AttendanceMarkRequest;
import com.school.backend.repository.AttendanceRepository;
import com.school.backend.service.AttendanceService;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.InjectMocks;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.springframework.security.access.AccessDeniedException;
import org.springframework.security.authentication.UsernamePasswordAuthenticationToken;
import org.springframework.security.core.authority.SimpleGrantedAuthority;
import org.springframework.security.core.context.SecurityContextHolder;

import java.lang.reflect.Field;
import java.time.LocalDate;
import java.util.Arrays;
import java.util.List;
import java.util.Optional;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.*;

@ExtendWith(MockitoExtension.class)
class AttendanceMassAssignmentSecurityTest {

    @Mock
    private AttendanceService attendanceService;
    @Mock
    private SchoolAccessPolicy accessPolicy;
    @InjectMocks
    private AttendanceController attendanceController;

    @Mock
    private AttendanceRepository attendanceRepository;
    @InjectMocks
    private AttendanceService realAttendanceService;

    @AfterEach
    void clearSecurityContext() {
        SecurityContextHolder.clearContext();
    }

    @Test
    void attendanceMarkRequest_exposesOnlyWhitelistedFields_noIdOrStudentEntity() {
        List<String> fieldNames = Arrays.stream(AttendanceMarkRequest.class.getDeclaredFields())
                .map(Field::getName)
                .toList();
        assertFalse(fieldNames.contains("id"));
        assertFalse(fieldNames.contains("student"));
        assertTrue(fieldNames.containsAll(List.of("studentId", "date", "status")));
    }

    @Test
    void markAttendance_alwaysVerifiesStudentAccessAndBlocksUnauthorizedTeacher() {
        var auth = new UsernamePasswordAuthenticationToken(
                "T001", "N/A", List.of(new SimpleGrantedAuthority("TEACHER")));
        SecurityContextHolder.getContext().setAuthentication(auth);

        AttendanceMarkRequest req = new AttendanceMarkRequest();
        req.setStudentId(99L);
        req.setStatus(AttendanceStatus.PRESENT);

        when(accessPolicy.verifyCanAccessStudent(auth, 99L))
                .thenThrow(new AccessDeniedException("Không có quyền điểm danh học sinh này."));

        assertThrows(AccessDeniedException.class, () -> attendanceController.markAttendance(req));
        verifyNoInteractions(attendanceService);
    }

    @Test
    void attendanceService_markAttendance_defaultsDateAndPreservesExistingRecordWithoutClientId() {
        Student student = new Student();
        student.setId(10L);

        AttendanceMarkRequest req = new AttendanceMarkRequest();
        req.setStudentId(10L);
        req.setStatus(AttendanceStatus.ABSENT);

        when(attendanceRepository.findByStudentIdAndDate(eq(10L), any(LocalDate.class)))
                .thenReturn(Optional.empty());
        when(attendanceRepository.save(any(Attendance.class))).thenAnswer(inv -> inv.getArgument(0));

        Attendance saved = realAttendanceService.markAttendance(student, req);
        assertNull(saved.getId());
        assertEquals(student, saved.getStudent());
        assertEquals(LocalDate.now(), saved.getDate());
        assertEquals(AttendanceStatus.ABSENT, saved.getStatus());
    }
}
