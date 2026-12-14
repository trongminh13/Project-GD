-- ====================================================================
-- Migration: V16__fix_class_subjects_bigint_columns.sql
-- Purpose: Align class_subjects foreign key columns (INT -> BIGINT)
--          with JPA @Entity ClassSubject (Long IDs).
-- ====================================================================

BEGIN;

ALTER TABLE class_subjects
    ALTER COLUMN class_id TYPE BIGINT,
    ALTER COLUMN subject_id TYPE BIGINT,
    ALTER COLUMN teacher_id TYPE BIGINT;

COMMIT;
