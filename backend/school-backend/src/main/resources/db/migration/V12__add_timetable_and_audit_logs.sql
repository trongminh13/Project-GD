-- ====================================================================
-- Migration: V12__add_timetable_and_audit_logs.sql
-- Subsystem: Class Timetable Slots & Sensitive Operation Audit Logs
-- Safe to run on both clean test DBs and existing production DBs.
-- ====================================================================

BEGIN;

CREATE TABLE IF NOT EXISTS timetable_slots (
    id BIGSERIAL PRIMARY KEY,
    class_id BIGINT NOT NULL REFERENCES classes(id) ON DELETE CASCADE,
    academic_year_id BIGINT NOT NULL REFERENCES academic_years(id) ON DELETE CASCADE,
    day_of_week VARCHAR(16) NOT NULL,
    period_number INT NOT NULL CHECK (period_number BETWEEN 1 AND 10),
    subject_id BIGINT REFERENCES subjects(id) ON DELETE SET NULL,
    teacher_id BIGINT REFERENCES teachers(id) ON DELETE SET NULL,
    room VARCHAR(50),
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    UNIQUE (class_id, academic_year_id, day_of_week, period_number)
);

CREATE INDEX IF NOT EXISTS idx_timetable_class_year
    ON timetable_slots (class_id, academic_year_id);

CREATE INDEX IF NOT EXISTS idx_timetable_teacher_year
    ON timetable_slots (teacher_id, academic_year_id);

CREATE TABLE IF NOT EXISTS audit_logs (
    id BIGSERIAL PRIMARY KEY,
    actor_username VARCHAR(100) NOT NULL,
    actor_role VARCHAR(30),
    action VARCHAR(80) NOT NULL,
    target_type VARCHAR(50),
    target_id VARCHAR(64),
    details TEXT,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE INDEX IF NOT EXISTS idx_audit_logs_created_at
    ON audit_logs (created_at DESC);

CREATE INDEX IF NOT EXISTS idx_audit_logs_action
    ON audit_logs (action);

COMMIT;
