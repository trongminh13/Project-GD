# Database Scripts & Migration Policy

## Nguồn Migration chính thức (Single Source of Truth)

Toàn bộ schema và migration của cơ sở dữ liệu được quản lý tập trung bằng **Flyway** tại:

- [`backend/school-backend/src/main/resources/db/migration/`](../backend/school-backend/src/main/resources/db/migration/) (`V1` → `V8`...)

### Quy tắc bắt buộc
1. **Không sửa** các file migration đã chạy (`V1`–`V8`). Mọi thay đổi schema mới phải tạo file mới theo thứ tự tăng dần (`V9__...sql`).
2. Flyway tự động chạy khi Spring Boot Backend khởi động. Chỉ cần tạo database trống `ashadeep_school_db`.
3. **Không chạy** các script trong `database/migrations/` lên database đang dùng Flyway để tránh lệch schema hoặc xung đột `flyway_schema_history`.

## Vai trò các file trong thư mục `database/`

- `scripts/audit_production_data.sql`: Script đối soát / kiểm tra dữ liệu (chỉ đọc).
- `migrations/` (**DEPRECATED — Legacy pre-Flyway**): Script lịch sử trước khi áp dụng Flyway (nội dung đã được hợp nhất vào `V1__initial_schema.sql` của Flyway). Chỉ giữ để tham khảo.
- `schema.sql` (**DEPRECATED — Legacy Snapshot**): Snapshot schema cũ trước khi chuyển hoàn toàn sang Flyway.
