# Runbook Chuyển Backend Từ Cloudflare Tunnel Sang Render (Giữ Nguyên Google Cloud Storage)

Tài liệu này mô tả từng bước hành động cụ thể dựa trên cấu hình thực tế của `Project-GD` (đã đối chiếu với `Dockerfile`, `application.properties`, `GcsConfig.java`, `WebSecurityConfig.java`, `SupportLeadController.java` và `api_timeout_policy.dart`), đảm bảo **không ảnh hưởng dữ liệu/bucket trên Google Cloud**.

---

## Tổng quan kiến trúc sau khi chuyển

```mermaid
flowchart LR
    U["Người dùng / Trình duyệt"] --> V["Frontend (Vercel)\nproject-gd-frontend.vercel.app"]
    V -- "HTTPS REST API\n(API_BASE_URL)" --> R["Backend (Render Web Service)\nSpring Boot 3.5 + Docker"]
    V -- "Direct Upload PUT & Read GET\n(V4 Signed URL)" --> GCS_PRIV["GCS Private Bucket\ndu-an-luu-tru-sach-giao-khoa-2026"]
    V -- "Public Assets GET" --> GCS_PUB["GCS Public Bucket\neducation-app-2026"]
    R -- "JDBC SSL" --> PG["PostgreSQL Cloud\n(Render Postgres / Cloud SQL)"]
    R -- "Service Account Key\n(/etc/secrets/gcp-key.json)" --> GCS_PRIV
    R -- "Service Account Key" --> GCS_PUB
```

---

## Pha 1 — Kiểm tra & bảo vệ Google Cloud Storage (Làm trước, không đụng dữ liệu)

### 1.1. Kiểm tra CORS thực tế trên Bucket Private
Luồng tải sách/tài liệu của giáo viên hiện dùng **Direct-to-GCS bằng V4 Signed PUT URL** (`GcsMaterialBlobStore.java`), nên trình duyệt gọi thẳng từ domain Vercel lên GCS.

Chạy lệnh kiểm tra CORS hiện tại (yêu cầu máy đã cài `gcloud` hoặc `gsutil`):
```bash
gcloud storage buckets describe gs://du-an-luu-tru-sach-giao-khoa-2026 --format="json(cors)"
```
- **Đạt chuẩn nếu thấy:**
  - `origin` chứa `https://project-gd-frontend.vercel.app` (hoặc domain custom của bạn).
  - `method` có đủ `GET`, `PUT`, `HEAD`, `OPTIONS`.
  - `responseHeader` có `Content-Type`, `Content-Length`, `Cache-Control` (và `ETag` nếu cần).
- **Cảnh báo:** **KHÔNG** chạy áp file `scripts/gcs-cors.json` trong repo đè lên bucket, vì file đó hiện chỉ ghi `http://localhost:*` và thiếu method `PUT`.

### 1.2. Chuẩn bị Service Account Key cho Render
- Lấy file JSON Service Account hiện tại (ví dụ file bạn đang mount ở local qua `GCP_CREDENTIALS_HOST_PATH`).
- **Khuyến nghị bảo mật:** Nếu bạn muốn xoay key mới trước khi lên cloud, tạo 1 key mới cho đúng Service Account hiện có trên GCP Console (**IAM & Admin → Service Accounts → Keys → Add Key**), sau đó xóa key cũ **sau khi** Render đã chạy ổn định. Không đổi quyền IAM của Service Account đối với 2 bucket.

---

## Pha 2 — Khởi tạo Database PostgreSQL cho Render

Backend trên Render không truy cập được PostgreSQL chạy trong Docker ở máy cá nhân. Chọn **1 trong 2** cách dưới đây:

### Cách A: Khởi tạo DB mới sạch (Khuyến nghị nếu chưa có dữ liệu khách hàng thật)
1. Trên Render Dashboard → **New + → PostgreSQL** (chọn Region gần Việt Nam nhất có thể, ví dụ **Singapore**, PostgreSQL 15+).
2. Lưu lại thông tin kết nối: **Internal Database URL** (hoặc Host, Port, Database, Username, Password).
3. Khi Backend khởi động lần đầu, **Flyway** (`spring.flyway.enabled=true`) sẽ tự chạy toàn bộ **20 file migration (`V1..V20`)** và nạp dữ liệu khởi tạo.
4. Lúc này bạn **nên tạo mới hoàn toàn** các khóa `JWT_SECRET`, `DB_ENCRYPTION_KEY`, `DB_BLIND_INDEX_KEY` (xem Pha 3.3).

