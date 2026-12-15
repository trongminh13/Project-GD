package com.school.backend.controller;

import com.school.backend.payload.dto.StudentAttendanceDto;
import com.school.backend.payload.dto.StudentMarkDto;
import com.school.backend.payload.dto.StudentProfileDto;
import com.school.backend.payload.response.StudentMarkbookResponse;
import com.school.backend.repository.StudentRepository;
import com.school.backend.repository.TimetableSlotRepository;
import com.school.backend.security.services.UserDetailsImpl;
import com.school.backend.service.StudentPortalService;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.context.SecurityContextHolder;
import org.springframework.web.bind.annotation.*;

import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;

@RestController
@RequestMapping("/api/student-portal")
public class StudentPortalController {

    @Autowired
    private StudentPortalService studentPortalService;

    @Autowired(required = false)
    private StudentRepository studentRepository;

    @Autowired(required = false)
    private TimetableSlotRepository timetableSlotRepository;

    private Long getCurrentUserId() {
        UserDetailsImpl user = (UserDetailsImpl) SecurityContextHolder.getContext().getAuthentication().getPrincipal();
        return user.getId();
    }

    private String getCurrentUsername() {
        UserDetailsImpl user = (UserDetailsImpl) SecurityContextHolder.getContext().getAuthentication().getPrincipal();
        return user.getUsername();
    }

    @GetMapping("/profile")
    @PreAuthorize("hasAuthority('STUDENT')")
    public ResponseEntity<StudentProfileDto> getMyProfile() {
        return ResponseEntity.ok(studentPortalService.getProfileByUserId(getCurrentUserId()));
    }

    @GetMapping("/attendance")
    @PreAuthorize("hasAuthority('STUDENT')")
    public ResponseEntity<List<StudentAttendanceDto>> getMyAttendance(
            @RequestParam(required = false) Integer month,
            @RequestParam(required = false) Integer year) {
        return ResponseEntity.ok(studentPortalService.getAttendanceByUserId(getCurrentUserId(), month, year));
    }

    @GetMapping("/marks")
    @PreAuthorize("hasAuthority('STUDENT')")
    public ResponseEntity<List<StudentMarkDto>> getMyMarks() {
        return ResponseEntity.ok(studentPortalService.getMarksByUserId(getCurrentUserId()));
    }

    @GetMapping("/markbook")
    @PreAuthorize("hasAuthority('STUDENT')")
    public ResponseEntity<StudentMarkbookResponse> getMyMarkbook(
            @RequestParam(required = false) Long academicYearId) {
        return ResponseEntity.ok(studentPortalService.getMarkbookByUserId(
                getCurrentUserId(), academicYearId, getCurrentUsername()));
    }

    @GetMapping("/timetable")
    @PreAuthorize("hasAuthority('STUDENT')")
    public ResponseEntity<List<Map<String, Object>>> getMyTimetable() {
        if (studentRepository == null || timetableSlotRepository == null) {
            return ResponseEntity.ok(List.of());
        }
        return studentRepository.findByUserId(getCurrentUserId())
                .filter(s -> s.getSchoolClass() != null)
                .map(s -> timetableSlotRepository
                        .findBySchoolClassIdAndAcademicYearIsCurrentTrueOrderByDayOfWeekAscPeriodNumberAsc(
                                s.getSchoolClass().getId())
                        .stream()
                        .map(slot -> {
                            Map<String, Object> dto = new LinkedHashMap<>();
                            dto.put("id", slot.getId());
                            dto.put("dayOfWeek", slot.getDayOfWeek());
                            dto.put("periodNumber", slot.getPeriodNumber());
                            dto.put("subjectName", slot.getSubject() != null ? slot.getSubject().getName() : "Tiết trống");
                            dto.put("teacherName", slot.getTeacher() != null ? slot.getTeacher().getName() : null);
                            dto.put("room", slot.getRoom());
                            return dto;
                        })
                        .toList())
                .map(ResponseEntity::ok)
                .orElse(ResponseEntity.ok(List.of()));
    }
}
