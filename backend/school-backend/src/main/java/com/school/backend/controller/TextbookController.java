package com.school.backend.controller;

import com.school.backend.entity.BookNote;
import com.school.backend.entity.BookProgress;
import com.school.backend.entity.Student;
import com.school.backend.entity.Subject;
import com.school.backend.entity.Textbook;
import com.school.backend.repository.BookNoteRepository;
import com.school.backend.repository.BookProgressRepository;
import com.school.backend.repository.StudentRepository;
import com.school.backend.repository.SubjectRepository;
import com.school.backend.repository.TextbookRepository;
import com.school.backend.security.services.UserDetailsImpl;
import com.school.backend.service.AuditLogService;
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
@RequestMapping("/api")
public class TextbookController {

    @Autowired
    private TextbookRepository textbookRepository;

    @Autowired
    private BookProgressRepository bookProgressRepository;

    @Autowired
    private BookNoteRepository bookNoteRepository;

    @Autowired
    private StudentRepository studentRepository;

    @Autowired
    private SubjectRepository subjectRepository;

    @Autowired(required = false)
    private AuditLogService auditLogService;

    private Student resolveCurrentStudent(Authentication authentication) {
        if (authentication == null || !(authentication.getPrincipal() instanceof UserDetailsImpl user)) {
            return null;
        }
        return studentRepository.findByUserId(user.getId()).orElse(null);
    }

    @GetMapping("/student/textbooks")
    @PreAuthorize("hasAuthority('STUDENT')")
    public ResponseEntity<List<Map<String, Object>>> getStudentTextbooks(
            @RequestParam(required = false) Integer gradeLevel,
            @RequestParam(required = false) String educationLevel,
            Authentication authentication) {
        Student student = resolveCurrentStudent(authentication);
        if (student == null) {
            return ResponseEntity.status(HttpStatus.NOT_FOUND).body(List.of());
        }

        List<Textbook> books;
        if (gradeLevel != null) {
            books = textbookRepository.findByGradeLevelAndIsActiveTrueOrderByTitleAsc(gradeLevel);
        } else if (StringUtils.hasText(educationLevel)) {
            books = textbookRepository.findByEducationLevelAndIsActiveTrueOrderByGradeLevelAscTitleAsc(
                    educationLevel.trim().toUpperCase());
        } else {
            Integer inferredGrade = parseGradeLevel(student.getSchoolClass() != null
                    ? student.getSchoolClass().getGrade()
                    : null);
            books = inferredGrade != null
                    ? textbookRepository.findByGradeLevelAndIsActiveTrueOrderByTitleAsc(inferredGrade)
                    : textbookRepository.findByIsActiveTrueOrderByGradeLevelAscTitleAsc();
        }

        Map<Long, BookProgress> progressMap = new LinkedHashMap<>();
        for (BookProgress progress : bookProgressRepository.findByStudentId(student.getId())) {
            if (progress.getTextbook() != null) {
                progressMap.put(progress.getTextbook().getId(), progress);
            }
        }

        List<Map<String, Object>> result = books.stream().map(book -> {
            BookProgress p = progressMap.get(book.getId());
            return toTextbookDto(book, p != null ? p.getCurrentPage() : 1);
        }).toList();
        return ResponseEntity.ok(result);
    }

    @PutMapping("/student/textbooks/{id}/progress")
    @PreAuthorize("hasAuthority('STUDENT')")
    public ResponseEntity<?> updateReadingProgress(
            @PathVariable Long id,
            @RequestBody Map<String, Object> body,
            Authentication authentication) {
        Student student = resolveCurrentStudent(authentication);
        if (student == null) {
            return ResponseEntity.status(HttpStatus.NOT_FOUND).body(Map.of("message", "Student profile not found"));
        }
        Textbook textbook = textbookRepository.findById(id).orElse(null);
        if (textbook == null || !Boolean.TRUE.equals(textbook.getIsActive())) {
            return ResponseEntity.status(HttpStatus.NOT_FOUND).body(Map.of("message", "Textbook not found"));
        }

        Integer requestedPage = parsePositiveInt(body != null ? body.get("currentPage") : null);
        if (requestedPage == null) {
            return ResponseEntity.badRequest().body(Map.of("message", "currentPage must be >= 1"));
        }
        int clampedPage = Math.min(requestedPage, Math.max(1, textbook.getPageCount()));

        BookProgress progress = bookProgressRepository
                .findByStudentIdAndTextbookId(student.getId(), textbook.getId())
                .orElseGet(() -> {
                    BookProgress bp = new BookProgress();
                    bp.setStudent(student);
                    bp.setTextbook(textbook);
                    return bp;
                });
        progress.setCurrentPage(clampedPage);
        progress.setLastReadAt(LocalDateTime.now());
        BookProgress saved = bookProgressRepository.save(progress);

        return ResponseEntity.ok(Map.of(
                "textbookId", textbook.getId(),
                "currentPage", saved.getCurrentPage(),
                "lastReadAt", String.valueOf(saved.getLastReadAt())));
    }

