# BẢN THIẾT KẾ KIẾN TRÚC HẠ TẦNG, PHÂN VAI HỆ THỐNG VÀ DỰ TOÁN CHI PHÍ TOÀN DIỆN
## HỆ THỐNG SỐ HÓA GIÁO DỤC ĐA CẤP HỌC (PROJECT-GD)

> **Tài liệu**: Comprehensive Infrastructure Architecture, Role Assignment & Real-World Cost Blueprint  
> **Phiên bản**: 2.1 (Rà soát hạn mức, chi phí và vận hành ngày 26/10/2026)  
> **Tác giả**: Senior Software Architect / Tech Lead  
> **Trạng thái**: Đề xuất Kiến trúc & Kế hoạch Kỹ thuật (Architectural Proposal & Implementation Plan)  
> **Kiểm chứng mã nguồn**: Số lượng test thay đổi theo các đợt QA; dùng kết quả và ngày chạy mới nhất trong `QA.md`. Các số đếm trong những giai đoạn cũ không phải kết quả xác nhận cho bản triển khai hiện tại.

---

## 1. TỔNG QUAN BỐI CẢNH & ĐỐI SOÁT TRẠNG THÁI DỰ ÁN THỰC TẾ

Hệ thống Giáo dục Đa Cấp Học (**Project-GD**) được thiết kế phục vụ xuyên suốt 3 cấp học phổ thông (Tiểu học: Lớp 1–5, THCS: Lớp 6–9, THPT: Lớp 10–12) cho 4 nhóm đối tượng: Quản trị viên, Giáo viên, Phụ huynh và Học sinh.

### 1.1. Bảng Đối Soát Trực Quan: Hiện Trạng Mã Nguồn vs. Kế Hoạch Đám Mây

| Hạng mục kỹ thuật | Trạng thái mã nguồn cục bộ (Local / Repository) | Trạng thái hạ tầng Cloud (Production Target) | Phân loại |
|---|---|---|:---:|
| **Bộ kiểm thử tự động (Automated Tests)** | Kết quả phải lấy từ lần chạy mới nhất trong `QA.md` và CI theo commit SHA; không cố định số test trong tài liệu hạ tầng vì suite được mở rộng liên tục. | Chưa được xem là CI/CD đã hoàn tất cho đến khi workflow chạy trên commit triển khai và lưu được log/artifact. | **Cần xác nhận theo commit** |
| **Kho Sách Giáo Khoa (Học liệu số)** | QA ghi nhận 562 trang render; tình trạng PDF vật lý và ảnh trang cần đối soát theo thư mục/tệp thực tế. Một giai đoạn QA ghi chỉ một PDF vật lý, trong khi các mô tả khác nói sáu PDF. | **0 tệp trên Cloudflare R2** theo trạng thái ghi trong tài liệu này; bucket và pipeline đồng bộ chưa triển khai. | **Kế hoạch triển khai (Planned)** |
| **Quy mô 3 Cấp Học Đầy Đủ Các Môn** | Ước tính ban đầu: 12 khối lớp x ~10-12 môn = ~130-150 đầu sách; chưa phải kiểm kê nội dung/số trang đã cấp phép và sẵn sàng số hóa. | Ước tính 25-31 GB cần được đo lại từ tệp thực tế, định dạng, số trang và chất lượng ảnh. Phần vượt 10 GB Standard R2 tính theo giá hiện hành. | **Kế hoạch mở rộng (Roadmap)** |
| **Cơ sở dữ liệu (Database)** | PostgreSQL 16 local, quản lý qua Flyway Migration từ V1 đến V8; sẵn sàng extension `pgvector`. | Giai đoạn 1 đề xuất Neon.tech Free (1GB storage, 6h history); Giai đoạn 2 đưa vào Docker VPS riêng hoặc Supabase Pro. | **Đề xuất Kiến trúc** |

---

## 2. GIẢI QUYẾT TRIỆT ĐỂ BÀI TOÁN R2, PRESIGNED URL VÀ CDN CUSTOM DOMAIN

### 2.1. Bản Chất Kỹ Thuật & Mâu Thuẫn Cần Làm Rõ
Cloudflare R2 hỗ trợ chuẩn S3 API với chữ ký AWS Signature Version 4 (SigV4). Khi tạo Presigned URL qua S3 SDK, chữ ký mật mã HMAC được tính toán dựa trên `Host` header của endpoint R2 chính thức:
`https://<account_id>.r2.cloudflarestorage.com/<bucket_name>/<object_key>?X-Amz-Signature=...`

> [!WARNING]
> **Giới hạn kỹ thuật của Cloudflare**: Presigned URL của R2 **không dùng được trực tiếp trên Custom Domain CDN**; URL dùng S3 API domain. Cache một presigned URL mà không xác thực token trên mọi request có thể làm sai semantics hết hạn/quyền truy cập; query string còn có thể làm phân mảnh cache key. Phải chọn rõ direct signed URL không qua custom domain hoặc Worker xác thực trước cache.

### 2.2. Hai Mô Hình Kiến Trúc Chuẩn Doanh Nghiệp Được Lựa Chọn

