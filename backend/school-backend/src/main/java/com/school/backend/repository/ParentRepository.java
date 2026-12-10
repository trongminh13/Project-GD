package com.school.backend.repository;

import com.school.backend.config.BlindIndexHelper;
import com.school.backend.entity.Parent;
import org.springframework.data.jpa.repository.JpaRepository;

import java.util.List;
import java.util.Optional;

public interface ParentRepository extends JpaRepository<Parent, Long> {
    Optional<Parent> findByPhoneHash(String phoneHash);
    Optional<Parent> findByUserId(Long userId);
    List<Parent> findByPhoneHashIsNull();
    long countByPhoneHashIsNull();

    /**
     * Tra cứu an toàn theo SĐT qua HMAC-SHA256 Blind Index (tránh query trực tiếp cột AES-GCM Random IV).
     */
    default Optional<Parent> findByPhone(String phone) {
        String hash = BlindIndexHelper.hashPhoneStatic(phone);
        return hash != null ? findByPhoneHash(hash) : Optional.empty();
    }
}
