package com.school.backend.security;

import com.school.backend.controller.MessagingController;
import com.school.backend.controller.SemesterController;
import com.school.backend.controller.SemesterSummaryController;
import com.school.backend.entity.*;
import com.school.backend.repository.*;
import com.school.backend.security.services.UserDetailsImpl;
import com.school.backend.service.AuditLogService;
import com.school.backend.service.MarksService;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.InjectMocks;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.authentication.UsernamePasswordAuthenticationToken;
import org.springframework.security.core.Authentication;
import org.springframework.security.core.authority.SimpleGrantedAuthority;
import org.springframework.web.server.ResponseStatusException;

import java.lang.reflect.Method;
import java.math.BigDecimal;
import java.util.List;
import java.util.Map;
import java.util.Optional;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.*;

@ExtendWith(MockitoExtension.class)
class AcademicSummaryAndMessagingSecurityTest {

    @Mock private SemesterRepository semesterRepository;
    @Mock private AcademicYearRepository academicYearRepository;
    @Mock private AuditLogService auditLogService;

    @Mock private SemesterSummaryRepository summaryRepository;
    @Mock private StudentRepository studentRepository;
    @Mock private ParentRepository parentRepository;
    @Mock private GuardianStudentRepository guardianStudentRepository;
    @Mock private TeacherRepository teacherRepository;
    @Mock private SchoolClassRepository schoolClassRepository;

    @Mock private ConversationRepository conversationRepository;
    @Mock private MessageRepository messageRepository;
    @Mock private TeachingAssignmentRepository teachingAssignmentRepository;
    @Mock private UserRepository userRepository;
    @Mock private MarksRepository marksRepository;
    @Mock private SchoolAccessPolicy schoolAccessPolicy;

    @InjectMocks private SemesterController semesterController;
    @InjectMocks private SemesterSummaryController summaryController;
    @InjectMocks private MessagingController messagingController;
    @InjectMocks private MarksService marksService;

    private Authentication auth(Long userId, String username, String role) {
        UserDetailsImpl principal = new UserDetailsImpl(
                userId, username, "hashed", false,
                List.of(new SimpleGrantedAuthority(role)));
        return new UsernamePasswordAuthenticationToken(principal, null, principal.getAuthorities());
    }

    @Test
    void controllers_declareExpectedPreAuthorizeAnnotations() throws NoSuchMethodException {
        Method lockMethod = SemesterController.class.getMethod(
                "setGradebookLock", Long.class, Map.class, Authentication.class);
        assertEquals("hasAuthority('ADMIN')", lockMethod.getAnnotation(PreAuthorize.class).value());

        Method parentSummary = SemesterSummaryController.class.getMethod(
                "getChildSummaries", Long.class, Authentication.class);
        assertEquals("hasAuthority('PARENT')", parentSummary.getAnnotation(PreAuthorize.class).value());

        Method upsertSummary = SemesterSummaryController.class.getMethod(
                "upsertStudentSummary", Long.class, Long.class, Map.class, Authentication.class);
        assertEquals("hasAnyAuthority('TEACHER','ADMIN')", upsertSummary.getAnnotation(PreAuthorize.class).value());

        Method getMessages = MessagingController.class.getMethod(
                "getMessages", Long.class, Authentication.class);
        assertEquals("hasAnyAuthority('TEACHER','PARENT')", getMessages.getAnnotation(PreAuthorize.class).value());
    }

    @Test
    void semesterController_lockRecordsAuditLog() {
        Semester sem = new Semester();
        sem.setId(3L);
        sem.setName("Học kỳ I");
        when(semesterRepository.findById(3L)).thenReturn(Optional.of(sem));
        when(semesterRepository.save(any(Semester.class))).thenAnswer(inv -> inv.getArgument(0));

        ResponseEntity<?> res = semesterController.setGradebookLock(
                3L, Map.of("locked", true), auth(1L, "admin", "ADMIN"));
        assertEquals(HttpStatus.OK, res.getStatusCode());
        assertEquals(true, ((Map<?, ?>) res.getBody()).get("isGradebookLocked"));
        verify(auditLogService).record("SEMESTER_LOCK", "Semester", "3", "Gradebook locked=true");
    }

    @Test
    void semesterSummaryController_enforcesParentIdorAndGradebookLock() {
        Parent parent = new Parent();
        parent.setId(20L);
        when(parentRepository.findByUserId(200L)).thenReturn(Optional.of(parent));
        when(guardianStudentRepository.findByGuardianIdAndStudentId(20L, 99L)).thenReturn(Optional.empty());

        ResponseEntity<?> forbiddenParent = summaryController.getChildSummaries(
                99L, auth(200L, "parent1", "PARENT"));
        assertEquals(HttpStatus.FORBIDDEN, forbiddenParent.getStatusCode());

        Teacher homeroom = new Teacher();
        homeroom.setId(5L);
        SchoolClass schoolClass = new SchoolClass();
        schoolClass.setId(10L);
        schoolClass.setHomeroomTeacher(homeroom);
        Student student = new Student();
        student.setId(99L);
        student.setSchoolClass(schoolClass);
        AcademicYear year = new AcademicYear();
        year.setId(1L);
        Semester lockedSem = new Semester();
        lockedSem.setIsGradebookLocked(true);

        when(schoolClassRepository.findById(10L)).thenReturn(Optional.of(schoolClass));
        when(studentRepository.findById(99L)).thenReturn(Optional.of(student));
        when(teacherRepository.findByUserId(50L)).thenReturn(Optional.of(homeroom));
        when(academicYearRepository.findById(1L)).thenReturn(Optional.of(year));
        when(semesterRepository.findByAcademicYearIdAndTermNumber(1L, 1)).thenReturn(Optional.of(lockedSem));

        ResponseEntity<?> lockedRes = summaryController.upsertStudentSummary(
                10L, 99L, Map.of("academicYearId", 1, "termScope", "HK1"),
                auth(50L, "gvcn", "TEACHER"));
        assertEquals(HttpStatus.LOCKED, lockedRes.getStatusCode());
    }

