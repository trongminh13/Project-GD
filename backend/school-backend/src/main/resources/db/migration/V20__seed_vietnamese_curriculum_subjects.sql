-- Seed đầy đủ 15 môn học chuẩn chương trình GDPT 2018 cho cả 3 cấp (Tiểu học, THCS, THPT).
-- Idempotent: không đụng vào dữ liệu cũ (Mathematics/English/Science) và bỏ qua nếu tên hoặc mã đã tồn tại.
INSERT INTO subjects (name, code)
VALUES
    ('Toán', 'TOAN'),
    ('Tiếng Việt', 'TIENG_VIET'),
    ('Ngữ văn', 'NGU_VAN'),
    ('Tiếng Anh', 'TIENG_ANH'),
    ('Tự nhiên & Xã hội', 'TNXH'),
    ('Đạo đức', 'DAO_DUC'),
    ('Tin học', 'TIN_HOC'),
    ('KHTN', 'KHTN'),
    ('Lịch sử & Địa lý', 'LS_DL'),
    ('GDCD', 'GDCD'),
    ('Vật lý', 'VAT_LY'),
    ('Hóa học', 'HOA_HOC'),
    ('Sinh học', 'SINH_HOC'),
    ('Lịch sử', 'LICH_SU'),
    ('Địa lý', 'DIA_LY')
ON CONFLICT DO NOTHING;
