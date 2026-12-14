package com.school.backend.entity;

import jakarta.persistence.*;
import lombok.Data;
import org.hibernate.annotations.CreationTimestamp;
import org.hibernate.annotations.UpdateTimestamp;

import java.math.BigDecimal;
import java.time.LocalDateTime;

@Data
@Entity
@Table(name = "semester_summaries", uniqueConstraints = {
        @UniqueConstraint(columnNames = {"student_id", "academic_year_id", "term_scope"})
})
public class SemesterSummary {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;

    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "student_id", nullable = false)
    private Student student;

    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "academic_year_id", nullable = false)
    private AcademicYear academicYear;

    @Column(name = "term_scope", nullable = false, length = 16)
    private String termScope;

    @Column(name = "conduct_rating", length = 30)
    private String conductRating;

    @Column(name = "academic_rating", length = 30)
    private String academicRating;

    @Column(precision = 4, scale = 2)
    private BigDecimal gpa;

    @Column(name = "award_title", length = 120)
    private String awardTitle;

    private Boolean promoted;

    @Column(name = "homeroom_comment", columnDefinition = "TEXT")
    private String homeroomComment;

    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "evaluated_by_teacher_id")
    private Teacher evaluatedByTeacher;

    @CreationTimestamp
    @Column(name = "created_at", updatable = false)
    private LocalDateTime createdAt;

    @UpdateTimestamp
    @Column(name = "updated_at")
    private LocalDateTime updatedAt;
}
