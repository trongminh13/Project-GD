import 'package:material_ui/material_ui.dart';
import 'package:ashadeep/core/widgets/app_error_presentation.dart';
import 'package:ashadeep/core/widgets/app_status_card.dart';

/// Khung hiển thị lỗi mạng cục bộ kèm nút Thử lại độc lập cho từng module.
///
/// Giữ nguyên API để không vỡ các caller/test cũ; phần hiển thị được uỷ quyền
/// cho [AppStatusCard]. Khi truyền [error] là 403/404/401/423 đã biết, tone,
/// tiêu đề và nhãn nút được lấy từ bộ ánh xạ dùng chung.
class AppCardErrorWithRetry extends StatelessWidget {
  final String title;
  final String message;
  final VoidCallback onRetry;
  final Object? error;

  const AppCardErrorWithRetry({
    super.key,
    required this.title,
    this.message = 'Không thể kết nối máy chủ để tải phần này.',
    required this.onRetry,
    this.error,
  });

  @override
  Widget build(BuildContext context) {
    final presentation = mapErrorPresentation(error);
    if (presentation != null) {
      return AppStatusCard(
        title: presentation.title,
        message: presentation.message,
        tone: presentation.tone,
        onRetry: onRetry,
        actionLabel: presentation.actionLabel,
        actionIcon: errorActionIcon(presentation),
      );
    }
    return AppStatusCard(
      title: title,
      message: message,
      tone: StatusTone.error,
      onRetry: onRetry,
    );
  }
}
