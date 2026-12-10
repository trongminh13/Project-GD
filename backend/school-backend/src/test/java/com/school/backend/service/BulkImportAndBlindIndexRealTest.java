package com.school.backend.service;

import com.school.backend.config.BlindIndexHelper;
import com.school.backend.entity.*;
import com.school.backend.enums.Role;
import com.school.backend.exception.ExcelValidationException;
import com.school.backend.repository.*;
import com.school.backend.util.BlindIndexBackfillRunner;
import org.apache.poi.ss.usermodel.Row;
import org.apache.poi.ss.usermodel.Sheet;
import org.apache.poi.ss.usermodel.Workbook;
import org.apache.poi.xssf.usermodel.XSSFWorkbook;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.mock.web.MockMultipartFile;
import org.springframework.security.crypto.password.PasswordEncoder;

import java.io.ByteArrayInputStream;
import java.io.ByteArrayOutputStream;
import java.util.List;
import java.util.Map;

import static org.junit.jupiter.api.Assertions.*;

@SpringBootTest
class BulkImportAndBlindIndexRealTest {

    private static final String PREFIX = "BI_DW_TEST_";
    private static final String PHONE_BULK = "9888777001";
    private static final String PHONE_MIG = "9888777002";
    private static final String PHONE_BACKFILL = "9888777003";
    private static final String PHONE_SIB1 = "9888777004";
    private static final String PHONE_SIB2 = "9888777005";

    @Autowired
    private BulkImportService bulkImportService;

    @Autowired
    private DataMigrationService dataMigrationService;

    @Autowired
    private StudentRepository studentRepository;

    @Autowired
    private ParentRepository parentRepository;

    @Autowired
    private TeacherRepository teacherRepository;

    @Autowired
    private UserRepository userRepository;

    @Autowired
    private EnrollmentRepository enrollmentRepository;

    @Autowired
    private GuardianStudentRepository guardianStudentRepository;

    @Autowired
    private BlindIndexHelper blindIndexHelper;

    @Autowired
    private BlindIndexBackfillRunner blindIndexBackfillRunner;

    @Autowired
    private PasswordEncoder passwordEncoder;

    @Autowired
    private JdbcTemplate jdbcTemplate;

    @BeforeEach
    @AfterEach
    void cleanUp() {
        List<Student> students = studentRepository.findAll().stream()
                .filter(s -> s.getAdmissionNumber() != null && (
                        s.getAdmissionNumber().startsWith(PREFIX)
                                || s.getAdmissionNumber().startsWith("ADM9888777")))
                .toList();
        studentRepository.deleteAll(students);
        studentRepository.flush();

        for (String phone : List.of(PHONE_BULK, PHONE_MIG, PHONE_BACKFILL, PHONE_SIB1, PHONE_SIB2)) {
            parentRepository.findByPhoneHash(blindIndexHelper.hashPhone(phone))
                    .ifPresent(parentRepository::delete);
            userRepository.findByUsername(phone).ifPresent(userRepository::delete);
        }

        for (String adm : List.of(PREFIX + "ADM1", PREFIX + "ADM2", "ADM" + PHONE_SIB1, "ADM" + PHONE_SIB1 + "_2", "ADM" + PHONE_SIB2)) {
            userRepository.findByUsername(adm).ifPresent(userRepository::delete);
        }

        for (String email : List.of("bi_teacher_1@ashadeep.edu", "bi_teacher_dup@ashadeep.edu")) {
            teacherRepository.findByEmailHash(blindIndexHelper.hashEmail(email))
                    .ifPresent(teacherRepository::delete);
        }
        teacherRepository.findAll().stream()
                .filter(t -> t.getName() != null && t.getName().startsWith(PREFIX))
                .forEach(teacherRepository::delete);
        teacherRepository.flush();

        userRepository.findByUsername(PREFIX + "T1").ifPresent(userRepository::delete);
        userRepository.findByUsername(PREFIX + "T2").ifPresent(userRepository::delete);
        userRepository.flush();
    }