```mermaid
flowchart TD
    subgraph ClientLayer["ỨNG DỤNG HỌC SINH (FLUTTER APP / WEB)"]
        Client["Flutter Client (Reader Engine)"]
    end

    subgraph OptionA["MÔ HÌNH A: DIRECT S3 PRESIGNED URL (Tối Ưu 0đ - Khuyên Dùng Giai Đoạn 1)"]
        direction TB
        BE_A["Spring Boot 3.5 Backend\n(Kiểm tra ReBAC: Học sinh có học lớp này?)"]
        R2_S3["Cloudflare R2 S3 Endpoint\n(https://<acc_id>.r2.cloudflarestorage.com)\n[BUCKET PRIVATE 100%]\nMiễn phí 100% Egress"]
        
        Client -->|1. Xin URL đọc sách kèm JWT| BE_A
        BE_A -->|2. Tạo S3 Presigned URL (15 phút)| Client
        Client -->|3. Tải ảnh trang trực tiếp (Zero Egress)| R2_S3
    end

    subgraph OptionB["MÔ HÌNH B: CLOUDFLARE WORKER EDGE AUTH + CDN (Tùy chọn mở rộng - Giai Đoạn 2)"]
        direction TB
        BE_B["Spring Boot Backend\n(Phát hành Short-Lived HMAC Cookie/Token)"]
        CF_Worker["Cloudflare Worker tại Edge CDN\n(cdn.school.edu.vn)\n- Kiểm tra token trước cache hit/miss\n- Fetch từ R2 qua Native Binding\n- Cache policy cần kiểm thử quyền"]
        R2_Native[("Cloudflare R2 Bucket (Private)\nNative Binding env.MY_BUCKET")]

        Client -->|1. Xác thực ban đầu| BE_B
        BE_B -->|2. Cấp Signed Cookie/Token| Client
        Client -->|3. GET https://cdn.school.edu.vn/books/p1.webp| CF_Worker
        CF_Worker -->|4. Lấy dữ liệu từ R2; cache theo cấu hình| R2_Native
    end
```

#### So sánh kỹ thuật giữa 2 mô hình:
1. **Mô hình A (Direct S3 Presigned URL - Đề xuất cho Hiện tại)**:
   - **Cơ chế**: Bucket R2 để **Private 100%**, không gắn Custom Domain. Spring Boot tạo Presigned URL hạn 15 phút trỏ thẳng vào endpoint `*.r2.cloudflarestorage.com`.
   - **Ưu điểm**: Không cần middleware/worker bổ sung; R2 không tính phí egress cho dữ liệu trực tiếp từ R2. Phương án này vẫn chịu phí nếu vượt hạn mức lưu trữ/operations, và không loại bỏ phí egress do nền tảng gọi R2 có thể tính.
   - **Giới hạn bảo mật/hiệu năng**: Presigned URL là bearer token: người nhận có thể chia sẻ và dùng đến khi hết hạn; thu hồi tức thời không được bảo đảm. URL này không qua custom-domain CDN. Không giả định vị trí dữ liệu là Singapore hoặc latency 50–80ms nếu chưa đo bằng thiết bị/mạng thật.
2. **Mô hình B (Cloudflare Worker Edge Auth + Custom Domain + Edge Cache - Dành cho Mở rộng)**:
   - **Cơ chế**: Bucket R2 Private. Một Cloudflare Worker đứng trước Custom Domain `cdn.school.edu.vn`. Client đính kèm Header/Cookie xác thực. Worker giải mã HMAC tại Edge; nếu hợp lệ, Worker dùng R2 Native Binding (`env.BUCKET.get()`) lấy file và kích hoạt CDN Edge Cache tại Việt Nam (PoP Viettel/VNPT).
   - **Ưu điểm**: Có thể xác thực ở edge rồi cache nội dung; lợi ích latency phụ thuộc PoP, cache hit ratio, rule và mạng người dùng, phải benchmark trước khi cam kết.
   - **Chi phí/giới hạn**: Theo bảng Cloudflare hiện hành, Workers Free giới hạn 100.000 lượt Worker/ngày; vượt ngưỡng có thể trả lỗi 1027 nếu route chạy fail-closed. Mỗi request đi qua Worker đều được tính, kể cả cache hit. Workers Paid hiện có mức cơ bản $5/tháng, gồm 10 triệu request/tháng; xác nhận lại giá và quota trước khi chốt ngân sách. Với giả định 990.000 lượt trang/tháng trong 22 ngày học, trung bình khoảng 45.000 lượt/ngày; 1.500 học sinh cùng vào đọc không tự làm vượt quota nếu tổng số request trong ngày vẫn dưới 100.000. Cần cộng lượt truy cập thực tế ngoài giả định và theo dõi theo ngày. Nếu dự báo vượt 100.000/ngày thì không triển khai Model B trên Free. Chọn Model A nếu cần giữ chi phí Worker bằng 0.
   - **Điều kiện an toàn cache**: Worker phải kiểm tra chữ ký/hạn dùng trước khi trả cả cache hit; cache key không được làm lẫn quyền giữa người dùng/tài liệu. Không cache nội dung riêng tư bằng custom domain công khai nếu chưa có kiểm soát truy cập và kiểm thử rò rỉ.

---

## 3. MÔ HÌNH GIẢ ĐỊNH TẢI & DỰ TOÁN QUY MÔ THỰC TẾ (WORKLOAD ASSUMPTIONS)

Để bảng dự toán tài chính có căn cứ kiểm chứng khoa học, hệ thống được tính toán dựa trên **Mô hình Giả định Tải chuẩn cho một trường học liên cấp quy mô trung bình (1.500 học sinh + 100 cán bộ/giáo viên)**:

### 3.1. Các Thông Số Tải Hoạt Động (Activity Metrics)
* **Quy mô người dùng**: 1.500 học sinh hoạt động thường xuyên (Active Users).
* **Số ngày học**: 22 ngày/tháng.
* **Tần suất đọc sách**: Trung bình mỗi học sinh truy cập học tập 2 lượt/ngày, mỗi lượt lật xem trung bình 15 trang sách (Toán, Văn, Khoa học...).
* **Lượt truy vấn trang sách (Page Views / Class B Operations)**:
  $$\text{Tổng lượt đọc/tháng} = 1.500 \times 22 \times 30 = 990.000 \text{ lượt tải ảnh trang/tháng}$$
  *(Nằm trọn vẹn trong hạn mức 10 triệu Class B Read Operations miễn phí hàng tháng của Cloudflare R2).*
