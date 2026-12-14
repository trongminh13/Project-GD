package com.school.backend.controller;

import com.school.backend.entity.*;
import com.school.backend.repository.*;
import com.school.backend.security.services.UserDetailsImpl;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.Authentication;
import org.springframework.util.StringUtils;
import org.springframework.web.bind.annotation.*;

import java.time.LocalDateTime;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;

@RestController
@RequestMapping("/api/messages")
public class MessagingController {

    private static final int MAX_MESSAGE_LENGTH = 2000;

    @Autowired
    private ConversationRepository conversationRepository;

    @Autowired
    private MessageRepository messageRepository;

    @Autowired
    private TeacherRepository teacherRepository;

    @Autowired
    private ParentRepository parentRepository;

    @Autowired
    private StudentRepository studentRepository;

    @Autowired
    private GuardianStudentRepository guardianStudentRepository;

    @Autowired
    private TeachingAssignmentRepository teachingAssignmentRepository;

    @Autowired
    private UserRepository userRepository;

    @GetMapping("/conversations")
    @PreAuthorize("hasAnyAuthority('TEACHER','PARENT')")
    public ResponseEntity<?> listMyConversations(Authentication authentication) {
        if (authentication == null || !(authentication.getPrincipal() instanceof UserDetailsImpl user)) {
            return ResponseEntity.status(HttpStatus.UNAUTHORIZED).build();
        }
        boolean isTeacher = hasAuthority(authentication, "TEACHER");
        List<Conversation> list;
        if (isTeacher) {
            Teacher teacher = teacherRepository.findByUserId(user.getId()).orElse(null);
            if (teacher == null) {
                return ResponseEntity.ok(List.of());
            }
            list = conversationRepository.findByTeacherIdOrderByLastMessageAtDesc(teacher.getId());
        } else {
            Parent parent = parentRepository.findByUserId(user.getId()).orElse(null);
            if (parent == null) {
                return ResponseEntity.ok(List.of());
            }
            list = conversationRepository.findByParentIdOrderByLastMessageAtDesc(parent.getId());
        }
        return ResponseEntity.ok(list.stream().map(this::toConversationDto).toList());
    }

    @PostMapping("/conversations")
    @PreAuthorize("hasAnyAuthority('TEACHER','PARENT')")
    public ResponseEntity<?> openOrGetConversation(
            @RequestBody Map<String, Object> body,
            Authentication authentication) {
        if (authentication == null || !(authentication.getPrincipal() instanceof UserDetailsImpl user)) {
            return ResponseEntity.status(HttpStatus.UNAUTHORIZED).build();
        }
        Long studentId = body != null && body.get("studentId") instanceof Number n ? n.longValue() : null;
        if (studentId == null) {
            return ResponseEntity.badRequest().body(Map.of("message", "studentId is required"));
        }
        Student student = studentRepository.findById(studentId).orElse(null);
        if (student == null || student.getSchoolClass() == null) {
            return ResponseEntity.status(HttpStatus.NOT_FOUND).body(Map.of("message", "Student or class not found"));
        }

        Teacher teacher;
        Parent parent;
        if (hasAuthority(authentication, "PARENT")) {
            parent = parentRepository.findByUserId(user.getId()).orElse(null);
            Long teacherId = body.get("teacherId") instanceof Number n ? n.longValue() : null;
            if (parent == null || teacherId == null) {
                return ResponseEntity.badRequest().body(Map.of("message", "teacherId is required"));
            }
            if (guardianStudentRepository.findByGuardianIdAndStudentId(parent.getId(), studentId).isEmpty()) {
                return ResponseEntity.status(HttpStatus.FORBIDDEN)
                        .body(Map.of("message", "Bạn không phải phụ huynh của học sinh này."));
            }
            teacher = teacherRepository.findById(teacherId).orElse(null);
            if (teacher == null || !isTeacherAssignedToClass(teacher.getId(), student.getSchoolClass())) {
                return ResponseEntity.status(HttpStatus.FORBIDDEN)
                        .body(Map.of("message", "Giáo viên không giảng dạy/chủ nhiệm lớp của học sinh."));
            }
        } else {
            teacher = teacherRepository.findByUserId(user.getId()).orElse(null);
            Long parentId = body.get("parentId") instanceof Number n ? n.longValue() : null;
            if (teacher == null || parentId == null) {
                return ResponseEntity.badRequest().body(Map.of("message", "parentId is required"));
            }
            if (!isTeacherAssignedToClass(teacher.getId(), student.getSchoolClass())) {
                return ResponseEntity.status(HttpStatus.FORBIDDEN)
                        .body(Map.of("message", "Bạn không giảng dạy/chủ nhiệm lớp của học sinh."));
            }
            if (guardianStudentRepository.findByGuardianIdAndStudentId(parentId, studentId).isEmpty()) {
                return ResponseEntity.status(HttpStatus.FORBIDDEN)
                        .body(Map.of("message", "Phụ huynh không liên kết với học sinh này."));
            }
            parent = parentRepository.findById(parentId).orElse(null);
            if (parent == null) {
                return ResponseEntity.status(HttpStatus.NOT_FOUND).body(Map.of("message", "Parent not found"));
            }
        }

        Conversation conversation = conversationRepository
                .findByTeacherIdAndParentIdAndStudentId(teacher.getId(), parent.getId(), student.getId())
                .orElseGet(() -> {
                    Conversation c = new Conversation();
                    c.setTeacher(teacher);
                    c.setParent(parent);
                    c.setStudent(student);
                    return conversationRepository.save(c);
                });
        return ResponseEntity.ok(toConversationDto(conversation));
    }