    @Test
    @DisplayName("Blind Index: Parent.phone & Teacher.email được mã hóa AES-GCM, tìm đúng qua hash và chặn trùng UNIQUE")
    void blindIndex_encryptsPiiAndEnforcesUniqueAndLookup() {
        User u1 = new User();
        u1.setUsername(PREFIX + "T1");
        u1.setPassword(passwordEncoder.encode("secret"));
        u1.setRole(Role.TEACHER);
        u1 = userRepository.save(u1);

        Teacher t1 = new Teacher();
        t1.setUser(u1);
        t1.setName(PREFIX + "Teacher 1");
        t1.setEmail("BI_Teacher_Dup@Ashadeep.EDU");
        t1.setPhone("0901112233");
        t1 = teacherRepository.saveAndFlush(t1);

        // Kiểm tra raw column trong DB đã được mã hóa AES-GCM (không lộ plaintext) và email_hash dài 64 ký tự hex
        Map<String, Object> rawTeacher = jdbcTemplate.queryForMap(
                "SELECT email, email_hash FROM teachers WHERE id = ?", t1.getId());
        assertNotEquals("BI_Teacher_Dup@Ashadeep.EDU", rawTeacher.get("email"));
        assertNotNull(rawTeacher.get("email_hash"));
        assertEquals(64, rawTeacher.get("email_hash").toString().length());

        // Tra cứu không phân biệt hoa/thường qua Blind Index
        assertTrue(teacherRepository.findByEmailHash(blindIndexHelper.hashEmail("bi_teacher_dup@ashadeep.edu")).isPresent());
        assertTrue(teacherRepository.findByEmail("  bi_teacher_dup@ashadeep.edu ").isPresent());

        // Cố tình chèn Teacher khác cùng email -> phải bị uk_teachers_email_hash từ chối
        User u2 = new User();
        u2.setUsername(PREFIX + "T2");
        u2.setPassword(passwordEncoder.encode("secret"));
        u2.setRole(Role.TEACHER);
        u2 = userRepository.save(u2);

        Teacher tDup = new Teacher();
        tDup.setUser(u2);
        tDup.setName(PREFIX + "Teacher Dup");
        tDup.setEmail("bi_teacher_dup@ashadeep.edu");
        tDup.setPhone("0909998888");
        assertThrows(DataIntegrityViolationException.class, () -> {
            teacherRepository.saveAndFlush(tDup);
        });
    }

    @Test
    @DisplayName("Backfill Runner: tự mã hóa legacy plaintext phone và điền phone_hash idempotent")
    void backfillRunner_encryptsLegacyPlaintextAndPopulatesHash() throws Exception {
        // Giả lập bản ghi Parent legacy có phone plaintext và phone_hash = NULL trực tiếp qua SQL
        jdbcTemplate.update(
                "INSERT INTO parents (name, phone, phone_hash) VALUES (?, ?, NULL)",
                PREFIX + "LegacyParent", PHONE_BACKFILL);

        blindIndexBackfillRunner.run(null);

        Map<String, Object> row = jdbcTemplate.queryForMap(
                "SELECT phone, phone_hash FROM parents WHERE phone_hash = ?",
                blindIndexHelper.hashPhone(PHONE_BACKFILL));
        assertNotEquals(PHONE_BACKFILL, row.get("phone"), "Legacy plaintext phone phải được mã hóa sang AES-GCM");

        Parent loaded = parentRepository.findByPhoneHash(blindIndexHelper.hashPhone(PHONE_BACKFILL)).orElseThrow();
        assertEquals(PHONE_BACKFILL, loaded.getPhone());

        // Chạy lại lần 2 không lỗi (idempotent)
        assertDoesNotThrow(() -> blindIndexBackfillRunner.run(null));
    }

    @Test
    @DisplayName("BulkImportService: ghi Dual-Write sang enrollments & guardian_students và không gán pass 123456")
    void bulkImport_performsDualWriteAndRandomParentPassword() throws Exception {
        byte[] excelBytes = buildSingleStudentExcel("Class 10A", PREFIX + "Student Bulk", PREFIX + "ADM1", "11", PHONE_BULK);
        MockMultipartFile file = new MockMultipartFile(
                "file", "bulk.xlsx",
                "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet",
                excelBytes);

        int imported = bulkImportService.save(file);
        assertEquals(1, imported);

        Student saved = studentRepository.findByAdmissionNumber(PREFIX + "ADM1").orElseThrow();
        Parent parent = parentRepository.findByPhoneHash(blindIndexHelper.hashPhone(PHONE_BULK)).orElseThrow();
        assertEquals(PHONE_BULK, parent.getPhone());

        // Kiểm tra mật khẩu Parent mới KHÔNG phải "123456"
        assertFalse(passwordEncoder.matches("123456", parent.getUser().getPassword()),
                "Mật khẩu Parent tạo từ BulkImport không được phép hardcode 123456");

        // Kiểm tra Dual-Write
        assertFalse(enrollmentRepository.findByStudentId(saved.getId()).isEmpty(),
                "BulkImport phải ghi đồng bộ vào bảng enrollments");
        assertTrue(guardianStudentRepository.findByGuardianIdAndStudentId(parent.getId(), saved.getId()).isPresent(),
                "BulkImport phải ghi đồng bộ vào bảng guardian_students");
    }

