-- ====================================================================
-- Migration: V14__add_textbooks_support_and_games.sql
-- Subsystem: Digital Textbooks & Reading Progress, Support Leads & Plans,
--            Educational Games & Student Badges
-- Safe to run on both clean test DBs and existing production DBs.
-- ====================================================================

BEGIN;

-- 1. Kho Sách giáo khoa điện tử & Tiến độ đọc
CREATE TABLE IF NOT EXISTS textbooks (
    id BIGSERIAL PRIMARY KEY,
    title VARCHAR(255) NOT NULL,
    subject_id BIGINT REFERENCES subjects(id) ON DELETE SET NULL,
    subject_name VARCHAR(120) NOT NULL,
    grade_level INT NOT NULL CHECK (grade_level BETWEEN 1 AND 12),
    education_level VARCHAR(20) NOT NULL CHECK (education_level IN ('PRIMARY', 'MIDDLE', 'HIGH')),
    publisher VARCHAR(180),
    series_name VARCHAR(120),
    page_count INT NOT NULL DEFAULT 1 CHECK (page_count > 0),
    file_url TEXT,
    gcs_object_key TEXT,
    cover_image_url TEXT,
    file_size_label VARCHAR(40),
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE INDEX IF NOT EXISTS idx_textbooks_grade_active
    ON textbooks (grade_level, is_active);

CREATE TABLE IF NOT EXISTS book_progress (
    id BIGSERIAL PRIMARY KEY,
    student_id BIGINT NOT NULL REFERENCES students(id) ON DELETE CASCADE,
    textbook_id BIGINT NOT NULL REFERENCES textbooks(id) ON DELETE CASCADE,
    current_page INT NOT NULL DEFAULT 1 CHECK (current_page >= 1),
    last_read_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    UNIQUE (student_id, textbook_id)
);

CREATE TABLE IF NOT EXISTS book_notes (
    id BIGSERIAL PRIMARY KEY,
    student_id BIGINT NOT NULL REFERENCES students(id) ON DELETE CASCADE,
    textbook_id BIGINT NOT NULL REFERENCES textbooks(id) ON DELETE CASCADE,
    page_number INT NOT NULL CHECK (page_number >= 1),
    note_type VARCHAR(20) NOT NULL DEFAULT 'BOOKMARK' CHECK (note_type IN ('BOOKMARK', 'NOTE')),
    content TEXT,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE INDEX IF NOT EXISTS idx_book_notes_student_book
    ON book_notes (student_id, textbook_id, page_number);

-- 2. Gói dịch vụ, Tư vấn nhanh & Đăng ký nhận tin
CREATE TABLE IF NOT EXISTS subscription_plans (
    id BIGSERIAL PRIMARY KEY,
    code VARCHAR(50) NOT NULL UNIQUE,
    name VARCHAR(150) NOT NULL,
    tagline VARCHAR(255),
    price_vnd BIGINT NOT NULL DEFAULT 0 CHECK (price_vnd >= 0),
    billing_cycle VARCHAR(30) NOT NULL DEFAULT 'YEARLY',
    features_json TEXT,
    is_featured BOOLEAN NOT NULL DEFAULT FALSE,
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

INSERT INTO subscription_plans (code, name, tagline, price_vnd, billing_cycle, features_json, is_featured, is_active)
VALUES
    ('PLUS_STANDARD', 'Đại Việt Plus Tiêu chuẩn', 'Lộ trình học tập & SGK điện tử nâng cao', 490000, 'YEARLY',
     '["Kho SGK điện tử 3 bộ sách chuẩn","Ghi chú & đánh dấu trang đồng bộ","Báo cáo tiến độ học tập theo tuần"]',
     FALSE, TRUE),
    ('PLUS_EXTENDED', 'Đại Việt Plus Mở Rộng', 'Trọn bộ học liệu số, ôn luyện & cố vấn học tập', 890000, 'YEARLY',
     '["Toàn bộ quyền lợi Plus Tiêu chuẩn","Thư viện đề ôn thi học kỳ có lời giải","Trò chơi học tập & huy hiệu thành tích","Ưu tiên tư vấn cố vấn học tập 1-1"]',
     TRUE, TRUE)
ON CONFLICT (code) DO NOTHING;

CREATE TABLE IF NOT EXISTS consultation_requests (
    id BIGSERIAL PRIMARY KEY,
    full_name VARCHAR(150) NOT NULL,
    phone VARCHAR(30) NOT NULL,
    email VARCHAR(150),
    education_level VARCHAR(40),
    note TEXT,
    plan_id BIGINT REFERENCES subscription_plans(id) ON DELETE SET NULL,
    source VARCHAR(40) NOT NULL DEFAULT 'PORTAL_DOCK',
    submitted_by_user_id BIGINT REFERENCES users(id) ON DELETE SET NULL,
    status VARCHAR(30) NOT NULL DEFAULT 'NEW' CHECK (status IN ('NEW', 'CONTACTED', 'CONVERTED', 'CLOSED')),
    handled_by_username VARCHAR(100),
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE INDEX IF NOT EXISTS idx_consultation_status_created
    ON consultation_requests (status, created_at DESC);

CREATE TABLE IF NOT EXISTS newsletter_subscriptions (
    id BIGSERIAL PRIMARY KEY,
    email VARCHAR(180) NOT NULL UNIQUE,
    source VARCHAR(40) NOT NULL DEFAULT 'LANDING_FOOTER',
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    subscribed_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- 3. Trò chơi học tập & Điểm thưởng
CREATE TABLE IF NOT EXISTS game_scores (
    id BIGSERIAL PRIMARY KEY,
    student_id BIGINT NOT NULL REFERENCES students(id) ON DELETE CASCADE,
    game_code VARCHAR(60) NOT NULL,
    subject_name VARCHAR(100),
    score INT NOT NULL CHECK (score >= 0),
    max_score INT CHECK (max_score IS NULL OR max_score >= score),
    duration_seconds INT CHECK (duration_seconds IS NULL OR duration_seconds >= 0),
    played_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE INDEX IF NOT EXISTS idx_game_scores_student_game
    ON game_scores (student_id, game_code, score DESC);

CREATE TABLE IF NOT EXISTS student_badges (
    id BIGSERIAL PRIMARY KEY,
    student_id BIGINT NOT NULL REFERENCES students(id) ON DELETE CASCADE,
    badge_code VARCHAR(60) NOT NULL,
    title VARCHAR(150) NOT NULL,
    description VARCHAR(255),
    awarded_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    UNIQUE (student_id, badge_code)
);

COMMIT;
