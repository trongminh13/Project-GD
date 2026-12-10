# Astra UI design contract

Phase 1 thiết lập hệ thống tối thiểu để các màn sau nhân rộng mà không tạo component library lớn. Tài liệu này là nguồn tham chiếu chung cho sản phẩm, không phải tài liệu riêng của `frontend/`.

## Current implementation scope

- Flutter frontend
- Admin Overview
- Student Dashboard
- Desktop web shell
- Mobile navigation

## Nguyên tắc chung

- Một codebase Flutter. Web và mobile dùng chung token, route, handler và dữ liệu; khác nhau ở shell/chrome, mật độ và hành vi điều hướng.
- Không đổi route, handler, binding, id, test hook, nội dung, số liệu, luồng bootstrap/auth và mascot đã duyệt.
- Theme lending: palette, face, radius, surface là của theme; layout/navigation/ornament là của sản phẩm.
- Một ý tưởng cho mỗi màn. Tool biến mất sau tác vụ; không hero, không marketing section, không số liệu bịa.

## Colour & typography

- Brand: cobalt `#2457C5` (`AppColors.primary`). Giữ nhận diện hiện tại.
- `core/theme/app_colors.dart` là nguồn token chuẩn cho brand và semantic color (`success`, `warning`, `error`, container và on-color tương ứng). `utils/constants.dart` chỉ giữ alias tương thích tạm thời; không định nghĩa màu brand/status mới trong từng feature.
- Text/border/surface lấy từ `AppColors` và `ThemeData` hiện hữu; accent chỉ đánh dấu hành động chính, lựa chọn hiện tại và trạng thái. Cobalt là brand/action color, không thay thế màu semantic hoặc màu nền.
- Type scale: tỷ lệ 1.125–1.2, không fluid head, không display face cho label/button/data.
- Font chữ theo cấp học đi qua `AppTypography`; keyboard/focus state phải nhìn thấy ngay.

### Markbook typography

- Áp dụng cho 3 widget markbook student (`MarksHeroKpiCard`, `MarksCriteriaCard`, `MarksEndorsementCard`).
- Title/card heading: tối đa `w700`. Label/meta: tối đa `w600`. Body: `w400`/`w500`.
- `w900` chỉ dùng cho số ĐTB hero (`avgScore`); các số/label còn lại tối đa `w700`.
- Structural copy dùng sentence case; giữ acronym và nhãn nghiệp vụ (`THPT`, `TT`, `GD&ĐT`, `ĐTB`, `TỐT`, `ĐẠT`, `QP-AN`, `HĐTN`).
- `letterSpacing: 0` cho label/meta/data thường. Không đổi font family/size.
- Mọi `Text` trong 3 widget trên phải khai báo `letterSpacing: 0` tường minh;
  không dựa vào kế thừa theme. Test typography phải bắt buộc giá trị này khác
  `null`.

### Categorical level colors

Level colors identify education levels. They must not be reused for success,
warning, error, or brand states. `#EF5350` is the high-school level color, not
an error color. Brand colors and semantic status colors are not categorical
level colors.

Each level has separate fill and text tokens in `core/theme/app_colors.dart`:

- `levelElementaryFill` / `levelElementaryTextLight` / `levelElementaryTextDark`
- `levelMiddleSchoolFill` / `levelMiddleSchoolTextLight` / `levelMiddleSchoolTextDark`
- `levelHighSchoolFill` / `levelHighSchoolTextLight` / `levelHighSchoolTextDark`

Use the fill token for badge surfaces, borders, and decorative icons. Use the
text token for labels and small text. Text variants must meet WCAG AA for the
active theme; do not use a fill token for small text.

Invariant: the four markbook cards (`MarksHeroKpiCard`, `MarksCriteriaCard`,
`MarksNationalHeader`, `MarksEndorsementCard`) retain a fixed white background
in both light and dark themes. Use the light level text tokens on these cards.
Theme-aware card backgrounds are out of scope for this cleanup.

### Performance colors

Performance colors are ordinal classification for academic and conduct results.
They are not system status colors (`success`, `warning`, `error`), not
education-level colors, and not brand colors. A result keeps its original label
text; only the presentation tier changes.

Five tiers in `core/theme/app_colors.dart`:

- `performanceExcellent`
- `performanceGood`
- `performanceMeets`
- `performanceNeedsSupport`
- `performanceCritical`