### Cách B: Mang dữ liệu hiện có từ Docker local lên Render DB
> [!CAUTION]
> **Ràng buộc khóa mã hóa PII:** Nếu mang dữ liệu cũ từ DB Docker local lên Render, **BẮT BUỘC giữ nguyên `DB_ENCRYPTION_KEY` và `DB_BLIND_INDEX_KEY`** từ `.env.gcs` (chỉ xoay được `JWT_SECRET`). Nếu đổi 2 key DB, dữ liệu cá nhân đã mã hóa AES-256-GCM và blind index cũ sẽ không giải mã/tra cứu được.

1. Tạo PostgreSQL mới trên Render (như bước 1 của Cách A) và **khoan bật Web Service Backend**, hoặc để Backend chạy 1 lần cho Flyway tạo xong toàn bộ bảng `V1..V20`.
2. **Không restore đè bảng `flyway_schema_history`** để tránh lệch checksum/version. Chỉ dump dữ liệu các bảng nghiệp vụ từ Docker local (`--data-only --exclude-table=flyway_schema_history`) rồi import vào DB mới, sau đó đồng bộ lại sequence (`SELECT setval(...)`).

---

## Pha 3 — Tạo & Cấu hình Web Service Backend trên Render

### 3.1. Tạo Service
1. Vào **Render Dashboard → New + → Web Service** → kết nối GitHub repo `Project-GD`.
2. Điền thông số Build:
   - **Branch:** `main` (hoặc nhánh ổn định bạn muốn deploy).
   - **Root Directory:** `backend/school-backend`
   - **Language / Runtime:** `Docker`
   - **Dockerfile Path:** `./Dockerfile`
   - **Region:** Chọn **cùng Region** với Render PostgreSQL ở Pha 2 (giảm độ trễ DB xuống < 2ms).
   - **Instance Type:**
     - **Khuyến nghị cho Demo khách hàng / Production:** Tối thiểu **Standard (2GB RAM)** hoặc **Starter (512MB RAM, Always-on)** nếu chưa render PDF nặng.
     - **Không dùng gói Free** cho demo thật vì ngủ sau 15 phút (cold start **30–50s**), trong khi Flutter `api_timeout_policy.dart` chỉ chờ `fastRead = 8s` và `mutation = 15s` → sẽ bị timeout request đầu.

### 3.2. Gắn Secret File cho Google Cloud
1. Trong Web Service vừa tạo → tab **Environment → Secret Files → Add Secret File**:
   - **Filename:** `gcp-key.json` *(Render mount mặc định tại `/etc/secrets/gcp-key.json`)*
   - **Contents:** Dán toàn bộ nội dung file JSON Service Account của Google Cloud.
2. Kiểm tra đối chiếu: `GcsConfig.java` đọc biến `GCP_CREDENTIALS_LOCATION` qua `Path.of(URI.create(...))`, nên giá trị `file:/etc/secrets/gcp-key.json` sẽ khớp trực tiếp.

### 3.3. Cấu hình Environment Variables trên Render
Vào tab **Environment → Environment Variables**, thêm đầy đủ các biến sau:

| Key | Value / Ghi chú |
| :--- | :--- |
| `SERVER_PORT` | `10000` *(Bắt buộc để ghi đè `ENV SERVER_PORT=8080` trong Dockerfile cho khớp port mặc định `10000` của Render)* |
| `JAVA_TOOL_OPTIONS` | `-XX:MaxRAMPercentage=70.0` *(Giới hạn heap JVM trong container, giảm nguy cơ OOM-kill khi chạy PDFBox)* |
| `DB_URL` | `jdbc:postgresql://<INTERNAL_DB_HOST>:<PORT>/<DB_NAME>?sslmode=require` *(Nếu cùng Render region dùng Internal host; ngoài Render dùng External host + `sslmode=require`)* |
| `DB_USERNAME` | `<username của PostgreSQL>` |
| `DB_PASSWORD` | `<password của PostgreSQL>` |
| `JWT_SECRET` | Chuỗi ngẫu nhiên Base64 64 bytes (`openssl rand -base64 64`) |
| `DB_ENCRYPTION_KEY` | Chuỗi Base64 32 bytes (giữ nguyên từ `.env.gcs` nếu dùng Cách B; tạo mới `openssl rand -base64 32` nếu dùng Cách A) |
| `DB_BLIND_INDEX_KEY` | Chuỗi Base64 32 bytes (tương tự `DB_ENCRYPTION_KEY`) |
| `FCM_ENABLED` | `false` |
| `GCP_STORAGE_ENABLED` | `true` |
| `GCP_PROJECT_ID` | `qa-project-505105` |
| `GCP_PRIVATE_BUCKET` | `du-an-luu-tru-sach-giao-khoa-2026` |
| `GCP_PUBLIC_BUCKET` | `education-app-2026` |
| `GCP_CREDENTIALS_LOCATION` | `file:/etc/secrets/gcp-key.json` |
| `GCP_SIGNED_URL_TTL_MINUTES` | `120` |

