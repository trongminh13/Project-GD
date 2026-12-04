-- ====================================================================
-- Migration: V11__add_blind_indexes_for_encrypted_pii.sql
-- Subsystem: Blind Index (HMAC-SHA256) for Encrypted Parent Phone & Teacher Email
-- Safe & 100% idempotent; NOT NULL enforced after BlindIndexBackfillRunner finishes.
-- ====================================================================

BEGIN;

-- 1. Teacher email_hash: thay thế UNIQUE trên cột ciphertext email (Random IV)
ALTER TABLE teachers ADD COLUMN IF NOT EXISTS email_hash VARCHAR(64);
ALTER TABLE teachers DROP CONSTRAINT IF EXISTS teachers_email_key;
DROP INDEX IF EXISTS teachers_email_key;
CREATE UNIQUE INDEX IF NOT EXISTS uk_teachers_email_hash
    ON teachers (email_hash) WHERE email_hash IS NOT NULL;

-- 2. Parent phone_hash: phục vụ tra cứu nhanh & UNIQUE khi parents.phone được mã hóa AES-GCM
ALTER TABLE parents ADD COLUMN IF NOT EXISTS phone_hash VARCHAR(64);
ALTER TABLE parents DROP CONSTRAINT IF EXISTS parents_phone_key;
DROP INDEX IF EXISTS parents_phone_key;
CREATE UNIQUE INDEX IF NOT EXISTS uk_parents_phone_hash
    ON parents (phone_hash) WHERE phone_hash IS NOT NULL;

COMMIT;