Each tier has a text token, a `*Fill` token for badge surfaces, borders and
decorative icons, and a `*Dark` variant for themed dark surfaces. Label mapping:

- Excellent: `Xuất sắc`
- Good: `Giỏi`, `Tốt`, `Hoàn thành tốt`, `Khá`
- Meets: `Đạt`, `Hoàn thành`
- Needs Support: `Trung bình`, `Yếu`, `Chưa đạt`, `Chưa hoàn thành`
- Critical: `Kém`

`Đạt`/`Hoàn thành` must not collapse into `Trung bình`/`Yếu`, and `Yếu` must not
collapse into `Kém`. Null or unknown labels fall back to neutral text.

Academic pass/fail uses performance tiers, not `AppColors.success`/`error`;
`success`/`warning`/`error` stay reserved for system and action status. The
fixed-white markbook cards (`MarksHeroKpiCard`, `MarksCriteriaCard`,
`MarksNationalHeader`, `MarksEndorsementCard`) use the light performance
helpers; theme-aware table surfaces use the context helpers.

### Honor / gold gradient

- `honorTitle` (danh hiệu khen thưởng) dùng tông vàng "honor", không dùng
  performance tier: danh hiệu là thành tích riêng, không phải xếp loại học lực.
- Token light-only trong `core/theme/app_colors.dart`: `honorGradientStart`
  `#FFF8E1`, `honorGradientEnd` `#FFECB3`, `honorBorder` `#FFB300`,
  `honorText` `#5D4037`, `honorTitleText` `#BF360C`.
- Card markbook luôn nền trắng nên dùng token light cho cả 2 theme; không thêm
  biến thể dark.
- `honorTitleText` phải đạt WCAG AA (≥ 4.5:1) trên cả hai đầu gradient. Cam
  `#E65100` của banner Parent cũ chỉ đạt ≈3.23:1 nên không dùng cho banner
  Student.
- Banner chỉ render khi model có `honorTitle` thật; null/rỗng thì ẩn hoàn toàn.
- `MarkbookTableWidget` (Parent) giữ gradient hiện tại; Phase C1 chưa refactor
  sang token chung — ghi nợ kỹ thuật.

### Content honesty

- Không hard-code nhận xét, tên giáo viên, chữ ký, phẩm chất/năng lực, kết quả
  đối soát hoặc trạng thái phê duyệt.
- Thiếu dữ liệu phải có trạng thái rõ: `Chưa có nhận xét`,
  `Chưa có dữ liệu đánh giá`, `Chưa đối soát`, `Chưa có dữ liệu phê duyệt`.
- `null` không được suy diễn thành đạt hoặc không đạt. Request lỗi có trạng thái
  riêng ở tầng screen, không tái dùng empty state.
- Mọi con số KPI phải tính từ model hiện tại. Không hiển thị `100%` hoặc
  fallback số mẫu khi chưa có công thức/dữ liệu chứng minh.
- Nhãn KPI phải mô tả đúng đại lượng: `Số môn đánh giá`, `Môn đạt ≥ 9.0`,
  `Môn đạt ≥ 8.0`.
- `MarkbookTableWidget` hiện chỉ được dùng ở Parent. Sửa semantic token dùng
  chung thì áp dụng nhất quán; composition/hierarchy/typography riêng của
  Student phải opt-in qua variant và không lan sang Parent.

## Spacing, radius, elevation

- Dùng thang spacing có tên (4/8/12/16/20/24/32) thay vì số rải trên shell.
- Radius nhất quán cho card/input/control; elevation chỉ để phân tầng thật, không dùng làm decoration.
- Control 32–40px với hit target 44px. Mật độ admin: dense vừa phải; student: thoáng hơn.

## Breakpoint & shell

