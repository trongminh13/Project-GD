package com.school.backend.service;

import com.school.backend.entity.*;
import com.school.backend.enums.ExamType;
import com.school.backend.payload.request.BulkMarksRequest;
import com.school.backend.repository.*;
import com.school.backend.security.SchoolAccessPolicy;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.InjectMocks;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.springframework.security.access.AccessDeniedException;
import org.springframework.security.authentication.UsernamePasswordAuthenticationToken;
import org.springframework.security.core.Authentication;
import org.springframework.security.core.authority.SimpleGrantedAuthority;

import java.math.BigDecimal;
import java.util.*;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.ArgumentMatchers.*;
import static org.mockito.Mockito.*;

@ExtendWith(MockitoExtension.class)
class MarksServiceGradebookTest {

    @Mock
    private MarksRepository marksRepository;
    @Mock
    private StudentRepository studentRepository;
    @Mock
    private ExamRepository examRepository;
    @Mock
    private SubjectRepository subjectRepository;
    @Mock
    private AcademicYearRepository academicYearRepository;
    @Mock
    private SchoolClassRepository schoolClassRepository;
    @Mock
    private EnrollmentRepository enrollmentRepository;
    @Mock
    private SchoolAccessPolicy schoolAccessPolicy;

    @InjectMocks
    private MarksService marksService;

    private Authentication teacherAuth() {
        return new UsernamePasswordAuthenticationToken(
                "teacher01",
                "N/A",
                List.of(new SimpleGrantedAuthority("TEACHER"))
        );
    }

    @Test
    @DisplayName("getClassGradebook trả về bảng điểm TX1..TX4, GK, CK đúng vị trí txIndex và tính ĐTB TT22/27")
    void getClassGradebook_MapsTxSlotsAndCalculatesAverage() {
        Authentication auth = teacherAuth();

        SchoolClass sc = new SchoolClass();
        sc.setId(301L);
        sc.setGrade("3");
        sc.setSection("A");

        Subject math = new Subject();
        math.setId(3L);
        math.setName("Toán");

        AcademicYear year = new AcademicYear();
        year.setId(1L);
        year.setIsCurrent(true);

        Student st = new Student();
        st.setId(101L);
        st.setName("Nguyễn Minh Anh");
        st.setAdmissionNumber("HS3A01");
        st.setSchoolClass(sc);

        Marks tx1 = new Marks();
        tx1.setStudent(st);
        tx1.setSubject(math);
        tx1.setExamType(ExamType.THUONG_XUYEN);
        tx1.setTxIndex(1);
        tx1.setScore(BigDecimal.valueOf(8.0));

        Marks tx3 = new Marks();
        tx3.setStudent(st);
        tx3.setSubject(math);
        tx3.setExamType(ExamType.THUONG_XUYEN);
        tx3.setTxIndex(3);
        tx3.setScore(BigDecimal.valueOf(9.0));

        Marks gk = new Marks();
        gk.setStudent(st);
        gk.setSubject(math);
        gk.setExamType(ExamType.GIUA_KY);
        gk.setScore(BigDecimal.valueOf(8.5));

        Marks ck = new Marks();
        ck.setStudent(st);
        ck.setSubject(math);
        ck.setExamType(ExamType.CUOI_KY);
        ck.setScore(BigDecimal.valueOf(9.5));

        when(schoolClassRepository.findByGradeAndSection("3", "A")).thenReturn(Optional.of(sc));
        when(subjectRepository.findByName("Toán")).thenReturn(Optional.of(math));
        when(studentRepository.findBySchoolClassId(301L)).thenReturn(new ArrayList<>(List.of(st)));
        when(academicYearRepository.findAll()).thenReturn(List.of(year));
        when(marksRepository.findByStudentIdInAndSubjectIdAndSemesterAndAcademicYearId(
                List.of(101L), 3L, 1, 1L)).thenReturn(List.of(tx1, tx3, gk, ck));

        List<Map<String, Object>> rows = marksService.getClassGradebook("3-A", "Toán", 1, null, auth);

        assertEquals(1, rows.size());
        Map<String, Object> row = rows.get(0);
        assertEquals("101", row.get("studentId"));
        assertEquals("Nguyễn Minh Anh", row.get("studentName"));

        @SuppressWarnings("unchecked")
        List<Double> txScores = (List<Double>) row.get("txScores");
        assertEquals(4, txScores.size());
        assertEquals(8.0, txScores.get(0));
        assertNull(txScores.get(1));
        assertEquals(9.0, txScores.get(2));
        assertNull(txScores.get(3));

        assertEquals(8.5, row.get("gkScore"));
        assertEquals(9.5, row.get("ckScore"));
        // (8.0 + 9.0 + 2*8.5 + 3*9.5) / (2 + 2 + 3) = (17 + 17 + 28.5)/7 = 62.5/7 = 8.9
        assertEquals(8.9, row.get("avg"));

        verify(schoolAccessPolicy).verifyTeacherCanViewClassGradebook(auth, sc, math);
    }

