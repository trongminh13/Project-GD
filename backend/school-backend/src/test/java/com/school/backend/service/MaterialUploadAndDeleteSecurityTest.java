package com.school.backend.service;

import com.school.backend.controller.MaterialController;
import com.school.backend.entity.Material;
import com.school.backend.entity.MaterialFile;
import com.school.backend.entity.SchoolClass;
import com.school.backend.entity.Subject;
import com.school.backend.entity.Teacher;
import com.school.backend.entity.User;
import com.school.backend.repository.EnrollmentRepository;
import com.school.backend.repository.MaterialClassRepository;
import com.school.backend.repository.MaterialFileRepository;
import com.school.backend.repository.MaterialRepository;
import com.school.backend.repository.SchoolClassRepository;
import com.school.backend.repository.StudentRepository;
import com.school.backend.repository.SubjectRepository;
import com.school.backend.repository.TeacherRepository;
import com.school.backend.repository.TeachingAssignmentRepository;
import com.school.backend.repository.UserRepository;
import com.school.backend.security.SchoolAccessPolicy;
import org.apache.pdfbox.pdmodel.PDDocument;
import org.apache.pdfbox.pdmodel.PDPage;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.ArgumentCaptor;
import org.mockito.InOrder;
import org.mockito.InjectMocks;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.mock.web.MockMultipartFile;
import org.springframework.security.access.AccessDeniedException;
import org.springframework.security.core.Authentication;
import org.springframework.security.core.authority.SimpleGrantedAuthority;
import org.springframework.test.util.ReflectionTestUtils;
import org.springframework.web.multipart.MaxUploadSizeExceededException;
import org.springframework.web.server.ResponseStatusException;

import java.io.ByteArrayOutputStream;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.Collection;
import java.util.concurrent.atomic.AtomicReference;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.concurrent.Semaphore;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.ArgumentMatchers.*;
import static org.mockito.Mockito.*;

@ExtendWith(MockitoExtension.class)
class MaterialUploadAndDeleteSecurityTest {

    @Mock private MaterialRepository materialRepository;
    @Mock private MaterialFileRepository materialFileRepository;
    @Mock private MaterialClassRepository materialClassRepository;
    @Mock private TeacherRepository teacherRepository;
    @Mock private SubjectRepository subjectRepository;
    @Mock private SchoolClassRepository schoolClassRepository;
    @Mock private StudentRepository studentRepository;
    @Mock private UserRepository userRepository;
    @Mock private EnrollmentRepository enrollmentRepository;
    @Mock private SchoolAccessPolicy accessPolicy;
    @Mock private PdfPreRenderJob pdfPreRenderJob;
    @Mock private MaterialBlobStore materialBlobStore;
    @Mock private TeachingAssignmentRepository teachingAssignmentRepository;
    @Mock private org.springframework.context.ApplicationEventPublisher applicationEventPublisher;

    @InjectMocks
    private MaterialService materialService;

    private static byte[] createMinimalValidPdfBytes() throws Exception {
        try (PDDocument doc = new PDDocument(); ByteArrayOutputStream out = new ByteArrayOutputStream()) {
            doc.addPage(new PDPage());
            doc.save(out);
            return out.toByteArray();
        }
    }

    @Test
    void uploadMaterialPdf_rejectsNonPdfMagicBytes() {
        MockMultipartFile fakePdf = new MockMultipartFile(
                "file", "hack.pdf", "application/pdf", "<html>not pdf</html>".getBytes(StandardCharsets.UTF_8));

        assertThrows(ResponseStatusException.class, () ->
                materialService.uploadMaterialPdf("gv_lan", "Tài liệu giả", null, 1L, List.of(1L), fakePdf));
        verifyNoInteractions(materialBlobStore);
    }

