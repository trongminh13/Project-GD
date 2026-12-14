package com.school.backend.security;

import com.fasterxml.jackson.databind.ObjectMapper;
import com.school.backend.entity.Notification;
import com.school.backend.entity.User;
import com.school.backend.entity.UserDevice;
import com.school.backend.enums.AudienceType;
import com.school.backend.enums.NotificationType;
import com.school.backend.enums.Role;
import com.school.backend.payload.request.SendNotificationRequest;
import com.school.backend.repository.*;
import com.school.backend.service.FcmPushService;
import com.school.backend.service.NotificationService;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.InjectMocks;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.springframework.security.access.AccessDeniedException;
import org.springframework.test.util.ReflectionTestUtils;

import java.util.List;
import java.util.Optional;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.*;

@ExtendWith(MockitoExtension.class)
class EventAndFcmSecurityTest {

    @Mock private NotificationRepository notificationRepository;
    @Mock private NotificationRecipientRepository notificationRecipientRepository;
    @Mock private UserDeviceRepository userDeviceRepository;
    @Mock private UserRepository userRepository;
    @Mock private StudentRepository studentRepository;
    @Mock private TeacherRepository teacherRepository;
    @Mock private TeachingAssignmentRepository teachingAssignmentRepository;
    @Mock private SchoolClassRepository schoolClassRepository;
    @Mock private ParentRepository parentRepository;
    @Mock private GuardianStudentRepository guardianStudentRepository;
    @Mock private FcmPushService fcmPushService;

    @InjectMocks
    private NotificationService notificationService;

    @BeforeEach
    void setUp() {
        ReflectionTestUtils.setField(notificationService, "objectMapper", new ObjectMapper());
    }

    @Test
    void sendEventNotification_byAdminToAll_savesEventFieldsAndDispatchesFcm() {
        User admin = new User();
        admin.setId(1L);
        admin.setUsername("admin");
        admin.setRole(Role.ADMIN);

        User parentUser = new User();
        parentUser.setId(10L);
        parentUser.setUsername("0912000101");
        parentUser.setRole(Role.PARENT);

        UserDevice device = UserDevice.builder()
                .id(5L)
                .user(parentUser)
                .deviceToken("fcm-token-xyz")
                .platform("ANDROID")
                .isActive(true)
                .build();

        when(userRepository.findById(1L)).thenReturn(Optional.of(admin));
        when(notificationRepository.save(any(Notification.class))).thenAnswer(inv -> {
            Notification n = inv.getArgument(0);
            n.setId(100L);
            return n;
        });
        when(userRepository.findAll()).thenReturn(List.of(admin, parentUser));
        when(userDeviceRepository.findByUserIdInAndIsActiveTrue(anyList())).thenReturn(List.of(device));
        when(fcmPushService.sendRawMessageJson(anyString())).thenReturn(true);

        SendNotificationRequest req = SendNotificationRequest.builder()
                .title("Họp phụ huynh học kỳ 1")
                .body("Kính mời phụ huynh tham dự họp sơ kết.")
                .notificationType(NotificationType.EVENT)
                .audienceType(AudienceType.ALL)
                .eventDate("20/12/2026 08:00")
                .location("Hội trường A")
                .build();

        Notification saved = notificationService.sendNotification(1L, req);

        assertEquals(NotificationType.EVENT, saved.getNotificationType());
        assertEquals("20/12/2026 08:00", saved.getEventDate());
        assertEquals("Hội trường A", saved.getLocation());
        verify(fcmPushService).sendRawMessageJson(contains("fcm-token-xyz"));
    }

    @Test
    void sendEventNotification_byTeacherToAll_isBlockedWithAccessDenied() {
        User teacher = new User();
        teacher.setId(2L);
        teacher.setUsername("gv_ha");
        teacher.setRole(Role.TEACHER);

        when(userRepository.findById(2L)).thenReturn(Optional.of(teacher));

        SendNotificationRequest req = SendNotificationRequest.builder()
                .title("Sự kiện toàn trường")
                .body("Nội dung")
                .notificationType(NotificationType.EVENT)
                .audienceType(AudienceType.ALL)
                .build();

        assertThrows(AccessDeniedException.class,
                () -> notificationService.sendNotification(2L, req));
        verify(notificationRepository, never()).save(any());
    }
}
