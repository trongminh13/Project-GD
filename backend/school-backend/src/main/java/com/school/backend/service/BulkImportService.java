package com.school.backend.service;

import com.school.backend.config.BlindIndexHelper;
import com.school.backend.entity.*;
import com.school.backend.enums.Role;
import com.school.backend.exception.ExcelValidationException;
import com.school.backend.payload.response.ImportRowError;
import com.school.backend.repository.*;
import org.apache.poi.ss.usermodel.*;
import org.apache.poi.xssf.usermodel.XSSFWorkbook;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.multipart.MultipartFile;

import java.io.IOException;
import java.io.InputStream;
import java.util.*;

@Service
public class BulkImportService {

    private static final Logger log = LoggerFactory.getLogger(BulkImportService.class);
    private static final int MAX_ROWS_LIMIT = 2000;

    @Autowired
    StudentRepository studentRepository;
    @Autowired
    SchoolClassRepository classRepository;
    @Autowired
    ParentRepository parentRepository;
    @Autowired
    UserRepository userRepository;
    @Autowired
    PasswordEncoder encoder;
    @Autowired
    BlindIndexHelper blindIndexHelper;
    @Autowired
    StudentRelationSyncService studentRelationSyncService;

    public static class StagedStudentRow {
        public String sheetName;
        public int rowNum;
        public String admNo;
        public String name;
        public String rollNo;
        public String grade;
        public String section;
        public String parentName;
        public String primaryPhone;
    }

    @Transactional(rollbackFor = Exception.class)
    public int save(MultipartFile file) {
        List<StagedStudentRow> stagedRows = new ArrayList<>();
        List<ImportRowError> validationErrors = new ArrayList<>();

        // 1. Chống rò rỉ tài nguyên: Dùng try-with-resources để tự động đóng file &
        // workbook
        try (InputStream is = file.getInputStream();
                Workbook workbook = new XSSFWorkbook(is)) {

            int totalRows = 0;
            for (int sheetIndex = 0; sheetIndex < workbook.getNumberOfSheets(); sheetIndex++) {
                Sheet sheet = workbook.getSheetAt(sheetIndex);
                totalRows += (sheet.getLastRowNum() + 1);
            }

            if (totalRows > MAX_ROWS_LIMIT) {
                throw new ExcelValidationException(
                        "Tệp vượt quá giới hạn tối đa cho phép (" + MAX_ROWS_LIMIT + " dòng). Vui lòng chia nhỏ tệp.",
                        List.of(new ImportRowError("General", 0, "file", String.valueOf(totalRows),
                                "Tổng số dòng vượt quá giới hạn " + MAX_ROWS_LIMIT)));
            }

            // PHA 1: Pre-validation toàn diện trên bộ nhớ (Không ghi vào DB)
            validateAndExtract(workbook, stagedRows, validationErrors);

        } catch (IOException e) {
            throw new IllegalArgumentException("Không thể đọc tệp Excel: " + e.getMessage(), e);
        }

        // Nếu có bất kỳ lỗi nào ở bất kỳ dòng nào, ném Exception trả về toàn bộ lỗi, DB
        // không bị đụng tới
        if (!validationErrors.isEmpty()) {
            throw new ExcelValidationException(
                    "Tệp Excel chứa " + validationErrors.size() + " lỗi dữ liệu. Vui lòng kiểm tra và sửa lại.",
                    validationErrors);
        }

        // PHA 2: Atomic Batch Commit (Ghi DB nguyên tử)
        return persistBatch(stagedRows);
    }

    private static final int PRECHECK_AUTO_SUFFIX_LIMIT = 5;

    private record RawImportRow(
            String sheetName,
            int rowDisplay,
            String name,
            String admNo,
            String rollNo,
            String classNameRaw,
            String gradeRaw,
            String sectionRaw,
            String parentName,
            String primaryPhone) {
    }

