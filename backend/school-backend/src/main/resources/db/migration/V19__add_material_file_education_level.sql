-- Thêm cột education_level vào material_files để phân tách thư mục lưu trữ theo cấp học
-- (primary / secondary / high_school / shared). Nullable để tương thích ngược với dữ liệu cũ.
ALTER TABLE material_files
    ADD COLUMN IF NOT EXISTS education_level VARCHAR(20);
