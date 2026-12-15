package com.school.backend.security;

import com.school.backend.controller.AuditLogController;
import com.school.backend.controller.TimetableController;
import com.school.backend.entity.*;
import com.school.backend.repository.*;
import com.school.backend.service.AuditLogService;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.InjectMocks;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.PageImpl;
import org.springframework.data.domain.Pageable;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.AccessDeniedException;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.authentication.UsernamePasswordAuthenticationToken;
import org.springframework.security.core.Authentication;
import org.springframework.security.core.authority.SimpleGrantedAuthority;

import java.lang.reflect.Method;
import java.util.List;
import java.util.Map;
import java.util.Optional;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.*;

@ExtendWith(MockitoExtension.class)
class TimetableAndAuditLogSecurityTest {

    @Mock private TimetableSlotRepository timetableSlotRepository;
    @Mock private SchoolClassRepository schoolClassRepository;
    @Mock private AcademicYearRepository academicYearRepository;
    @Mock private SubjectRepository subjectRepository;
    @Mock private TeacherRepository teacherRepository;
    @Mock private StudentRepository studentRepository;
    @Mock private ParentRepository parentRepository;
    @Mock private GuardianStudentRepository guardianStudentRepository;
    @Mock private SchoolAccessPolicy accessPolicy;
    @Mock private AuditLogService auditLogService;
    @Mock private AuditLogRepository auditLogRepository;

    @InjectMocks
    private TimetableController timetableController;

    @InjectMocks
    private AuditLogController auditLogController;

    @Test
    void timetableController_saveClassDayTimetable_requiresAdminAndRecordsAuditLog() throws NoSuchMethodException {
        Method putMethod = TimetableController.class.getMethod("saveClassDayTimetable", Long.class, Map.class);
        assertEquals("hasAuthority('ADMIN')", putMethod.getAnnotation(PreAuthorize.class).value());

        SchoolClass schoolClass = new SchoolClass();
        schoolClass.setId(10L);
        schoolClass.setGrade("10");
        schoolClass.setSection("A1");
        AcademicYear year = new AcademicYear();
        year.setId(1L);
        year.setIsCurrent(true);
        Subject math = new Subject();
        math.setId(2L);
        math.setName("Toán học");

        when(schoolClassRepository.findById(10L)).thenReturn(Optional.of(schoolClass));
        when(academicYearRepository.findByIsCurrentTrue()).thenReturn(Optional.of(year));
        when(subjectRepository.findById(2L)).thenReturn(Optional.of(math));
        when(timetableSlotRepository.saveAll(any())).thenAnswer(inv -> inv.getArgument(0));

        ResponseEntity<List<Map<String, Object>>> res = timetableController.saveClassDayTimetable(10L, Map.of(
                "dayOfWeek", "MONDAY",
                "slots", List.of(
                        Map.of("periodNumber", 1, "subjectId", 2, "room", "P201"),
                        Map.of("periodNumber", 2, "subjectName", "Tiết trống")
                )
        ));

        assertEquals(HttpStatus.OK, res.getStatusCode());
        assertEquals(1, res.getBody().size());
        assertEquals("Toán học", res.getBody().get(0).get("subjectName"));
        verify(timetableSlotRepository).deleteBySchoolClassIdAndAcademicYearIdAndDayOfWeek(10L, 1L, "MONDAY");
        verify(auditLogService).record(eq("UPDATE_TIMETABLE"), eq("SchoolClass"), eq("10"), anyString());
    }

    @Test
    void timetableController_parentRebac_allowsOwnChildClassAndBlocksOtherClass() {
        Authentication parentAuth = new UsernamePasswordAuthenticationToken(
                "0912000101", "pass", List.of(new SimpleGrantedAuthority("PARENT")));

        Parent parent = new Parent();
        parent.setId(50L);
        SchoolClass ownClass = new SchoolClass();
        ownClass.setId(10L);
        ownClass.setGrade("10");
        ownClass.setSection("A1");
        Student ownChild = new Student();
        ownChild.setId(101L);
        ownChild.setSchoolClass(ownClass);
        GuardianStudent gs = new GuardianStudent();
        gs.setGuardian(parent);
        gs.setStudent(ownChild);

        when(parentRepository.findByPhone("0912000101")).thenReturn(Optional.of(parent));
        when(guardianStudentRepository.findByGuardianId(50L)).thenReturn(List.of(gs));
        when(timetableSlotRepository.findBySchoolClassIdAndAcademicYearIsCurrentTrueOrderByDayOfWeekAscPeriodNumberAsc(10L))
                .thenReturn(List.of());

        ResponseEntity<List<Map<String, Object>>> allowed = timetableController.getClassTimetable(10L, parentAuth);
        assertEquals(HttpStatus.OK, allowed.getStatusCode());

        assertThrows(AccessDeniedException.class,
                () -> timetableController.getClassTimetable(99L, parentAuth));
    }

    @Test
    void auditLogController_enforcesAdminAndReturnsPagedLogs() throws NoSuchMethodException {
        Method getMethod = AuditLogController.class.getMethod("getAuditLogs", String.class, int.class, int.class);
        assertEquals("hasAuthority('ADMIN')", getMethod.getAnnotation(PreAuthorize.class).value());

        AuditLog entry = new AuditLog();
        entry.setId(1L);
        entry.setActorUsername("admin");
        entry.setAction("UPDATE_TIMETABLE");
        entry.setDetails("Cập nhật TKB 10A1");

        when(auditLogService.getAuditLogs(eq("UPDATE_TIMETABLE"), any(Pageable.class)))
                .thenReturn(new PageImpl<>(List.of(entry)));

        ResponseEntity<Page<AuditLog>> res = auditLogController.getAuditLogs("UPDATE_TIMETABLE", 0, 20);
        assertEquals(HttpStatus.OK, res.getStatusCode());
        assertEquals(1, res.getBody().getTotalElements());
        assertEquals("UPDATE_TIMETABLE", res.getBody().getContent().get(0).getAction());
    }
}