    @Test
    @DisplayName("DataMigrationService: ghi Dual-Write sang enrollments & guardian_students và không gán pass 123456")
    void dataMigration_performsDualWriteAndRandomParentPassword() throws Exception {
        byte[] excelBytes = buildSingleStudentExcel("Class 10A", PREFIX + "Student Mig", PREFIX + "ADM2", "12", PHONE_MIG);
        String msg = dataMigrationService.processExcelData(new ByteArrayInputStream(excelBytes));
        assertTrue(msg.contains("Inserted 1"));

        Student saved = studentRepository.findByAdmissionNumber(PREFIX + "ADM2").orElseThrow();
        Parent parent = parentRepository.findByPhoneHash(blindIndexHelper.hashPhone(PHONE_MIG)).orElseThrow();

        assertFalse(passwordEncoder.matches("123456", parent.getUser().getPassword()),
                "Mật khẩu Parent tạo từ DataMigrationService không được phép hardcode 123456");

        assertFalse(enrollmentRepository.findByStudentId(saved.getId()).isEmpty(),
                "DataMigrationService phải ghi đồng bộ vào bảng enrollments");
        assertTrue(guardianStudentRepository.findByGuardianIdAndStudentId(parent.getId(), saved.getId()).isPresent(),
                "DataMigrationService phải ghi đồng bộ vào bảng guardian_students");
    }

    @Test
    @DisplayName("BulkImportService Pha 1: từ chối mã đã tồn tại trong DB và sinh mã không đụng độ cho anh/chị em")
    void bulkImport_rejectsExistingAdmNoAndGeneratesNonCollidingSiblingAdmNos() throws Exception {
        // 1. Nhập 3 học sinh không có Adm No (2 anh/chị em cùng SĐT + 1 gia đình khác trùng 7 số đầu 9888777)
        byte[] multiExcel;
        try (Workbook workbook = new XSSFWorkbook();
             ByteArrayOutputStream out = new ByteArrayOutputStream()) {
            Sheet sheet = workbook.createSheet("Class 10A");
            Row header = sheet.createRow(0);
            header.createCell(0).setCellValue("Name");
            header.createCell(1).setCellValue("Adm No");
            header.createCell(2).setCellValue("Roll No");
            header.createCell(3).setCellValue("Phone");

            Object[][] rows = {
                    {PREFIX + "Sibling 1", "", "21", PHONE_SIB1},
                    {PREFIX + "Sibling 2", "", "22", PHONE_SIB1},
                    {PREFIX + "Family B",  "", "23", PHONE_SIB2}
            };
            for (int i = 0; i < rows.length; i++) {
                Row r = sheet.createRow(i + 1);
                r.createCell(0).setCellValue((String) rows[i][0]);
                r.createCell(1).setCellValue((String) rows[i][1]);
                r.createCell(2).setCellValue((String) rows[i][2]);
                r.createCell(3).setCellValue((String) rows[i][3]);
            }
            workbook.write(out);
            multiExcel = out.toByteArray();
        }

        int imported = bulkImportService.save(new MockMultipartFile(
                "file", "siblings.xlsx",
                "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet",
                multiExcel));
        assertEquals(3, imported);
        assertTrue(studentRepository.findByAdmissionNumber("ADM" + PHONE_SIB1).isPresent());
        assertTrue(studentRepository.findByAdmissionNumber("ADM" + PHONE_SIB1 + "_2").isPresent());
        assertTrue(studentRepository.findByAdmissionNumber("ADM" + PHONE_SIB2).isPresent());

        // 2. Upload lại file chứa mã đã tồn tại trong DB -> Pha 1 ném ExcelValidationException
        byte[] dupExcel = buildSingleStudentExcel(
                "Class 10A", PREFIX + "Dup DB", "ADM" + PHONE_SIB1, "24", PHONE_SIB1);
        ExcelValidationException ex = assertThrows(ExcelValidationException.class, () ->
                bulkImportService.save(new MockMultipartFile(
                        "file", "dup_db.xlsx",
                        "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet",
                        dupExcel)));
        assertTrue(ex.getErrors().stream().anyMatch(e -> e.getMessage().contains("đã tồn tại trong hệ thống")));
    }

    private static byte[] buildSingleStudentExcel(String sheetName, String name, String admNo, String rollNo, String phone)
            throws Exception {
        try (Workbook workbook = new XSSFWorkbook();
             ByteArrayOutputStream out = new ByteArrayOutputStream()) {
            Sheet sheet = workbook.createSheet(sheetName);
            Row header = sheet.createRow(0);
            header.createCell(0).setCellValue("Name");
            header.createCell(1).setCellValue("Adm No");
            header.createCell(2).setCellValue("Roll No");
            header.createCell(3).setCellValue("Phone");

            Row r1 = sheet.createRow(1);
            r1.createCell(0).setCellValue(name);
            r1.createCell(1).setCellValue(admNo);
            r1.createCell(2).setCellValue(rollNo);
            r1.createCell(3).setCellValue(phone);

            workbook.write(out);
            return out.toByteArray();
        }
    }
}
