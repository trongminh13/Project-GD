package com.school.backend.controller;

import com.fasterxml.jackson.databind.ObjectMapper;
import com.school.backend.entity.AcademicYear;
import com.school.backend.entity.Enrollment;
import com.school.backend.entity.SchoolClass;
import com.school.backend.entity.Student;
import com.school.backend.entity.User;
import com.school.backend.enums.Role;
import com.school.backend.payload.request.LoginRequest;
import com.school.backend.repository.AcademicYearRepository;
import com.school.backend.repository.EnrollmentRepository;
import com.school.backend.repository.SchoolClassRepository;
import com.school.backend.repository.StudentRepository;
import com.school.backend.repository.UserRepository;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.AutoConfigureMockMvc;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.http.MediaType;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.MvcResult;

import java.time.LocalDate;

import static org.hamcrest.Matchers.hasItem;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

@SpringBootTest
@AutoConfigureMockMvc
public class StudentAuthIntegrationTest {

    @Autowired
    private MockMvc mockMvc;

    @Autowired
    private ObjectMapper objectMapper;

    @Autowired
    private UserRepository userRepository;

    @Autowired
    private StudentRepository studentRepository;

    @Autowired
    private SchoolClassRepository schoolClassRepository;

    @Autowired
    private AcademicYearRepository academicYearRepository;

    @Autowired
    private EnrollmentRepository enrollmentRepository;

    @Autowired
    private PasswordEncoder passwordEncoder;

    @BeforeEach
    void ensureDemoStudentsExist() {
        AcademicYear currentYear = academicYearRepository.findByIsCurrentTrue().orElseGet(() -> {
            AcademicYear ay = new AcademicYear();
            ay.setName("2025-2026");
            ay.setStartDate(LocalDate.of(2025, 9, 5));
            ay.setEndDate(LocalDate.of(2026, 5, 31));
            ay.setIsCurrent(true);
            ay.setStatus("ACTIVE");
            return academicYearRepository.save(ay);
        });

        SchoolClass class1A = ensureClass("1", "A");
        SchoolClass class6A = ensureClass("6", "A");
        SchoolClass class10A = ensureClass("10", "A");

        ensureStudent("student01", "STU001", "Nguyễn Minh Anh", "01", class1A, currentYear);
        ensureStudent("student02", "STU002", "Trần Bảo Nam", "02", class6A, currentYear);
        ensureStudent("student03", "STU003", "Lê Hoàng Phúc", "03", class10A, currentYear);
    }

    private SchoolClass ensureClass(String grade, String section) {
        return schoolClassRepository.findByGradeAndSection(grade, section).orElseGet(() -> {
            SchoolClass sc = new SchoolClass();
            sc.setGrade(grade);
            sc.setSection(section);
            return schoolClassRepository.save(sc);
        });
    }

    private void ensureStudent(
            String username,
            String admissionNumber,
            String name,
            String rollNo,
            SchoolClass schoolClass,
            AcademicYear year) {
        User user = userRepository.findByUsername(username).orElseGet(() -> {
            User u = new User();
            u.setUsername(username);
            u.setPassword(passwordEncoder.encode("student123"));
            u.setRole(Role.STUDENT);
            u.setMustChangePassword(false);
            return userRepository.save(u);
        });
        if (!passwordEncoder.matches("student123", user.getPassword()) || Boolean.TRUE.equals(user.getMustChangePassword())) {
            user.setPassword(passwordEncoder.encode("student123"));
            user.setMustChangePassword(false);
            user = userRepository.save(user);
        }

        final User linkedUser = user;
        Student student = studentRepository.findByAdmissionNumber(admissionNumber)
                .or(() -> studentRepository.findByUserId(linkedUser.getId()))
                .orElseGet(() -> {
                    Student s = new Student();
                    s.setAdmissionNumber(admissionNumber);
                    s.setName(name);
                    s.setRollNo(rollNo);
                    s.setGender("Female");
                    s.setSchoolClass(schoolClass);
                    s.setUser(linkedUser);
                    return studentRepository.save(s);
                });
        student.setUser(linkedUser);
        student.setSchoolClass(schoolClass);
        student = studentRepository.save(student);

        if (enrollmentRepository.findByStudentIdAndAcademicYearId(student.getId(), year.getId()).isEmpty()) {
            Enrollment e = new Enrollment();
            e.setStudent(student);
            e.setSchoolClass(schoolClass);
            e.setAcademicYear(year);
            e.setEnrollmentDate(LocalDate.now());
            e.setStatus("ENROLLED");
            enrollmentRepository.save(e);
        }
    }

