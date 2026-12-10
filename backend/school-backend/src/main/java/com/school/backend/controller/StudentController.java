package com.school.backend.controller;

import com.school.backend.entity.Student;
import com.school.backend.payload.request.StudentCreateRequest;
import com.school.backend.security.SchoolAccessPolicy;
import com.school.backend.service.StudentService;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.PageRequest;
import org.springframework.data.domain.Pageable;
import org.springframework.data.domain.Sort;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.web.bind.annotation.*;

import java.util.List;
import java.util.Map;

import org.springframework.security.core.Authentication;
import org.springframework.security.core.context.SecurityContextHolder;

@CrossOrigin(origins = "*", maxAge = 3600)
@RestController
@RequestMapping("/api/students")
public class StudentController {

    @Autowired
    private StudentService studentService;

    @Autowired
    private SchoolAccessPolicy accessPolicy;

    @GetMapping
    @PreAuthorize("hasAuthority('ADMIN') or hasAuthority('TEACHER')")
    public Page<Student> getAllStudents(
            @RequestParam(defaultValue = "0") int page,
            @RequestParam(defaultValue = "20") int size,
            @RequestParam(defaultValue = "id") String sortBy,
            @RequestParam(defaultValue = "asc") String sortDir) {

        Sort sort = sortDir.equalsIgnoreCase("desc")
                ? Sort.by(sortBy).descending()
                : Sort.by(sortBy).ascending();
        Pageable pageable = PageRequest.of(page, size, sort);
        return studentService.getAllStudents(pageable);
    }

    @GetMapping("/my-wards")
    @PreAuthorize("hasAuthority('PARENT')")
    public ResponseEntity<List<Student>> getMyWards() {
        Authentication auth = SecurityContextHolder.getContext().getAuthentication();
        List<Student> wards = studentService.getMyWards(auth.getName());
        return ResponseEntity.ok(wards);
    }

    // IDOR Protection: PARENT chỉ dùng /my-wards; TEACHER chỉ xem được học sinh thuộc lớp mình chủ nhiệm/giảng dạy.
    @GetMapping("/{id}")
    @PreAuthorize("hasAuthority('ADMIN') or hasAuthority('TEACHER')")
    public ResponseEntity<Student> getStudentById(@PathVariable Long id, Authentication auth) {
        Student student = accessPolicy.verifyCanAccessStudent(auth, id);
        return ResponseEntity.ok(student);
    }

    @PostMapping
    @PreAuthorize("hasAuthority('ADMIN')")
    public ResponseEntity<Student> createStudent(@RequestBody StudentCreateRequest request) {
        Student created = studentService.createStudentFromRequest(request);
        return ResponseEntity.ok(created);
    }

    @DeleteMapping("/cleanup-duplicates")
    @PreAuthorize("hasAuthority('ADMIN')")
    public ResponseEntity<Map<String, Object>> cleanupDuplicates() {
        int deleted = studentService.cleanupDuplicates();
        Map<String, Object> result = new java.util.HashMap<>();
        result.put("deletedCount", deleted);
        result.put("message", "Removed " + deleted + " duplicate student records.");
        return ResponseEntity.ok(result);
    }

    @DeleteMapping("/{id}")
    @PreAuthorize("hasAuthority('ADMIN')")
    public ResponseEntity<Void> deleteStudent(@PathVariable Long id) {
        studentService.deleteStudent(id);
        return ResponseEntity.ok().build();
    }
}
