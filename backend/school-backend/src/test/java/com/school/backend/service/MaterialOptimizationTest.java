package com.school.backend.service;

import com.school.backend.entity.Material;
import com.school.backend.entity.MaterialClass;
import com.school.backend.entity.MaterialFile;
import com.school.backend.entity.SchoolClass;
import com.school.backend.entity.Student;
import com.school.backend.entity.Subject;
import com.school.backend.entity.Teacher;
import com.school.backend.entity.User;
import com.school.backend.enums.Role;
import com.school.backend.repository.MaterialClassRepository;
import com.school.backend.repository.MaterialFileRepository;
import com.school.backend.repository.MaterialRepository;
import com.school.backend.repository.SchoolClassRepository;
import com.school.backend.repository.StudentRepository;
import com.school.backend.repository.SubjectRepository;
import com.school.backend.repository.TeacherRepository;
import com.school.backend.repository.UserRepository;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.security.crypto.password.PasswordEncoder;

import java.io.IOException;
import java.nio.file.Files;
import java.nio.file.Path;
import java.nio.file.Paths;
import java.util.List;
import java.util.Map;

import static org.junit.jupiter.api.Assertions.*;

@SpringBootTest
public class MaterialOptimizationTest {

    @Autowired
    private MaterialService materialService;

    @Autowired
    private MaterialPageService materialPageService;

    @Autowired
    private MaterialRepository materialRepository;

    @Autowired
    private MaterialFileRepository materialFileRepository;

    @Autowired
    private MaterialClassRepository materialClassRepository;

    @Autowired
    private SchoolClassRepository schoolClassRepository;

    @Autowired
    private StudentRepository studentRepository;

    @Autowired
    private TeacherRepository teacherRepository;

    @Autowired
    private SubjectRepository subjectRepository;

    @Autowired
    private UserRepository userRepository;

    @Autowired
    private PasswordEncoder passwordEncoder;

    @BeforeEach
    void ensureMaterialsAndStudentsExist() {
        User teacherUser = userRepository.findByUsername("material_opt_teacher").orElseGet(() -> {
            User u = new User();
            u.setUsername("material_opt_teacher");
            u.setPassword(passwordEncoder.encode("teacher123"));
            u.setRole(Role.TEACHER);
            return userRepository.save(u);
        });
        Teacher author = teacherRepository.findByUserId(teacherUser.getId()).orElseGet(() -> {
            Teacher t = new Teacher();
            t.setUser(teacherUser);
            t.setName("GV Tài liệu Test");
            t.setEmail("material_opt_teacher@ashadeep.edu");
            t.setPhone("0900000123");
            return teacherRepository.save(t);
        });

        SchoolClass class1A = ensureClass("1", "A");
        SchoolClass class6A = ensureClass("6", "A");
        SchoolClass class10A = ensureClass("10", "A");

        ensureStudent("student01", "STU001", "Nguyễn Minh Anh", "01", class1A);
        ensureStudent("student02", "STU002", "Trần Bảo Nam", "02", class6A);
        ensureStudent("student03", "STU003", "Lê Hoàng Phúc", "03", class10A);

        ensureTextbook("Sách giáo khoa Toán 1 - Tập 1", "Toán", "SGK_Toan_1_Tap_1.pdf", 118, class1A, author);
        ensureTextbook("Sách giáo khoa Tiếng Việt 1 - Tập 1", "Tiếng Việt", "sgk_tieng_viet_1_tap_1.pdf", 57, class1A, author);
        ensureTextbook("Sách giáo khoa Ngữ văn 6 - Tập 1", "Ngữ văn", "sgk_ngu_van_6_tap_1.pdf", 120, class6A, author);
        ensureTextbook("Sách giáo khoa Toán 6 - Tập 1", "Toán", "sgk_toan_6_tap_1.pdf", 126, class6A, author);
        ensureTextbook("Sách giáo khoa Ngữ văn 10 - Tập 2", "Ngữ văn", "sgk_ngu_van_10_tap_2.pdf", 71, class10A, author);
        ensureTextbook("Sách giáo khoa Toán 10 - Tập 2", "Toán", "sgk_toan_10_tap_2.pdf", 52, class10A, author);
    }

    private SchoolClass ensureClass(String grade, String section) {
        return schoolClassRepository.findByGradeAndSection(grade, section).orElseGet(() -> {
            SchoolClass sc = new SchoolClass();
            sc.setGrade(grade);
            sc.setSection(section);
            return schoolClassRepository.save(sc);
        });
    }

    private void ensureStudent(String username, String admissionNumber, String name, String rollNo, SchoolClass schoolClass) {
        User user = userRepository.findByUsername(username).orElseGet(() -> {
            User u = new User();
            u.setUsername(username);
            u.setPassword(passwordEncoder.encode("student123"));
            u.setRole(Role.STUDENT);
            u.setMustChangePassword(false);
            return userRepository.save(u);
        });
        Student student = studentRepository.findByAdmissionNumber(admissionNumber)
                .or(() -> studentRepository.findByUserId(user.getId()))
                .orElseGet(() -> {
                    Student s = new Student();
                    s.setAdmissionNumber(admissionNumber);
                    s.setName(name);
                    s.setRollNo(rollNo);
                    s.setSchoolClass(schoolClass);
                    s.setUser(user);
                    return studentRepository.save(s);
                });
        student.setUser(user);
        student.setSchoolClass(schoolClass);
        studentRepository.save(student);
    }