### 3.4. Cấu hình Health Check
- Trong **Settings → Health & Check Path** của Web Service trên Render:
  - Điền: `/api/public/plans`
  - *(Endpoint này có sẵn trong `SupportLeadController.java`, được `permitAll()` trong `WebSecurityConfig.java`, trả JSON 200 OK mà không cần token).*

---

## Pha 4 — Nối Frontend trên Vercel sang Render

1. Chờ Render báo **Live** và lấy URL cố định, ví dụ: `https://project-gd-backend.onrender.com`.
2. Kiểm tra nhanh backend trên Render đã sống và kết nối DB thành công:
   ```bash
   curl -i https://project-gd-backend.onrender.com/api/public/plans
   ```
   Kỳ vọng: `HTTP/2 200` và trả về danh sách gói JSON.
3. Vào **Vercel Dashboard → `project-gd-frontend` → Settings → Environment Variables**:
   - Sửa `API_BASE_URL` từ URL `*.trycloudflare.com/api` cũ thành:
     ```text
     https://project-gd-backend.onrender.com/api
     ```
     *(Bắt buộc có `/api` ở cuối, không có dấu `/` dư sau `/api`).*
4. Vào tab **Deployments** trên Vercel → chọn bản mới nhất → **Redeploy** (bỏ tick cache nếu cần) để `flutter build web` nạp biến `API_BASE_URL` mới vào `main.dart.js`.

---

## Pha 5 — Checklist nghiệm thu E2E sau chuyển đổi

Thực hiện kiểm tra trực tiếp trên `https://project-gd-frontend.vercel.app`:

- [ ] **Đăng nhập:** Đăng nhập thành công với tài khoản thật trong DB (`admin`, `T001`, `student01`, v.v.); kiểm tra Network tab thấy request gọi tới `https://<service>.onrender.com/api/auth/signin` (không còn `trycloudflare.com`).
- [ ] **Public Assets GCS:** Ảnh nền/branding từ `education-app-2026` hiển thị bình thường.
- [ ] **Giáo viên Upload PDF (Direct-to-GCS PUT):** Tải lên 1 file PDF nhỏ → xác nhận bước lấy Signed PUT URL từ Render thành công → bước đẩy file `PUT` thẳng lên `storage.googleapis.com` trả `200 OK` (không lỗi CORS) → sách xuất hiện trong danh sách.
- [ ] **Học sinh Đọc sách:** Mở sách vừa upload → gọi `/signed-urls` từ Render thành công → ảnh các trang tải trực tiếp từ GCS hiển thị mượt.
- [ ] **Học sinh Nộp bài tập:** Mở bài tập → chọn đáp án → nộp bài → kiểm tra điểm/kết quả lưu bền vững sau khi F5.
- [ ] **Tắt Cloudflare Tunnel ở máy local:** Tắt hẳn `cloudflared` và Docker ở máy cá nhân, thử thao tác lại trên Vercel để chắc chắn hệ thống đã độc lập hoàn toàn.

---

## Việc cần làm tiếp ở đợt Hardening Production (Sau khi đã chạy ổn trên Render)

1. **Siết CORS trên Backend (`WebSecurityConfig.java`):** Thay `setAllowedOriginPatterns(List.of("*"))` bằng biến môi trường `CORS_ALLOWED_ORIGINS=https://project-gd-frontend.vercel.app`.
2. **Bổ sung `spring-boot-starter-actuator`:** Dùng `/actuator/health` làm health check chuẩn thay cho `/api/public/plans`, và cập nhật `Dockerfile` đọc `${PORT:-8080}` + `-XX:MaxRAMPercentage=70.0`.
3. **Bảo vệ OOM cho PDFBox:** Nếu chạy gói RAM thấp (512MB–1GB), tách job pre-render PDF sang worker riêng hoặc giới hạn kích thước/số trang tối đa khi render đồng bộ.
4. **Dọn key JSON mẫu trên workspace:** Xóa/xoay key GCP từng xuất hiện trong `database/migrations/` nếu key đó còn hiệu lực.
