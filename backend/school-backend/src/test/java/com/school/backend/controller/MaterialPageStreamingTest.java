package com.school.backend.controller;

import com.school.backend.entity.*;
import com.school.backend.enums.Role;
import com.school.backend.repository.*;
import com.school.backend.security.jwt.JwtUtils;
import com.school.backend.service.MaterialBlobStore;
import org.apache.pdfbox.pdmodel.PDDocument;
import org.apache.pdfbox.pdmodel.PDPage;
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

import java.io.ByteArrayOutputStream;
import java.nio.file.Files;
import java.nio.file.Path;
import java.nio.file.Paths;
import java.time.LocalDate;

import static org.hamcrest.Matchers.is;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.*;

@SpringBootTest
@AutoConfigureMockMvc
public class MaterialPageStreamingTest {

    @Autowired
    private MockMvc mockMvc;

    @Autowired
    private JwtUtils jwtUtils;

    @Autowired
    private PasswordEncoder passwordEncoder;

    @Autowired
    private UserRepository userRepository;

    @Autowired
    private StudentRepository studentRepository;

    @Autowired
    private TeacherRepository teacherRepository;

    @Autowired
    private SchoolClassRepository classRepository;

    @Autowired
    private AcademicYearRepository academicYearRepository;

    @Autowired
    private EnrollmentRepository enrollmentRepository;

    @Autowired
    private SubjectRepository subjectRepository;

    @Autowired
    private MaterialRepository materialRepository;

    @Autowired
    private MaterialFileRepository materialFileRepository;

    @Autowired
    private MaterialClassRepository materialClassRepository;

    @Autowired
    private MaterialBlobStore materialBlobStore;

    private static final String TEST_PREFIX = "test_stream_";
    private static final String TEST_PDF_NAME = "test_stream_sample.pdf";
    private static final int TEST_PDF_PAGES = 3;

    private User userStudentA;
    private User userStudentB;
    private Student studentA;
    private Student studentB;
    private Teacher teacher;
    private SchoolClass classA;
    private SchoolClass classB;
    private AcademicYear academicYear;
    private Subject mathSubject;
    private Material material;
    private MaterialFile materialFile;

    private static byte[] createPdfWithPages(int pageCount) throws Exception {
        try (PDDocument document = new PDDocument();
             ByteArrayOutputStream output = new ByteArrayOutputStream()) {
            for (int i = 0; i < pageCount; i++) {
                document.addPage(new PDPage());
            }
            document.save(output);
            return output.toByteArray();
        }
    }

    @BeforeEach
    void setUp() throws Exception {
        cleanUp();

        academicYear = academicYearRepository.findByIsCurrentTrue().orElseGet(() -> {
            AcademicYear year = new AcademicYear();
            year.setName(TEST_PREFIX + "AY");
            year.setStartDate(LocalDate.of(2026, 9, 1));
            year.setEndDate(LocalDate.of(2027, 6, 30));
            year.setIsCurrent(true);
            year.setStatus("ACTIVE");
            return academicYearRepository.save(year);
        });

        mathSubject = subjectRepository.findByName("Toán").orElseGet(() -> {
            Subject subject = new Subject();
            subject.setName("Toán");
            return subjectRepository.save(subject);
        });

        User teacherUser = new User();
        teacherUser.setUsername(TEST_PREFIX + "teacher");
        teacherUser.setPassword(passwordEncoder.encode("secret"));
        teacherUser.setRole(Role.TEACHER);
        teacherUser = userRepository.save(teacherUser);

        teacher = new Teacher();
        teacher.setUser(teacherUser);
        teacher.setName("Cô Thu Hà Test");
        teacher.setEmail(TEST_PREFIX + "teacher@school.edu");
        teacher.setPhone("0988776655");
        teacher = teacherRepository.save(teacher);

        classA = new SchoolClass();
        classA.setGrade("1");
        classA.setSection(TEST_PREFIX + "A");
        classA.setHomeroomTeacher(teacher);
        classA = classRepository.save(classA);

        classB = new SchoolClass();
        classB.setGrade("1");
        classB.setSection(TEST_PREFIX + "B");
        classB = classRepository.save(classB);

        userStudentA = new User();
        userStudentA.setUsername(TEST_PREFIX + "studentA");
        userStudentA.setPassword(passwordEncoder.encode("secret"));
        userStudentA.setRole(Role.STUDENT);
        userStudentA = userRepository.save(userStudentA);

        studentA = new Student();
        studentA.setUser(userStudentA);
        studentA.setName("Học sinh A");
        studentA.setAdmissionNumber(TEST_PREFIX + "ADM_A");
        studentA.setRollNo("01");
        studentA.setSchoolClass(classA);
        studentA = studentRepository.save(studentA);

        Enrollment enrollmentA = new Enrollment();
        enrollmentA.setStudent(studentA);
        enrollmentA.setSchoolClass(classA);
        enrollmentA.setAcademicYear(academicYear);
        enrollmentRepository.save(enrollmentA);

        userStudentB = new User();
        userStudentB.setUsername(TEST_PREFIX + "studentB");
        userStudentB.setPassword(passwordEncoder.encode("secret"));
        userStudentB.setRole(Role.STUDENT);
        userStudentB = userRepository.save(userStudentB);

        studentB = new Student();
        studentB.setUser(userStudentB);
        studentB.setName("Học sinh B");
        studentB.setAdmissionNumber(TEST_PREFIX + "ADM_B");
        studentB.setRollNo("02");
        studentB.setSchoolClass(classB);
        studentB = studentRepository.save(studentB);

        Enrollment enrollmentB = new Enrollment();
        enrollmentB.setStudent(studentB);
        enrollmentB.setSchoolClass(classB);
        enrollmentB.setAcademicYear(academicYear);
        enrollmentRepository.save(enrollmentB);

        material = new Material();
        material.setTitle("SGK Toán 1 Test Stream");
        material.setStatus("PUBLISHED");
        material.setSubject(mathSubject);
        material.setCreatedByTeacher(teacher);
        material = materialRepository.save(material);

        materialFile = new MaterialFile();
        materialFile.setMaterial(material);
        materialFile.setFileName(TEST_PDF_NAME);
        materialFile.setFileUrl("uploads/materials/" + TEST_PDF_NAME);
        materialFile.setPageCount(TEST_PDF_PAGES);
        materialFile.setVersion(1);
        materialFile = materialFileRepository.save(materialFile);

        materialBlobStore.saveRawPdf(
                materialFile.getId(),
                materialFile.getEducationLevel(),
                materialFile.getFileName(),
                createPdfWithPages(TEST_PDF_PAGES));

        MaterialClass materialClass = new MaterialClass();
        materialClass.setMaterial(material);
        materialClass.setSchoolClass(classA);
        materialClassRepository.save(materialClass);
    }