    @Test
    void messagingController_enforcesParticipantOwnershipAndSendsMessage() {
        Teacher teacher = new Teacher();
        teacher.setId(7L);
        Parent ownerParent = new Parent();
        ownerParent.setId(12L);
        Parent outsiderParent = new Parent();
        outsiderParent.setId(99L);

        Conversation conv = new Conversation();
        conv.setId(100L);
        conv.setTeacher(teacher);
        conv.setParent(ownerParent);

        when(conversationRepository.findById(100L)).thenReturn(Optional.of(conv));
        when(parentRepository.findByUserId(999L)).thenReturn(Optional.of(outsiderParent));

        ResponseEntity<?> outsiderRes = messagingController.getMessages(
                100L, auth(999L, "outsider", "PARENT"));
        assertEquals(HttpStatus.FORBIDDEN, outsiderRes.getStatusCode());

        User senderUser = new User();
        senderUser.setId(500L);
        when(parentRepository.findByUserId(500L)).thenReturn(Optional.of(ownerParent));
        when(userRepository.findById(500L)).thenReturn(Optional.of(senderUser));
        when(messageRepository.save(any(Message.class))).thenAnswer(inv -> {
            Message m = inv.getArgument(0);
            m.setId(1L);
            return m;
        });

        ResponseEntity<?> sendRes = messagingController.sendMessage(
                100L, Map.of("content", "Em chào cô ạ"), auth(500L, "ph12", "PARENT"));
        assertEquals(HttpStatus.CREATED, sendRes.getStatusCode());
        assertEquals("PARENT", ((Map<?, ?>) sendRes.getBody()).get("senderRole"));
    }

    @Test
    void semesterController_validatesDateAndResetsPreviousCurrent() {
        AcademicYear year = new AcademicYear();
        year.setId(1L);
        when(academicYearRepository.findById(1L)).thenReturn(Optional.of(year));

        ResponseEntity<?> badDate = semesterController.createOrUpdateSemester(Map.of(
                "academicYearId", 1,
                "termNumber", 1,
                "name", "Học kỳ I",
                "startDate", "invalid-date",
                "endDate", "2026-12-31"));
        assertEquals(HttpStatus.BAD_REQUEST, badDate.getStatusCode());

        Semester prevCurrent = new Semester();
        prevCurrent.setId(9L);
        prevCurrent.setIsCurrent(true);
        when(semesterRepository.findByAcademicYearIdAndTermNumber(1L, 2)).thenReturn(Optional.empty());
        when(semesterRepository.findAll()).thenReturn(List.of(prevCurrent));
        when(semesterRepository.save(any(Semester.class))).thenAnswer(inv -> inv.getArgument(0));

        ResponseEntity<?> ok = semesterController.createOrUpdateSemester(Map.of(
                "academicYearId", 1,
                "termNumber", 2,
                "name", "Học kỳ II",
                "startDate", "2027-01-05",
                "endDate", "2027-05-30",
                "isCurrent", true));
        assertEquals(HttpStatus.CREATED, ok.getStatusCode());
        assertFalse(prevCurrent.getIsCurrent());
    }

    @Test
    void marksService_blocksTeacherWhenSemesterLockedAndAuditsAdminOverride() {
        AcademicYear year = new AcademicYear();
        year.setId(1L);
        Semester locked = new Semester();
        locked.setId(5L);
        locked.setIsGradebookLocked(true);

        Marks mark = new Marks();
        mark.setId(77L);
        mark.setAcademicYear(year);
        mark.setSemester(1);
        mark.setMaxScore(BigDecimal.TEN);

        when(marksRepository.findById(77L)).thenReturn(Optional.of(mark));
        when(semesterRepository.findByAcademicYearIdAndTermNumber(1L, 1)).thenReturn(Optional.of(locked));
        when(marksRepository.save(any(Marks.class))).thenAnswer(inv -> inv.getArgument(0));

        ResponseStatusException lockedEx = assertThrows(ResponseStatusException.class, () ->
                marksService.updateSingleMark(77L, BigDecimal.valueOf(8.5), null, auth(50L, "gv", "TEACHER")));
        assertEquals(HttpStatus.LOCKED, lockedEx.getStatusCode());

        Marks updated = marksService.updateSingleMark(
                77L, BigDecimal.valueOf(9.0), null, auth(1L, "admin", "ADMIN"));
        assertEquals(BigDecimal.valueOf(9.0), updated.getScore());
        verify(auditLogService).record(eq("GRADEBOOK_OVERRIDE"), eq("Semester"), eq("5"), anyString());
    }
}