    @Test
    @DisplayName("TC-AUTH-STU-01: student01 (Cấp 1 Tiểu học) logs in and gets PRIMARY profile")
    void testStudent01LoginAndProfile() throws Exception {
        LoginRequest req = new LoginRequest();
        req.setUsername("student01");
        req.setPassword("student123");

        MvcResult result = mockMvc.perform(post("/api/auth/signin")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(req)))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.username").value("student01"))
                .andExpect(jsonPath("$.roles", hasItem("STUDENT")))
                .andReturn();

        String token = objectMapper.readTree(result.getResponse().getContentAsString()).get("token").asText();

        mockMvc.perform(get("/api/student-portal/profile")
                        .header("Authorization", "Bearer " + token))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.educationLevel").value("PRIMARY"))
                .andExpect(jsonPath("$.educationLevelName").value("Tiểu học"));
    }

    @Test
    @DisplayName("TC-AUTH-STU-02: student02 (Cấp 2 THCS) logs in and gets SECONDARY profile")
    void testStudent02LoginAndProfile() throws Exception {
        LoginRequest req = new LoginRequest();
        req.setUsername("student02");
        req.setPassword("student123");

        MvcResult result = mockMvc.perform(post("/api/auth/signin")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(req)))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.username").value("student02"))
                .andExpect(jsonPath("$.roles", hasItem("STUDENT")))
                .andReturn();

        String token = objectMapper.readTree(result.getResponse().getContentAsString()).get("token").asText();

        mockMvc.perform(get("/api/student-portal/profile")
                        .header("Authorization", "Bearer " + token))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.educationLevel").value("SECONDARY"))
                .andExpect(jsonPath("$.educationLevelName").value("THCS"));
    }

    @Test
    @DisplayName("TC-AUTH-STU-03: student03 (Cấp 3 THPT) logs in and gets HIGH_SCHOOL profile")
    void testStudent03LoginAndProfile() throws Exception {
        LoginRequest req = new LoginRequest();
        req.setUsername("student03");
        req.setPassword("student123");

        MvcResult result = mockMvc.perform(post("/api/auth/signin")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(req)))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.username").value("student03"))
                .andExpect(jsonPath("$.roles", hasItem("STUDENT")))
                .andReturn();

        String token = objectMapper.readTree(result.getResponse().getContentAsString()).get("token").asText();

        mockMvc.perform(get("/api/student-portal/profile")
                        .header("Authorization", "Bearer " + token))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.educationLevel").value("HIGH_SCHOOL"))
                .andExpect(jsonPath("$.educationLevelName").value("THPT"));
    }

    @Test
    @DisplayName("TC-AUTH-STU-04: Student can log in using admissionNumber STU002")
    void testStudentLoginViaAdmissionNumber() throws Exception {
        LoginRequest req = new LoginRequest();
        req.setUsername("STU002");
        req.setPassword("student123");

        mockMvc.perform(post("/api/auth/signin")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(req)))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.username").value("student02"))
                .andExpect(jsonPath("$.roles", hasItem("STUDENT")));
    }

    @Test
    @DisplayName("TC-MARKBOOK-STU-01: student01, student02, student03 can fetch their full Vietnamese markbook")
    void testStudentGetMyMarkbook() throws Exception {
        // student02 (THCS)
        LoginRequest req = new LoginRequest();
        req.setUsername("student02");
        req.setPassword("student123");

        MvcResult result = mockMvc.perform(post("/api/auth/signin")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(req)))
                .andExpect(status().isOk())
                .andReturn();

        String token = objectMapper.readTree(result.getResponse().getContentAsString()).get("token").asText();

        mockMvc.perform(get("/api/student-portal/markbook")
                        .header("Authorization", "Bearer " + token))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.educationLevel").value("SECONDARY"))
                .andExpect(jsonPath("$.studentName").isNotEmpty())
                .andExpect(jsonPath("$.subjects").isArray());

        // student01 (Tiểu học)
        req.setUsername("student01");
        result = mockMvc.perform(post("/api/auth/signin")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(req)))
                .andExpect(status().isOk())
                .andReturn();
        token = objectMapper.readTree(result.getResponse().getContentAsString()).get("token").asText();

        mockMvc.perform(get("/api/student-portal/markbook")
                        .header("Authorization", "Bearer " + token))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.educationLevel").value("PRIMARY"))
                .andExpect(jsonPath("$.studentName").isNotEmpty());

        // student03 (THPT)
        req.setUsername("student03");
        result = mockMvc.perform(post("/api/auth/signin")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(req)))
                .andExpect(status().isOk())
                .andReturn();
        token = objectMapper.readTree(result.getResponse().getContentAsString()).get("token").asText();

        mockMvc.perform(get("/api/student-portal/markbook")
                        .header("Authorization", "Bearer " + token))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.educationLevel").value("HIGH_SCHOOL"))
                .andExpect(jsonPath("$.studentName").isNotEmpty());
    }
}
