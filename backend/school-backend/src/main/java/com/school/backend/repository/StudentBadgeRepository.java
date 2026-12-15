package com.school.backend.repository;

import com.school.backend.entity.StudentBadge;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.stereotype.Repository;

import java.util.List;

@Repository
public interface StudentBadgeRepository extends JpaRepository<StudentBadge, Long> {
    List<StudentBadge> findByStudentIdOrderByAwardedAtDesc(Long studentId);

    boolean existsByStudentIdAndBadgeCode(Long studentId, String badgeCode);
}