    @Test
    void uploadMaterialPdf_savesRawPdfAndSchedulesPreRender() throws Exception {
        byte[] validPdf = createMinimalValidPdfBytes();
        MockMultipartFile pdfFile = new MockMultipartFile("file", "toan_5.pdf", "application/pdf", validPdf);

        Teacher teacher = new Teacher();
        teacher.setId(10L);
        Subject subject = new Subject();
        subject.setId(2L);
        SchoolClass sc = new SchoolClass();
        sc.setId(3L);
        sc.setHomeroomTeacher(teacher);

        when(teacherRepository.findByUserUsername("gv_lan")).thenReturn(Optional.of(teacher));
        when(subjectRepository.findById(2L)).thenReturn(Optional.of(subject));
        when(schoolClassRepository.findById(3L)).thenReturn(Optional.of(sc));
        when(materialRepository.save(any(Material.class))).thenAnswer(inv -> {
            Material m = inv.getArgument(0);
            m.setId(100L);
            return m;
        });
        when(materialFileRepository.save(any(MaterialFile.class))).thenAnswer(inv -> {
            MaterialFile mf = inv.getArgument(0);
            mf.setId(200L);
            return mf;
        });
        when(materialRepository.findById(100L)).thenAnswer(inv -> {
            Material m = new Material();
            m.setId(100L);
            return Optional.of(m);
        });

        AtomicReference<Path> uploadedPathRef = new AtomicReference<>();
        AtomicReference<byte[]> uploadedBytesRef = new AtomicReference<>();
        doAnswer(inv -> {
            Path src = inv.getArgument(3, Path.class);
            uploadedPathRef.set(src);
            uploadedBytesRef.set(Files.readAllBytes(src));
            return null;
        }).when(materialBlobStore).saveRawPdfFromFile(eq(200L), eq("primary"), eq("toan_5.pdf"), any(Path.class));

        Material result = materialService.uploadMaterialPdf("gv_lan", "Toán lớp 5", "Mô tả", 2L, List.of(3L), pdfFile);

        assertNotNull(result);
        assertEquals(100L, result.getId());
        ArgumentCaptor<MaterialFile> mfCaptor = ArgumentCaptor.forClass(MaterialFile.class);
        verify(materialFileRepository).save(mfCaptor.capture());
        assertEquals(1, mfCaptor.getValue().getPageCount());
        assertEquals("primary", mfCaptor.getValue().getEducationLevel());
        verify(materialBlobStore, times(1)).saveRawPdfFromFile(eq(200L), eq("primary"), eq("toan_5.pdf"), any(Path.class));
        verify(materialBlobStore, never()).saveRawPdf(anyLong(), any(), anyString(), any());
        assertArrayEquals(validPdf, uploadedBytesRef.get());
        assertNotNull(uploadedPathRef.get());
        assertTrue(Files.notExists(uploadedPathRef.get()), "Phải xóa file tạm sau khi uploadMaterialPdf xong");
        verify(pdfPreRenderJob, times(1)).preRenderAllPages(200L);
    }

    @Test
    void uploadMaterialPdf_rejectsCorruptPdfAndUnauthorizedClassBeforeTouchingGcs() throws Exception {
        MockMultipartFile corruptPdf = new MockMultipartFile(
                "file", "broken.pdf", "application/pdf", "%PDF-1.4\ncorrupt-body".getBytes(StandardCharsets.US_ASCII));
        assertThrows(ResponseStatusException.class, () ->
                materialService.uploadMaterialPdf("gv_lan", "Broken", null, 2L, List.of(3L), corruptPdf));
        verifyNoInteractions(materialBlobStore);

        byte[] validPdf = createMinimalValidPdfBytes();
        MockMultipartFile okPdf = new MockMultipartFile("file", "toan.pdf", "application/pdf", validPdf);
        Teacher teacher = new Teacher();
        teacher.setId(10L);
        Teacher otherTeacher = new Teacher();
        otherTeacher.setId(99L);
        Subject subject = new Subject();
        subject.setId(2L);
        SchoolClass otherClass = new SchoolClass();
        otherClass.setId(7L);
        otherClass.setHomeroomTeacher(otherTeacher);

        when(teacherRepository.findByUserUsername("gv_lan")).thenReturn(Optional.of(teacher));
        when(subjectRepository.findById(2L)).thenReturn(Optional.of(subject));
        when(schoolClassRepository.findById(7L)).thenReturn(Optional.of(otherClass));
        when(teachingAssignmentRepository.findByTeacherIdAndSchoolClassIdAndAcademicYearIsCurrentTrue(10L, 7L))
                .thenReturn(List.of());

        assertThrows(AccessDeniedException.class, () ->
                materialService.uploadMaterialPdf("gv_lan", "Toán", null, 2L, List.of(7L), okPdf));
        verifyNoInteractions(materialBlobStore);
    }