    private void ensureTextbook(
            String title,
            String subjectName,
            String fileName,
            int pageCount,
            SchoolClass targetClass,
            Teacher author) {
        if (materialRepository.existsByTitle(title)) {
            return;
        }
        Subject subject = subjectRepository.findByName(subjectName).orElseGet(() -> {
            Subject s = new Subject();
            s.setName(subjectName);
            return subjectRepository.save(s);
        });
        Material book = new Material();
        book.setTitle(title);
        book.setDescription(title);
        book.setSubject(subject);
        book.setCreatedByTeacher(author);
        book.setStatus("PUBLISHED");
        book = materialRepository.save(book);

        MaterialFile mf = new MaterialFile();
        mf.setMaterial(book);
        mf.setFileName(fileName);
        mf.setFileUrl("uploads/materials/" + fileName);
        mf.setPageCount(pageCount);
        mf.setVersion(1);
        materialFileRepository.save(mf);

        MaterialClass mc = new MaterialClass();
        mc.setMaterial(book);
        mc.setSchoolClass(targetClass);
        materialClassRepository.save(mc);
    }

    @Test
    @DisplayName("TC-OPT-01: ReBAC phân quyền sách chính xác cho từng khối lớp")
    public void testReBACIsolationByClass() {
        // student01 -> Lớp 1A (Tiểu học)
        List<Map<String, Object>> books1 = materialService.getMaterialsForStudent("student01");
        assertFalse(books1.isEmpty(), "student01 phải có sách");
        for (Map<String, Object> b : books1) {
            String title = (String) b.get("title");
            assertTrue(title.contains("1") && !title.contains("10"),
                    "student01 chỉ được thấy sách lớp 1, phát hiện: " + title);
        }

        // student02 -> Lớp 6A (THCS)
        List<Map<String, Object>> books6 = materialService.getMaterialsForStudent("student02");
        assertFalse(books6.isEmpty(), "student02 phải có sách");
        for (Map<String, Object> b : books6) {
            String title = (String) b.get("title");
            assertTrue(title.contains("6"),
                    "student02 chỉ được thấy sách lớp 6, phát hiện: " + title);
        }

        // student03 -> Lớp 10A (THPT)
        List<Map<String, Object>> books10 = materialService.getMaterialsForStudent("student03");
        assertFalse(books10.isEmpty(), "student03 phải có sách");
        for (Map<String, Object> b : books10) {
            String title = (String) b.get("title");
            assertTrue(title.contains("10"),
                    "student03 chỉ được thấy sách lớp 10, phát hiện: " + title);
        }
    }

    @Test
    @DisplayName("TC-OPT-02: Kiểm tra tối ưu truy vấn existsByTitle trong MaterialRepository")
    public void testExistsByTitle() {
        assertTrue(materialRepository.existsByTitle("Sách giáo khoa Toán 1 - Tập 1"));
        assertTrue(materialRepository.existsByTitle("Sách giáo khoa Tiếng Việt 1 - Tập 1"));
        assertTrue(materialRepository.existsByTitle("Sách giáo khoa Ngữ văn 6 - Tập 1"));
        assertTrue(materialRepository.existsByTitle("Sách giáo khoa Toán 6 - Tập 1"));
        assertTrue(materialRepository.existsByTitle("Sách giáo khoa Ngữ văn 10 - Tập 2"));
        assertTrue(materialRepository.existsByTitle("Sách giáo khoa Toán 10 - Tập 2"));
        assertFalse(materialRepository.existsByTitle("Sách Không Tồn Tại 999"));
    }

    @Test
    @DisplayName("TC-OPT-03: Lớp 2 Disk Cache - Ảnh JPEG được phân phối trực tiếp từ đĩa với tốc độ cao")
    public void testDiskCacheSpeed() throws IOException {
        List<MaterialFile> files = materialFileRepository.findAll();
        assertFalse(files.isEmpty(), "Phải có MaterialFile trong hệ thống");

        MaterialFile sample = files.get(0);
        Path pdfPath = Paths.get("uploads/materials").resolve(sample.getFileName()).toAbsolutePath().normalize();

        // Kiểm tra ảnh trên đĩa có tồn tại
        Path diskImg = Paths.get("uploads/materials/pages").resolve(sample.getId() + "/p1.jpg").toAbsolutePath().normalize();
        if (Files.exists(diskImg)) {
            long start = System.currentTimeMillis();
            byte[] pageBytes = materialPageService.renderPage(pdfPath, 1, 120, sample.getId(), sample.getVersion());
            long duration = System.currentTimeMillis() - start;

            assertNotNull(pageBytes);
            assertTrue(pageBytes.length > 0);
            assertTrue(duration < 50, "Thời gian đọc từ Disk Cache L2 phải dưới 50ms, thực tế: " + duration + "ms");
        }
    }
}
