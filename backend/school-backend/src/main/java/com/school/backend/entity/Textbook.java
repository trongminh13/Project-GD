package com.school.backend.entity;

import jakarta.persistence.*;
import lombok.Data;
import org.hibernate.annotations.CreationTimestamp;
import org.hibernate.annotations.UpdateTimestamp;

import java.time.LocalDateTime;

@Data
@Entity
@Table(name = "textbooks")
public class Textbook {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;

    @Column(nullable = false, length = 255)
    private String title;

    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "subject_id")
    private Subject subject;

    @Column(name = "subject_name", nullable = false, length = 120)
    private String subjectName;

    @Column(name = "grade_level", nullable = false)
    private Integer gradeLevel;

    @Column(name = "education_level", nullable = false, length = 20)
    private String educationLevel;

    @Column(length = 180)
    private String publisher;

    @Column(name = "series_name", length = 120)
    private String seriesName;

    @Column(name = "page_count", nullable = false)
    private Integer pageCount = 1;

    @Column(name = "file_url", columnDefinition = "TEXT")
    private String fileUrl;

    @Column(name = "gcs_object_key", columnDefinition = "TEXT")
    private String gcsObjectKey;

    @Column(name = "cover_image_url", columnDefinition = "TEXT")
    private String coverImageUrl;

    @Column(name = "file_size_label", length = 40)
    private String fileSizeLabel;

    @Column(name = "is_active", nullable = false)
    private Boolean isActive = true;

    @CreationTimestamp
    @Column(name = "created_at", updatable = false)
    private LocalDateTime createdAt;

    @UpdateTimestamp
    @Column(name = "updated_at")
    private LocalDateTime updatedAt;
}