    @AfterEach
    void tearDown() {
        cleanUp();
    }

    private void cleanUp() {
        materialRepository.findAll().stream()
                .filter(item -> "SGK Toán 1 Test Stream".equals(item.getTitle()))
                .forEach(item -> {
                    materialClassRepository.deleteAll(
                            materialClassRepository.findByMaterialId(item.getId()));

                    materialFileRepository.findByMaterialId(item.getId()).forEach(file -> {
                        materialBlobStore.deleteFileBlobs(
                                file.getId(),
                                file.getEducationLevel());
                        materialFileRepository.delete(file);
                    });

                    materialFileRepository.flush();
                    materialRepository.delete(item);
                    materialRepository.flush();
                });

        studentRepository.findByAdmissionNumber(TEST_PREFIX + "ADM_A").ifPresent(student -> {
            enrollmentRepository.deleteAll(
                    enrollmentRepository.findByStudentId(student.getId()));
            studentRepository.delete(student);
            studentRepository.flush();
        });

        studentRepository.findByAdmissionNumber(TEST_PREFIX + "ADM_B").ifPresent(student -> {
            enrollmentRepository.deleteAll(
                    enrollmentRepository.findByStudentId(student.getId()));
            studentRepository.delete(student);
            studentRepository.flush();
        });

        classRepository.findAll().stream()
                .filter(schoolClass ->
                        (TEST_PREFIX + "A").equals(schoolClass.getSection())
                                || (TEST_PREFIX + "B").equals(schoolClass.getSection()))
                .forEach(classRepository::delete);

        teacherRepository.findByUserUsername(TEST_PREFIX + "teacher").ifPresent(item -> {
            teacherRepository.delete(item);
            teacherRepository.flush();
        });

        userRepository.findByUsername(TEST_PREFIX + "studentA")
                .ifPresent(userRepository::delete);
        userRepository.findByUsername(TEST_PREFIX + "studentB")
                .ifPresent(userRepository::delete);
        userRepository.findByUsername(TEST_PREFIX + "teacher")
                .ifPresent(userRepository::delete);

        Path testPdf = Paths.get("uploads/materials")
                .toAbsolutePath()
                .normalize()
                .resolve(TEST_PDF_NAME);
        try {
            Files.deleteIfExists(testPdf);
        } catch (Exception ignored) {
            // The local blob store may not have created a local file.
        }
    }

    @Test
    @DisplayName("PDF Page Info: Học sinh đúng lớp lấy tổng số trang -> 200 OK & totalPages = 3")
    void testGetPageInfo_StudentBelongingToClass() throws Exception {
        String token = jwtUtils.generateTokenFromUsername(userStudentA.getUsername());

        mockMvc.perform(get("/api/materials/files/" + materialFile.getId() + "/pages")
                        .header("Authorization", "Bearer " + token))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.totalPages", is(TEST_PDF_PAGES)));
    }

    @Test
    @DisplayName("PDF Render Page: Học sinh đúng lớp xem trang 1 -> 200 OK & Content-Type image/jpeg")
    void testGetPage_StudentBelongingToClass() throws Exception {
        String token = jwtUtils.generateTokenFromUsername(userStudentA.getUsername());

        mockMvc.perform(get("/api/materials/files/" + materialFile.getId() + "/pages/1")
                        .param("dpi", "110")
                        .header("Authorization", "Bearer " + token))
                .andExpect(status().isOk())
                .andExpect(content().contentType(MediaType.IMAGE_JPEG))
                .andExpect(header().exists("ETag"))
                .andExpect(header().string("X-Content-Type-Options", "nosniff"));
    }

    @Test
    @DisplayName("PDF Render Page: Yêu cầu số trang vượt quá giới hạn -> 404 Not Found")
    void testGetPage_PageOutOfRange_Returns404() throws Exception {
        String token = jwtUtils.generateTokenFromUsername(userStudentA.getUsername());

        mockMvc.perform(get("/api/materials/files/" + materialFile.getId() + "/pages/999")
                        .header("Authorization", "Bearer " + token))
                .andExpect(status().isNotFound());
    }

    @Test
    @DisplayName("PDF ReBAC: Học sinh lớp khác cố tình xem trang sách -> 403 Forbidden")
    void testGetPage_StudentOtherClass_Returns403() throws Exception {
        String token = jwtUtils.generateTokenFromUsername(userStudentB.getUsername());

        mockMvc.perform(get("/api/materials/files/" + materialFile.getId() + "/pages/1")
                        .header("Authorization", "Bearer " + token))
                .andExpect(status().isForbidden());
    }
}