    private void validateAndExtract(Workbook workbook, List<StagedStudentRow> stagedRows, List<ImportRowError> errors) {
        List<RawImportRow> rawRows = new ArrayList<>();
        Set<String> candidateCodes = new HashSet<>();
        extractRawRows(workbook, rawRows, candidateCodes);

        // Batch pre-check DB đúng 2 query thay vì 2*N query đơn lẻ
        Set<String> existingAdmNos = candidateCodes.isEmpty()
                ? Collections.emptySet()
                : new HashSet<>(studentRepository.findExistingAdmissionNumbers(candidateCodes));
        Set<String> existingUsernames = candidateCodes.isEmpty()
                ? Collections.emptySet()
                : new HashSet<>(userRepository.findExistingUsernames(candidateCodes));

        Map<String, Integer> seenAdmNosInFile = new HashMap<>();

        for (RawImportRow row : rawRows) {
            if (row.name.isEmpty()) {
                errors.add(new ImportRowError(row.sheetName, row.rowDisplay, "name", "",
                        "Họ và tên học sinh không được để trống"));
            }

            String admNo = row.admNo;
            if (admNo.isEmpty()) {
                if (!row.primaryPhone.isEmpty()) {
                    admNo = resolveUniqueAutoAdmNo(
                            row.primaryPhone, seenAdmNosInFile, existingAdmNos, existingUsernames);
                    seenAdmNosInFile.put(admNo, row.rowDisplay);
                } else {
                    errors.add(new ImportRowError(row.sheetName, row.rowDisplay, "admissionNumber", "",
                            "Thiếu mã học sinh và không có số điện thoại phụ huynh để tạo mã"));
                }
            } else {
                if (seenAdmNosInFile.containsKey(admNo)) {
                    errors.add(new ImportRowError(row.sheetName, row.rowDisplay, "admissionNumber", admNo,
                            "Mã học sinh bị trùng lặp với dòng " + seenAdmNosInFile.get(admNo) + " trong tệp"));
                } else {
                    seenAdmNosInFile.put(admNo, row.rowDisplay);
                }
                if (existingAdmNos.contains(admNo)) {
                    errors.add(new ImportRowError(row.sheetName, row.rowDisplay, "admissionNumber", admNo,
                            "Mã học sinh đã tồn tại trong hệ thống"));
                }
                if (existingUsernames.contains(admNo)) {
                    errors.add(new ImportRowError(row.sheetName, row.rowDisplay, "admissionNumber", admNo,
                            "Tài khoản đăng nhập đã tồn tại trong hệ thống"));
                }
            }

            String[] gradeSection = resolveGradeAndSection(
                    row.classNameRaw, row.gradeRaw, row.sectionRaw, row.sheetName);

            StagedStudentRow staged = new StagedStudentRow();
            staged.sheetName = row.sheetName;
            staged.rowNum = row.rowDisplay;
            staged.admNo = admNo;
            staged.name = row.name;
            staged.rollNo = row.rollNo.isEmpty() ? "0" : row.rollNo;
            staged.grade = gradeSection[0];
            staged.section = gradeSection[1];
            staged.parentName = row.parentName;
            staged.primaryPhone = row.primaryPhone;
            stagedRows.add(staged);
        }
    }

    private void extractRawRows(
            Workbook workbook,
            List<RawImportRow> rawRows,
            Set<String> candidateCodes) {
        for (int sheetIndex = 0; sheetIndex < workbook.getNumberOfSheets(); sheetIndex++) {
            Sheet sheet = workbook.getSheetAt(sheetIndex);
            String sheetName = sheet.getSheetName();

            int headerRowIndex = -1;
            Map<String, Integer> columnMap = new HashMap<>();

            for (int i = 0; i < Math.min(20, sheet.getLastRowNum() + 1); i++) {
                Row row = sheet.getRow(i);
                if (row != null) {
                    Map<String, Integer> tempMap = extractColumnMap(row);
                    if (tempMap.containsKey("name")) {
                        headerRowIndex = i;
                        columnMap = tempMap;
                        break;
                    }
                }
            }

            if (headerRowIndex == -1) {
                continue;
            }

            for (int i = headerRowIndex + 1; i <= sheet.getLastRowNum(); i++) {
                Row currentRow = sheet.getRow(i);
                if (currentRow == null) {
                    continue;
                }

                String name = getSafeCellValue(currentRow, columnMap.get("name"));
                String admNo = getSafeCellValue(currentRow, columnMap.get("admNo"));
                String parentPhone = getSafeCellValue(currentRow, columnMap.get("phone"));

                if (name.isEmpty() && admNo.isEmpty() && parentPhone.isEmpty()) {
                    continue;
                }

                String rollNo = getSafeCellValue(currentRow, columnMap.get("rollNo"));
                String classNameRaw = getSafeCellValue(currentRow, columnMap.get("class"));
                String gradeRaw = getSafeCellValue(currentRow, columnMap.get("grade"));
                String sectionRaw = getSafeCellValue(currentRow, columnMap.get("section"));
                String parentName = getSafeCellValue(currentRow, columnMap.get("parentName"));
                String primaryPhone = extractPrimaryPhone(parentPhone);

                if (!admNo.isEmpty()) {
                    candidateCodes.add(admNo);
                } else if (!primaryPhone.isEmpty()) {
                    // Dùng toàn bộ primaryPhone thay vì cắt 7 số đầu để tránh đụng độ giữa các gia đình
                    String base = "ADM" + primaryPhone;
                    candidateCodes.add(base);
                    for (int suffix = 2; suffix <= PRECHECK_AUTO_SUFFIX_LIMIT; suffix++) {
                        candidateCodes.add(base + "_" + suffix);
                    }
                }

                rawRows.add(new RawImportRow(
                        sheetName, i + 1, name, admNo, rollNo,
                        classNameRaw, gradeRaw, sectionRaw, parentName, primaryPhone));
            }
        }
    }