    @Test
    void materialPageService_usesSavedPageCountWithoutDownloadingRawPdfFromGcs() throws Exception {
        MaterialPageService pageService = new MaterialPageService(new Semaphore(2));
        ReflectionTestUtils.setField(pageService, "materialBlobStore", materialBlobStore);

        MaterialFile mf = new MaterialFile();
        mf.setId(300L);
        mf.setFileName("sgk.pdf");
        mf.setPageCount(42);

        assertEquals(42, pageService.pageCount(mf));
        verifyNoInteractions(materialBlobStore);
    }

    @Test
    @SuppressWarnings({"unchecked", "rawtypes"})
    void deleteMaterial_rejectsOtherTeacherAndDeletesBlobsForOwner() {
        User ownerUser = new User();
        ownerUser.setUsername("gv_lan");
        Teacher owner = new Teacher();
        owner.setUser(ownerUser);

        Material material = new Material();
        material.setId(55L);
        material.setCreatedByTeacher(owner);

        when(materialRepository.findById(55L)).thenReturn(Optional.of(material));

        Authentication intruder = mock(Authentication.class);
        when(intruder.getName()).thenReturn("gv_khac");
        when(intruder.getAuthorities()).thenReturn((Collection) List.of(new SimpleGrantedAuthority("TEACHER")));

        assertThrows(AccessDeniedException.class, () -> materialService.deleteMaterial(55L, intruder));
        verify(materialBlobStore, never()).deleteFileBlobs(any());

        MaterialFile mf = new MaterialFile();
        mf.setId(550L);
        mf.setEducationLevel("secondary");
        when(materialFileRepository.findByMaterialId(55L)).thenReturn(List.of(mf));
        when(materialClassRepository.findByMaterialId(55L)).thenReturn(List.of());

        Authentication realOwner = mock(Authentication.class);
        when(realOwner.getName()).thenReturn("gv_lan");
        when(realOwner.getAuthorities()).thenReturn((Collection) List.of(new SimpleGrantedAuthority("TEACHER")));

        materialService.deleteMaterial(55L, realOwner);
        InOrder inOrder = inOrder(materialRepository, applicationEventPublisher);
        inOrder.verify(materialRepository, times(1)).delete(material);
        inOrder.verify(applicationEventPublisher, times(1))
                .publishEvent(new MaterialBlobsCleanupEvent(
                        55L, List.of(new MaterialBlobsCleanupEvent.FileCleanupTarget(550L, "secondary"))));
        verifyNoInteractions(materialBlobStore);
    }

    @Test
    void materialController_returnsStorageStatusAnd413OnMaxUploadSize() {
        MaterialController controller = new MaterialController();
        ReflectionTestUtils.setField(controller, "materialService", materialService);
        ReflectionTestUtils.setField(controller, "maxFileSizeConfig", "150MB");
        when(materialBlobStore.isCloudEnabled()).thenReturn(true);

        ResponseEntity<Map<String, Object>> statusRes = controller.getStorageStatus();
        assertEquals(HttpStatus.OK, statusRes.getStatusCode());
        assertEquals(true, statusRes.getBody().get("cloudEnabled"));
        assertEquals("GCS", statusRes.getBody().get("storageMode"));
        assertEquals(150, statusRes.getBody().get("maxUploadMb"));

        ResponseEntity<Map<String, Object>> tooLargeRes = controller.handleMaxUploadSize(
                new MaxUploadSizeExceededException(150L * 1024 * 1024));
        assertEquals(HttpStatus.PAYLOAD_TOO_LARGE, tooLargeRes.getStatusCode());
        assertTrue(String.valueOf(tooLargeRes.getBody().get("message")).contains("150MB"));
    }

