package com.school.backend.repository;

import com.school.backend.entity.BookNote;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.stereotype.Repository;

import java.util.List;
import java.util.Optional;

@Repository
public interface BookNoteRepository extends JpaRepository<BookNote, Long> {
    List<BookNote> findByStudentIdAndTextbookIdOrderByPageNumberAscCreatedAtDesc(Long studentId, Long textbookId);

    Optional<BookNote> findByIdAndStudentId(Long id, Long studentId);
}
