# AshaDeep School Management System

Hệ thống quản lý trường học full-stack gồm **Java/Spring Boot** backend và **Flutter** frontend (web/mobile). Hỗ trợ phân quyền cho Admin, Teacher, Parent, Student.

## Tech Stack

| Layer | Technology |
| --- | --- |
| Backend | Java 17, Spring Boot 3.5, Spring Security, JPA/Hibernate |
| Frontend | Flutter (Dart SDK `^3.13.0`), Provider |
| Games | TypeScript, Vite, `vite-plugin-singlefile`, Vitest, Three.js (`0.187.0`) |
| Database | PostgreSQL 15 |
| Auth | JWT (role-based: ADMIN, TEACHER, PARENT, STUDENT) |
| Storage | Local disk hoặc Google Cloud Storage (GCS) |
| Infra | Docker Compose, GitHub Actions |

## Features

### Admin
- Student & teacher enrollment and management
- Class and subject management
- Timetable editing
- Fee structure setup and payment tracking
- Bulk import from Excel/CSV
- Attendance reports and analytics
- Audit log
- Send notices to parents

### Teacher
- View dashboard and timetable
- Mark student attendance
- Enter and upload marks
- Manage homework assignments and grading
- Review leave applications (Homeroom teachers)
- View class details

### Parent
- View ward’s attendance, marks, and timetable
- Track fee payments
- Submit and track leave applications
- View performance reports
- Receive notices

### Student
- View personal timetable, subjects, and study materials
- View assigned homework and submit solutions
- Track personal attendance and grades
- Update password on initial login

## Default Credentials (Demo Accounts & Multi-Level Testing)

Hệ thống được cấu hình sẵn các tài khoản thử nghiệm cho toàn bộ các vai trò và cấp học để phục vụ kiểm thử nhanh (cả chế độ **Online Backend** và **Offline/Demo Fallback**).

### Bảng Danh Sách Tài Khoản Thử Nghiệm

| Vai trò (Role) | Username / Số ĐT | Mật khẩu | Cấp học & Khối lớp | Họ tên & Phạm vi kiểm thử (Scope) |
| --- | --- | --- | --- | --- |
| **ADMIN** | `admin` | `admin123` | Toàn trường | **Quản trị viên Đại Việt** — Toàn quyền quản trị hệ thống, quản lý giáo viên, phân công lớp, gửi thông báo toàn trường, cấu hình học phí, nhập liệu Excel |
| **TEACHER** | `T001` | `teacher123` | Lớp 1A (Tiểu học) | **Thầy Nguyễn Minh Quang** — GV Chủ nhiệm & GV bộ môn Toán Lớp 1A. Điểm danh học sinh, tạo/chấm bài tập, duyệt đơn xin nghỉ, xem danh sách lớp |
| **TEACHER** | `T002` | `teacher123` | Lớp 1A (Tiểu học) | **Cô Trần Thu Hà** — GV bộ môn Tiếng Anh Lớp 1A. Quản lý và giao bài tập bộ môn |
| **TEACHER** | `T003` | `teacher123` | Chưa phân công | **Thầy Lê Quốc Huy** — GV bộ môn Khoa học (Dùng để kiểm thử phân quyền IDOR khi giáo viên truy cập lớp chưa được phân công) |
| **STUDENT (Cấp 1)** | `student01` | `student123` | **Cấp 1 - Lớp 1A** (Tiểu học) | **Em Nguyễn Minh Anh** (Mã HS: `STU001`) — Badge **Tiểu học**, nạp động môn học GDPT 2018 Cấp 1 (*Toán, Tiếng Việt, Đạo đức, TN&XH…*), xếp loại theo **Thông tư 27/2020/TT-BGDĐT** (*Hoàn thành xuất sắc/tốt/hoàn thành*) |
| **STUDENT (Cấp 2)** | `student02` | `student123` | **Cấp 2 - Lớp 6A** (THCS) | **Em Trần Bảo Nam** (Mã HS: `STU002`) — Badge **THCS**, nạp động môn học GDPT 2018 Cấp 2 (*Toán, Ngữ văn, KHTN, Lịch sử & Địa lí, GDCD…*), xếp loại theo **Thông tư 22/2021/TT-BGDĐT** (*Tốt, Khá, Đạt, Chưa đạt*) |
| **STUDENT (Cấp 3)** | `student03` | `student123` | **Cấp 3 - Lớp 10A** (THPT) | **Em Lê Hoàng Long** (Mã HS: `STU003`) — Badge **THPT**, nạp động môn học GDPT 2018 Cấp 3 (*Toán, Ngữ văn, Vật lí, Hóa học, Sinh học, Lịch sử, Địa lí, Tin học, GDKT&PL…*), xếp loại theo **Thông tư 22/2021/TT-BGDĐT** (*Tốt, Khá, Đạt, Chưa đạt*) |
| **STUDENT (Mẫu API)** | `ADM-2026-TEST` | `ADM-2026-TEST@School` | Theo hồ sơ tạo mới | Tài khoản học sinh mẫu tạo qua API/Import — Bắt buộc đổi mật khẩu ở lần đăng nhập đầu tiên (`must_change_password = true`) |
| **PARENT** | `9910157611` | `123456` | Toàn bộ 3 cấp | **Phụ huynh Nguyễn Văn Hùng** — Phụ huynh liên kết của cả 3 học sinh (`student01`, `student02`, `student03`). Theo dõi điểm danh, điểm số, bài tập, đơn xin nghỉ và nhận thông báo con em |