* **Băng thông tải sách (Data Transfer)**:
  Mỗi ảnh trang sách tối ưu WebP/JPEG hiển thị có kích thước trung bình 250 KB:
  $$\text{Băng thông/tháng} = 990.000 \times 250\text{ KB} \approx 247.5\text{ GB / tháng}$$
  *(R2 không tính egress trực tiếp từ R2. So sánh với nhà cung cấp khác cần tính free allowance, request charges, khu vực, cache hit và egress của nền tảng trung gian; không dùng con số $22.28 như báo giá chắc chắn.)*
* **Tải Backend API**: Điểm danh, nộp bài tập, tra cứu điểm bạ, thông báo: ~1.200.000 requests/tháng (giả định). Nếu ký URL từng ảnh, cộng thêm tối đa khoảng 990.000 lượt gọi API/tháng theo mô hình trên; nên cấp URL theo cụm trang gần thời điểm đọc và tính số này vào sizing Cloud Run. Một API trả URL cho ba trang có thể giảm số lần gọi so với ký từng ảnh, nhưng mức giảm phụ thuộc cách client làm mới cửa sổ; nếu client xin URL trang kế tiếp ở mỗi lần lật thì tổng số lần gọi dài hạn không giảm 70%. Dùng thời hạn ngắn (ví dụ 20 phút), làm mới nền khi gần hết hạn và chỉ cấp trước vài trang; xử lý URL hết hạn bằng cách xin lại, không phát URL sống nhiều giờ.
* **Tải Cơ sở Dữ liệu**: Connection pool giới hạn 10 kết nối, tỷ lệ Read/Write: 85% Read / 15% Write.
* **Giới hạn mô hình tải**: 1.500 học sinh là quy mô dự kiến, chưa phải tải đồng thời đã đo. Trước khi chốt cấu hình cần xác định concurrent users, peak requests/sec, burst lúc vào lớp/thi, kích thước response, và thời gian xử lý API.

### 3.2. Dự Toán Dung Lượng Kho Sách 3 Cấp Học Đủ Các Môn
* **Tổng số đầu sách chính khóa**: 12 khối lớp x trung bình 11 môn học = **~132 cuốn sách**.
* **Dung lượng tệp PDF gốc lưu trữ**: 132 cuốn x 60 MB/cuốn = **~7.92 GB**.
* **Dung lượng trang ảnh tĩnh (High-res WebP/JPEG phục vụ Reader)**:
  132 cuốn x trung bình 140 trang/cuốn = **18.480 trang ảnh**.
  18.480 trang x 1.1 MB/trang = **~20.32 GB**.
* **Tổng dung lượng lưu trữ thực tế**:
  $$7.92\text{ GB (PDF)} + 20.32\text{ GB (Ảnh)} = \mathbf{28.24\text{ GB}}$$
* **Đánh giá vượt hạn mức Free Tier của Cloudflare R2 (10 GB Free)**:
  Kho sách đầy đủ 3 cấp học sẽ vượt hạn mức miễn phí:
  $$\text{Dung lượng tính phí} = 28.24\text{ GB} - 10\text{ GB} = 18.24\text{ GB}$$
  $$\text{Ước tính trước làm tròn billing unit} = 18.24\text{ GB} \times 0.015\text{ USD/GB} \approx 0.274\text{ USD/tháng}$$
  Cloudflare làm tròn theo billing unit; ngân sách sơ bộ nên dự phòng khoảng **$0.29/tháng (~7.300 VNĐ)** cho storage ở giả định này, trước backup, thao tác và tỷ giá.

---

## 4. ĐÍNH CHÍNH & CẬP NHẬT CÁC SỐ LIỆU ĐỊNH MỨC KỸ THUẬT

1. **Firebase Hosting**:
   - **Hạn mức chuẩn**: Miễn phí **10 GB truyền dữ liệu/tháng** (Google đã bỏ cách tính 360 MB/ngày từ lâu).
   - **Cơ chế Budget Alert của Google Cloud**: alert chỉ thông báo, không tự dừng mọi dịch vụ hay giới hạn hóa đơn. Không coi alert $1 là spend cap; kết hợp alert với giới hạn quyền billing và theo dõi usage. Tránh tự động vô hiệu hóa billing toàn project vì có thể gián đoạn các dịch vụ khác.
2. **Google Cloud Run**:
   - **Hạn mức Free Tier hàng tháng**: **2 triệu requests**, **360.000 GiB-giây RAM**, **180.000 vCPU-giây**.
  - **Băng thông tải ra (Egress)**: Free allowance 1 GiB/tháng chỉ áp dụng cho Bắc Mỹ; outbound internet sang Việt Nam được tính theo bảng giá Google Cloud, khu vực và loại lưu lượng. Không chốt một mức $/GB chung nếu chưa dùng Pricing Calculator. Hạn mức free CPU/RAM/requests không đồng nghĩa toàn bộ lưu lượng ra ngoài miễn phí.
  - **Cold Start**: Khi scale về 0, thời gian phụ thuộc image, JVM, kết nối database và region; đo p50/p95/p99 trên build thực. Startup CPU Boost có thể làm tăng phí.
