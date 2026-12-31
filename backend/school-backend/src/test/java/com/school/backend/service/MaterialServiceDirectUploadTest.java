package com.school.backend.service;

import com.school.backend.entity.*;
import com.school.backend.repository.*;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.InjectMocks;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.springframework.http.HttpStatus;
import org.springframework.security.access.AccessDeniedException;
import org.springframework.security.authentication.UsernamePasswordAuthenticationToken;
import org.springframework.security.core.Authentication;
import org.springframework.security.core.authority.SimpleGrantedAuthority;
import org.springframework.web.server.ResponseStatusException;

import java.nio.charset.StandardCharsets;
import java.util.List;
import java.util.Map;
import java.util.Optional;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.ArgumentMatchers.*;
import static org.mockito.Mockito.*;

@ExtendWith(MockitoExtension.class)
class MaterialServiceDirectUploadTest {

    @Mock
    private MaterialRepository materialRepository;
    @Mock
    private MaterialFileRepository materialFileRepository;
    @Mock
    private MaterialClassRepository materialClassRepository;
    @Mock
    private TeacherRepository teacherRepository;
    @Mock
    private SubjectRepository subjectRepository;
    @Mock
    private SchoolClassRepository schoolClassRepository;
    @Mock
    private PdfPreRenderJob pdfPreRenderJob;
    @Mock
    private MaterialBlobStore materialBlobStore;

    @InjectMocks
    private MaterialService materialService;

    private Teacher teacher;
    private Subject subject;
    private SchoolClass class1A;

    @BeforeEach
    void setUp() {
        User teacherUser = new User();
        teacherUser.setId(2L);
        teacherUser.setUsername("T001");

        teacher = new Teacher();
        teacher.setId(10L);
        teacher.setUser(teacherUser);
        teacher.setName("Cô Lan");

        subject = new Subject();
        subject.setId(4L);
        subject.setName("Toán");

        class1A = new SchoolClass();
        class1A.setId(1L);
        class1A.setGrade("1");
        class1A.setSection("A");
        class1A.setHomeroomTeacher(teacher);
    }

    @Test
    void initDirectPdfUpload_whenCloudEnabled_createsDraftAndReturnsSignedPutUrl() {
        when(materialBlobStore.isCloudEnabled()).thenReturn(true);
        when(teacherRepository.findByUserUsername("T001")).thenReturn(Optional.of(teacher));
        when(subjectRepository.findById(4L)).thenReturn(Optional.of(subject));
        when(schoolClassRepository.findById(1L)).thenReturn(Optional.of(class1A));
        when(materialRepository.save(any(Material.class))).thenAnswer(inv -> {
            Material m = inv.getArgument(0);
            m.setId(99L);
            return m;
        });
        when(materialFileRepository.save(any(MaterialFile.class))).thenAnswer(inv -> {
            MaterialFile mf = inv.getArgument(0);
            mf.setId(199L);
            return mf;
        });
        when(materialClassRepository.save(any(MaterialClass.class))).thenAnswer(inv -> inv.getArgument(0));
        when(materialBlobStore.generateRawPdfUploadSignedUrl(199L, "primary", "application/pdf", 15L))
                .thenReturn(Optional.of("https://storage.googleapis.com/test-bucket/signed-put"));

        Map<String, Object> res = materialService.initDirectPdfUpload(
                "T001", "SGK Toán 1", "Mô tả", 4L, List.of(1L), "primary",
                "SGK_Toan_1.pdf", 1024L * 1024L, 150L * 1024L * 1024L);

        assertEquals(99L, res.get("materialId"));
        assertEquals(199L, res.get("fileId"));
        assertEquals("https://storage.googleapis.com/test-bucket/signed-put", res.get("uploadUrl"));
        assertEquals(Map.of("Content-Type", "application/pdf"), res.get("requiredHeaders"));
    }

    @Test
    void initDirectPdfUpload_whenCloudDisabled_throwsBadRequest() {
        when(materialBlobStore.isCloudEnabled()).thenReturn(false);

        ResponseStatusException ex = assertThrows(ResponseStatusException.class, () ->
                materialService.initDirectPdfUpload(
                        "T001", "SGK", null, 4L, List.of(1L), "primary",
                        "test.pdf", 1024L, 150L * 1024L * 1024L));

        assertEquals(HttpStatus.BAD_REQUEST, ex.getStatusCode());
    }