### Hướng Dẫn Kiểm Thử Nhanh

#### 1. Đăng nhập 1-chạm trên Flutter (Demo Chips)
- Mở màn hình Đăng nhập trên Mobile hoặc Web.
- Dùng nút điền nhanh: `[HS Cấp 1]`, `[HS Cấp 2]`, `[HS Cấp 3]`, `[Giáo viên]`, `[Admin]`, `[Phụ huynh]`.
- Bấm **Đăng nhập**.

#### 2. Offline / Demo Fallback
- Nếu backend chạy: app xác thực qua PostgreSQL.
- Nếu backend chưa chạy/lỗi mạng: app có thể dùng cơ chế Demo Fallback (tùy cấu hình `DEMO_MODE` khi build/run).

#### 3. Đăng nhập Phụ huynh bằng OTP
- Chọn tab **Phụ huynh**, nhập `9910157611` và gửi OTP.
- Ở môi trường dev local, OTP 6 số được in ra log console của backend Spring Boot.

#### 4. Quy chuẩn đổi mật khẩu học sinh mới
- Khi Admin tạo học sinh mới qua API/Import: mật khẩu mặc định `<admission_number>@School`.
- `must_change_password=true` nên lần đăng nhập đầu sẽ yêu cầu đổi mật khẩu.

## Chạy nhanh bằng Docker (khuyến nghị cho web/full stack)

> Chạy từ thư mục gốc repo: `Project-GD`

```bash
cd /home/dotrongminh/Documents/CTY-GIAODUC-DAIVIET/Astra/Project-GD

cp .env.docker.example .env.docker
# Sửa .env.docker: DB_PASSWORD, JWT_SECRET, DB_ENCRYPTION_KEY (và biến GCP nếu cần)

docker compose --env-file .env.docker up --build
```

Services mặc định:
- Frontend web: `http://localhost:8081` (`FRONTEND_HOST_PORT=8081`)
- Backend API: `http://localhost:8080` (`BACKEND_HOST_PORT=8080`, container chạy `SERVER_PORT=8080`)
- PostgreSQL: `localhost:5439` (`POSTGRES_HOST_PORT=5439`)

Dừng:
```bash
cd /home/dotrongminh/Documents/CTY-GIAODUC-DAIVIET/Astra/Project-GD
docker compose --env-file .env.docker down
```

Chạy Docker + GCS:
```bash
cd /home/dotrongminh/Documents/CTY-GIAODUC-DAIVIET/Astra/Project-GD
docker compose --env-file .env.gcs -f docker-compose.yml -f docker-compose.gcs.yml up -d --build
```

> **Gợi ý deploy dài hạn:** Xem thêm [RENDER_MIGRATION.md](RENDER_MIGRATION.md) nếu chuyển backend sang Render/Neon thay vì chạy Cloudflare Quick Tunnel.

### Kết nối lại Vercel với Backend sau khi đóng hết Terminal (Docker GCS + Cloudflare Tunnel)

Khi tắt hết các cửa sổ terminal, Docker vẫn có thể chạy ngầm (nếu chưa tắt máy), nhưng Cloudflare Quick Tunnel sẽ dừng và cấp URL mới ở lần chạy sau. Làm đúng 4 bước dưới đây để bản Web trên Vercel kết nối lại được Backend:

