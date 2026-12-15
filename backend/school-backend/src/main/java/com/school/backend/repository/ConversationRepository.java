package com.school.backend.repository;

import com.school.backend.entity.Conversation;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.stereotype.Repository;

import java.util.List;
import java.util.Optional;

@Repository
public interface ConversationRepository extends JpaRepository<Conversation, Long> {
    List<Conversation> findByTeacherIdOrderByLastMessageAtDesc(Long teacherId);

    List<Conversation> findByParentIdOrderByLastMessageAtDesc(Long parentId);

    Optional<Conversation> findByTeacherIdAndParentIdAndStudentId(Long teacherId, Long parentId, Long studentId);
}
