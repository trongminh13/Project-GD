package com.school.backend.util;

import com.school.backend.config.BlindIndexHelper;
import com.school.backend.entity.Parent;
import com.school.backend.entity.Teacher;
import com.school.backend.repository.ParentRepository;
import com.school.backend.repository.TeacherRepository;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.InjectMocks;
import org.mockito.Mock;
import org.mockito.Spy;
import org.mockito.junit.jupiter.MockitoExtension;

import javax.crypto.spec.SecretKeySpec;
import java.util.Collections;
import java.util.List;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.*;

@ExtendWith(MockitoExtension.class)
@DisplayName("UNIT: BlindIndexBackfillRunner Idempotency Tests")
class BlindIndexBackfillRunnerTest {

    @Mock
    private ParentRepository parentRepository;

    @Mock
    private TeacherRepository teacherRepository;

    @Spy
    private BlindIndexHelper blindIndexHelper = BlindIndexHelper.deriveFromEncryptionKey(
            new SecretKeySpec(new byte[32], "HmacSHA256"));

    @InjectMocks
    private BlindIndexBackfillRunner backfillRunner;

    @Test
    void run_doesNotWriteWhenAllHashesAlreadyPopulated() {
        when(teacherRepository.findByEmailHashIsNull()).thenReturn(Collections.emptyList());
        when(parentRepository.findByPhoneHashIsNull()).thenReturn(Collections.emptyList());

        backfillRunner.run(null);

        verify(teacherRepository, never()).save(any());
        verify(parentRepository, never()).save(any());
    }

    @Test
    void run_populatesOnlyMissingHashesAndSavesExactRecords() {
        Teacher t = new Teacher();
        t.setId(1L);
        t.setEmail("  GV.Backfill@Ashadeep.edu ");

        Parent p = new Parent();
        p.setId(2L);
        p.setPhone(" 0912345678 ");

        when(teacherRepository.findByEmailHashIsNull()).thenReturn(List.of(t));
        when(parentRepository.findByPhoneHashIsNull()).thenReturn(List.of(p));

        backfillRunner.run(null);

        assertNotNull(t.getEmailHash());
        assertEquals(64, t.getEmailHash().length());
        assertEquals(blindIndexHelper.hashEmail("gv.backfill@ashadeep.edu"), t.getEmailHash());

        assertNotNull(p.getPhoneHash());
        assertEquals(64, p.getPhoneHash().length());
        assertEquals(blindIndexHelper.hashPhone("0912345678"), p.getPhoneHash());

        verify(teacherRepository, times(1)).save(t);
        verify(parentRepository, times(1)).save(p);
    }
}