    @GetMapping("/conversations/{id}/messages")
    @PreAuthorize("hasAnyAuthority('TEACHER','PARENT')")
    public ResponseEntity<?> getMessages(@PathVariable Long id, Authentication authentication) {
        Conversation conversation = conversationRepository.findById(id).orElse(null);
        if (conversation == null) {
            return ResponseEntity.status(HttpStatus.NOT_FOUND).body(Map.of("message", "Conversation not found"));
        }
        if (!isParticipant(conversation, authentication)) {
            return ResponseEntity.status(HttpStatus.FORBIDDEN).body(Map.of("message", "Access denied"));
        }
        List<Map<String, Object>> result = messageRepository
                .findByConversationIdOrderByCreatedAtAsc(id)
                .stream()
                .map(this::toMessageDto)
                .toList();
        return ResponseEntity.ok(result);
    }

    @PostMapping("/conversations/{id}/messages")
    @PreAuthorize("hasAnyAuthority('TEACHER','PARENT')")
    public ResponseEntity<?> sendMessage(
            @PathVariable Long id,
            @RequestBody Map<String, Object> body,
            Authentication authentication) {
        if (authentication == null || !(authentication.getPrincipal() instanceof UserDetailsImpl userDetails)) {
            return ResponseEntity.status(HttpStatus.UNAUTHORIZED).build();
        }
        Conversation conversation = conversationRepository.findById(id).orElse(null);
        if (conversation == null) {
            return ResponseEntity.status(HttpStatus.NOT_FOUND).body(Map.of("message", "Conversation not found"));
        }
        if (!isParticipant(conversation, authentication)) {
            return ResponseEntity.status(HttpStatus.FORBIDDEN).body(Map.of("message", "Access denied"));
        }

        String content = body != null && body.get("content") != null
                ? String.valueOf(body.get("content")).trim()
                : "";
        if (!StringUtils.hasText(content) || content.length() > MAX_MESSAGE_LENGTH) {
            return ResponseEntity.badRequest()
                    .body(Map.of("message", "content must be 1.." + MAX_MESSAGE_LENGTH + " chars"));
        }

        User sender = userRepository.findById(userDetails.getId()).orElse(null);
        if (sender == null) {
            return ResponseEntity.status(HttpStatus.UNAUTHORIZED).build();
        }

        Message msg = new Message();
        msg.setConversation(conversation);
        msg.setSenderUser(sender);
        msg.setSenderRole(hasAuthority(authentication, "TEACHER") ? "TEACHER" : "PARENT");
        msg.setContent(content);
        msg.setIsRead(false);
        Message saved = messageRepository.save(msg);

        conversation.setLastMessagePreview(content.length() > 120 ? content.substring(0, 120) : content);
        conversation.setLastMessageAt(LocalDateTime.now());
        conversationRepository.save(conversation);

        return ResponseEntity.status(HttpStatus.CREATED).body(toMessageDto(saved));
    }

