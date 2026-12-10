package com.school.backend.security;

import com.school.backend.controller.StudentController;
import com.school.backend.entity.*;
import com.school.backend.enums.AudienceType;
import com.school.backend.enums.Role;
import com.school.backend.payload.request.SendNotificationRequest;
import com.school.backend.repository.*;
import com.school.backend.service.HomeworkService;
import com.school.backend.service.NotificationService;
import com.school.backend.service.StudentService;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.InjectMocks;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.AccessDeniedException;
import org.springframework.security.core.Authentication;

import java.util.Collections;
import java.util.List;
import java.util.Optional;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.*;

@ExtendWith(MockitoExtension.class)
class IdorAuthorizationSecurityTest {

    @Mock
    private StudentService studentService;
    @Mock
    private SchoolAccessPolicy accessPolicy;
    @InjectMocks
    private StudentController studentController;

    @Mock
    private HomeworkRepository homeworkRepository;
    @InjectMocks
    private HomeworkService homeworkService;

    @Mock
    private NotificationRepository notificationRepository;
    @Mock
    private NotificationRecipientRepository notificationRecipientRepository;
    @Mock
    private UserDeviceRepository userDeviceRepository;
    @Mock
    private UserRepository userRepository;
    @Mock
    private StudentRepository studentRepository;
    @Mock
    private SchoolClassRepository schoolClassRepository;
    @Mock
    private TeacherRepository teacherRepository;
    @Mock
    private TeachingAssignmentRepository teachingAssignmentRepository;
    @InjectMocks
    private NotificationService notificationService;

    @Test
    void studentController_getStudentById_delegatesToAccessPolicyAndBlocksUnauthorizedTeacher() {
        Authentication auth = mock(Authentication.class);
        when(accessPolicy.verifyCanAccessStudent(auth, 99L))
                .thenThrow(new AccessDeniedException("Không có quyền truy cập hồ sơ học sinh này."));

        assertThrows(AccessDeniedException.class, () -> studentController.getStudentById(99L, auth));

        Student allowed = new Student();
        allowed.setId(10L);
        when(accessPolicy.verifyCanAccessStudent(auth, 10L)).thenReturn(allowed);

        ResponseEntity<Student> res = studentController.getStudentById(10L, auth);
        assertEquals(200, res.getStatusCode().value());
        assertEquals(10L, res.getBody().getId());
    }

    @Test
    void homeworkService_getHomeworkDetails_blocksOtherTeacherAndAllowsOwner() {
        User ownerUser = new User();
        ownerUser.setUsername("T001");
        Teacher owner = new Teacher();
        owner.setId(1L);
        owner.setUser(ownerUser);

        Homework hw = new Homework();
        hw.setId(50L);
        hw.setCreatedByTeacher(owner);

        when(homeworkRepository.findById(50L)).thenReturn(Optional.of(hw));

        assertThrows(AccessDeniedException.class, () -> homeworkService.getHomeworkDetails(50L, "T002"));
        assertSame(hw, homeworkService.getHomeworkDetails(50L, "T001"));
    }

    @Test
    void notificationService_blocksTeacherBroadcastAllAndGrade() {
        User teacherUser = new User();
        teacherUser.setId(2L);
        teacherUser.setUsername("T001");
        teacherUser.setRole(Role.TEACHER);
        when(userRepository.findById(2L)).thenReturn(Optional.of(teacherUser));

        SendNotificationRequest allReq = new SendNotificationRequest();
        allReq.setTitle("Test");
        allReq.setBody("Body");
        allReq.setAudienceType(AudienceType.ALL);

        assertThrows(AccessDeniedException.class, () -> notificationService.sendNotification(2L, allReq));

        SendNotificationRequest gradeReq = new SendNotificationRequest();
        gradeReq.setTitle("Test");
        gradeReq.setBody("Body");
        gradeReq.setAudienceType(AudienceType.GRADE);
        gradeReq.setTargetId("1");

        assertThrows(AccessDeniedException.class, () -> notificationService.sendNotification(2L, gradeReq));
    }

    @Test
    void notificationService_blocksTeacherSendingToUnassignedClass() {
        User teacherUser = new User();
        teacherUser.setId(2L);
        teacherUser.setUsername("T001");
        teacherUser.setRole(Role.TEACHER);
        when(userRepository.findById(2L)).thenReturn(Optional.of(teacherUser));

        Teacher teacher = new Teacher();
        teacher.setId(10L);
        teacher.setUser(teacherUser);
        when(teacherRepository.findByUserUsername("T001")).thenReturn(Optional.of(teacher));

        SchoolClass otherClass = new SchoolClass();
        otherClass.setId(99L);
        otherClass.setGrade("5");
        otherClass.setSection("A");
        when(schoolClassRepository.findAll()).thenReturn(List.of(otherClass));
        when(teachingAssignmentRepository.findByTeacherIdAndSchoolClassIdAndAcademicYearIsCurrentTrue(10L, 99L))
                .thenReturn(Collections.emptyList());

        SendNotificationRequest classReq = new SendNotificationRequest();
        classReq.setTitle("Test");
        classReq.setBody("Body");
        classReq.setAudienceType(AudienceType.CLASS);
        classReq.setTargetId("5 A");

        assertThrows(AccessDeniedException.class, () -> notificationService.sendNotification(2L, classReq));
    }

    @Test
    void notificationService_allowsAdminBroadcastAll() {
        User adminUser = new User();
        adminUser.setId(1L);
        adminUser.setUsername("admin");
        adminUser.setRole(Role.ADMIN);
        when(userRepository.findById(1L)).thenReturn(Optional.of(adminUser));
        when(notificationRepository.save(any(Notification.class))).thenAnswer(inv -> inv.getArgument(0));
        when(userRepository.findAll()).thenReturn(List.of(adminUser));

        SendNotificationRequest allReq = new SendNotificationRequest();
        allReq.setTitle("Toàn trường");
        allReq.setBody("Nội dung");
        allReq.setAudienceType(AudienceType.ALL);

        Notification saved = notificationService.sendNotification(1L, allReq);
        assertEquals("Ban Giám Hiệu", saved.getSenderName());
        verify(notificationRecipientRepository).saveAll(anyList());
    }
}
