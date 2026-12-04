package com.school.backend.entity;

import com.school.backend.config.BlindIndexHelper;
import com.school.backend.util.EncryptedStringConverter;
import jakarta.persistence.*;
import lombok.Data;
import org.hibernate.annotations.CreationTimestamp;

import java.time.LocalDateTime;

@Data
@Entity
@Table(name = "parents")
public class Parent {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;

    @OneToOne
    @JoinColumn(name = "user_id", referencedColumnName = "id")
    private User user;

    @Column(nullable = false)
    private String name;

    @Convert(converter = EncryptedStringConverter.class)
    @Column(nullable = false)
    private String phone;

    // Blind index HMAC-SHA256 để tra cứu & kiểm soát UNIQUE khi phone được mã hóa AES-GCM
    @Column(name = "phone_hash", length = 64)
    private String phoneHash;

    @Convert(converter = EncryptedStringConverter.class)
    private String email;

    @Convert(converter = EncryptedStringConverter.class)
    @Column(columnDefinition = "TEXT")
    private String address;

    @CreationTimestamp
    @Column(name = "created_at", updatable = false)
    private LocalDateTime createdAt;

    @PrePersist
    @PreUpdate
    private void syncPhoneHash() {
        String computed = BlindIndexHelper.hashPhoneStatic(this.phone);
        if (computed != null) {
            this.phoneHash = computed;
        }
    }
}