    private String resolveUniqueAutoAdmNo(
            String primaryPhone,
            Map<String, Integer> seenAdmNosInFile,
            Set<String> existingAdmNos,
            Set<String> existingUsernames) {
        String base = "ADM" + primaryPhone;
        int suffix = 1;
        while (true) {
            String candidate = suffix == 1 ? base : (base + "_" + suffix);
            boolean usedInBatch = seenAdmNosInFile.containsKey(candidate)
                    || existingAdmNos.contains(candidate)
                    || existingUsernames.contains(candidate);
            boolean usedInDbFallback = suffix > PRECHECK_AUTO_SUFFIX_LIMIT
                    && (studentRepository.findByAdmissionNumber(candidate).isPresent()
                            || userRepository.findByUsername(candidate).isPresent());
            if (!usedInBatch && !usedInDbFallback) {
                return candidate;
            }
            suffix++;
        }
    }

    private String[] resolveGradeAndSection(
            String classNameRaw, String gradeRaw, String sectionRaw, String sheetName) {
        if (!classNameRaw.isEmpty()) {
            String cleaned = classNameRaw.trim();
            if (cleaned.toLowerCase().startsWith("class ")) {
                cleaned = cleaned.substring(6).trim();
            }
            if (cleaned.contains(" ")) {
                String[] parts = cleaned.split(" ", 2);
                return new String[]{parts[0], parts[1].trim()};
            }
            return new String[]{cleaned, sectionRaw.isEmpty() ? "A" : sectionRaw};
        }
        if (!gradeRaw.isEmpty()) {
            return new String[]{gradeRaw, sectionRaw.isEmpty() ? "A" : sectionRaw};
        }
        String sheetClass = sheetName.trim();
        if (sheetClass.toLowerCase().startsWith("class ")) {
            sheetClass = sheetClass.substring(6).trim();
        }
        return new String[]{sheetClass, "A"};
    }

