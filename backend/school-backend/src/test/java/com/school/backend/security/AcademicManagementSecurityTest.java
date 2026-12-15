package com.school.backend.security;

import com.school.backend.controller.StudentController;
import com.school.backend.controller.SubjectController;
import com.school.backend.controller.TeachingAssignmentController;
import com.school.backend.entity.*;
import com.school.backend.repository.*;
import com.school.backend.service.StudentService;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.InjectMocks;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.web.server.ResponseStatusException;

import java.lang.reflect.Method;
import java.util.List;
import java.util.Map;
import java.util.Optional;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.*;

@ExtendWith(MockitoExtension.class)
class AcademicManagementSecurityTest {

    @Mock private SubjectRepository subjectRepository;
    @Mock private TeachingAssignmentRepository teachingAssignmentRepository;
    @Mock private TeacherRepository teacherRepository;
    @Mock private SchoolClassRepository schoolClassRepository;
    @Mock private AcademicYearRepository academicYearRepository;
    @Mock private SchoolAccessPolicy accessPolicy;

    @Mock private StudentService studentService;
    @Mock private GuardianStudentRepository guardianStudentRepository;
    @Mock private ParentRepository parentRepository;
    @Mock private StudentRepository studentRepository;

    @InjectMocks
    private SubjectController subjectController;

    @InjectMocks
    private TeachingAssignmentController teachingAssignmentController;

    @InjectMocks
    private StudentController studentController;

    @Test
    void subjectController_createUpdateDelete_enforcesAdminAndConflictChecks() throws NoSuchMethodException {
        Method createMethod = SubjectController.class.getMethod("createSubject", Map.class);
        Method deleteMethod = SubjectController.class.getMethod("deleteSubject", Long.class);
        assertEquals("hasAuthority('ADMIN')", createMethod.getAnnotation(PreAuthorize.class).value());
        assertEquals("hasAuthority('ADMIN')", deleteMethod.getAnnotation(PreAuthorize.class).value());

        when(subjectRepository.findByName("Toán nâng cao")).thenReturn(Optional.empty());
        when(subjectRepository.findByCode("MATH-ADV")).thenReturn(Optional.empty());
        when(subjectRepository.save(any(Subject.class))).thenAnswer(inv -> {
            Subject s = inv.getArgument(0);
            s.setId(10L);
            return s;
        });

        ResponseEntity<Subject> created = subjectController.createSubject(Map.of(
                "name", "Toán nâng cao",
                "code", "MATH-ADV"
        ));
        assertEquals(HttpStatus.CREATED, created.getStatusCode());
        assertEquals("Toán nâng cao", created.getBody().getName());

        Subject existing = new Subject();
        existing.setId(10L);
        existing.setName("Toán nâng cao");
        when(subjectRepository.findById(10L)).thenReturn(Optional.of(existing));
        when(teachingAssignmentRepository.existsBySubjectId(10L)).thenReturn(true);

        ResponseStatusException conflict = assertThrows(ResponseStatusException.class,
                () -> subjectController.deleteSubject(10L));
        assertEquals(HttpStatus.CONFLICT, conflict.getStatusCode());
        verify(subjectRepository, never()).delete(any());
    }