    @Test
    void initDirectPdfUpload_allowsAdminWithTeacherProfileForAnyExistingClass() {
        Teacher otherTeacher = new Teacher();
        otherTeacher.setId(99L);
        SchoolClass otherClass = new SchoolClass();
        otherClass.setId(2L);
        otherClass.setGrade("2");
        otherClass.setSection("B");
        otherClass.setHomeroomTeacher(otherTeacher);

        when(materialBlobStore.isCloudEnabled()).thenReturn(true);
        when(teacherRepository.findByUserUsername("T001")).thenReturn(Optional.of(teacher));
        when(subjectRepository.findById(4L)).thenReturn(Optional.of(subject));
        when(schoolClassRepository.findById(2L)).thenReturn(Optional.of(otherClass));
        when(materialRepository.save(any(Material.class))).thenAnswer(inv -> {
            Material m = inv.getArgument(0);
            m.setId(101L);
            return m;
        });
        when(materialFileRepository.save(any(MaterialFile.class))).thenAnswer(inv -> {
            MaterialFile mf = inv.getArgument(0);
            mf.setId(201L);
            return mf;
        });
        when(materialClassRepository.save(any(MaterialClass.class))).thenAnswer(inv -> inv.getArgument(0));
        when(materialBlobStore.generateRawPdfUploadSignedUrl(201L, "primary", "application/pdf", 15L))
                .thenReturn(Optional.of("https://storage.googleapis.com/test-bucket/signed-put-admin"));

        Map<String, Object> res = materialService.initDirectPdfUpload(
                "T001", "SGK Admin", null, 4L, List.of(2L), "primary",
                "admin.pdf", 1024L, 150L * 1024L * 1024L, true);

        assertEquals(101L, res.get("materialId"));
        assertEquals("https://storage.googleapis.com/test-bucket/signed-put-admin", res.get("uploadUrl"));
    }

    @Test
    void confirmDirectPdfUpload_validPdfHeader_publishesAndTriggersPreRender() throws Exception {
        Material m = new Material();
        m.setId(99L);
        m.setStatus("DRAFT");
        m.setCreatedByTeacher(teacher);

        MaterialFile mf = new MaterialFile();
        mf.setId(199L);
        mf.setMaterial(m);
        mf.setFileName("SGK_Toan_1.pdf");
        mf.setEducationLevel("primary");
        mf.setRenderStatus("UPLOADING");

        when(materialRepository.findById(99L)).thenReturn(Optional.of(m));
        when(materialFileRepository.findByMaterialIdOrderByVersionDesc(99L)).thenReturn(List.of(mf));
        when(materialBlobStore.readRawPdfHeaderBytes(199L, "primary", "SGK_Toan_1.pdf", 5))
                .thenReturn(Optional.of("%PDF-".getBytes(StandardCharsets.US_ASCII)));
        when(materialRepository.save(any(Material.class))).thenAnswer(inv -> inv.getArgument(0));
        when(materialFileRepository.save(any(MaterialFile.class))).thenAnswer(inv -> inv.getArgument(0));

        Authentication auth = new UsernamePasswordAuthenticationToken(
                "T001", null, List.of(new SimpleGrantedAuthority("TEACHER")));

        Material published = materialService.confirmDirectPdfUpload(99L, auth);

        assertEquals("PUBLISHED", published.getStatus());
        assertEquals("PROCESSING", mf.getRenderStatus());
        verify(pdfPreRenderJob, times(1)).preRenderAllPages(199L);
    }

    @Test
    void confirmDirectPdfUpload_invalidMagicBytes_deletesBlobAndThrowsBadRequest() throws Exception {
        Material m = new Material();
        m.setId(99L);
        m.setStatus("DRAFT");
        m.setCreatedByTeacher(teacher);

        MaterialFile mf = new MaterialFile();
        mf.setId(199L);
        mf.setMaterial(m);
        mf.setFileName("fake.pdf");
        mf.setEducationLevel("primary");

        when(materialRepository.findById(99L)).thenReturn(Optional.of(m));
        when(materialFileRepository.findByMaterialIdOrderByVersionDesc(99L)).thenReturn(List.of(mf));
        when(materialBlobStore.readRawPdfHeaderBytes(199L, "primary", "fake.pdf", 5))
                .thenReturn(Optional.of("NOTPF".getBytes(StandardCharsets.US_ASCII)));

        Authentication auth = new UsernamePasswordAuthenticationToken(
                "T001", null, List.of(new SimpleGrantedAuthority("TEACHER")));

        ResponseStatusException ex = assertThrows(ResponseStatusException.class, () ->
                materialService.confirmDirectPdfUpload(99L, auth));

        assertEquals(HttpStatus.BAD_REQUEST, ex.getStatusCode());
        verify(materialBlobStore, times(1)).deleteFileBlobs(199L, "primary");
        verify(pdfPreRenderJob, never()).preRenderAllPages(any());
    }

    @Test
    void confirmDirectPdfUpload_byAnotherTeacher_throwsAccessDenied() {
        Material m = new Material();
        m.setId(99L);
        m.setStatus("DRAFT");
        m.setCreatedByTeacher(teacher);

        when(materialRepository.findById(99L)).thenReturn(Optional.of(m));

        Authentication otherTeacher = new UsernamePasswordAuthenticationToken(
                "T002", null, List.of(new SimpleGrantedAuthority("TEACHER")));

        assertThrows(AccessDeniedException.class, () ->
                materialService.confirmDirectPdfUpload(99L, otherTeacher));
    }
}