1. **Đảm bảo Docker Backend (chế độ GCS) đang chạy:**
   ```bash
   cd /home/dotrongminh/Documents/CTY-GIAODUC-DAIVIET/Astra/Project-GD
   docker compose --env-file .env.gcs -f docker-compose.yml -f docker-compose.gcs.yml up -d
   ```
2. **Mở lại Cloudflare Tunnel (giữ nguyên cửa sổ terminal này, không đóng):**
   ```bash
   cloudflared tunnel --url http://127.0.0.1:8080
   ```
   Copy URL dạng `https://<tên-ngẫu-nhiên>.trycloudflare.com`.
   *(Hoặc chạy ngầm để đóng được terminal: `nohup cloudflared tunnel --url http://127.0.0.1:8080 > /tmp/cloudflared.log 2>&1 &` rồi xem URL trong `/tmp/cloudflared.log`).*
3. **Cập nhật `API_BASE_URL` trên Vercel:**
   - Vào **Vercel Dashboard** → project → **Settings** → **Environment Variables**.
   - Sửa `API_BASE_URL` thành `https://<tên-ngẫu-nhiên>.trycloudflare.com/api` *(bắt buộc có `/api` ở cuối)*.
4. **Redeploy trên Vercel:**
   - Vào tab **Deployments** → `...` ở bản deploy mới nhất → **Redeploy** (hoặc `git push` lên nhánh `main` nếu có code mới) để `flutter build web` nạp URL mới.

## Chạy local (không Docker)

### Prerequisites
- JDK 17
- Flutter SDK (Dart SDK `^3.13.0`)
- Node.js 22+ *(khi phát triển/build các game TypeScript trong `game/`)*
- PostgreSQL
- Maven (đã có wrapper `mvnw`)

### 1. Database
```bash
createdb ashadeep_school_db
```

> `backend/school-backend/src/main/resources/db/migration/` là nguồn migration chính (Flyway). `database/schema.sql` và `database/migrations/` là tài liệu/tham chiếu legacy.

### 2. Backend
```bash
cd /home/dotrongminh/Documents/CTY-GIAODUC-DAIVIET/Astra/Project-GD/backend/school-backend

export DB_PASSWORD=your_postgres_password
export JWT_SECRET=$(openssl rand -base64 64)
export DB_ENCRYPTION_KEY=$(openssl rand -base64 32)

# Optional
export DB_URL=jdbc:postgresql://localhost:5432/ashadeep_school_db
export DB_USERNAME=postgres

./mvnw spring-boot:run
```

Backend local mặc định chạy tại `http://localhost:8081` (`server.port=8081`).

### 3. Frontend Web (Flutter)
```bash
cd /home/dotrongminh/Documents/CTY-GIAODUC-DAIVIET/Astra/Project-GD/frontend

flutter pub get
flutter run -d chrome --dart-define=API_BASE_URL=http://localhost:8081/api
```

Nếu muốn chạy demo mode:
```bash
flutter run -d chrome --dart-define=DEMO_MODE=true
```

### 4. App Mobile (Flutter)
```bash
cd /home/dotrongminh/Documents/CTY-GIAODUC-DAIVIET/Astra/Project-GD/frontend

flutter pub get
flutter devices
flutter run -d <device_id> --dart-define=API_BASE_URL=http://<IP_MAY_BACKEND>:8081/api
```

Build app:
```bash
cd /home/dotrongminh/Documents/CTY-GIAODUC-DAIVIET/Astra/Project-GD/frontend
flutter build apk --debug
flutter build apk --release
flutter build ios      # cần macOS + Xcode
flutter build web
```

## Chạy & Build Game

3 game chính dùng kiến trúc modular (TypeScript + Vite + `vite-plugin-singlefile` + Vitest), dùng chung `game/shared/{game-core,three-kit,tactile-ui}/`:
- `game/game-chemistry/` — Phòng thí nghiệm Hóa học 3D
- `game/game-tech/` — Phòng thực hành Công nghệ 3D
- `game/game-music/` — Game nhịp điệu Âm nhạc

```bash
cd /home/dotrongminh/Documents/CTY-GIAODUC-DAIVIET/Astra/Project-GD/game/game-chemistry
npm install
npm run typecheck && npm test && npm run build
```

Sau khi build ra `dist/index.html`, copy bundle sang:
- Mobile/assets: `frontend/assets/games/<game-name>/index.html`
- Web: `frontend/web/games/<game-name>.html`