    @Test
    void teachingAssignmentController_createAndDelete_enforcesAdminAndDuplicateCheck() throws NoSuchMethodException {
        Method createMethod = TeachingAssignmentController.class.getMethod("createAssignment", Map.class);
        Method deleteMethod = TeachingAssignmentController.class.getMethod("deleteAssignment", Long.class);
        assertEquals("hasAuthority('ADMIN')", createMethod.getAnnotation(PreAuthorize.class).value());
        assertEquals("hasAuthority('ADMIN')", deleteMethod.getAnnotation(PreAuthorize.class).value());

        Teacher teacher = new Teacher();
        teacher.setId(1L);
        SchoolClass schoolClass = new SchoolClass();
        schoolClass.setId(2L);
        Subject subject = new Subject();
        subject.setId(3L);
        AcademicYear currentYear = new AcademicYear();
        currentYear.setId(4L);
        currentYear.setIsCurrent(true);

        when(teacherRepository.findById(1L)).thenReturn(Optional.of(teacher));
        when(schoolClassRepository.findById(2L)).thenReturn(Optional.of(schoolClass));
        when(subjectRepository.findById(3L)).thenReturn(Optional.of(subject));
        when(academicYearRepository.findByIsCurrentTrue()).thenReturn(Optional.of(currentYear));
        when(teachingAssignmentRepository.existsByTeacherIdAndSchoolClassIdAndSubjectIdAndAcademicYearId(
                1L, 2L, 3L, 4L)).thenReturn(false, true);
        when(teachingAssignmentRepository.save(any(TeachingAssignment.class))).thenAnswer(inv -> {
            TeachingAssignment ta = inv.getArgument(0);
            ta.setId(99L);
            return ta;
        });

        ResponseEntity<TeachingAssignment> created = teachingAssignmentController.createAssignment(Map.of(
                "teacherId", 1,
                "classId", 2,
                "subjectId", 3
        ));
        assertEquals(HttpStatus.CREATED, created.getStatusCode());
        assertEquals(99L, created.getBody().getId());

        ResponseStatusException duplicate = assertThrows(ResponseStatusException.class,
                () -> teachingAssignmentController.createAssignment(Map.of(
                        "teacherId", 1,
                        "classId", 2,
                        "subjectId", 3
                )));
        assertEquals(HttpStatus.CONFLICT, duplicate.getStatusCode());
    }

    @Test
    void studentController_linkAndUnlinkGuardian_supportsMultiWardAndBlocksDuplicates() throws NoSuchMethodException {
        Method linkMethod = StudentController.class.getMethod("linkGuardian", Long.class, Map.class);
        Method unlinkMethod = StudentController.class.getMethod("unlinkGuardian", Long.class, Long.class);
        assertEquals("hasAuthority('ADMIN')", linkMethod.getAnnotation(PreAuthorize.class).value());
        assertEquals("hasAuthority('ADMIN')", unlinkMethod.getAnnotation(PreAuthorize.class).value());

        Student ward1 = new Student();
        ward1.setId(101L);
        Student ward2 = new Student();
        ward2.setId(102L);
        Parent parent = new Parent();
        parent.setId(50L);
        parent.setName("Nguyễn Văn A");
        parent.setPhone("0901234567");

        when(studentRepository.findById(101L)).thenReturn(Optional.of(ward1));
        when(studentRepository.findById(102L)).thenReturn(Optional.of(ward2));
        when(parentRepository.findByPhone("0901234567")).thenReturn(Optional.of(parent));
        when(guardianStudentRepository.findByGuardianIdAndStudentId(50L, 101L)).thenReturn(Optional.empty());
        when(guardianStudentRepository.findByGuardianIdAndStudentId(50L, 102L)).thenReturn(Optional.empty());
        when(guardianStudentRepository.save(any(GuardianStudent.class))).thenAnswer(inv -> {
            GuardianStudent gs = inv.getArgument(0);
            gs.setId(gs.getStudent().getId() + 1000);
            return gs;
        });

        ResponseEntity<Map<String, Object>> link1 = studentController.linkGuardian(101L, Map.of(
                "guardianPhone", "0901234567",
                "relationship", "FATHER",
                "isPrimary", true
        ));
        ResponseEntity<Map<String, Object>> link2 = studentController.linkGuardian(102L, Map.of(
                "guardianPhone", "0901234567",
                "relationship", "FATHER",
                "isPrimary", true
        ));

        assertEquals(HttpStatus.CREATED, link1.getStatusCode());
        assertEquals(HttpStatus.CREATED, link2.getStatusCode());
        assertEquals("Nguyễn Văn A", link1.getBody().get("fullName"));

        GuardianStudent existingLink = new GuardianStudent();
        existingLink.setId(1101L);
        existingLink.setGuardian(parent);
        existingLink.setStudent(ward1);
        when(guardianStudentRepository.findByGuardianIdAndStudentId(50L, 101L))
                .thenReturn(Optional.of(existingLink));

        ResponseStatusException dup = assertThrows(ResponseStatusException.class,
                () -> studentController.linkGuardian(101L, Map.of("guardianPhone", "0901234567")));
        assertEquals(HttpStatus.CONFLICT, dup.getStatusCode());

        ResponseEntity<Map<String, String>> unlinked = studentController.unlinkGuardian(101L, 50L);
        assertEquals(HttpStatus.OK, unlinked.getStatusCode());
        verify(guardianStudentRepository).delete(existingLink);
    }
}