    @Test
    void downloadFile_streamsViaTempFileForLocalStorageAndDeletesAfterClose() throws Exception {
        Authentication studentAuth = mock(Authentication.class);
        MaterialFile mf = new MaterialFile();
        mf.setId(777L);
        mf.setEducationLevel("high_school");
        mf.setFileName("vat_ly_10.pdf");
        mf.setFileUrl("blob://materials/raw/high_school/vat_ly_10.pdf");

        when(accessPolicy.verifyCanDownloadMaterialFile(studentAuth, 777L)).thenReturn(mf);
        when(materialBlobStore.generateRawPdfSignedUrl(777L, "high_school", "vat_ly_10.pdf"))
                .thenReturn(Optional.empty());
        byte[] pdfBytes = createMinimalValidPdfBytes();
        AtomicReference<Path> tmpRef = new AtomicReference<>();
        when(materialBlobStore.downloadRawPdfToFile(eq(777L), eq("high_school"), eq("vat_ly_10.pdf"), any(Path.class)))
                .thenAnswer(inv -> {
                    Path target = inv.getArgument(3, Path.class);
                    tmpRef.set(target);
                    Files.write(target, pdfBytes);
                    return true;
                });

        ResponseEntity<?> res = materialService.downloadFile(777L, studentAuth);
        assertEquals(HttpStatus.OK, res.getStatusCode());
        assertEquals(pdfBytes.length, res.getHeaders().getContentLength());
        assertTrue(String.valueOf(res.getHeaders().getFirst("Content-Disposition")).contains("vat_ly_10.pdf"));
        verify(materialBlobStore, never()).loadRawPdf(anyLong(), any(), anyString());

        org.springframework.core.io.Resource body = (org.springframework.core.io.Resource) res.getBody();
        assertNotNull(body);
        try (java.io.InputStream in = body.getInputStream()) {
            assertArrayEquals(pdfBytes, in.readAllBytes());
        }
        assertNotNull(tmpRef.get());
        assertTrue(Files.notExists(tmpRef.get()), "Phải xóa file tạm sau khi đóng stream tải xuống");

        AtomicReference<Path> missingTmpRef = new AtomicReference<>();
        when(materialBlobStore.downloadRawPdfToFile(eq(777L), eq("high_school"), eq("vat_ly_10.pdf"), any(Path.class)))
                .thenAnswer(inv -> {
                    missingTmpRef.set(inv.getArgument(3, Path.class));
                    return false;
                });
        ResponseEntity<?> notFoundRes = materialService.downloadFile(777L, studentAuth);
        assertEquals(HttpStatus.NOT_FOUND, notFoundRes.getStatusCode());
        assertNotNull(missingTmpRef.get());
        assertTrue(Files.notExists(missingTmpRef.get()), "Phải xóa file tạm ngay khi tệp không tồn tại");
    }

    @Test
    void getAuthorizedClassesForTeacher_includesGradeAndEducationLevel() {
        User u = new User();
        u.setUsername("gv_lan");
        Teacher t = new Teacher();
        t.setId(1L);
        t.setUser(u);

        SchoolClass sc10 = new SchoolClass();
        sc10.setId(30L);
        sc10.setGrade("10");
        sc10.setSection("A");

        when(teacherRepository.findByUserUsername("gv_lan")).thenReturn(Optional.of(t));
        when(schoolClassRepository.findByClassTeacherId(1L)).thenReturn(List.of(sc10));
        when(schoolClassRepository.findAll()).thenReturn(List.of(sc10));
        when(teachingAssignmentRepository.findByTeacherIdAndAcademicYearIsCurrentTrue(1L))
                .thenReturn(List.of());

        List<Map<String, Object>> classes = materialService.getAuthorizedClassesForTeacher("gv_lan");
        assertEquals(1, classes.size());
        assertEquals("10", classes.get(0).get("grade"));
        assertEquals("high_school", classes.get(0).get("educationLevel"));
    }

    @Test
    void uploadMaterialPdf_usesRequestedEducationLevelWhenNoClassSelected() throws Exception {
        byte[] validPdf = createMinimalValidPdfBytes();
        MockMultipartFile pdfFile = new MockMultipartFile(
                "file", "chung.pdf", "application/pdf", validPdf);

        User u = new User();
        u.setUsername("admin");
        Teacher teacher = new Teacher();
        teacher.setId(1L);
        teacher.setUser(u);
        Subject subject = new Subject();
        subject.setId(2L);
        subject.setName("Toán");

        when(teacherRepository.findByUserUsername("admin")).thenReturn(Optional.of(teacher));
        when(subjectRepository.findById(2L)).thenReturn(Optional.of(subject));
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
        when(materialRepository.findById(101L)).thenAnswer(inv -> {
            Material m = new Material();
            m.setId(101L);
            return Optional.of(m);
        });

        AtomicReference<Path> uploadedPathRef = new AtomicReference<>();
        AtomicReference<byte[]> uploadedBytesRef = new AtomicReference<>();
        doAnswer(inv -> {
            Path src = inv.getArgument(3, Path.class);
            uploadedPathRef.set(src);
            uploadedBytesRef.set(Files.readAllBytes(src));
            return null;
        }).when(materialBlobStore).saveRawPdfFromFile(eq(201L), eq("high_school"), eq("chung.pdf"), any(Path.class));

        materialService.uploadMaterialPdf("admin", "Tài liệu THPT", null, 2L, List.of(), "high_school", pdfFile);

        verify(materialBlobStore, times(1)).saveRawPdfFromFile(eq(201L), eq("high_school"), eq("chung.pdf"), any(Path.class));
        verify(materialBlobStore, never()).saveRawPdf(anyLong(), any(), anyString(), any());
        assertArrayEquals(validPdf, uploadedBytesRef.get());
        assertNotNull(uploadedPathRef.get());
        assertTrue(Files.notExists(uploadedPathRef.get()), "Phải xóa file tạm sau khi uploadMaterialPdf xong");
    }

