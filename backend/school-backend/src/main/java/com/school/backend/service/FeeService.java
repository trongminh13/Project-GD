package com.school.backend.service;

import com.razorpay.Order;
import com.razorpay.RazorpayClient;
import com.razorpay.RazorpayException;
import com.razorpay.Utils;
import com.school.backend.entity.FeePayment;
import com.school.backend.entity.FeeStructure;
import com.school.backend.entity.Student;
import com.school.backend.payload.FeeStatement;
import com.school.backend.payload.RazorpayOrderRequest;
import com.school.backend.payload.RazorpayVerifyRequest;
import com.school.backend.repository.FeePaymentRepository;
import com.school.backend.repository.FeeStructureRepository;
import com.school.backend.repository.StudentRepository;
import com.school.backend.security.SchoolAccessPolicy;
import org.json.JSONObject;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.security.access.AccessDeniedException;
import org.springframework.security.core.Authentication;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.math.BigDecimal;
import java.time.LocalDate;
import java.util.List;
import java.util.stream.Collectors;

@Service
public class FeeService {

    @Autowired
    private FeePaymentRepository feePaymentRepository;

    @Autowired
    private FeeStructureRepository feeStructureRepository;

    @Autowired
    private StudentRepository studentRepository;

    @Autowired
    private SchoolAccessPolicy accessPolicy;

    @Value("${razorpay.key.id:rzp_test_placeholder}")
    private String razorpayKeyId;

    @Value("${razorpay.key.secret:rzp_secret_placeholder}")
    private String razorpayKeySecret;

    public FeeStatement getFeeStatement(Long studentId) {
        Student student = studentRepository.findById(studentId)
                .orElseThrow(() -> new RuntimeException("Student not found"));

        List<FeePayment> paidFees = feePaymentRepository.findByStudentId(studentId).stream()
                .filter(p -> "PAID".equalsIgnoreCase(p.getStatus()))
                .collect(Collectors.toList());

        List<FeeStructure> allClassFees = (student.getSchoolClass() != null)
                ? feeStructureRepository.findBySchoolClassId(student.getSchoolClass().getId())
                : List.of();

        List<Long> paidStructureIds = paidFees.stream()
                .filter(p -> p.getFeeStructure() != null)
                .map(p -> p.getFeeStructure().getId())
                .collect(Collectors.toList());

        List<FeeStructure> pendingFees = allClassFees.stream()
                .filter(f -> !paidStructureIds.contains(f.getId()))
                .collect(Collectors.toList());

        BigDecimal totalPending = pendingFees.stream()
                .map(FeeStructure::getAmount)
                .reduce(BigDecimal.ZERO, BigDecimal::add);

        FeeStatement statement = new FeeStatement();
        statement.setPaidFees(paidFees);
        statement.setPendingFees(pendingFees);
        statement.setTotalPending(totalPending);
        return statement;
    }

    public String createRazorpayOrder(RazorpayOrderRequest request) throws RazorpayException {
        if (request == null || request.getStudentId() == null) {
            throw new IllegalArgumentException("Student ID is required to create order");
        }

        Student student = studentRepository.findById(request.getStudentId())
                .orElseThrow(() -> new RuntimeException("Student not found with ID: " + request.getStudentId()));

        FeeStructure feeStructure = null;
        BigDecimal finalAmount;

        if (request.getFeeStructureId() != null) {
            feeStructure = feeStructureRepository.findById(request.getFeeStructureId())
                    .orElseThrow(() -> new IllegalArgumentException(
                            "Không tìm thấy cấu trúc học phí ID: " + request.getFeeStructureId()));
            // Server-Authoritative: Luôn lấy số tiền từ DB, bỏ qua amount do client gửi
            finalAmount = feeStructure.getAmount();
        } else {
            // Server-Authoritative: Tính từ tổng dư nợ thực tế trong DB
            finalAmount = getFeeStatement(student.getId()).getTotalPending();
        }

        if (finalAmount == null || finalAmount.compareTo(BigDecimal.ZERO) <= 0) {
            throw new IllegalArgumentException("Không có khoản học phí hợp lệ cần thanh toán.");
        }

        // External Network I/O is performed OUTSIDE of database transaction
        // to prevent connection pool exhaustion in HikariCP.
        RazorpayClient razorpay = new RazorpayClient(razorpayKeyId, razorpayKeySecret);

        JSONObject orderRequest = new JSONObject();
        // Amount is in paise (1 INR = 100 paise)
        orderRequest.put("amount", finalAmount.multiply(new BigDecimal("100")).intValue());
        orderRequest.put("currency", "INR");
        orderRequest.put("receipt", "fee_rcpt_" + System.currentTimeMillis());

        Order order = razorpay.orders.create(orderRequest);
        String orderId = order.get("id");

        // Save PENDING transaction
        savePendingPayment(student, feeStructure, finalAmount, orderId);

        return orderId;
    }

