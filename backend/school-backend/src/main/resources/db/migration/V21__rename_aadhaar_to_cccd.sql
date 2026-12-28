-- Đổi tên cột aadhaar_masked sang cccd_masked (idempotent) và cập nhật tên giáo viên demo sang tiếng Việt
DO $$
BEGIN
    IF EXISTS (
        SELECT 1
        FROM information_schema.columns
        WHERE table_schema = 'public'
          AND table_name = 'students'
          AND column_name = 'aadhaar_masked'
    ) THEN
        ALTER TABLE students RENAME COLUMN aadhaar_masked TO cccd_masked;
    END IF;
END $$;

UPDATE teachers t
SET name = 'Nguyễn Minh Quang'
FROM users u
WHERE t.user_id = u.id
  AND u.username = 'T001'
  AND t.name = 'Rajesh Sharma';

UPDATE teachers t
SET name = 'Trần Thu Hà',
    email = CASE WHEN t.email = 'priya@ashadeep.edu' THEN 'ha.tran@ashadeep.edu' ELSE t.email END
FROM users u
WHERE t.user_id = u.id
  AND u.username = 'T002'
  AND t.name = 'Priya Singh';

UPDATE teachers t
SET name = 'Lê Quốc Huy',
    email = CASE WHEN t.email = 'amit@ashadeep.edu' THEN 'huy.le@ashadeep.edu' ELSE t.email END
FROM users u
WHERE t.user_id = u.id
  AND u.username = 'T003'
  AND t.name = 'Amit Patel';
