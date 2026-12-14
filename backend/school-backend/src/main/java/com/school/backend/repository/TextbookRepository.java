package com.school.backend.repository;

import com.school.backend.entity.Textbook;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.stereotype.Repository;

import java.util.List;

@Repository
public interface TextbookRepository extends JpaRepository<Textbook, Long> {
    List<Textbook> findByIsActiveTrueOrderByGradeLevelAscTitleAsc();

    List<Textbook> findByGradeLevelAndIsActiveTrueOrderByTitleAsc(Integer gradeLevel);

    List<Textbook> findByEducationLevelAndIsActiveTrueOrderByGradeLevelAscTitleAsc(String educationLevel);
}
