package com.school.backend.service;

import com.school.backend.entity.AcademicYear;
import com.school.backend.entity.Enrollment;
import com.school.backend.entity.GuardianStudent;
import com.school.backend.entity.Student;
import com.school.backend.repository.AcademicYearRepository;
import com.school.backend.repository.EnrollmentRepository;
import com.school.backend.repository.GuardianStudentRepository;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.LocalDate;
import java.util.List;

/**
 * Nguồn sự thật dùng chung cho Dual-Write:
 * mỗi học sinh tạo/cập nhật qua API, Bulk Import hay Data Migration đều được đồng bộ
 * sang bảng enrollments (năm học hiện tại) và guardian_students (liên hệ chính).
 */
@Service
@RequiredArgsConstructor
public class StudentRelationSyncService {

    private final AcademicYearRepository academicYearRepository;
    private final EnrollmentRepository enrollmentRepository;
    private final GuardianStudentRepository guardianStudentRepository;

    @Transactional(rollbackFor = Exception.class)
    public void syncStudent(Student student) {
        if (student == null || student.getId() == null) {
            return;
        }
        AcademicYear currentYear = student.getSchoolClass() != null ? resolveOrCreateCurrentAcademicYear() : null;
        syncOneWithYear(student, currentYear);
    }

    @Transactional(rollbackFor = Exception.class)
    public void syncBatch(List<Student> students) {
        if (students == null || students.isEmpty()) {
            return;
        }
        boolean hasClass = students.stream().anyMatch(s -> s != null && s.getSchoolClass() != null);
        AcademicYear currentYear = hasClass ? resolveOrCreateCurrentAcademicYear() : null;
        for (Student student : students) {
            syncOneWithYear(student, currentYear);
        }
    }

    private AcademicYear resolveOrCreateCurrentAcademicYear() {
        return academicYearRepository.findByIsCurrentTrue()
                .orElseGet(() -> {
                    AcademicYear fallback = new AcademicYear();
                    fallback.setName("2026-2027");
                    fallback.setStartDate(LocalDate.of(2026, 9, 1));
                    fallback.setEndDate(LocalDate.of(2027, 6, 30));
                    fallback.setIsCurrent(true);
                    return academicYearRepository.save(fallback);
                });
    }

    private void syncOneWithYear(Student student, AcademicYear currentYear) {
        if (student == null || student.getId() == null) {
            return;
        }

        if (student.getSchoolClass() != null && currentYear != null) {
            enrollmentRepository.findByStudentIdAndAcademicYearId(student.getId(), currentYear.getId())
                    .ifPresentOrElse(
                            existing -> {
                                existing.setSchoolClass(student.getSchoolClass());
                                enrollmentRepository.save(existing);
                            },
                            () -> {
                                Enrollment enrollment = new Enrollment();
                                enrollment.setStudent(student);
                                enrollment.setSchoolClass(student.getSchoolClass());
                                enrollment.setAcademicYear(currentYear);
                                enrollment.setEnrollmentDate(LocalDate.now());
                                enrollment.setStatus("ENROLLED");
                                enrollmentRepository.save(enrollment);
                            }
                    );
        }

        if (student.getParent() != null) {
            guardianStudentRepository.findByGuardianIdAndStudentId(student.getParent().getId(), student.getId())
                    .ifPresentOrElse(
                            existing -> {
                                existing.setIsPrimary(true);
                                guardianStudentRepository.save(existing);
                            },
                            () -> {
                                GuardianStudent gs = new GuardianStudent();
                                gs.setGuardian(student.getParent());
                                gs.setStudent(student);
                                gs.setRelationship("GUARDIAN");
                                gs.setIsPrimary(true);
                                guardianStudentRepository.save(gs);
                            }
                    );
        }
    }
}
