package com.school.backend.repository;

import com.school.backend.config.BlindIndexHelper;
import com.school.backend.entity.Teacher;
import org.springframework.data.jpa.repository.JpaRepository;

import java.util.List;
import java.util.Optional;

public interface TeacherRepository extends JpaRepository<Teacher, Long> {
    Optional<Teacher> findByEmailHash(String emailHash);
    Optional<Teacher> findByUserId(Long userId);
    Optional<Teacher> findByUserUsername(String username);
    List<Teacher> findByEmailHashIsNull();
    long countByEmailHashIsNull();

    /**
     * Tra cứu an toàn theo email qua HMAC-SHA256 Blind Index (tránh query trực tiếp cột AES-GCM Random IV).
     */
    default Optional<Teacher> findByEmail(String email) {
        String hash = BlindIndexHelper.hashEmailStatic(email);
        return hash != null ? findByEmailHash(hash) : Optional.empty();
    }
}
