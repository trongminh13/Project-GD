import 'package:material_ui/material_ui.dart';
import 'package:ashadeep/core/network/api_exceptions.dart';
import 'package:ashadeep/core/page_flip/material_pdf_page_image_source.dart';
import 'package:ashadeep/core/widgets/app_status_card.dart';

/// Cách trình bày lỗi: nằm trong luồng nội dung hoặc hộp thoại chặn.
enum ErrorDisplay { inline, dialog }

/// Dữ liệu trình bày thuần của một lỗi đã biết.
///
/// Không chứa màu, font hay widget: các giá trị này chỉ được tiêu thụ bởi
/// [AppStatusCard] và các hộp thoại lỗi dùng chung.
class ErrorPresentation {
  const ErrorPresentation({
    required this.tone,
    required this.title,
    required this.message,
    required this.actionLabel,
    required this.display,
  });

  final StatusTone tone;
  final String title;
  final String message;
  final String actionLabel;
  final ErrorDisplay display;
}

/// Hết phiên: cảnh báo, hộp thoại, nút đăng nhập lại.
const sessionExpiredPresentation = ErrorPresentation(
  tone: StatusTone.warning,
  title: 'Phiên đăng nhập đã hết hạn',
  message: 'Vui lòng đăng nhập lại để tiếp tục.',
  actionLabel: 'Đăng nhập lại',
  display: ErrorDisplay.dialog,
);

/// Không có quyền: lỗi, trình bày inline, nút quay lại.
const forbiddenPresentation = ErrorPresentation(
  tone: StatusTone.error,
  title: 'Bạn không có quyền truy cập',
  message: 'Bạn không thể xem nội dung này.',
  actionLabel: 'Quay lại',
  display: ErrorDisplay.inline,
);

/// Không tìm thấy nội dung: thông tin, trình bày inline, nút quay lại.
const notFoundPresentation = ErrorPresentation(
  tone: StatusTone.info,
  title: 'Không tìm thấy nội dung',
  message: 'Nội dung có thể đã bị xoá hoặc không còn tồn tại.',
  actionLabel: 'Quay lại',
  display: ErrorDisplay.inline,
);

/// Tài khoản bị khóa: lỗi, hộp thoại, nút liên hệ hỗ trợ.
const accountLockedPresentation = ErrorPresentation(
  tone: StatusTone.error,
  title: 'Tài khoản tạm thời bị khóa',
  message: 'Vui lòng liên hệ tổng đài 1900 8888 để được hỗ trợ.',
  actionLabel: 'Liên hệ hỗ trợ',
  display: ErrorDisplay.dialog,
);

/// Server bận render (503): cảnh báo, trình bày inline, nút thử lại tại chỗ.
const serverBusyPresentation = ErrorPresentation(
  tone: StatusTone.warning,
  title: 'Trang sách đang được xử lý',
  message: 'Hệ thống đang bận tách ảnh trang này, vui lòng thử lại sau vài giây.',
  actionLabel: 'Thử lại',
  display: ErrorDisplay.inline,
);

/// Trích mã HTTP từ các ngoại lệ đã biết. Trả `null` cho lỗi không phân loại.
int? errorStatusCode(Object? error) {
  if (error is ApiException) return error.statusCode;
  if (error is BookPageLoadException) return error.statusCode;
  return null;
}

/// Ánh xạ mã HTTP sang cách trình bày. `null` nghĩa là giữ hành vi cũ.
ErrorPresentation? mapHttpErrorPresentation(int? statusCode) =>
    switch (statusCode) {
      401 => sessionExpiredPresentation,
      403 => forbiddenPresentation,
      404 => notFoundPresentation,
      423 => accountLockedPresentation,
      503 => serverBusyPresentation,
      _ => null,
    };

/// Ánh xạ một ngoại lệ bất kỳ sang cách trình bày đã biết.
ErrorPresentation? mapErrorPresentation(Object? error) =>
    mapHttpErrorPresentation(errorStatusCode(error));

/// Biểu tượng đi kèm nút hành động, suy từ nhãn đã duyệt.
IconData errorActionIcon(ErrorPresentation presentation) =>
    switch (presentation.actionLabel) {
      'Đăng nhập lại' => Icons.login_rounded,
      'Liên hệ hỗ trợ' => Icons.support_agent_outlined,
      'Quay lại' => Icons.arrow_back_rounded,
      _ => Icons.refresh_rounded,
    };
