package com.school.backend.repository;

import com.school.backend.entity.Semester;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.stereotype.Repository;

import java.util.List;
import java.util.Optional;

@Repository
public interface SemesterRepository extends JpaRepository<Semester, Long> {
    List<Semester> findByAcademicYearIdOrderByTermNumberAsc(Long academicYearId);

    Optional<Semester> findByAcademicYearIdAndTermNumber(Long academicYearId, Integer termNumber);

    Optional<Semester> findByIsCurrentTrue();
}
