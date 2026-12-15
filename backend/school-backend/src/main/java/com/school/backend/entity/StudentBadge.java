package com.school.backend.entity;

import jakarta.persistence.*;
import lombok.Data;
import org.hibernate.annotations.CreationTimestamp;

import java.time.LocalDateTime;

@Data
@Entity
@Table(name = "student_badges", uniqueConstraints = {
        @UniqueConstraint(columnNames = {"student_id", "badge_code"})
})
public class StudentBadge {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;

    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "student_id", nullable = false)
    private Student student;

    @Column(name = "badge_code", nullable = false, length = 60)
    private String badgeCode;

    @Column(nullable = false, length = 150)
    private String title;

    @Column(length = 255)
    private String description;

    @CreationTimestamp
    @Column(name = "awarded_at", updatable = false)
    private LocalDateTime awardedAt;
}