    @Transactional(rollbackFor = Exception.class)
    public FeePayment savePendingPayment(Student student, FeeStructure feeStructure, BigDecimal amount, String orderId) {
        FeePayment pendingPayment = new FeePayment();
        pendingPayment.setStudent(student);
        pendingPayment.setFeeStructure(feeStructure);
        pendingPayment.setAmountPaid(amount);
        pendingPayment.setTransactionId(orderId);
        pendingPayment.setStatus("PENDING");
        pendingPayment.setMode("ONLINE");
        pendingPayment.setPaymentDate(LocalDate.now());
        return feePaymentRepository.save(pendingPayment);
    }

    @Transactional(rollbackFor = Exception.class)
    public FeePayment verifyRazorpayPayment(RazorpayVerifyRequest request) throws RazorpayException {
        return verifyRazorpayPaymentInternal(request, null, false);
    }

    @Transactional(rollbackFor = Exception.class)
    public FeePayment verifyRazorpayPayment(RazorpayVerifyRequest request, Authentication auth) throws RazorpayException {
        if (auth == null) {
            throw new AccessDeniedException("Yêu cầu xác thực để xác minh thanh toán.");
        }
        return verifyRazorpayPaymentInternal(request, auth, true);
    }

    private FeePayment verifyRazorpayPaymentInternal(
            RazorpayVerifyRequest request,
            Authentication auth,
            boolean enforceAccessPolicy) throws RazorpayException {
        if (request == null || request.getRazorpayOrderId() == null
                || request.getRazorpayPaymentId() == null
                || request.getRazorpaySignature() == null) {
            throw new IllegalArgumentException("Missing Razorpay signature or payment details");
        }

        // Idempotency: Kiểm tra giao dịch đã xử lý trước đó
        FeePayment alreadyProcessed = feePaymentRepository.findFirstByTransactionId(request.getRazorpayPaymentId()).orElse(null);
        if (alreadyProcessed != null && "PAID".equalsIgnoreCase(alreadyProcessed.getStatus())) {
            if (enforceAccessPolicy && alreadyProcessed.getStudent() != null) {
                accessPolicy.verifyCanAccessStudent(auth, alreadyProcessed.getStudent().getId());
            }
            return alreadyProcessed;
        }

        // Chống TOCTOU: Tra cứu bản ghi PENDING theo orderId và kiểm tra quyền TRƯỚC khi xác thực & ghi PAID
        FeePayment payment = feePaymentRepository.findFirstByTransactionId(request.getRazorpayOrderId())
                .orElseThrow(() -> new IllegalStateException("Payment record not found for Order ID: " + request.getRazorpayOrderId()));

        if (enforceAccessPolicy) {
            if (payment.getStudent() == null) {
                throw new AccessDeniedException("Giao dịch không gắn với học sinh hợp lệ.");
            }
            accessPolicy.verifyCanAccessStudent(auth, payment.getStudent().getId());
        }

        JSONObject options = new JSONObject();
        options.put("razorpay_order_id", request.getRazorpayOrderId());
        options.put("razorpay_payment_id", request.getRazorpayPaymentId());
        options.put("razorpay_signature", request.getRazorpaySignature());

        boolean status = Utils.verifyPaymentSignature(options, razorpayKeySecret);
        if (!status) {
            throw new IllegalArgumentException("Invalid Razorpay Signature");
        }

        payment.setStatus("PAID");
        payment.setTransactionId(request.getRazorpayPaymentId());
        payment.setPaymentDate(LocalDate.now());
        return feePaymentRepository.save(payment);
    }

    public List<FeePayment> getFeesByStudent(Long studentId) {
        return feePaymentRepository.findByStudentId(studentId);
    }

    public FeePayment saveFeePayment(FeePayment feePayment) {
        return feePaymentRepository.save(feePayment);
    }
}
