package com.school.backend.security;

import com.school.backend.controller.StudentGameController;
import com.school.backend.controller.SupportLeadController;
import com.school.backend.controller.TextbookController;
import com.school.backend.entity.*;
import com.school.backend.repository.*;
import com.school.backend.security.services.UserDetailsImpl;
import com.school.backend.service.AuditLogService;
import jakarta.servlet.http.HttpServletRequest;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.InjectMocks;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.authentication.UsernamePasswordAuthenticationToken;
import org.springframework.security.core.Authentication;
import org.springframework.security.core.authority.SimpleGrantedAuthority;

import java.lang.reflect.Method;
import java.util.List;
import java.util.Map;
import java.util.Optional;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.*;

@ExtendWith(MockitoExtension.class)
class TextbookSupportAndGameSecurityTest {

    @Mock private TextbookRepository textbookRepository;
    @Mock private BookProgressRepository bookProgressRepository;
    @Mock private BookNoteRepository bookNoteRepository;
    @Mock private StudentRepository studentRepository;
    @Mock private SubjectRepository subjectRepository;
    @Mock private AuditLogService auditLogService;

    @Mock private SubscriptionPlanRepository subscriptionPlanRepository;
    @Mock private ConsultationRequestRepository consultationRequestRepository;
    @Mock private NewsletterSubscriptionRepository newsletterSubscriptionRepository;
    @Mock private UserRepository userRepository;

    @Mock private GameScoreRepository gameScoreRepository;
    @Mock private StudentBadgeRepository studentBadgeRepository;

    @InjectMocks private TextbookController textbookController;
    @InjectMocks private SupportLeadController supportLeadController;
    @InjectMocks private StudentGameController studentGameController;

    private Authentication studentAuth(Long userId, String username) {
        UserDetailsImpl principal = new UserDetailsImpl(
                userId, username, "hashed",
                false, List.of(new SimpleGrantedAuthority("STUDENT")));
        return new UsernamePasswordAuthenticationToken(principal, null, principal.getAuthorities());
    }

    @Test
    void controllers_enforceExpectedPreAuthorizeAuthorities() throws NoSuchMethodException {
        Method createBook = TextbookController.class.getMethod("createTextbook", Map.class);
        assertEquals("hasAuthority('ADMIN')", createBook.getAnnotation(PreAuthorize.class).value());

        Method updateProgress = TextbookController.class.getMethod(
                "updateReadingProgress", Long.class, Map.class, Authentication.class);
        assertEquals("hasAuthority('STUDENT')", updateProgress.getAnnotation(PreAuthorize.class).value());

        Method listConsultations = SupportLeadController.class.getMethod(
                "listConsultations", String.class, int.class, int.class);
        assertEquals("hasAuthority('ADMIN')", listConsultations.getAnnotation(PreAuthorize.class).value());

        Method submitScore = StudentGameController.class.getMethod(
                "submitGameScore", Map.class, Authentication.class);
        assertEquals("hasAuthority('STUDENT')", submitScore.getAnnotation(PreAuthorize.class).value());
    }

    @Test
    void textbookController_deleteNote_enforcesStudentOwnershipAndClampsProgress() {
        Student student = new Student();
        student.setId(7L);
        when(studentRepository.findByUserId(100L)).thenReturn(Optional.of(student));
        when(bookNoteRepository.findByIdAndStudentId(999L, 7L)).thenReturn(Optional.empty());

        ResponseEntity<?> deleteRes = textbookController.deleteBookNote(999L, studentAuth(100L, "hs1"));
        assertEquals(HttpStatus.NOT_FOUND, deleteRes.getStatusCode());
        verify(bookNoteRepository, never()).delete(any());

        Textbook book = new Textbook();
        book.setId(5L);
        book.setPageCount(80);
        book.setIsActive(true);
        when(textbookRepository.findById(5L)).thenReturn(Optional.of(book));
        when(bookProgressRepository.findByStudentIdAndTextbookId(7L, 5L)).thenReturn(Optional.empty());
        when(bookProgressRepository.save(any(BookProgress.class))).thenAnswer(inv -> inv.getArgument(0));

        ResponseEntity<?> progressRes = textbookController.updateReadingProgress(
                5L, Map.of("currentPage", 250), studentAuth(100L, "hs1"));
        assertEquals(HttpStatus.OK, progressRes.getStatusCode());
        assertEquals(80, ((Map<?, ?>) progressRes.getBody()).get("currentPage"));
    }

