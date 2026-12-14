-- ====================================================================
-- Migration: V15__add_academic_semesters_summaries_and_messaging.sql
-- Subsystem: Class Subjects normalization, Academic Semesters,
--            Semester Summaries (Conduct/TT22/TT27), and 2-way Messaging
-- Safe to run on both clean test DBs and existing production DBs.
-- ====================================================================

BEGIN;

-- 1. Chuẩn hóa bảng class_subjects (từ V1) để map @Entity ClassSubject
ALTER TABLE class_subjects
    ALTER COLUMN class_id TYPE BIGINT,
    ALTER COLUMN subject_id TYPE BIGINT,
    ALTER COLUMN teacher_id TYPE BIGINT;

ALTER TABLE class_subjects
    ADD COLUMN IF NOT EXISTS id BIGSERIAL;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM pg_constraint
        WHERE conrelid = 'class_subjects'::regclass AND contype = 'p'
    ) THEN
        ALTER TABLE class_subjects ADD PRIMARY KEY (id);
    END IF;
END $$;

CREATE UNIQUE INDEX IF NOT EXISTS uq_class_subjects_class_subject
    ON class_subjects (class_id, subject_id);

-- 2. Học kỳ (Semester) gắn AcademicYear & khóa sổ điểm
CREATE TABLE IF NOT EXISTS semesters (
    id BIGSERIAL PRIMARY KEY,
    academic_year_id BIGINT NOT NULL REFERENCES academic_years(id) ON DELETE CASCADE,
    term_number INT NOT NULL CHECK (term_number IN (1, 2)),
    name VARCHAR(80) NOT NULL,
    start_date DATE NOT NULL,
    end_date DATE NOT NULL,
    is_current BOOLEAN NOT NULL DEFAULT FALSE,
    is_gradebook_locked BOOLEAN NOT NULL DEFAULT FALSE,
    locked_at TIMESTAMP,
    locked_by_username VARCHAR(100),
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    UNIQUE (academic_year_id, term_number)
);

CREATE INDEX IF NOT EXISTS idx_semesters_year_current
    ON semesters (academic_year_id, is_current);

-- 3. Tổng kết học kỳ & Hạnh kiểm/Rèn luyện (TT22 / TT27)
CREATE TABLE IF NOT EXISTS semester_summaries (
    id BIGSERIAL PRIMARY KEY,
    student_id BIGINT NOT NULL REFERENCES students(id) ON DELETE CASCADE,
    academic_year_id BIGINT NOT NULL REFERENCES academic_years(id) ON DELETE CASCADE,
    term_scope VARCHAR(16) NOT NULL CHECK (term_scope IN ('HK1', 'HK2', 'CA_NAM')),
    conduct_rating VARCHAR(30),
    academic_rating VARCHAR(30),
    gpa NUMERIC(4,2) CHECK (gpa IS NULL OR (gpa >= 0 AND gpa <= 10)),
    award_title VARCHAR(120),
    promoted BOOLEAN,
    homeroom_comment TEXT,
    evaluated_by_teacher_id BIGINT REFERENCES teachers(id) ON DELETE SET NULL,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    UNIQUE (student_id, academic_year_id, term_scope)
);

CREATE INDEX IF NOT EXISTS idx_semester_summaries_student_year
    ON semester_summaries (student_id, academic_year_id);

-- 4. Trao đổi 2 chiều Giáo viên - Phụ huynh
CREATE TABLE IF NOT EXISTS conversations (
    id BIGSERIAL PRIMARY KEY,
    teacher_id BIGINT NOT NULL REFERENCES teachers(id) ON DELETE CASCADE,
    parent_id BIGINT NOT NULL REFERENCES parents(id) ON DELETE CASCADE,
    student_id BIGINT NOT NULL REFERENCES students(id) ON DELETE CASCADE,
    last_message_preview VARCHAR(255),
    last_message_at TIMESTAMP,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    UNIQUE (teacher_id, parent_id, student_id)
);

CREATE INDEX IF NOT EXISTS idx_conversations_teacher_last
    ON conversations (teacher_id, last_message_at DESC);

CREATE INDEX IF NOT EXISTS idx_conversations_parent_last
    ON conversations (parent_id, last_message_at DESC);

CREATE TABLE IF NOT EXISTS messages (
    id BIGSERIAL PRIMARY KEY,
    conversation_id BIGINT NOT NULL REFERENCES conversations(id) ON DELETE CASCADE,
    sender_user_id BIGINT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    sender_role VARCHAR(30) NOT NULL,
    content TEXT NOT NULL,
    is_read BOOLEAN NOT NULL DEFAULT FALSE,
    read_at TIMESTAMP,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE INDEX IF NOT EXISTS idx_messages_conversation_created
    ON messages (conversation_id, created_at ASC);

COMMIT;