3. **Neon.tech PostgreSQL Free Tier**:
   - **Hạn mức chuẩn**: Miễn phí **1 GB dung lượng lưu trữ/project** (con số 0.5 GB là thông tin cũ).
   - **Quota cần tính cùng backup**: Free có giới hạn compute và public network transfer theo tháng. `pg_dump` full mỗi ngày sẽ tải dữ liệu ra ngoài nhiều lần; nếu DB gần 1 GB, riêng backup có thể vượt 5 GB/tháng. Ước tính kích thước dump/egress trước khi gọi phương án 0đ.
   - **Cửa sổ khôi phục lịch sử (History Window)**: **6 giờ**, tối đa 1 GB history trên Free. Đây là time-travel ngắn hạn, **KHÔNG THỂ THAY THẾ BẢN SAO LƯU ĐỘC LẬP (Offsite Backup)**. Dự án cần xuất `pg_dump` định kỳ sang nơi lưu trữ độc lập.
   - **Kết nối pool**: dùng connection string pooled do Neon Console cấp (hostname có hậu tố `-pooler`); không ghi cổng `6543` chung cho Neon. Cổng và endpoint phải theo nhà cung cấp/cấu hình thực tế.
4. **AWS Lightsail (Cập nhật bảng giá có IPv4 công khai từ Tháng 05/2024)**:
   - Giá tham khảo gói Linux/Unix có public IPv4 trên trang AWS tại ngày cập nhật:
     - **Gói 5.00$ / tháng**: 2 vCPUs, 512 MB RAM, 20 GB SSD, 1 TB transfer. *(512 MB thường quá chật cho Spring Boot; không khuyến nghị chạy kèm PostgreSQL).*
     - **Gói 7.00$ / tháng**: 2 vCPUs, **1 GB RAM**, 40 GB SSD, 2 TB transfer. *(Chỉ xem xét sau khi đo heap/RSS; vẫn chật nếu chạy cả PostgreSQL cùng máy).*
     - **Gói 12.00$ / tháng**: 2 vCPUs, **2 GB RAM**, 60 GB SSD, 3 TB transfer. *(Mức tối thiểu để benchmark; chưa mặc định đủ cho Spring Boot + PostgreSQL và tải thật).*
     - Gói IPv6-only và public IPv4 có bảng giá riêng; xác nhận loại IP khi tạo instance. Không suy ra mọi gói $5 là IPv6-only.
   - **Snapshot tự động của Lightsail**: Tính phí lưu trữ riêng **$0.05 / GB-tháng**; snapshot máy chủ không thay thế bản backup database đã kiểm thử khôi phục.
   - **Chính sách ưu đãi 3 tháng đầu**: Chỉ là khuyến mãi dùng thử ngắn hạn, **không được đưa vào tính toán chi phí vận hành thường xuyên (OPEX) dài hạn**.

---

## 5. DỰ TOÁN TỔNG THỂ & CÁC CHI PHÍ VẬN HÀNH BỔ SUNG (TOTAL COST OF OWNERSHIP)

Bảng tổng hợp chi phí vận hành cho 1 trường học (1.500 học sinh) với đầy đủ các chi phí phát sinh thực tế:

| Hạng mục dịch vụ | Giai đoạn Thử Nghiệm / Đồ Án (0đ) | Giai đoạn Vận Hành Thật (Phương án Tối Ưu Ngân Sách) | Giai đoạn Vận Hành Thật (Phương án Chuẩn Doanh Nghiệp) |
|---|:---:|:---:|:---:|
| **Máy chủ Ứng dụng Lõi (Spring Boot Backend)** | **0 VNĐ** *(Render Free hoặc Cloud Run Free Tier)* | **80.000đ – 120.000đ** *(VPS riêng 2 CPU, 4GB RAM)* | **300.000đ** *(AWS Lightsail 2GB RAM IPv4: $12/tháng)* |
| **Cơ sở Dữ liệu PostgreSQL** | **0 VNĐ** *(Neon Free 1GB + 6h history)* | **0 VNĐ** *(Cài trực tiếp trong Docker trên VPS)* | **625.000đ** *(Supabase Pro Database Managed: $25/tháng)* |
| **Lưu trữ Sách & Media (Cloudflare R2)** | **0 VNĐ** *(6 sách mẫu local < 10GB)* | **~$0.29/tháng (~7.300đ)** *(28.24 GB: vượt 18.24 GB x $0.015, làm tròn billing unit)* | **~$0.29/tháng (~7.300đ)** *(28.24 GB kho sách 3 cấp học)* |
| **Băng thông tải sách (Egress Data Transfer)** | **0 VNĐ phí egress từ R2** *(không đồng nghĩa các dịch vụ trung gian miễn phí)* | **0 VNĐ phí egress từ R2** | **0 VNĐ phí egress từ R2** |
| **Web Portal & CDN (Cloudflare Pages / Firebase)** | **0 VNĐ trong quota hiện hành** *(Pages có giới hạn build/file; Firebase Hosting có quota transfer)* | **0 VNĐ trong quota** | **0 VNĐ trong quota** |
| **Thông báo đẩy di động (Firebase FCM)** | **0 VNĐ phí gửi FCM theo bảng giá hiện hành** *(không bao gồm SMS/OTP)* | **0 VNĐ phí gửi FCM** | **0 VNĐ phí gửi FCM** |
| **Giám sát lỗi ứng dụng (Crashlytics / Sentry)** | **0 VNĐ trong quota hiện hành** *(Crashlytics cho mobile; chọn công cụ riêng cho Web/API)* | **Cần xác nhận quota** | **Cần xác nhận quota/retention** |
| **Tên miền trường học (`.edu.vn` hoặc `.vn` / `.com`)** | **0 VNĐ** *(Dùng subdomain `.web.app` / `.pages.dev`)* | **~25.000đ / tháng** *(Tên miền `.edu.vn` ~300k/năm)* | **~25.000đ / tháng** *(Tên miền `.edu.vn`)* |
| **Xác thực OTP Học sinh/Phụ huynh** | **0 VNĐ trong quota** *(Email OTP; xác nhận quota/điều khoản nhà cung cấp)* | **Chưa chốt** *(email hay SMS; tính theo volume và nhà cung cấp)* | **200.000đ – 400.000đ cần báo giá** *(SMS Brandname / Zalo ZNS)* |
| **Cổng thanh toán học phí (Payment Gateway)** | **Chưa bật** | **Chưa chốt** *(phí ngân hàng/đối soát tùy phương thức)* | **Biến phí theo hợp đồng và phương thức thanh toán; cần báo giá nhà cung cấp** |
| **Dịch vụ AI / RAG Gia sư số** | **0 VNĐ khi chưa bật tính năng** | **Chưa dự toán** *(Gemini 1.5 Flash đã shutdown ngày 29/09/2025; cần chọn model còn hoạt động và tính lại theo token/embedding)* | **Chưa dự toán theo model, token, embedding và lưu lượng thực tế** |
| **Lưu trữ Snapshot & Bản sao lưu (Offsite Backup)** | **R2 trong quota + GitHub Actions trong quota** *(vẫn cần mã hóa và thử restore)* | **Ước tính theo kích thước, retention và số bản; chưa gồm bản sao thứ ba 3-2-1** | **Lightsail snapshot 50 GB tham khảo: ~$2.50/tháng (~62.500đ), lưu trữ tính riêng; không thay DB backup** |
| **TỔNG CHI PHÍ VẬN HÀNH HÀNG THÁNG** | **Chưa thể cam kết 0đ** *(chỉ đạt 0đ nếu mọi quota, billing, domain và dịch vụ ngoài đều miễn phí)* | **Tạm tính; cần báo giá VPS, VAT, domain, backup và SMS** | **Tạm tính; cần báo giá cuối cùng, phí PITR, SMS, giao dịch và egress** |