    @GetMapping("/student/textbooks/{id}/notes")
    @PreAuthorize("hasAuthority('STUDENT')")
    public ResponseEntity<?> getBookNotes(@PathVariable Long id, Authentication authentication) {
        Student student = resolveCurrentStudent(authentication);
        if (student == null) {
            return ResponseEntity.status(HttpStatus.NOT_FOUND).body(List.of());
        }
        List<Map<String, Object>> notes = bookNoteRepository
                .findByStudentIdAndTextbookIdOrderByPageNumberAscCreatedAtDesc(student.getId(), id)
                .stream()
                .map(this::toNoteDto)
                .toList();
        return ResponseEntity.ok(notes);
    }

    @PostMapping("/student/textbooks/{id}/notes")
    @PreAuthorize("hasAuthority('STUDENT')")
    public ResponseEntity<?> createBookNote(
            @PathVariable Long id,
            @RequestBody Map<String, Object> body,
            Authentication authentication) {
        Student student = resolveCurrentStudent(authentication);
        if (student == null) {
            return ResponseEntity.status(HttpStatus.NOT_FOUND).body(Map.of("message", "Student profile not found"));
        }
        Textbook textbook = textbookRepository.findById(id).orElse(null);
        if (textbook == null) {
            return ResponseEntity.status(HttpStatus.NOT_FOUND).body(Map.of("message", "Textbook not found"));
        }
        Integer pageNumber = parsePositiveInt(body != null ? body.get("pageNumber") : null);
        if (pageNumber == null || pageNumber > Math.max(1, textbook.getPageCount())) {
            return ResponseEntity.badRequest().body(Map.of("message", "Invalid pageNumber"));
        }
        String rawType = body.get("noteType") != null
                ? String.valueOf(body.get("noteType")).trim().toUpperCase()
                : "BOOKMARK";
        if (!"BOOKMARK".equals(rawType) && !"NOTE".equals(rawType)) {
            return ResponseEntity.badRequest().body(Map.of("message", "noteType must be BOOKMARK or NOTE"));
        }
        String content = body.get("content") != null ? String.valueOf(body.get("content")).trim() : null;
        if ("NOTE".equals(rawType) && !StringUtils.hasText(content)) {
            return ResponseEntity.badRequest().body(Map.of("message", "content is required for NOTE"));
        }

        BookNote note = new BookNote();
        note.setStudent(student);
        note.setTextbook(textbook);
        note.setPageNumber(pageNumber);
        note.setNoteType(rawType);
        note.setContent(content);
        BookNote saved = bookNoteRepository.save(note);
        return ResponseEntity.status(HttpStatus.CREATED).body(toNoteDto(saved));
    }

    @DeleteMapping("/student/textbooks/notes/{noteId}")
    @PreAuthorize("hasAuthority('STUDENT')")
    public ResponseEntity<?> deleteBookNote(@PathVariable Long noteId, Authentication authentication) {
        Student student = resolveCurrentStudent(authentication);
        if (student == null) {
            return ResponseEntity.status(HttpStatus.NOT_FOUND).body(Map.of("message", "Student profile not found"));
        }
        BookNote note = bookNoteRepository.findByIdAndStudentId(noteId, student.getId()).orElse(null);
        if (note == null) {
            return ResponseEntity.status(HttpStatus.NOT_FOUND).body(Map.of("message", "Note not found"));
        }
        bookNoteRepository.delete(note);
        return ResponseEntity.ok(Map.of("deleted", true, "id", noteId));
    }