    @Test
    void uploadMaterialPdf_rejectsMixedEducationLevelClasses() throws Exception {
        byte[] validPdf = createMinimalValidPdfBytes();
        MockMultipartFile pdfFile = new MockMultipartFile(
                "file", "mixed.pdf", "application/pdf", validPdf);

        User u = new User();
        u.setUsername("gv_lan");
        Teacher teacher = new Teacher();
        teacher.setId(1L);
        teacher.setUser(u);
        Subject subject = new Subject();
        subject.setId(2L);
        subject.setName("Toán");

        SchoolClass class1A = new SchoolClass();
        class1A.setId(10L);
        class1A.setGrade("1");
        class1A.setSection("A");
        class1A.setClassTeacher(teacher);

        SchoolClass class10A = new SchoolClass();
        class10A.setId(20L);
        class10A.setGrade("10");
        class10A.setSection("A");
        class10A.setClassTeacher(teacher);

        when(teacherRepository.findByUserUsername("gv_lan")).thenReturn(Optional.of(teacher));
        when(subjectRepository.findById(2L)).thenReturn(Optional.of(subject));
        when(schoolClassRepository.findById(10L)).thenReturn(Optional.of(class1A));
        when(schoolClassRepository.findById(20L)).thenReturn(Optional.of(class10A));

        ResponseStatusException ex = assertThrows(ResponseStatusException.class, () ->
                materialService.uploadMaterialPdf("gv_lan", "Trộn cấp", null, 2L, List.of(10L, 20L), pdfFile));

        assertEquals(HttpStatus.BAD_REQUEST, ex.getStatusCode());
        verifyNoInteractions(materialBlobStore);
    }

    @Test
    void createMaterial_enforcesTargetClassAuthorizationForTeachersAndAllowsAdminWithExistingClass() {
        User uA = new User();
        uA.setUsername("gv_a");
        Teacher teacherA = new Teacher();
        teacherA.setId(10L);
        teacherA.setUser(uA);

        Teacher teacherB = new Teacher();
        teacherB.setId(20L);

        Subject subject = new Subject();
        subject.setId(1L);

        SchoolClass classOfA = new SchoolClass();
        classOfA.setId(100L);
        classOfA.setGrade("3");
        classOfA.setSection("A");
        classOfA.setHomeroomTeacher(teacherA);

        SchoolClass classOfB = new SchoolClass();
        classOfB.setId(200L);
        classOfB.setGrade("4");
        classOfB.setSection("B");
        classOfB.setHomeroomTeacher(teacherB);

        when(teacherRepository.findByUserUsername("gv_a")).thenReturn(Optional.of(teacherA));
        when(subjectRepository.findById(1L)).thenReturn(Optional.of(subject));
        when(schoolClassRepository.findById(200L)).thenReturn(Optional.of(classOfB));
        when(teachingAssignmentRepository
                .findByTeacherIdAndSchoolClassIdAndAcademicYearIsCurrentTrue(10L, 200L))
                .thenReturn(List.of());

        com.school.backend.payload.request.MaterialCreateRequest reqUnauthorized =
                new com.school.backend.payload.request.MaterialCreateRequest();
        reqUnauthorized.setSubjectId(1L);
        reqUnauthorized.setTitle("Trái quyền");
        reqUnauthorized.setTargetClassIds(List.of(200L));

        assertThrows(AccessDeniedException.class,
                () -> materialService.createMaterial(reqUnauthorized, "gv_a", false));
        verify(materialRepository, never()).save(any());

        when(schoolClassRepository.findById(100L)).thenReturn(Optional.of(classOfA));
        when(materialRepository.save(any(Material.class))).thenAnswer(inv -> {
            Material m = inv.getArgument(0);
            m.setId(55L);
            return m;
        });
        when(materialRepository.findById(55L)).thenReturn(Optional.of(new Material()));

        com.school.backend.payload.request.MaterialCreateRequest reqOwn =
                new com.school.backend.payload.request.MaterialCreateRequest();
        reqOwn.setSubjectId(1L);
        reqOwn.setTitle("Đúng lớp");
        reqOwn.setTargetClassIds(List.of(100L));
        assertNotNull(materialService.createMaterial(reqOwn, "gv_a", false));

        assertNotNull(materialService.createMaterial(reqUnauthorized, "gv_a", true));
        verify(materialClassRepository, times(2)).save(any());

        com.school.backend.payload.request.MaterialCreateRequest reqMissingClass =
                new com.school.backend.payload.request.MaterialCreateRequest();
        reqMissingClass.setSubjectId(1L);
        reqMissingClass.setTitle("Lớp không tồn tại");
        reqMissingClass.setTargetClassIds(List.of(999L));
        when(schoolClassRepository.findById(999L)).thenReturn(Optional.empty());
        assertThrows(ResponseStatusException.class,
                () -> materialService.createMaterial(reqMissingClass, "gv_a", true));
    }