    @Test
    void supportLeadController_validatesPhoneEmailAndRecordsAuditLog() {
        HttpServletRequest req = mock(HttpServletRequest.class);
        when(req.getRemoteAddr()).thenReturn("127.0.0.1");

        ResponseEntity<?> badPhone = supportLeadController.submitConsultation(
                Map.of("fullName", "Phu Huynh", "phone", "123"), null, req);
        assertEquals(HttpStatus.BAD_REQUEST, badPhone.getStatusCode());

        ResponseEntity<?> badEmail = supportLeadController.subscribeNewsletter(
                Map.of("email", "not-an-email"), req);
        assertEquals(HttpStatus.BAD_REQUEST, badEmail.getStatusCode());

        when(consultationRequestRepository.save(any(ConsultationRequest.class))).thenAnswer(inv -> {
            ConsultationRequest c = inv.getArgument(0);
            c.setId(42L);
            return c;
        });
        ResponseEntity<?> okConsult = supportLeadController.submitConsultation(
                Map.of("fullName", "Nguyen Van A", "phone", "0912345678", "educationLevel", "THPT"),
                null, req);
        assertEquals(HttpStatus.CREATED, okConsult.getStatusCode());

        ConsultationRequest existing = new ConsultationRequest();
        existing.setId(42L);
        existing.setStatus("NEW");
        when(consultationRequestRepository.findById(42L)).thenReturn(Optional.of(existing));
        when(consultationRequestRepository.save(any(ConsultationRequest.class))).thenAnswer(inv -> inv.getArgument(0));

        ResponseEntity<?> statusRes = supportLeadController.updateConsultationStatus(
                42L, Map.of("status", "CONTACTED"), studentAuth(1L, "admin"));
        assertEquals(HttpStatus.OK, statusRes.getStatusCode());
        verify(auditLogService).record(eq("CONSULTATION_STATUS_UPDATE"), eq("ConsultationRequest"), eq("42"), anyString());
    }

    @Test
    void studentGameController_validatesScoreAndAwardsEligibleBadges() {
        Student student = new Student();
        student.setId(9L);
        when(studentRepository.findByUserId(200L)).thenReturn(Optional.of(student));

        ResponseEntity<?> invalid = studentGameController.submitGameScore(
                Map.of("gameCode", "MATH_SPRINT", "score", 120, "maxScore", 100),
                studentAuth(200L, "hs2"));
        assertEquals(HttpStatus.BAD_REQUEST, invalid.getStatusCode());

        when(gameScoreRepository.save(any(GameScore.class))).thenAnswer(inv -> {
            GameScore g = inv.getArgument(0);
            g.setId(11L);
            return g;
        });
        when(gameScoreRepository.countByStudentId(9L)).thenReturn(1L);
        when(studentBadgeRepository.existsByStudentIdAndBadgeCode(9L, "FIRST_GAME")).thenReturn(false);
        when(studentBadgeRepository.existsByStudentIdAndBadgeCode(9L, "PERFECT_SCORE")).thenReturn(false);
        when(studentBadgeRepository.save(any(StudentBadge.class))).thenAnswer(inv -> {
            StudentBadge b = inv.getArgument(0);
            b.setId(1L);
            return b;
        });

        ResponseEntity<?> ok = studentGameController.submitGameScore(
                Map.of("gameCode", "MATH_SPRINT", "subjectName", "Toán", "score", 100, "maxScore", 100),
                studentAuth(200L, "hs2"));
        assertEquals(HttpStatus.CREATED, ok.getStatusCode());
        List<?> badges = (List<?>) ((Map<?, ?>) ok.getBody()).get("newlyAwardedBadges");
        assertEquals(2, badges.size());
    }

    @Test
    void supportLeadController_rateLimitsExcessiveRequestsPerIp() {
        HttpServletRequest req = mock(HttpServletRequest.class);
        when(req.getRemoteAddr()).thenReturn("10.20.30.40");
        when(newsletterSubscriptionRepository.findByEmailIgnoreCase(anyString())).thenReturn(Optional.empty());
        when(newsletterSubscriptionRepository.save(any(NewsletterSubscription.class)))
                .thenAnswer(inv -> inv.getArgument(0));

        for (int i = 0; i < 15; i++) {
            ResponseEntity<?> res = supportLeadController.subscribeNewsletter(
                    Map.of("email", "user" + i + "@test.vn"), req);
            assertEquals(HttpStatus.OK, res.getStatusCode());
        }
        ResponseEntity<?> limited = supportLeadController.subscribeNewsletter(
                Map.of("email", "overflow@test.vn"), req);
        assertEquals(HttpStatus.TOO_MANY_REQUESTS, limited.getStatusCode());
    }
}