*(Các file `.html` cũ ở thư mục `game/` là bản legacy có thể xem nhanh bằng `python3 -m http.server 8000`.)*

## Kiểm tra nhanh API bằng cURL

```bash
# 1. Đăng nhập Admin
curl -X POST http://localhost:8081/api/auth/login \
  -H "Content-Type: application/json" \
  -d '{"username": "admin", "password": "admin123"}'

# 2. Đăng nhập Giáo viên (T001)
curl -X POST http://localhost:8081/api/auth/login \
  -H "Content-Type: application/json" \
  -d '{"username": "T001", "password": "teacher123"}'

# 3. Đăng nhập Học sinh Cấp 1 (student01)
curl -X POST http://localhost:8081/api/auth/login \
  -H "Content-Type: application/json" \
  -d '{"username": "student01", "password": "student123"}'
```

> Nếu dùng Docker backend mặc định, đổi port `8081` -> `8080`.

## Project Structure

```text
Project-GD/
├── backend/school-backend/       # Spring Boot API (Maven, Dockerfile)
├── frontend/                     # Flutter app/web (Dockerfile, pubspec.yaml)
├── database/                     # schema.sql + migrations/scripts (legacy/reference)
├── game/                         # 3 game TS/Vite (chemistry, tech, music) + shared/ + legacy HTML
├── qa/                           # Test plan/cases/reports/bugs
├── scripts/                      # Helper scripts (GCS cors, init env, run backend GCS)
├── .github/workflows/            # CI/CD (deploy Flutter web)
├── docker-compose.yml            # postgres + backend + frontend
├── docker-compose.gcs.yml        # GCS overlay
├── .env.docker.example           # mẫu env Docker
└── README.md
```

## Environment Variables

Xem thêm:
- `.env.docker.example` (Docker)
- `backend/school-backend/src/main/resources/application.properties.example` (backend local)

Các biến quan trọng:

| Variable | Required | Description |
| --- | --- | --- |
| `DB_PASSWORD` | Yes | PostgreSQL password |
| `JWT_SECRET` | Yes | Base64-encoded JWT signing key (256+ bits) |
| `DB_ENCRYPTION_KEY` | Yes | Base64-encoded AES-256 key for field encryption |
| `DB_URL` | No | JDBC URL (local default thường là `jdbc:postgresql://localhost:5432/ashadeep_school_db`) |
| `DB_USERNAME` | No | Database user (default: postgres) |
| `GCP_STORAGE_ENABLED` | No | Bật/tắt GCS (`true/false`) |

## Security

- JWT authentication với role-based access control
- AES-256-GCM field-level encryption cho dữ liệu nhạy cảm
- Password hash bằng BCrypt
- Secrets nạp từ environment variables (không hardcode)

## API Endpoints (tóm tắt)

| Prefix | Controller | Description |
| --- | --- | --- |
| `/api/auth` | AuthController | Login, registration, password update, OTP flow |
| `/api/student-portal` | StudentPortalController | Student profile (EducationLevel), bảng điểm, điểm danh, thông báo |
| `/api/students` | StudentController | Student CRUD, `/api/students/my-wards` cho phụ huynh |
| `/api/teachers` | TeacherController | Teacher CRUD |
| `/api/classes` | SchoolClassController | Class management & timetable |
| `/api/subjects` | SubjectController | Subject management |
| `/api/materials` | MaterialController | SGK/PDF/Video materials |
| `/api/homework` | HomeworkController | Bài tập, giao bài, nộp bài, chấm điểm |
| `/api/notifications` | NotificationController | Thông báo, đánh dấu đã đọc |
| `/api/fees` | FeeController | Fee structure & payments |
| `/api/attendance` | AttendanceController | Attendance tracking |
| `/api/bulk-import` | BulkImportController | Excel/CSV import |

## Notes

- Mã nguồn 3 game chính nằm ở `game/game-{chemistry,tech,music}/` (dùng chung `game/shared/`); bản bundle phục vụ Flutter mobile nằm ở `frontend/assets/games/<game>/index.html` và bản web nằm ở `frontend/web/games/<game>.html`.
- README này đã được cập nhật theo cấu hình repo hiện tại (Docker + local). Nếu môi trường của bạn dùng port/host khác, chỉnh lại biến env/port tương ứng.

## License

See [LICENSE](LICENSE).