    @PutMapping("/conversations/{id}/read")
    @PreAuthorize("hasAnyAuthority('TEACHER','PARENT')")
    public ResponseEntity<?> markConversationRead(@PathVariable Long id, Authentication authentication) {
        if (authentication == null || !(authentication.getPrincipal() instanceof UserDetailsImpl userDetails)) {
            return ResponseEntity.status(HttpStatus.UNAUTHORIZED).build();
        }
        Conversation conversation = conversationRepository.findById(id).orElse(null);
        if (conversation == null) {
            return ResponseEntity.status(HttpStatus.NOT_FOUND).body(Map.of("message", "Conversation not found"));
        }
        if (!isParticipant(conversation, authentication)) {
            return ResponseEntity.status(HttpStatus.FORBIDDEN).body(Map.of("message", "Access denied"));
        }

        List<Message> unread = messageRepository
                .findByConversationIdAndIsReadFalseAndSenderUserIdNot(id, userDetails.getId());
        LocalDateTime now = LocalDateTime.now();
        for (Message m : unread) {
            m.setIsRead(true);
            m.setReadAt(now);
        }
        messageRepository.saveAll(unread);
        return ResponseEntity.ok(Map.of("markedRead", unread.size()));
    }

    private boolean isParticipant(Conversation conversation, Authentication authentication) {
        if (authentication == null || !(authentication.getPrincipal() instanceof UserDetailsImpl user)) {
            return false;
        }
        if (hasAuthority(authentication, "TEACHER")) {
            return teacherRepository.findByUserId(user.getId())
                    .map(t -> conversation.getTeacher() != null && t.getId().equals(conversation.getTeacher().getId()))
                    .orElse(false);
        }
        if (hasAuthority(authentication, "PARENT")) {
            return parentRepository.findByUserId(user.getId())
                    .map(p -> conversation.getParent() != null && p.getId().equals(conversation.getParent().getId()))
                    .orElse(false);
        }
        return false;
    }

    private boolean isTeacherAssignedToClass(Long teacherId, SchoolClass schoolClass) {
        Teacher homeroom = schoolClass.getEffectiveHomeroomTeacher();
        if (homeroom != null && teacherId.equals(homeroom.getId())) {
            return true;
        }
        return !teachingAssignmentRepository
                .findByTeacherIdAndSchoolClassIdAndAcademicYearIsCurrentTrue(teacherId, schoolClass.getId())
                .isEmpty();
    }

    private static boolean hasAuthority(Authentication auth, String authority) {
        return auth.getAuthorities().stream().anyMatch(a -> authority.equals(a.getAuthority()));
    }

    private Map<String, Object> toConversationDto(Conversation c) {
        Map<String, Object> dto = new LinkedHashMap<>();
        dto.put("id", c.getId());
        dto.put("teacherId", c.getTeacher() != null ? c.getTeacher().getId() : null);
        dto.put("parentId", c.getParent() != null ? c.getParent().getId() : null);
        dto.put("studentId", c.getStudent() != null ? c.getStudent().getId() : null);
        dto.put("lastMessagePreview", c.getLastMessagePreview());
        dto.put("lastMessageAt", c.getLastMessageAt() != null ? c.getLastMessageAt().toString() : null);
        return dto;
    }

    private Map<String, Object> toMessageDto(Message m) {
        Map<String, Object> dto = new LinkedHashMap<>();
        dto.put("id", m.getId());
        dto.put("conversationId", m.getConversation() != null ? m.getConversation().getId() : null);
        dto.put("senderUserId", m.getSenderUser() != null ? m.getSenderUser().getId() : null);
        dto.put("senderRole", m.getSenderRole());
        dto.put("content", m.getContent());
        dto.put("isRead", m.getIsRead());
        dto.put("createdAt", m.getCreatedAt() != null ? m.getCreatedAt().toString() : null);
        return dto;
    }
}
