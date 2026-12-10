package com.school.backend.controller;

import com.fasterxml.jackson.databind.ObjectMapper;
import com.school.backend.entity.AcademicYear;
import com.school.backend.entity.SchoolClass;
import com.school.backend.entity.Subject;
import com.school.backend.entity.Teacher;
import com.school.backend.entity.TeachingAssignment;
import com.school.backend.entity.User;
import com.school.backend.enums.Role;
import com.school.backend.payload.dto.ProfileDto;
import com.school.backend.repository.AcademicYearRepository;
import com.school.backend.repository.SchoolClassRepository;
import com.school.backend.repository.SubjectRepository;
import com.school.backend.repository.TeacherRepository;
import com.school.backend.repository.TeachingAssignmentRepository;
import com.school.backend.repository.UserRepository;
import com.school.backend.security.jwt.JwtUtils;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.AutoConfigureMockMvc;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.http.MediaType;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.test.web.servlet.MockMvc;

import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

@SpringBootTest
@AutoConfigureMockMvc
public class TeacherMeAndProfileControllerTest {

    @Autowired
    private MockMvc mockMvc;

    @Autowired
    private UserRepository userRepository;

    @Autowired
    private TeacherRepository teacherRepository;

    @Autowired
    private SchoolClassRepository classRepository;

    @Autowired
    private SubjectRepository subjectRepository;

    @Autowired
    private AcademicYearRepository academicYearRepository;

    @Autowired
    private TeachingAssignmentRepository teachingAssignmentRepository;

    @Autowired
    private PasswordEncoder passwordEncoder;

    @Autowired
    private JwtUtils jwtUtils;

    @Autowired
    private ObjectMapper objectMapper;

    private User dummyUser;
    private User teacherUser;
    private User studentUser;
    private Teacher teacher;
    private SchoolClass schoolClass;
    private Subject subject;
    private AcademicYear currentYear;
    private boolean createdAcademicYear;
    private TeachingAssignment assignment;

    @BeforeEach
    void setUp() {
        cleanUp();

        // Tạo User phụ để đảm bảo teacherUser.id != teacher.id khi test
        dummyUser = new User();
        dummyUser.setUsername("DUMMY_TME_OFFSET");
        dummyUser.setPassword(passwordEncoder.encode("Password@123"));
        dummyUser.setRole(Role.STUDENT);
        dummyUser = userRepository.save(dummyUser);

        teacherUser = new User();
        teacherUser.setUsername("TCH_ME_TEST");
        teacherUser.setPassword(passwordEncoder.encode("Password@123"));
        teacherUser.setRole(Role.TEACHER);
        teacherUser.setMustChangePassword(false);
        teacherUser = userRepository.save(teacherUser);

        studentUser = new User();
        studentUser.setUsername("STU_ME_TEST");
        studentUser.setPassword(passwordEncoder.encode("Password@123"));
        studentUser.setRole(Role.STUDENT);
        studentUser.setMustChangePassword(false);
        studentUser = userRepository.save(studentUser);

        teacher = new Teacher();
        teacher.setUser(teacherUser);
        teacher.setName("Cô Lê Thu Hà Test");
        teacher.setEmail("tch_me_test@school.edu.vn");
        teacher.setPhone("0912345678");
        teacher.setSubjectSpecialization("Toán");
        teacher = teacherRepository.save(teacher);

        schoolClass = classRepository.findByGradeAndSection("98", "TME").orElseGet(() -> {
            SchoolClass sc = new SchoolClass();
            sc.setGrade("98");
            sc.setSection("TME");
            sc.setHomeroomTeacher(teacher);
            return classRepository.save(sc);
        });

        subject = subjectRepository.findByName("Toán Test TME").orElseGet(() -> {
            Subject s = new Subject();
            s.setName("Toán Test TME");
            s.setCode("TOAN_TME");
            return subjectRepository.save(s);
        });

        currentYear = academicYearRepository.findByIsCurrentTrue().orElseGet(() -> {
            createdAcademicYear = true;
            AcademicYear ay = new AcademicYear();
            ay.setName("2098-2099-TME");
            ay.setStartDate(java.time.LocalDate.of(2098, 9, 5));
            ay.setEndDate(java.time.LocalDate.of(2099, 5, 31));
            ay.setIsCurrent(true);
            return academicYearRepository.save(ay);
        });

        assignment = new TeachingAssignment();
        assignment.setTeacher(teacher);
        assignment.setSchoolClass(schoolClass);
        assignment.setSubject(subject);
        assignment.setAcademicYear(currentYear);
        assignment = teachingAssignmentRepository.save(assignment);
    }

    @AfterEach
    void tearDown() {
        cleanUp();
    }