    @Test
    void uploadMaterialPdf_allowsAdminWithTeacherProfileForAnyExistingClass() throws Exception {
        User uAdmin = new User();
        uAdmin.setUsername("admin_gv");
        Teacher adminTeacher = new Teacher();
        adminTeacher.setId(1L);
        adminTeacher.setUser(uAdmin);

        Teacher otherTeacher = new Teacher();
        otherTeacher.setId(99L);

        Subject subject = new Subject();
        subject.setId(2L);

        SchoolClass otherClass = new SchoolClass();
        otherClass.setId(300L);
        otherClass.setGrade("5");
        otherClass.setSection("A");
        otherClass.setHomeroomTeacher(otherTeacher);

        when(teacherRepository.findByUserUsername("admin_gv")).thenReturn(Optional.of(adminTeacher));
        when(subjectRepository.findById(2L)).thenReturn(Optional.of(subject));
        when(schoolClassRepository.findById(300L)).thenReturn(Optional.of(otherClass));
        when(materialRepository.save(any(Material.class))).thenAnswer(inv -> {
            Material m = inv.getArgument(0);
            m.setId(77L);
            return m;
        });
        when(materialFileRepository.save(any(MaterialFile.class))).thenAnswer(inv -> {
            MaterialFile mf = inv.getArgument(0);
            mf.setId(770L);
            return mf;
        });
        when(materialRepository.findById(77L)).thenReturn(Optional.of(new Material()));

        MockMultipartFile pdfFile = new MockMultipartFile(
                "file", "toan5.pdf", "application/pdf", createMinimalValidPdfBytes());

        Material created = materialService.uploadMaterialPdf(
                "admin_gv", "Toán 5", null, 2L, List.of(300L), "primary", pdfFile, true);
        assertNotNull(created);
        verify(materialClassRepository, times(1)).save(any());
    }

    @Test
    void getMyMaterials_adminReturnsSortedByCreatedAtDescAndIdDesc() {
        Authentication adminAuth = new org.springframework.security.authentication.UsernamePasswordAuthenticationToken(
                "admin", "pw", List.of(new SimpleGrantedAuthority("ADMIN")));
        when(materialRepository.findAll(any(org.springframework.data.domain.Sort.class)))
                .thenReturn(List.of());

        materialService.getMyMaterials(adminAuth);

        ArgumentCaptor<org.springframework.data.domain.Sort> sortCaptor =
                ArgumentCaptor.forClass(org.springframework.data.domain.Sort.class);
        verify(materialRepository).findAll(sortCaptor.capture());
        List<org.springframework.data.domain.Sort.Order> orders = sortCaptor.getValue().toList();
        assertEquals(2, orders.size());
        assertEquals("createdAt", orders.get(0).getProperty());
        assertEquals(org.springframework.data.domain.Sort.Direction.DESC, orders.get(0).getDirection());
        assertEquals("id", orders.get(1).getProperty());
        assertEquals(org.springframework.data.domain.Sort.Direction.DESC, orders.get(1).getDirection());
    }
}