- `ResponsiveWebFrame.desktopBreakpoint = 60rem = 960px CSS` là ngưỡng duy nhất quyết định shell.
- `<60rem`: hành vi mobile/tablet navigation. `>=60rem`: desktop shell.
- Không rải `960/900/840/600` trực tiếp cho shell/navigation. `gridTabletBreakpoint`/`gridCompactBreakpoint` chỉ cho grid nội bộ và phải có tên.
- `kIsWeb` dùng để tinh chỉnh shell web (ví dụ chiều rộng rail/content), không thay thế breakpoint.
- Desktop: navigation rail cố định + top bar gọn gồm nút mở drawer, tiêu đề trang và action của trang (ví dụ Làm mới, Đăng xuất); không bottom navigation.
- Search, notification và account **chưa triển khai** ở top bar. Đây là vị trí dành cho future actions; không thêm control placeholder khi chưa có scope, route và state riêng.
- Vùng nội dung: fluid theo bề rộng khả dụng, tối đa 1440px. Dưới 1440px dùng full bề rộng trừ padding ngang; trên 1440px phần dư thành outer margin và nội dung căn giữa. Shell/nền vẫn full viewport.
- Mobile: drawer + bottom navigation theo số destination thực tế; không ép sidebar desktop xuống mobile.

## Navigation phân vai

- Bottom nav: các đích chính đã xác nhận. Student giữ 6 tab theo thứ tự hiện tại: Trang chủ, Lịch học, Sách học, Bài tập, Bảng điểm, Thông báo.
- Drawer: destination phụ, tài khoản, cài đặt, trợ giúp, route không phù hợp cho bottom nav.
- Không trùng một route ở cả hai nơi nếu không có lý do UX rõ ràng.
- Ghi chú cần theo dõi: 6 tab mobile khá dày; giữ nguyên phase 1, xem lại khi có dữ liệu sử dụng thực tế.

## Table, form, states

- Table trước card cho dữ liệu có thể scan; filter row nằm gần bảng, stat row là figure + label với tabular numeral.
- Form: label rõ, error inline, thao tác huỷ/xác nhận rõ ràng; hành động phá huỷ phải xác nhận hoặc undo.
- Mọi vùng load dữ liệu có 4 states: loading (skeleton đúng shape), empty (nội dung thuộc về đây + 1 CTA), error (lý do + cách sửa), full. Không chỉ vẽ full state.
- Motion chỉ là state change (`--dur-micro`/`--dur-short` tương đương), không decoration; tôn trọng `prefers-reduced-motion`.

## Accessibility & mascot

- Focus visible xuất hiện ngay, không delay; hit target tối thiểu 44px.
- Web cho phép zoom và scroll; chỉ khoá cục bộ vùng thật sự cần (overlay), không khoá toàn shell.
- Mascot chỉ hỗ trợ onboarding, empty state hoặc feedback nhẹ, không cạnh tranh thông tin chính.

## Student tab page frame

Áp dụng cho 6 tab Student và trang chủ desktop. Mục này bổ sung, không thay thế các mục trên.

- **Một page frame**: mỗi tab dùng `StudentPageHeader` (icon, title, description, tone semantic, optional metric) thay cho banner tự chế. Radius 16, sentence case, `letterSpacing: 0`; không in hoa toàn bộ.
- **Một filter row**: `AppFilterChipRow` cho mọi bộ lọc ngang. Selected dùng `AppColors.primary`; không tự đặt màu/radius riêng.
- **Title**: top bar hiển thị tên tab hiện tại; home là `Trang chủ`. Tên sản phẩm giữ ở header/drawer.
- **Width**: nội dung Student tối đa 1240px, căn giữa trong shell 1440px. Copy dài tối đa 720px.
- **Token**: không literal `Color(0x...)`, không `Colors.white`/`Colors.black` trong tab; dùng `AppColors` hoặc token semantic. Accent phân môn/bìa sách dùng palette categorical có tên, không tái dùng level/performance/status.
- **Radius**: card/control 16 (`AppColors.cardRadius`); full-bleed banner được phép 0 nếu là chủ ý. Không trộn 8/10/12/14.
- **Typography**: font qua `AppTypography`; không hardcode `Georgia`/`Plus Jakarta Sans` trong feature. Structural copy sentence case; label/meta ≤15px `letterSpacing: 0`.
- **Separators**: không nối metadata bằng `·` hoặc `→`; dùng `Wrap(spacing: 12)`, xuống dòng, hoặc icon có gap.
- **States**: tab có network fetch phải có loading/empty/error/full; error dùng `AppCardErrorWithRetry`. Empty không thay thế error.
- **Timetable provenance**: lịch học demo phải ghi rõ `Lịch học minh hoạ`; không thêm error state giả khi chưa có API. Khi có API, backend trả week label; client không neo ngày cứng.
- **Dark mode**: surface/card dùng token theme-aware; không hardcode trắng.
