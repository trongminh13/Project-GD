-- ====================================================================
-- Migration: V9__add_notifications_and_marks_created_at.sql
-- Subsystem: Notifications & Marks Audit Timestamp
-- Safe to run on both clean test DBs and existing production DBs.
-- ====================================================================

BEGIN;

-- 1. Bổ sung cột created_at cho bảng marks (khớp @CreationTimestamp ở Marks entity)
ALTER TABLE marks ADD COLUMN IF NOT EXISTS created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP;

-- 2. Bảng notifications (khớp Notification entity)
CREATE TABLE IF NOT EXISTS notifications (
    id BIGSERIAL PRIMARY KEY,
    title VARCHAR(255) NOT NULL,
    body TEXT NOT NULL,
    notification_type VARCHAR(255) NOT NULL DEFAULT 'ANNOUNCEMENT',
    audience_type VARCHAR(255) NOT NULL DEFAULT 'ALL',
    target_id VARCHAR(255),
    sender_id BIGINT REFERENCES users(id) ON DELETE SET NULL,
    sender_name VARCHAR(255) NOT NULL,
    data_payload TEXT,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- 3. Bảng notification_recipients (khớp NotificationRecipient entity)
CREATE TABLE IF NOT EXISTS notification_recipients (
    id BIGSERIAL PRIMARY KEY,
    notification_id BIGINT NOT NULL REFERENCES notifications(id) ON DELETE CASCADE,
    user_id BIGINT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    is_read BOOLEAN NOT NULL DEFAULT FALSE,
    read_at TIMESTAMP,
    is_sent BOOLEAN NOT NULL DEFAULT FALSE,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT uk_notification_recipients_notif_user UNIQUE (notification_id, user_id)
);

CREATE INDEX IF NOT EXISTS idx_notification_recipients_user_read
    ON notification_recipients (user_id, is_read);

CREATE INDEX IF NOT EXISTS idx_notifications_created_at
    ON notifications (created_at DESC);

COMMIT;
