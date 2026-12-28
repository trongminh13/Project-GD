import 'package:material_ui/material_ui.dart';
import 'package:ashadeep/core/theme/app_colors.dart';
import 'package:ashadeep/core/widgets/app_error_presentation.dart';
import 'package:ashadeep/core/widgets/app_status_card.dart';
import 'package:ashadeep/core/widgets/floating_support_dialogs.dart';

/// Hộp thoại hết phiên. Chặn tap ngoài để người dùng phải chọn hành động.
///
/// [onReLogin] do caller cung cấp (logout + về LoginScreen) nhằm giữ tầng core
/// không phụ thuộc vào features và giữ đúng luồng auth đã duyệt.
Future<void> showSessionExpiredDialog(
  BuildContext context, {
  required Future<void> Function() onReLogin,
}) {
  final presentation = sessionExpiredPresentation;
  return showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => Dialog(
      key: const Key('session_expired_dialog'),
      shape: RoundedRectangleBorder(borderRadius: AppColors.cardBorderRadius),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 360),
        child: AppStatusCard(
          title: presentation.title,
          message: presentation.message,
          tone: presentation.tone,
          showMascot: false,
          actionLabel: presentation.actionLabel,
          actionIcon: errorActionIcon(presentation),
          onRetry: () async {
            final navigator = Navigator.of(context, rootNavigator: true);
            navigator.pop();
            await onReLogin();
          },
        ),
      ),
    ),
  );
}

/// Hộp thoại tài khoản tạm khóa. [detailMessage] là chuỗi nghiệp vụ từ backend,
/// hiển thị bên dưới tiêu đề đã duyệt; nút "Liên hệ hỗ trợ" mở hotline có sẵn.
Future<void> showAccountLockedDialog(
  BuildContext context, {
  String? detailMessage,
}) {
  final presentation = accountLockedPresentation;
  return showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => Dialog(
      key: const Key('account_locked_dialog'),
      shape: RoundedRectangleBorder(borderRadius: AppColors.cardBorderRadius),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 360),
        child: AppStatusCard(
          title: presentation.title,
          message: detailMessage?.trim().isNotEmpty == true
              ? detailMessage!.trim()
              : presentation.message,
          tone: presentation.tone,
          showMascot: false,
          actionLabel: presentation.actionLabel,
          actionIcon: errorActionIcon(presentation),
          onRetry: () {
            final navigator = Navigator.of(context, rootNavigator: true);
            navigator.pop();
            showGeneralHotlineDialog(context);
          },
        ),
      ),
    ),
  );
}