> **Giới hạn của bảng**: Đây là kịch bản ước tính, không phải báo giá. Chi phí Cloud Run egress, GitHub Actions vượt quota, domain/renewal, SMS OTP, phí giao dịch, backup thứ ba, log/monitoring và AI chưa được khóa theo hợp đồng. Google Cloud Budget Alert là cảnh báo, không phải trần chi tiêu. Supabase Pro có daily backup 7 ngày; PITR là khoản/add-on riêng, không được gộp vào $25 nếu chưa xác nhận giá hiện tại. Nếu dùng Worker để bảo vệ từng request ảnh, phải dự toán cả cache hit trong Worker quota; không chỉ đếm lượt gọi R2.
>
> Bảng chưa tính phí phát hành ứng dụng (Apple Developer/Google Play), thuế và tỷ giá, registry/artifact retention, hỗ trợ vận hành, kiểm thử tải, kiểm thử khôi phục và xử lý sự cố. Giá VPS 80–120 nghìn/tháng là mục tiêu cần báo giá đúng cấu hình 2 CPU/4 GB RAM tại nhà cung cấp cụ thể; không xem là giá đã xác minh.

---

## 6. QUY CHUẨN VẬN HÀNH & AN TOÀN THÔNG TIN DOANH NGHIỆP (ENTERPRISE OPS & SECURITY)

```mermaid
flowchart LR
    subgraph SecurityControl["QUẢN TRỊ BẢO MẬT & KẾT NỐI"]
        Sec1["Quản lý Secrets: GitHub Secrets / Runtime Secret Store\nXoay vòng theo chính sách nội bộ"]
        Sec2["HikariCP pool: size theo quota DB\nDùng pool endpoint đúng nhà cung cấp/mode"]
        Sec3["CORS & HTTP Range: Accept-Ranges: bytes\n206 Partial Content cho Reader lật trang"]
    end

    subgraph DisasterRecovery["QUY TRÌNH PHÒNG CHỐNG THẢM HỌA"]
        DR1["Mục tiêu RPO <= 24h | RTO <= 2h"]
        DR2["Offsite pg_dump mã hóa -> R2\nChưa gọi là 3-2-1 đến khi có bản sao thứ ba"]
        DR3["Quy trình Diễn tập: Thứ 7 tuần đầu tháng\nPhục hồi dữ liệu trên staging kiểm chứng 100%"]
        DR4["Mục tiêu Rollback < 60s (cần diễn tập)\nContainer Image tagging theo SHA"]
    end

    SecurityControl --- DisasterRecovery
```

### 6.1. Mục Tiêu Khôi Phục Thảm Họa (RPO & RTO Targets)
* **RPO (Recovery Point Objective)**: Mục tiêu **tối đa 24 giờ** chỉ khi backup hàng ngày hoàn tất và được giám sát. Cửa sổ Neon 6 giờ là khả năng phục hồi lịch sử của cùng dịch vụ, không phải offsite backup và không tự bảo đảm RPO 6 giờ.
* **RTO (Recovery Time Objective)**: **Mục tiêu dưới 2 giờ**, chưa phải cam kết cho đến khi diễn tập có bấm giờ việc dựng ứng dụng, database, DNS/TLS và secrets.

### 6.2. Chính Sách Lưu Trữ Sao Lưu (Backup Retention) & Diễn Tập Khôi Phục
* **Chính sách lưu trữ (Retention Policy)**: Dự kiến xoay vòng backup trên Cloudflare R2 Private Bucket:
  - Giữ 7 bản sao lưu hàng ngày gần nhất (Daily).
  - Giữ 4 bản sao lưu cuối tuần của tháng (Weekly).
  - Giữ 12 bản sao lưu cuối tháng của năm (Monthly).
  - Cấu hình **R2 Lifecycle Rule** sau khi kiểm tra quy tắc retention trên dữ liệu thử nghiệm; không tự động xóa trước khi xác nhận có bản backup mới hợp lệ.
  - Một database đang chạy và một bản dump trên R2 là **hai bản sao, chưa phải 3-2-1**. Chỉ dùng nhãn 3-2-1 nếu có thêm bản sao độc lập thứ ba (ví dụ bản mã hóa offline/nhà cung cấp thứ hai) và kiểm thử khôi phục được.