    private void cleanUp() {
        if (assignment != null && assignment.getId() != null) {
            teachingAssignmentRepository.findById(assignment.getId()).ifPresent(teachingAssignmentRepository::delete);
            assignment = null;
        }
        classRepository.findByGradeAndSection("98", "TME").ifPresent(sc -> {
            sc.setHomeroomTeacher(null);
            sc.setClassTeacher(null);
            classRepository.save(sc);
            classRepository.delete(sc);
        });
        subjectRepository.findByName("Toán Test TME").ifPresent(subjectRepository::delete);
        if (createdAcademicYear && currentYear != null && currentYear.getId() != null) {
            academicYearRepository.findById(currentYear.getId()).ifPresent(academicYearRepository::delete);
            createdAcademicYear = false;
        }
        teacherRepository.findByUserUsername("TCH_ME_TEST").ifPresent(teacherRepository::delete);
        userRepository.findByUsername("TCH_ME_TEST").ifPresent(userRepository::delete);
        userRepository.findByUsername("STU_ME_TEST").ifPresent(userRepository::delete);
        userRepository.findByUsername("DUMMY_TME_OFFSET").ifPresent(userRepository::delete);
    }

    @Test
    @DisplayName("GET /api/teachers/me returns real Teacher entity matching authenticated username")
    void testGetMyTeacherProfile_ReturnsTeacherEntity() throws Exception {
        String token = jwtUtils.generateTokenFromUsername(teacherUser.getUsername());

        mockMvc.perform(get("/api/teachers/me")
                        .header("Authorization", "Bearer " + token))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.id").value(teacher.getId()))
                .andExpect(jsonPath("$.name").value("Cô Lê Thu Hà Test"))
                .andExpect(jsonPath("$.email").value("tch_me_test@school.edu.vn"));
    }

    @Test
    @DisplayName("GET /api/teaching-assignments/me resolves Teacher by JWT even when user.id != teacher.id")
    void testGetMyAssignments_ResolvesByJwt() throws Exception {
        String token = jwtUtils.generateTokenFromUsername(teacherUser.getUsername());

        mockMvc.perform(get("/api/teaching-assignments/me")
                        .header("Authorization", "Bearer " + token))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$[0].schoolClass.id").value(schoolClass.getId()))
                .andExpect(jsonPath("$[0].subject.name").value("Toán Test TME"));
    }

    @Test
    @DisplayName("GET and PUT /api/profile for TEACHER reads and updates real Teacher record")
    void testTeacherProfileGetAndPut() throws Exception {
        String token = jwtUtils.generateTokenFromUsername(teacherUser.getUsername());

        mockMvc.perform(get("/api/profile")
                        .header("Authorization", "Bearer " + token))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.role").value("TEACHER"))
                .andExpect(jsonPath("$.name").value("Cô Lê Thu Hà Test"))
                .andExpect(jsonPath("$.phone").value("0912345678"))
                .andExpect(jsonPath("$.email").value("tch_me_test@school.edu.vn"));

        ProfileDto updateReq = new ProfileDto();
        updateReq.setName("Cô Lê Thu Hà Updated");
        updateReq.setPhone("0988777666");

        mockMvc.perform(put("/api/profile")
                        .header("Authorization", "Bearer " + token)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(updateReq)))
                .andExpect(status().isOk());

        mockMvc.perform(get("/api/profile")
                        .header("Authorization", "Bearer " + token))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.name").value("Cô Lê Thu Hà Updated"))
                .andExpect(jsonPath("$.phone").value("0988777666"));
    }

    @Test
    @DisplayName("STUDENT role cannot access /api/teachers/me or /api/teaching-assignments/me")
    void testStudentAccessForbidden() throws Exception {
        String studentToken = jwtUtils.generateTokenFromUsername(studentUser.getUsername());

        mockMvc.perform(get("/api/teachers/me")
                        .header("Authorization", "Bearer " + studentToken))
                .andExpect(status().isForbidden());

        mockMvc.perform(get("/api/teaching-assignments/me")
                        .header("Authorization", "Bearer " + studentToken))
                .andExpect(status().isForbidden());
    }

    @Test
    @DisplayName("PUT /api/profile returns 404 when Teacher profile record is missing")
    void testTeacherProfilePutNotFoundWhenNoTeacherRecord() throws Exception {
        User orphanTeacherUser = new User();
        orphanTeacherUser.setUsername("orphan_teacher_user");
        orphanTeacherUser.setPassword(passwordEncoder.encode("secret123"));
        orphanTeacherUser.setRole(Role.TEACHER);
        orphanTeacherUser = userRepository.save(orphanTeacherUser);

        try {
            String token = jwtUtils.generateTokenFromUsername(orphanTeacherUser.getUsername());

            ProfileDto updateReq = new ProfileDto();
            updateReq.setName("Ghost Teacher");

            mockMvc.perform(put("/api/profile")
                            .header("Authorization", "Bearer " + token)
                            .contentType(MediaType.APPLICATION_JSON)
                            .content(objectMapper.writeValueAsString(updateReq)))
                    .andExpect(status().isNotFound())
                    .andExpect(jsonPath("$.message").value("Error: Teacher profile not found for user."));
        } finally {
            userRepository.delete(orphanTeacherUser);
        }
    }
}
