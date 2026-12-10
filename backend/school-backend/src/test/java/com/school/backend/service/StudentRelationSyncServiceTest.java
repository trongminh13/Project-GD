package com.school.backend.service;

import com.school.backend.entity.*;
import com.school.backend.repository.AcademicYearRepository;
import com.school.backend.repository.EnrollmentRepository;
import com.school.backend.repository.GuardianStudentRepository;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.ArgumentCaptor;
import org.mockito.InjectMocks;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;

import java.util.Collections;
import java.util.List;
import java.util.Optional;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.*;

@ExtendWith(MockitoExtension.class)
@DisplayName("UNIT: StudentRelationSyncService Dual-Write & Class Transfer Tests")
class StudentRelationSyncServiceTest {

    @Mock
    private AcademicYearRepository academicYearRepository;

    @Mock
    private EnrollmentRepository enrollmentRepository;

    @Mock
    private GuardianStudentRepository guardianStudentRepository;

    @InjectMocks
    private StudentRelationSyncService syncService;

    @Test
    void syncStudent_createsEnrollmentAndGuardianStudentWhenMissing() {
        AcademicYear year = new AcademicYear();
        year.setId(1L);
        year.setIsCurrent(true);

        SchoolClass class1A = new SchoolClass();
        class1A.setId(10L);

        Parent parent = new Parent();
        parent.setId(20L);

        Student student = new Student();
        student.setId(100L);
        student.setSchoolClass(class1A);
        student.setParent(parent);

        when(academicYearRepository.findByIsCurrentTrue()).thenReturn(Optional.of(year));
        when(enrollmentRepository.findByStudentIdAndAcademicYearId(100L, 1L)).thenReturn(Optional.empty());
        when(guardianStudentRepository.findByGuardianIdAndStudentId(20L, 100L)).thenReturn(Optional.empty());

        syncService.syncStudent(student);

        ArgumentCaptor<Enrollment> enrCap = ArgumentCaptor.forClass(Enrollment.class);
        verify(enrollmentRepository).save(enrCap.capture());
        assertEquals(class1A, enrCap.getValue().getSchoolClass());
        assertEquals(year, enrCap.getValue().getAcademicYear());
        assertEquals("ENROLLED", enrCap.getValue().getStatus());

        ArgumentCaptor<GuardianStudent> gsCap = ArgumentCaptor.forClass(GuardianStudent.class);
        verify(guardianStudentRepository).save(gsCap.capture());
        assertEquals(parent, gsCap.getValue().getGuardian());
        assertEquals("GUARDIAN", gsCap.getValue().getRelationship());
        assertTrue(gsCap.getValue().getIsPrimary());
    }

    @Test
    void syncStudent_updatesExistingEnrollmentWhenStudentChangesClass() {
        AcademicYear year = new AcademicYear();
        year.setId(1L);

        SchoolClass oldClass = new SchoolClass();
        oldClass.setId(10L);
        SchoolClass newClass = new SchoolClass();
        newClass.setId(11L);

        Enrollment existingEnrollment = new Enrollment();
        existingEnrollment.setId(500L);
        existingEnrollment.setSchoolClass(oldClass);
        existingEnrollment.setAcademicYear(year);

        Parent parent = new Parent();
        parent.setId(20L);
        GuardianStudent existingLink = new GuardianStudent();
        existingLink.setId(600L);
        existingLink.setIsPrimary(false);

        Student student = new Student();
        student.setId(100L);
        student.setSchoolClass(newClass);
        student.setParent(parent);

        when(academicYearRepository.findByIsCurrentTrue()).thenReturn(Optional.of(year));
        when(enrollmentRepository.findByStudentIdAndAcademicYearId(100L, 1L)).thenReturn(Optional.of(existingEnrollment));
        when(guardianStudentRepository.findByGuardianIdAndStudentId(20L, 100L)).thenReturn(Optional.of(existingLink));

        syncService.syncStudent(student);

        verify(enrollmentRepository).save(existingEnrollment);
        assertEquals(newClass, existingEnrollment.getSchoolClass());
        verify(guardianStudentRepository).save(existingLink);
        assertTrue(existingLink.getIsPrimary());
    }

    @Test
    void syncBatch_resolvesAcademicYearOnceAndCreatesFallbackWhenAbsent() {
        AcademicYear fallbackYear = new AcademicYear();
        fallbackYear.setId(2L);

        SchoolClass classA = new SchoolClass();
        classA.setId(10L);

        Student s1 = new Student();
        s1.setId(101L);
        s1.setSchoolClass(classA);

        Student s2 = new Student();
        s2.setId(102L);
        s2.setSchoolClass(classA);

        when(academicYearRepository.findByIsCurrentTrue()).thenReturn(Optional.empty());
        when(academicYearRepository.save(any(AcademicYear.class))).thenReturn(fallbackYear);

        syncService.syncBatch(List.of(s1, s2));

        verify(academicYearRepository, times(1)).findByIsCurrentTrue();
        verify(academicYearRepository, times(1)).save(any(AcademicYear.class));
        verify(enrollmentRepository, times(2)).save(any(Enrollment.class));
        verifyNoInteractions(guardianStudentRepository);
    }

    @Test
    void syncStudentAndBatch_ignoreNullOrUnsavedStudents() {
        syncService.syncStudent(null);
        syncService.syncStudent(new Student());
        syncService.syncBatch(Collections.emptyList());
        syncService.syncBatch(null);

        verifyNoInteractions(academicYearRepository, enrollmentRepository, guardianStudentRepository);
    }
}
