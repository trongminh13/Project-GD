package com.school.backend.repository;

import com.school.backend.entity.TimetableSlot;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.stereotype.Repository;

import java.util.List;

@Repository
public interface TimetableSlotRepository extends JpaRepository<TimetableSlot, Long> {
    List<TimetableSlot> findBySchoolClassIdAndAcademicYearIsCurrentTrueOrderByDayOfWeekAscPeriodNumberAsc(Long classId);
    List<TimetableSlot> findByTeacherIdAndAcademicYearIsCurrentTrueOrderByDayOfWeekAscPeriodNumberAsc(Long teacherId);
    void deleteBySchoolClassIdAndAcademicYearIdAndDayOfWeek(Long classId, Long academicYearId, String dayOfWeek);
}