* **Quy trình diễn tập khôi phục (Restore Rehearsal Drill)**:
  - **Trách nhiệm**: Senior Backend Engineer / DevOps chịu trách nhiệm trực tiếp.
  - **Tần suất**: Định kỳ vào **Thứ Bảy đầu tiên của mỗi tháng**.
  - **Kịch bản**: Tải bản dump từ R2, giải mã vào môi trường test riêng, phục hồi PostgreSQL rồi kiểm tra schema, migrations và dữ liệu mẫu; không dùng dữ liệu học sinh thật trên staging không được bảo vệ.

### 6.3. Quản Lý & Xoay Vòng Thông Tin Bí Mật (Secrets Management & Rotation)
* Tuyệt đối không commit tệp `.env`, API keys, Database passwords vào Git repository (đã có rule kiểm duyệt).
* Quản trị biến môi trường qua **GitHub Actions Secrets** (chỉ cho workflow cần dùng) và secret store của nền tảng chạy backend khi runtime. Không in secret vào log, artifact hoặc URL.
* Xoay vòng theo chính sách tổ chức và ngay khi nghi ngờ lộ khóa, thay đổi nhân sự/quyền truy cập hoặc sự cố; nếu chọn chu kỳ 90 ngày thì ghi rõ đó là chính sách nội bộ, không phải yêu cầu chung của nhà cung cấp:
  - `JWT_SECRET_KEY` (khóa ký token xác thực người dùng).
  - `DATABASE_PASSWORD` (mật khẩu truy cập PostgreSQL).
  - `R2_ACCESS_KEY_ID` & `R2_SECRET_ACCESS_KEY` (khóa quyền truy cập S3 API).

### 6.4. Kiểm Soát Kết Nối Cơ Sở Dữ Liệu (HikariCP Connection Pool)
* Connection limit thay đổi theo nhà cung cấp, gói, compute size và pool mode; lấy con số trong console của project đang triển khai thay vì ghi một mức chung.
* Cấu hình bắt buộc trong `application.properties` của Spring Boot:
  ```properties
  spring.datasource.hikari.maximum-pool-size=10
  spring.datasource.hikari.minimum-idle=2
  spring.datasource.hikari.idle-timeout=300000
  spring.datasource.hikari.max-lifetime=1800000
  spring.datasource.hikari.connection-timeout=20000
  ```
* Với Neon, dùng pooled connection string do Neon Console cấp (host có `-pooler`; không mặc định cổng 6543); Neon PgBouncer hỗ trợ protocol-level prepared statements, nhưng vẫn kiểm thử với phiên bản driver/JDBC và Hibernate đang dùng. Với Supabase, transaction pooler dùng port 6543 và không hỗ trợ prepared statements; nếu buộc dùng chế độ này, Supabase hướng dẫn JDBC đặt `prepareThreshold=0`, hoặc chọn session/direct endpoint. Không áp dụng tham số này chung cho mọi nhà cung cấp. Luôn sizing Hikari pool theo tổng số instance × pool size và DB quota.

### 6.5. Cấu Hình CORS & HTTP Range Requests Cho Trình Đọc Sách
* Bộ đọc PDF 3D và Player âm thanh có thể cần tải phân mảnh; ảnh JPEG/WebP trang đơn không mặc nhiên cần HTTP Range. Kiểm tra cách đọc thực tế và từng endpoint.
* R2 Bucket và Nginx Gateway bắt buộc phải cấu hình:
  - Hỗ trợ header: `Accept-Ranges: bytes` và phản hồi mã trạng thái `HTTP 206 Partial Content`.
  - Cấu hình CORS chặt chẽ:
    ```json
    [
      {
        "AllowedOrigins": ["https://app.yourdomain.com", "https://project-gd.web.app"],
        "AllowedMethods": ["GET", "HEAD"],
        "AllowedHeaders": ["Range", "Authorization"],
        "ExposeHeaders": ["Content-Range", "Content-Length", "ETag"],
        "MaxAgeSeconds": 86400
      }
    ]
    ```

### 6.6. Quy Trình Rollback Khi Triển Khai Gặp Sự Cố
1. Mỗi bản phát hành container được gắn tag theo Git Commit SHA (ví dụ: `project-gd-backend:sha-8f2a1b9`), tuyệt đối không dùng tag `latest`.
2. Pipeline GitHub Actions chạy tự động kiểm thử sức khỏe (Healthcheck) sau khi deploy qua endpoint `/actuator/health`.
3. Tự động rollback chỉ được bật sau khi pipeline thực sự triển khai, healthcheck và rollback đã được diễn tập. Thời gian dưới 60 giây là mục tiêu cần đo; Docker tag theo SHA tự nó không thực hiện rollback. Database migration phải tương thích ngược hoặc có kế hoạch phục hồi riêng.

