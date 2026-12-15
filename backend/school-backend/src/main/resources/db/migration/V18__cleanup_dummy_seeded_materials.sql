-- Dọn sạch 6 bản ghi SGK giả từng được DataSeeder.seedTextbook tạo với file_url = 'uploads/materials/%'.
-- Không đụng tới bất kỳ tài liệu thật nào do giáo viên tải lên (file_url = 'blob://materials/raw/...').

DELETE FROM material_classes
WHERE material_id IN (
    SELECT m.id
    FROM materials m
    JOIN material_files mf ON mf.material_id = m.id
    WHERE mf.file_url LIKE 'uploads/materials/%'
      AND m.title IN (
          'Sách giáo khoa Toán 1 - Tập 1',
          'Sách giáo khoa Tiếng Việt 1 - Tập 1',
          'Sách giáo khoa Ngữ văn 6 - Tập 1',
          'Sách giáo khoa Toán 6 - Tập 1',
          'Sách giáo khoa Ngữ văn 10 - Tập 2',
          'Sách giáo khoa Toán 10 - Tập 2'
      )
);

DELETE FROM material_files
WHERE file_url LIKE 'uploads/materials/%'
  AND material_id IN (
      SELECT id FROM materials
      WHERE title IN (
          'Sách giáo khoa Toán 1 - Tập 1',
          'Sách giáo khoa Tiếng Việt 1 - Tập 1',
          'Sách giáo khoa Ngữ văn 6 - Tập 1',
          'Sách giáo khoa Toán 6 - Tập 1',
          'Sách giáo khoa Ngữ văn 10 - Tập 2',
          'Sách giáo khoa Toán 10 - Tập 2'
      )
  );

DELETE FROM materials m
WHERE m.title IN (
    'Sách giáo khoa Toán 1 - Tập 1',
    'Sách giáo khoa Tiếng Việt 1 - Tập 1',
    'Sách giáo khoa Ngữ văn 6 - Tập 1',
    'Sách giáo khoa Toán 6 - Tập 1',
    'Sách giáo khoa Ngữ văn 10 - Tập 2',
    'Sách giáo khoa Toán 10 - Tập 2'
)
  AND NOT EXISTS (
      SELECT 1 FROM material_files mf WHERE mf.material_id = m.id
  );
