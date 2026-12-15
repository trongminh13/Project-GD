-- ====================================================================
-- Migration: V16__add_material_render_status.sql
-- Subsystem: Material PDF Pre-Render Status & Error Tracking
-- Safe to run on both clean test DBs and existing production DBs.
-- ====================================================================

BEGIN;

ALTER TABLE material_files
    ADD COLUMN IF NOT EXISTS render_status VARCHAR(20) NOT NULL DEFAULT 'PROCESSING',
    ADD COLUMN IF NOT EXISTS error_message TEXT;

UPDATE material_files
SET render_status = 'READY'
WHERE rendered_at IS NOT NULL AND render_status = 'PROCESSING';

COMMIT;