    private int persistBatch(List<StagedStudentRow> stagedRows) {
        List<Student> allStudents = new ArrayList<>();
        Map<String, SchoolClass> classCache = new HashMap<>();
        Map<String, Parent> parentCache = new HashMap<>();

        for (StagedStudentRow staged : stagedRows) {
            // 1. Phân giải/Tạo lớp học
            String classKey = staged.grade + "_" + staged.section;
            SchoolClass schoolClass = classCache.computeIfAbsent(classKey,
                    k -> classRepository.findByGradeAndSection(staged.grade, staged.section)
                            .orElseGet(() -> {
                                SchoolClass newClass = new SchoolClass();
                                newClass.setGrade(staged.grade);
                                newClass.setSection(staged.section);
                                return classRepository.save(newClass);
                            }));

            // 2. Phân giải/Tạo phụ huynh
            Parent parent = null;
            if (!staged.primaryPhone.isEmpty()) {
                final String phone = staged.primaryPhone;
                final String pName = (staged.parentName != null && !staged.parentName.isEmpty()) ? staged.parentName
                        : "Parent";
                parent = parentCache.computeIfAbsent(phone,
                        pKey -> parentRepository.findByPhoneHash(blindIndexHelper.hashPhone(phone))
                                .orElseGet(() -> {
                                    User user = userRepository.findByUsername(phone).orElseGet(() -> {
                                        User u = new User();
                                        u.setUsername(phone);
                                        u.setPassword(encoder.encode(
                                                com.school.backend.util.PasswordGeneratorUtil
                                                        .generateRandomPassword()));
                                        u.setRole(Role.PARENT);
                                        u.setMustChangePassword(false);
                                        return userRepository.save(u);
                                    });

                                    Parent newParent = new Parent();
                                    newParent.setName(pName);
                                    newParent.setPhone(phone);
                                    newParent.setUser(user);
                                    return parentRepository.save(newParent);
                                }));
            }

            // 3. Tạo tài khoản User cho Học sinh
            final String studentAdmNo = staged.admNo;
            User studentUser = userRepository.findByUsername(studentAdmNo).orElseGet(() -> {
                User newUser = new User();
                newUser.setUsername(studentAdmNo);
                String tempPass = com.school.backend.util.PasswordGeneratorUtil.generateRandomPassword();
                newUser.setPassword(encoder.encode(tempPass));
                newUser.setRole(Role.STUDENT);
                newUser.setMustChangePassword(true);
                return userRepository.save(newUser);
            });

            // 4. Khởi tạo đối tượng Student
            Student student = new Student();
            student.setAdmissionNumber(staged.admNo);
            student.setName(staged.name);
            student.setRollNo(staged.rollNo);
            student.setSchoolClass(schoolClass);
            student.setUser(studentUser);
            if (parent != null) {
                student.setParent(parent);
            }

            allStudents.add(student);
        }

        List<Student> savedStudents = studentRepository.saveAll(allStudents);
        studentRelationSyncService.syncBatch(savedStudents);
        log.info("Bulk import completed successfully: {} students imported (with Dual-Write)", savedStudents.size());
        return savedStudents.size();
    }

    private Map<String, Integer> extractColumnMap(Row headerRow) {
        Map<String, Integer> map = new HashMap<>();
        for (Cell cell : headerRow) {
            if (cell == null)
                continue;
            String header = getCellValue(cell).trim().toLowerCase().replaceAll("[\\n\\r]", "");
            int colIdx = cell.getColumnIndex();

            if (header.contains("adm") || header.contains("admission")) {
                map.put("admNo", colIdx);
            } else if (header.contains("name") || header.contains("student")) {
                map.put("name", colIdx);
            } else if (header.contains("class")) {
                map.put("class", colIdx);
            } else if (header.contains("grade")) {
                map.put("grade", colIdx);
            } else if (header.contains("section") || header.contains("sec")) {
                map.put("section", colIdx);
            } else if (header.contains("roll")) {
                map.put("rollNo", colIdx);
            } else if (header.contains("father") || header.contains("mother") || header.contains("parent")) {
                if (!map.containsKey("parentName")) {
                    map.put("parentName", colIdx);
                }
            } else if (header.contains("phone") || header.contains("mobile") || header.contains("contact")
                    || header.contains("no.")) {
                if (!header.contains("adm") && !header.contains("s.no") && !header.contains("serial")) {
                    map.put("phone", colIdx);
                }
            }
        }
        return map;
    }

    private String extractPrimaryPhone(String phoneRaw) {
        if (phoneRaw == null || phoneRaw.isEmpty())
            return "";
        String cleaned = phoneRaw.replaceAll("[^0-9,/]", "");
        String[] parts = cleaned.split("[,/]");
        if (parts.length > 0) {
            String first = parts[0].trim();
            if (first.length() > 10) {
                return first.substring(first.length() - 10);
            }
            return first;
        }
        return cleaned;
    }

    private String getSafeCellValue(Row row, Integer colIdx) {
        if (colIdx == null || colIdx < 0)
            return "";
        Cell cell = row.getCell(colIdx);
        if (cell == null)
            return "";
        DataFormatter formatter = new DataFormatter();
        return formatter.formatCellValue(cell).trim();
    }

    private String getCellValue(Cell cell) {
        if (cell == null)
            return "";
        DataFormatter formatter = new DataFormatter();
        return formatter.formatCellValue(cell);
    }
}