### 6.7. Bảo Vệ Dữ Liệu Học Sinh & Quyền Truy Cập Vận Hành
* Chỉ cho backend truy cập database; không nhúng credentials DB/R2/FCM trong Flutter Web hoặc ứng dụng mobile. Dùng TLS, quyền tối thiểu và giới hạn IP/network nếu nhà cung cấp hỗ trợ.
* Presigned URL là bearer token: không ghi URL đầy đủ vào application/access log, analytics hoặc crash report; đặt hạn ngắn phù hợp tải trang, và không coi URL đã phát hành là có thể thu hồi tức thì.
* Backup phải mã hóa trước khi upload, giới hạn quyền đọc/xóa R2, tách credentials backup khỏi runtime app và kiểm tra restore bằng dữ liệu test.
* Trước go-live, xác nhận nơi lưu trữ/xử lý dữ liệu, thời hạn lưu/xóa, quyền truy cập nhân sự, quy trình xử lý sự cố và điều khoản dịch vụ phù hợp với dữ liệu học sinh; cấu hình log không ghi PII/secret.
* Bật MFA cho GitHub, Cloudflare, Google Cloud và nhà cung cấp database; CI/CD dùng secrets riêng theo môi trường, không dùng một token admin dùng chung.

---

## 7. MỤC TIÊU HIỆU NĂNG THỰC TẾ & TÍNH TOÁN ĐỘ TRỄ MẠNG (LATENCY REALITY)

> [!IMPORTANT]
> **Tuyên ngôn kỹ thuật của Senior Architect**:  
> **"Zero Egress Cost KHÔNG ĐỒNG NGHĨA VỚI Zero Latency"**.  
> Cloudflare R2 miễn phí cước truyền tải dữ liệu tải ra Internet, nhưng gói tin vẫn bị ràng buộc bởi các định luật vật lý về độ trễ mạng viễn thông.

### 7.1. Phân Rã Độ Trễ Thực Tế Tại Việt Nam
* **Con số "<15 ms"**: Chỉ có thể dùng làm mục tiêu cache cục bộ trong điều kiện test xác định; không phải latency mạng/backend đầu-cuối.
* **Độ trễ mạng thực tế qua mạng 4G / Wifi tại Việt Nam**:
  - **R2 direct / CDN / API**: Chưa có benchmark production. Đo từ mạng và thiết bị người dùng, báo cáo p50/p95/p99, cache hit/miss và cold/warm start; không giả định vị trí object hoặc PoP cụ thể nếu chưa xác minh.

### 7.2. Chiến Lược Prefetch Client-Side Triệt Tiêu Cảm Giác Giật Lag
Để người dùng có trải nghiệm lật trang mượt mà tức thì như đang cầm cuốn sách giấy thật:
1. **Thuật toán Window Prefetch trên Flutter**: Khi học sinh đang mở trang $N$, ứng dụng chạy ngầm tải trước đồng thời trang $N+1$ và $N+2$ vào bộ nhớ đệm thiết bị (`PageImageWindowCache`).
2. Khi ảnh trang kế tiếp đã tải xong, prefetch có thể giảm cảm nhận chờ; thời gian hiển thị vẫn phụ thuộc decode/render và thiết bị, nên cần profile trên thiết bị mục tiêu.

---

## 8. LỘ TRÌNH TRIỂN KHAI VÀ CHECKLIST ĐỐI SOÁT (DEPLOYMENT ROADMAP)

```mermaid
timeline
    title Lộ Trình Triển Khai Hạ Tầng Thực Tế
    Giai đoạn Hiện Tại : Đối soát kết quả QA theo commit : Kiểm kê PDF/JPEG nguồn : Hoàn thiện tài liệu và báo giá
    Giai đoạn Triển Khai R2 : Tạo Private Bucket R2 : Tích hợp S3 Presigned URL vào Spring Boot : Đồng bộ PDF/JPEG đã kiểm kê lên Cloud
    Giai đoạn Mở Rộng 3 Cấp : Số hóa toàn bộ 132 cuốn SGK chính khóa : Render ~18.500 ảnh trang WebP : Nâng cấp lưu trữ R2 (28GB)
    Giai đoạn Triển Khai VPS : Khởi tạo VPS 2GB-4GB RAM : Cài đặt Docker Compose + PostgreSQL + SSL : Thiết lập Cronjob sao lưu R2 tự động
    Giai đoạn Tích Hợp AI : Triển khai FastAPI Microservice : Kích hoạt pgvector : Chọn model Gemini còn được hỗ trợ, dự toán lại token/embedding
```

### Checklist Thực Hiện Minh Bạch:

#### 📋 Giai đoạn 1: Chuẩn bị & Đồng bộ Kho Media R2 (Theo Mô hình A)
- [ ] Đăng ký tài khoản Cloudflare, tạo R2 Bucket tên `project-gd-storage` (chế độ **Private 100%**).
- [ ] Tạo API Token (R2 Token) cấp quyền `Object Read/Write` cho bucket.
- [ ] Thêm thư viện `software.amazon.awssdk:s3` vào `backend/pom.xml` của Spring Boot.
- [ ] Viết `R2StorageService.java` tạo S3 Presigned URL (thời hạn 15 phút) có kiểm tra ReBAC.
- [ ] Kiểm kê các PDF/JPEG thật trên môi trường triển khai, đối chiếu với `QA.md`, rồi đồng bộ đúng các tệp đã xác nhận lên bucket R2.

#### 📋 Giai đoạn 2: Thiết lập Tự Động Sao Lưu Cơ Sở Dữ Liệu Ngoại Vi (0 VNĐ)
- [ ] Viết workflow GitHub Actions `.github/workflows/database-backup.yml` chạy hằng ngày lúc 19:00 UTC (`cron: '0 19 * * *'`, tức 02:00 sáng ngày kế tiếp ở Việt Nam, GMT+7) để tránh giờ học cao điểm; lịch GitHub cron có thể trễ, vì vậy cần cảnh báo khi backup không hoàn tất.
- [ ] Cài đặt `pg_dump`, nén backup rồi **mã hóa riêng bằng age/GPG hoặc công cụ tương đương** trước khi upload; mật khẩu kết nối PostgreSQL không mã hóa file dump.
- [ ] Đẩy tệp backup vào thư mục `backups/db/` trên Cloudflare R2 Private Bucket.
- [ ] Viết kịch bản kiểm thử khôi phục tự động định kỳ hàng tháng.

