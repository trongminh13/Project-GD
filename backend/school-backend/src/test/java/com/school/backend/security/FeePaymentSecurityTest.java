package com.school.backend.security;

import com.school.backend.controller.FeeController;
import com.school.backend.entity.FeePayment;
import com.school.backend.entity.Student;
import com.school.backend.payload.RazorpayOrderRequest;
import com.school.backend.payload.RazorpayVerifyRequest;
import com.school.backend.repository.FeePaymentRepository;
import com.school.backend.repository.FeeStructureRepository;
import com.school.backend.repository.StudentRepository;
import com.school.backend.service.FeeService;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.InjectMocks;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.springframework.security.access.AccessDeniedException;
import org.springframework.security.authentication.UsernamePasswordAuthenticationToken;
import org.springframework.security.core.authority.SimpleGrantedAuthority;
import org.springframework.security.core.context.SecurityContextHolder;

import java.math.BigDecimal;
import java.util.Collections;
import java.util.List;
import java.util.Optional;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.Mockito.*;

@ExtendWith(MockitoExtension.class)
class FeePaymentSecurityTest {

    @Mock
    private FeePaymentRepository feePaymentRepository;
    @Mock
    private FeeStructureRepository feeStructureRepository;
    @Mock
    private StudentRepository studentRepository;
    @Mock
    private SchoolAccessPolicy accessPolicy;
    @InjectMocks
    private FeeService feeService;

    @Mock
    private FeeService mockedFeeService;
    @Mock
    private SchoolAccessPolicy controllerAccessPolicy;
    @InjectMocks
    private FeeController feeController;

    @AfterEach
    void tearDown() {
        SecurityContextHolder.clearContext();
    }

    @Test
    void createRazorpayOrder_rejectsNonExistentFeeStructureAndIgnoresClientAmount() {
        Student student = new Student();
        student.setId(1L);
        when(studentRepository.findById(1L)).thenReturn(Optional.of(student));
        when(feeStructureRepository.findById(999L)).thenReturn(Optional.empty());

        RazorpayOrderRequest req = new RazorpayOrderRequest();
        req.setStudentId(1L);
        req.setFeeStructureId(999L);
        req.setAmount(BigDecimal.valueOf(0.01));

        assertThrows(IllegalArgumentException.class, () -> feeService.createRazorpayOrder(req));
    }

    @Test
    void createRazorpayOrder_rejectsZeroPendingBalanceWhenNoFeeStructureProvided() {
        Student student = new Student();
        student.setId(1L);
        when(studentRepository.findById(1L)).thenReturn(Optional.of(student));
        when(feePaymentRepository.findByStudentId(1L)).thenReturn(Collections.emptyList());

        RazorpayOrderRequest req = new RazorpayOrderRequest();
        req.setStudentId(1L);
        req.setAmount(BigDecimal.valueOf(1)); // Bị bỏ qua, không dùng fallback 100

        assertThrows(IllegalArgumentException.class, () -> feeService.createRazorpayOrder(req));
    }

    @Test
    void verifyRazorpayPayment_checksAccessPolicyBeforeSavingPaidStatus_noToctou() {
        var auth = new UsernamePasswordAuthenticationToken(
                "parent_other", "N/A", List.of(new SimpleGrantedAuthority("PARENT")));

        Student student = new Student();
        student.setId(55L);
        FeePayment pending = new FeePayment();
        pending.setId(100L);
        pending.setStudent(student);
        pending.setStatus("PENDING");
        pending.setTransactionId("order_xyz");

        when(feePaymentRepository.findFirstByTransactionId("pay_xyz")).thenReturn(Optional.empty());
        when(feePaymentRepository.findFirstByTransactionId("order_xyz")).thenReturn(Optional.of(pending));
        when(accessPolicy.verifyCanAccessStudent(auth, 55L))
                .thenThrow(new AccessDeniedException("Không phải phụ huynh của học sinh này."));

        RazorpayVerifyRequest req = new RazorpayVerifyRequest();
        req.setRazorpayOrderId("order_xyz");
        req.setRazorpayPaymentId("pay_xyz");
        req.setRazorpaySignature("sig_xyz");

        assertThrows(AccessDeniedException.class, () -> feeService.verifyRazorpayPayment(req, auth));
        verify(feePaymentRepository, never()).save(any());
    }

    @Test
    void verifyRazorpayPayment_rejectsMissingPendingOrder_noZeroAmountFallback() {
        var auth = new UsernamePasswordAuthenticationToken(
                "parent1", "N/A", List.of(new SimpleGrantedAuthority("PARENT")));

        when(feePaymentRepository.findFirstByTransactionId("pay_new")).thenReturn(Optional.empty());
        when(feePaymentRepository.findFirstByTransactionId("order_missing")).thenReturn(Optional.empty());

        RazorpayVerifyRequest req = new RazorpayVerifyRequest();
        req.setRazorpayOrderId("order_missing");
        req.setRazorpayPaymentId("pay_new");
        req.setRazorpaySignature("sig");
        req.setStudentId(1L);

        assertThrows(IllegalStateException.class, () -> feeService.verifyRazorpayPayment(req, auth));
        verify(feePaymentRepository, never()).save(any());
    }

    @Test
    void feeController_verifyPayment_rethrowsAccessDeniedInsteadOf400() throws Exception {
        var auth = new UsernamePasswordAuthenticationToken(
                "parent_other", "N/A", List.of(new SimpleGrantedAuthority("PARENT")));
        SecurityContextHolder.getContext().setAuthentication(auth);

        RazorpayVerifyRequest req = new RazorpayVerifyRequest();
        when(mockedFeeService.verifyRazorpayPayment(req, auth))
                .thenThrow(new AccessDeniedException("Forbidden"));

        assertThrows(AccessDeniedException.class, () -> feeController.verifyPayment(req));
    }
}
