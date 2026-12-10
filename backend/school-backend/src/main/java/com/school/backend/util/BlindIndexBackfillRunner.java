package com.school.backend.util;

import com.school.backend.config.BlindIndexHelper;
import com.school.backend.entity.Parent;
import com.school.backend.entity.Teacher;
import com.school.backend.repository.ParentRepository;
import com.school.backend.repository.TeacherRepository;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.boot.ApplicationArguments;
import org.springframework.boot.ApplicationRunner;
import org.springframework.core.Ordered;
import org.springframework.core.annotation.Order;
import org.springframework.stereotype.Component;
import org.springframework.transaction.annotation.Transactional;

import java.util.List;

/**
 * Chạy một lần khi khởi động (trước DataSeeder) để backfill phone_hash / email_hash
 * và chuẩn hóa mã hóa AES-GCM cho các bản ghi Parent/Teacher legacy nếu còn thiếu.
 */
@Slf4j
@Component
@Order(Ordered.HIGHEST_PRECEDENCE)
@RequiredArgsConstructor
public class BlindIndexBackfillRunner implements ApplicationRunner {

    private final ParentRepository parentRepository;
    private final TeacherRepository teacherRepository;
    private final BlindIndexHelper blindIndexHelper;

    @Override
    @Transactional(rollbackFor = Exception.class)
    public void run(ApplicationArguments args) {
        List<Teacher> missingTeachers = teacherRepository.findByEmailHashIsNull();
        int updatedTeachers = 0;
        for (Teacher teacher : missingTeachers) {
            String hash = blindIndexHelper.hashEmail(teacher.getEmail());
            if (hash != null) {
                teacher.setEmailHash(hash);
                teacherRepository.save(teacher);
                updatedTeachers++;
            }
        }

        List<Parent> missingParents = parentRepository.findByPhoneHashIsNull();
        int updatedParents = 0;
        for (Parent parent : missingParents) {
            String hash = blindIndexHelper.hashPhone(parent.getPhone());
            if (hash != null) {
                parent.setPhoneHash(hash);
                parentRepository.save(parent);
                updatedParents++;
            }
        }

        if (updatedTeachers > 0 || updatedParents > 0) {
            long remainingTeachers = teacherRepository.countByEmailHashIsNull();
            long remainingParents = parentRepository.countByPhoneHashIsNull();
            log.info("[BlindIndexBackfill] Đã cập nhật {} teacher email_hash (còn thiếu: {}), {} parent phone_hash (còn thiếu: {}).",
                    updatedTeachers, remainingTeachers, updatedParents, remainingParents);
        }
    }
}
