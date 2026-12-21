import 'package:material_ui/material_ui.dart';
import 'package:ashadeep/core/widgets/app_status_card.dart';

/// Khung hiển thị lỗi mạng cục bộ kèm nút Thử lại độc lập cho từng module.
///
/// Giữ nguyên API để không vỡ các caller/test cũ; phần hiển thị được uỷ quyền
/// cho [AppStatusCard] với tone lỗi.
class AppCardErrorWithRetry extends StatelessWidget {
  final String title;
  final String message;
  final VoidCallback onRetry;

  const AppCardErrorWithRetry({
    super.key,
    required this.title,
    this.message = 'Không thể kết nối máy chủ để tải phần này.',
    required this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    return AppStatusCard(
      title: title,
      message: message,
      tone: StatusTone.error,
      onRetry: onRetry,
    );
  }
}