    @PostMapping("/admin/textbooks")
    @PreAuthorize("hasAuthority('ADMIN')")
    public ResponseEntity<?> createTextbook(@RequestBody Map<String, Object> body) {
        String title = body != null && body.get("title") != null ? String.valueOf(body.get("title")).trim() : "";
        String subjectName = body != null && body.get("subjectName") != null
                ? String.valueOf(body.get("subjectName")).trim()
                : "";
        Integer gradeLevel = parsePositiveInt(body != null ? body.get("gradeLevel") : null);
        if (!StringUtils.hasText(title) || !StringUtils.hasText(subjectName)
                || gradeLevel == null || gradeLevel < 1 || gradeLevel > 12) {
            return ResponseEntity.badRequest().body(Map.of("message", "Invalid textbook metadata"));
        }

        Textbook book = new Textbook();
        book.setTitle(title);
        book.setSubjectName(subjectName);
        book.setGradeLevel(gradeLevel);
        book.setEducationLevel(resolveEducationLevel(gradeLevel));
        if (body.get("subjectId") instanceof Number num) {
            Subject subject = subjectRepository.findById(num.longValue()).orElse(null);
            book.setSubject(subject);
        }
        book.setPublisher(body.get("publisher") != null ? String.valueOf(body.get("publisher")).trim() : null);
        book.setSeriesName(body.get("seriesName") != null ? String.valueOf(body.get("seriesName")).trim() : null);
        Integer pageCount = parsePositiveInt(body.get("pageCount"));
        book.setPageCount(pageCount != null ? pageCount : 1);
        book.setFileUrl(body.get("fileUrl") != null ? String.valueOf(body.get("fileUrl")).trim() : null);
        book.setGcsObjectKey(body.get("gcsObjectKey") != null ? String.valueOf(body.get("gcsObjectKey")).trim() : null);
        book.setCoverImageUrl(
                body.get("coverImageUrl") != null ? String.valueOf(body.get("coverImageUrl")).trim() : null);
        book.setFileSizeLabel(
                body.get("fileSizeLabel") != null ? String.valueOf(body.get("fileSizeLabel")).trim() : null);
        book.setIsActive(true);

        Textbook saved = textbookRepository.save(book);
        if (auditLogService != null) {
            auditLogService.record("TEXTBOOK_CREATE", "Textbook", String.valueOf(saved.getId()),
                    "Created textbook: " + saved.getTitle());
        }
        return ResponseEntity.status(HttpStatus.CREATED).body(toTextbookDto(saved, 1));
    }

    private Map<String, Object> toTextbookDto(Textbook book, int currentPage) {
        Map<String, Object> dto = new LinkedHashMap<>();
        dto.put("id", book.getId());
        dto.put("title", book.getTitle());
        dto.put("subjectName", book.getSubjectName());
        dto.put("gradeLevel", book.getGradeLevel());
        dto.put("educationLevel", book.getEducationLevel());
        dto.put("publisher", book.getPublisher());
        dto.put("seriesName", book.getSeriesName());
        dto.put("pageCount", book.getPageCount());
        dto.put("currentPage", currentPage);
        dto.put("fileUrl", book.getFileUrl());
        dto.put("gcsObjectKey", book.getGcsObjectKey());
        dto.put("coverImageUrl", book.getCoverImageUrl());
        dto.put("fileSizeLabel", book.getFileSizeLabel());
        return dto;
    }

    private Map<String, Object> toNoteDto(BookNote note) {
        Map<String, Object> dto = new LinkedHashMap<>();
        dto.put("id", note.getId());
        dto.put("textbookId", note.getTextbook() != null ? note.getTextbook().getId() : null);
        dto.put("pageNumber", note.getPageNumber());
        dto.put("noteType", note.getNoteType());
        dto.put("content", note.getContent());
        dto.put("createdAt", note.getCreatedAt() != null ? note.getCreatedAt().toString() : null);
        return dto;
    }

    private static Integer parsePositiveInt(Object raw) {
        if (raw == null) {
            return null;
        }
        try {
            int value = raw instanceof Number n ? n.intValue() : Integer.parseInt(String.valueOf(raw).trim());
            return value >= 1 ? value : null;
        } catch (NumberFormatException e) {
            return null;
        }
    }

    private static Integer parseGradeLevel(String rawGrade) {
        if (!StringUtils.hasText(rawGrade)) {
            return null;
        }
        String digits = rawGrade.replaceAll("[^0-9]", "");
        if (digits.isEmpty()) {
            return null;
        }
        try {
            int level = Integer.parseInt(digits);
            return (level >= 1 && level <= 12) ? level : null;
        } catch (NumberFormatException e) {
            return null;
        }
    }

    private static String resolveEducationLevel(int gradeLevel) {
        if (gradeLevel <= 5) {
            return "PRIMARY";
        }
        if (gradeLevel <= 9) {
            return "MIDDLE";
        }
        return "HIGH";
    }
}
