package com.school.backend.security;

import com.school.backend.config.BlindIndexHelper;
import com.school.backend.entity.LeaveRequest;
import com.school.backend.entity.Parent;
import com.school.backend.entity.Student;
import com.school.backend.repository.GuardianStudentRepository;
import com.school.backend.repository.LeaveRequestRepository;
import com.school.backend.repository.ParentRepository;
import com.school.backend.service.LeaveRequestService;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.InjectMocks;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.springframework.security.access.AccessDeniedException;
import org.springframework.test.util.ReflectionTestUtils;
import org.springframework.web.server.ResponseStatusException;

import javax.crypto.spec.SecretKeySpec;
import java.nio.charset.StandardCharsets;
import java.util.Optional;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.*;

@ExtendWith(MockitoExtension.class)
class LeaveRequestCancelSecurityTest {

    @Mock private LeaveRequestRepository leaveRequestRepository;
    @Mock private ParentRepository parentRepository;
    @Mock private GuardianStudentRepository guardianStudentRepository;

    private BlindIndexHelper blindIndexHelper;

    @InjectMocks
    private LeaveRequestService leaveRequestService;

    @BeforeEach
    void setUp() {
        byte[] keyBytes = "0123456789abcdef0123456789abcdef".getBytes(StandardCharsets.UTF_8);
        blindIndexHelper = new BlindIndexHelper(new SecretKeySpec(keyBytes, "HmacSHA256"));
        ReflectionTestUtils.setField(leaveRequestService, "blindIndexHelper", blindIndexHelper);
    }

    @Test
    void cancelLeaveRequest_pendingByOwner_updatesStatusToCancelled() {
        Parent guardian = new Parent();
        guardian.setId(10L);
        guardian.setPhone("0912345678");

        Student student = new Student();
        student.setId(100L);

        LeaveRequest lr = new LeaveRequest();
        lr.setId(50L);
        lr.setStatus("PENDING");
        lr.setSubmittedByGuardian(guardian);
        lr.setStudent(student);

        when(parentRepository.findByPhoneHash(blindIndexHelper.hashPhone("0912345678")))
                .thenReturn(Optional.of(guardian));
        when(leaveRequestRepository.findById(50L)).thenReturn(Optional.of(lr));
        when(leaveRequestRepository.save(any(LeaveRequest.class))).thenAnswer(inv -> inv.getArgument(0));

        LeaveRequest res = leaveRequestService.cancelLeaveRequest(50L, "0912345678");
        assertEquals("CANCELLED", res.getStatus());
        verify(leaveRequestRepository, times(1)).save(lr);
    }

    @Test
    void cancelLeaveRequest_byUnrelatedParent_throwsAccessDenied() {
        Parent intruder = new Parent();
        intruder.setId(99L);

        Parent realOwner = new Parent();
        realOwner.setId(10L);

        Student student = new Student();
        student.setId(100L);

        LeaveRequest lr = new LeaveRequest();
        lr.setId(50L);
        lr.setStatus("PENDING");
        lr.setSubmittedByGuardian(realOwner);
        lr.setStudent(student);

        when(parentRepository.findByPhoneHash(blindIndexHelper.hashPhone("0999999999")))
                .thenReturn(Optional.of(intruder));
        when(leaveRequestRepository.findById(50L)).thenReturn(Optional.of(lr));
        when(guardianStudentRepository.findByGuardianIdAndStudentId(99L, 100L)).thenReturn(Optional.empty());

        assertThrows(AccessDeniedException.class,
                () -> leaveRequestService.cancelLeaveRequest(50L, "0999999999"));
        verify(leaveRequestRepository, never()).save(any());
    }

    @Test
    void cancelLeaveRequest_alreadyApproved_throwsBadRequest() {
        Parent guardian = new Parent();
        guardian.setId(10L);

        LeaveRequest lr = new LeaveRequest();
        lr.setId(51L);
        lr.setStatus("APPROVED");
        lr.setSubmittedByGuardian(guardian);

        when(parentRepository.findByPhoneHash(blindIndexHelper.hashPhone("0912345678")))
                .thenReturn(Optional.of(guardian));
        when(leaveRequestRepository.findById(51L)).thenReturn(Optional.of(lr));

        assertThrows(ResponseStatusException.class,
                () -> leaveRequestService.cancelLeaveRequest(51L, "0912345678"));
        verify(leaveRequestRepository, never()).save(any());
    }
}