#### 📋 Giai đoạn 3: Đưa Ứng Dụng Web Lên Cloudflare Pages & Kích Hoạt FCM
- [ ] Tạo Cloudflare Pages project theo kiểu Direct Upload để nhận artifact đã build từ GitHub Actions; không cấu hình Pages tự build Flutter từ Git Repository.
- [ ] Dùng GitHub Actions build Flutter Web (`flutter build web --release --base-href "/"`), cache Flutter/Dart và dependencies, sau đó upload thư mục `build/web` đã build sẵn bằng Wrangler/Direct Upload hoặc action Cloudflare được hỗ trợ; không giả định runner mặc định của Pages đã cài Flutter SDK.
- [ ] Lưu token triển khai Pages trong GitHub Secrets với quyền tối thiểu; kiểm tra giới hạn Pages hiện hành (số build, số file, kích thước file) và bundle thực tế.
- [ ] Tạo project Firebase Console, tải `google-services.json` và `GoogleService-Info.plist` vào Flutter để kích hoạt Push Notification FCM miễn phí.

#### 📋 Giai đoạn 4: Mở Rộng Kho Học Liệu 3 Cấp Học Đủ Các Môn
- [ ] Thu thập và chuẩn hóa dữ liệu số của ~132 cuốn sách giáo khoa theo chương trình GDPT 2018.
- [ ] Chạy pipeline batch job cắt trang và tối ưu hóa ảnh WebP độ phân giải 1080p.
- [ ] Đồng bộ ~18.500 ảnh trang lên Cloudflare R2 (dự phòng khoảng ~$0.29/tháng cho storage theo giả định 28.24 GB; chưa gồm backup/operations/tỷ giá).
- [ ] Cập nhật bảng metadata trong PostgreSQL để kết nối toàn bộ hệ thống mục lục 3 cấp học.

---

## 9. KẾT LUẬN & CAM KẾT CHẤT LƯỢNG CHUẨN SENIOR (SENIOR TAKEAWAY)

Bản thiết kế kiến trúc này đã được rà soát, đối soát nghiêm ngặt với hiện trạng thực tế của mã nguồn và các quy chuẩn hạ tầng điện toán đám mây hiện hành:
1. **Ước tính có điều kiện**: Không xem free tier là 0 đồng vĩnh viễn; ở giả định 28.24 GB, dự phòng khoảng $0.29/tháng cho R2 Standard storage sau khi làm tròn, chưa gồm backup, operations, domain, AI, SMS hoặc egress của dịch vụ khác.
2. **Kiến trúc bảo mật mạch lạc**: Khắc phục dứt điểm mâu thuẫn giữa R2, Presigned URL và CDN qua việc phân định rõ Mô hình A (Direct S3 Presigned URL - 0đ) và Mô hình B (Cloudflare Worker Edge Auth - Enterprise).
3. **Kiểm chứng có thể truy vết**: Dùng kết quả QA/CI mới nhất gắn với commit SHA; số liệu test cũ không được dùng làm bằng chứng cho bản triển khai mới. Các checklist triển khai R2, backup và Cloud vẫn đang mở.

---

## 10. NGUỒN THAM CHIẾU NHÀ CUNG CẤP

Các quota và giá thay đổi theo gói, khu vực và thời điểm; kiểm tra lại ngay trước khi đăng ký hoặc phê duyệt ngân sách. Các trang đã đối chiếu ngày 26/10/2026:

* [Cloudflare R2 pricing](https://developers.cloudflare.com/r2/pricing/) và [Presigned URLs](https://developers.cloudflare.com/r2/api/s3/presigned-urls/).
* [Cloudflare Workers limits](https://developers.cloudflare.com/workers/platform/limits/) và [pricing](https://developers.cloudflare.com/workers/platform/pricing/).
* [Cloudflare Pages limits](https://developers.cloudflare.com/pages/platform/limits/), [Direct Upload](https://developers.cloudflare.com/pages/get-started/direct-upload/) và [CI với Direct Upload](https://developers.cloudflare.com/pages/how-to/use-direct-upload-with-continuous-integration/).
* [Firebase Hosting quotas](https://firebase.google.com/docs/hosting/usage-quotas-pricing) và [Firebase budget alerts](https://firebase.google.com/docs/projects/billing/budget-alerts).
* [Google Cloud Run pricing](https://cloud.google.com/run/pricing).
* [Neon history window](https://neon.com/docs/postgres/backup-restore/history-window), [Free plan limits](https://neon.com/docs/introduction/plans) và [PgBouncer prepared statements](https://neon.com/blog/pgbouncer-the-one-with-prepared-statements).
* [Supabase database backups](https://supabase.com/docs/guides/platform/backups) và [connection modes / prepared statements](https://supabase.com/docs/guides/database/connecting-to-postgres).
* [Render Free limits](https://render.com/docs/free).
* [AWS Lightsail pricing](https://aws.amazon.com/lightsail/pricing/) và [snapshot billing](https://docs.aws.amazon.com/lightsail/latest/userguide/amazon-lightsail-faq-snapshots.html).
* [Gemini model deprecations](https://ai.google.dev/gemini-api/docs/deprecations) và [Gemini API changelog](https://ai.google.dev/gemini-api/docs/changelog) (Gemini 1.5 models shutdown ngày 29/09/2025).
