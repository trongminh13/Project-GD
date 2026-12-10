package com.school.backend.repository;

import com.school.backend.entity.Student;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

import java.util.Collection;
import java.util.List;
import java.util.Optional;
import java.util.Set;

public interface StudentRepository extends JpaRepository<Student, Long> {
    Optional<Student> findByAdmissionNumber(String admissionNumber);
    Optional<Student> findByUserId(Long userId);
    List<Student> findBySchoolClassId(Long classId);
    List<Student> findByParentId(Long parentId);

    @Query("SELECT s.admissionNumber FROM Student s WHERE s.admissionNumber IN :admNos")
    Set<String> findExistingAdmissionNumbers(@Param("admNos") Collection<String> admNos);
}