    @Test
    @DisplayName("getClassGradebook chặn giáo viên không có quyền thông qua SchoolAccessPolicy")
    void getClassGradebook_ForbiddenWhenPolicyRejects() {
        Authentication auth = teacherAuth();
        SchoolClass sc = new SchoolClass();
        sc.setId(301L);
        sc.setGrade("3");
        sc.setSection("A");

        when(schoolClassRepository.findByGradeAndSection("3", "A")).thenReturn(Optional.of(sc));
        doThrow(new AccessDeniedException("Denied"))
                .when(schoolAccessPolicy).verifyTeacherCanViewClassGradebook(eq(auth), eq(sc), isNull());

        assertThrows(AccessDeniedException.class,
                () -> marksService.getClassGradebook("3-A", "Môn lạ", 1, null, auth));
    }

    @Test
    @DisplayName("saveBulkMarks xóa điểm cũ khi gửi marksObtained=null cho cột điểm TX/GK/CK")
    void saveBulkMarks_DeletesExistingMarkWhenCleared() {
        Authentication auth = teacherAuth();
        Subject math = new Subject();
        math.setId(3L);
        math.setName("Toán");

        AcademicYear year = new AcademicYear();
        year.setId(1L);
        year.setIsCurrent(true);

        Exam exam = new Exam();
        exam.setId(10L);

        Student st = new Student();
        st.setId(101L);
        st.setName("Nguyễn Minh Anh");

        Marks existing = new Marks();
        existing.setId(555L);
        existing.setStudent(st);
        existing.setSubject(math);
        existing.setScore(BigDecimal.valueOf(8.0));

        when(examRepository.findAll()).thenReturn(List.of(exam));
        when(subjectRepository.findByName("Toán")).thenReturn(Optional.of(math));
        when(academicYearRepository.findAll()).thenReturn(List.of(year));
        when(studentRepository.findById(101L)).thenReturn(Optional.of(st));
        when(marksRepository.findByStudentIdAndSubjectIdAndSemesterAndAcademicYearIdAndExamTypeAndTxIndex(
                101L, 3L, 1, 1L, ExamType.THUONG_XUYEN, 2))
                .thenReturn(Optional.of(existing));

        BulkMarksRequest req = new BulkMarksRequest();
        req.setSubject("Toán");
        req.setSemester(1);
        req.setExamType(ExamType.THUONG_XUYEN);
        req.setTxIndex(2);
        BulkMarksRequest.Record rec = new BulkMarksRequest.Record();
        rec.setStudentId(101L);
        rec.setMarksObtained(null);
        req.setRecords(List.of(rec));

        List<Marks> saved = marksService.saveBulkMarks(req, auth);

        assertTrue(saved.isEmpty());
        verify(marksRepository).delete(existing);
        verify(marksRepository, never()).saveAndFlush(any());
    }

    @Test
    @DisplayName("getClassGradebook gộp học sinh từ Enrollment theo năm học và loại trùng với Student.schoolClass")
    void getClassGradebook_MergesEnrolledStudentsAndDeduplicates() {
        Authentication auth = teacherAuth();

        SchoolClass sc = new SchoolClass();
        sc.setId(301L);
        sc.setGrade("3");
        sc.setSection("A");

        Subject math = new Subject();
        math.setId(3L);
        math.setName("Toán");

        AcademicYear year = new AcademicYear();
        year.setId(1L);
        year.setIsCurrent(true);

        Student legacyStudent = new Student();
        legacyStudent.setId(101L);
        legacyStudent.setName("An");
        legacyStudent.setAdmissionNumber("HS01");
        legacyStudent.setSchoolClass(sc);

        Student enrolledStudent = new Student();
        enrolledStudent.setId(102L);
        enrolledStudent.setName("Bình");
        enrolledStudent.setAdmissionNumber("HS02");

        Enrollment e1 = new Enrollment();
        e1.setStudent(legacyStudent);
        e1.setSchoolClass(sc);
        e1.setAcademicYear(year);

        Enrollment e2 = new Enrollment();
        e2.setStudent(enrolledStudent);
        e2.setSchoolClass(sc);
        e2.setAcademicYear(year);

        when(schoolClassRepository.findByGradeAndSection("3", "A")).thenReturn(Optional.of(sc));
        when(subjectRepository.findByName("Toán")).thenReturn(Optional.of(math));
        when(academicYearRepository.findAll()).thenReturn(List.of(year));
        when(studentRepository.findBySchoolClassId(301L)).thenReturn(new ArrayList<>(List.of(legacyStudent)));
        when(enrollmentRepository.findBySchoolClassIdAndAcademicYearId(301L, 1L))
                .thenReturn(List.of(e1, e2));
        when(marksRepository.findByStudentIdInAndSubjectIdAndSemesterAndAcademicYearId(
                anyList(), eq(3L), eq(1), eq(1L))).thenReturn(Collections.emptyList());

        List<Map<String, Object>> rows = marksService.getClassGradebook("3-A", "Toán", 1, null, auth);

        assertEquals(2, rows.size());
        assertEquals("101", rows.get(0).get("studentId"));
        assertEquals("102", rows.get(1).get("studentId"));
    }
}
