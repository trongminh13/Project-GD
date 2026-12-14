package com.school.backend.controller;

import com.school.backend.entity.GameScore;
import com.school.backend.entity.Student;
import com.school.backend.entity.StudentBadge;
import com.school.backend.repository.GameScoreRepository;
import com.school.backend.repository.StudentBadgeRepository;
import com.school.backend.repository.StudentRepository;
import com.school.backend.security.services.UserDetailsImpl;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.Authentication;
import org.springframework.util.StringUtils;
import org.springframework.web.bind.annotation.*;

import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;

@RestController
@RequestMapping("/api/student/games")
public class StudentGameController {

    @Autowired
    private GameScoreRepository gameScoreRepository;

    @Autowired
    private StudentBadgeRepository studentBadgeRepository;

    @Autowired
    private StudentRepository studentRepository;

    private Student resolveCurrentStudent(Authentication authentication) {
        if (authentication == null || !(authentication.getPrincipal() instanceof UserDetailsImpl user)) {
            return null;
        }
        return studentRepository.findByUserId(user.getId()).orElse(null);
    }

    @GetMapping("/summary")
    @PreAuthorize("hasAuthority('STUDENT')")
    public ResponseEntity<?> getMyGameSummary(Authentication authentication) {
        Student student = resolveCurrentStudent(authentication);
        if (student == null) {
            return ResponseEntity.status(HttpStatus.NOT_FOUND).body(Map.of("message", "Student profile not found"));
        }

        List<GameScore> scores = gameScoreRepository.findByStudentIdOrderByPlayedAtDesc(student.getId());
        Map<String, Integer> highScores = new LinkedHashMap<>();
        for (GameScore gs : scores) {
            highScores.merge(gs.getGameCode(), gs.getScore(), Math::max);
        }

        List<Map<String, Object>> badges = studentBadgeRepository
                .findByStudentIdOrderByAwardedAtDesc(student.getId())
                .stream()
                .map(this::toBadgeDto)
                .toList();

        Map<String, Object> response = new LinkedHashMap<>();
        response.put("totalPlays", scores.size());
        response.put("highScores", highScores);
        response.put("badges", badges);
        return ResponseEntity.ok(response);
    }

    @PostMapping("/scores")
    @PreAuthorize("hasAuthority('STUDENT')")
    public ResponseEntity<?> submitGameScore(
            @RequestBody Map<String, Object> body,
            Authentication authentication) {
        Student student = resolveCurrentStudent(authentication);
        if (student == null) {
            return ResponseEntity.status(HttpStatus.NOT_FOUND).body(Map.of("message", "Student profile not found"));
        }

        String gameCode = body != null && body.get("gameCode") != null
                ? String.valueOf(body.get("gameCode")).trim()
                : "";
        Integer score = parseInt(body != null ? body.get("score") : null);
        Integer maxScore = parseInt(body != null ? body.get("maxScore") : null);
        Integer durationSeconds = parseInt(body != null ? body.get("durationSeconds") : null);

        if (!StringUtils.hasText(gameCode) || gameCode.length() > 60 || score == null || score < 0) {
            return ResponseEntity.badRequest().body(Map.of("message", "Valid gameCode and score >= 0 are required"));
        }
        if (maxScore != null && maxScore < score) {
            return ResponseEntity.badRequest().body(Map.of("message", "maxScore cannot be less than score"));
        }
        if (durationSeconds != null && durationSeconds < 0) {
            return ResponseEntity.badRequest().body(Map.of("message", "durationSeconds cannot be negative"));
        }

        GameScore entity = new GameScore();
        entity.setStudent(student);
        entity.setGameCode(gameCode);
        entity.setSubjectName(body.get("subjectName") != null
                ? String.valueOf(body.get("subjectName")).trim()
                : null);
        entity.setScore(score);
        entity.setMaxScore(maxScore);
        entity.setDurationSeconds(durationSeconds);
        GameScore saved = gameScoreRepository.save(entity);

        List<Map<String, Object>> newlyAwarded = awardEligibleBadges(student, saved);

        Map<String, Object> result = new LinkedHashMap<>();
        result.put("id", saved.getId());
        result.put("gameCode", saved.getGameCode());
        result.put("score", saved.getScore());
        result.put("newlyAwardedBadges", newlyAwarded);
        return ResponseEntity.status(HttpStatus.CREATED).body(result);
    }

    private List<Map<String, Object>> awardEligibleBadges(Student student, GameScore latest) {
        List<Map<String, Object>> awarded = new ArrayList<>();
        long totalPlays = gameScoreRepository.countByStudentId(student.getId());

        if (totalPlays >= 1) {
            awardIfMissing(student, "FIRST_GAME", "Khởi động trí tuệ",
                    "Hoàn thành trò chơi học tập đầu tiên", awarded);
        }
        if (totalPlays >= 5) {
            awardIfMissing(student, "FIVE_GAMES", "Chiến binh chăm chỉ",
                    "Hoàn thành 5 lượt trò chơi học tập", awarded);
        }
        if (latest.getMaxScore() != null && latest.getMaxScore() > 0
                && latest.getScore().equals(latest.getMaxScore())) {
            awardIfMissing(student, "PERFECT_SCORE", "Điểm tuyệt đối",
                    "Đạt điểm tối đa trong một trò chơi học tập", awarded);
        }
        return awarded;
    }

    private void awardIfMissing(
            Student student,
            String badgeCode,
            String title,
            String description,
            List<Map<String, Object>> awarded) {
        if (studentBadgeRepository.existsByStudentIdAndBadgeCode(student.getId(), badgeCode)) {
            return;
        }
        StudentBadge badge = new StudentBadge();
        badge.setStudent(student);
        badge.setBadgeCode(badgeCode);
        badge.setTitle(title);
        badge.setDescription(description);
        StudentBadge saved = studentBadgeRepository.save(badge);
        awarded.add(toBadgeDto(saved));
    }

    private Map<String, Object> toBadgeDto(StudentBadge badge) {
        Map<String, Object> dto = new LinkedHashMap<>();
        dto.put("id", badge.getId());
        dto.put("badgeCode", badge.getBadgeCode());
        dto.put("title", badge.getTitle());
        dto.put("description", badge.getDescription());
        dto.put("awardedAt", badge.getAwardedAt() != null ? badge.getAwardedAt().toString() : null);
        return dto;
    }

    private static Integer parseInt(Object raw) {
        if (raw == null) {
            return null;
        }
        try {
            return raw instanceof Number n ? n.intValue() : Integer.parseInt(String.valueOf(raw).trim());
        } catch (NumberFormatException e) {
            return null;
        }
    }
}
