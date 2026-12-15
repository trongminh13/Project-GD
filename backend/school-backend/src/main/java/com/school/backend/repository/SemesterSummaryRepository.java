package com.school.backend.repository;

import com.school.backend.entity.SemesterSummary;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.stereotype.Repository;

import java.util.List;
import java.util.Optional;

@Repository
public interface SemesterSummaryRepository extends JpaRepository<SemesterSummary, Long> {
    List<SemesterSummary> findByStudentIdOrderByAcademicYearIdDescTermScopeAsc(Long studentId);

    Optional<SemesterSummary> findByStudentIdAndAcademicYearIdAndTermScope(
            Long studentId, Long academicYearId, String termScope);
}
