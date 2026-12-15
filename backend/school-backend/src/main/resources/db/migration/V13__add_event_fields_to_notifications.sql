-- ====================================================================
-- Migration: V13__add_event_fields_to_notifications.sql
-- Subsystem: School/Grade/Class Events & Notifications
-- Safe to run on both clean test DBs and existing production DBs.
-- ====================================================================

BEGIN;

ALTER TABLE notifications
    ADD COLUMN IF NOT EXISTS event_date VARCHAR(40);

ALTER TABLE notifications
    ADD COLUMN IF NOT EXISTS location VARCHAR(255);

COMMIT;
