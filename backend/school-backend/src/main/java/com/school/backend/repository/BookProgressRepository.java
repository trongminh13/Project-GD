package com.school.backend.repository;

import com.school.backend.entity.BookProgress;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.stereotype.Repository;

import java.util.List;
import java.util.Optional;

@Repository
public interface BookProgressRepository extends JpaRepository<BookProgress, Long> {
    Optional<BookProgress> findByStudentIdAndTextbookId(Long studentId, Long textbookId);

    List<BookProgress> findByStudentId(Long studentId);
}
