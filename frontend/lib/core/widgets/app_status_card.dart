import 'package:material_ui/material_ui.dart';
import 'package:ashadeep/core/enums/education_level.dart';
import 'package:ashadeep/core/intro/book_mascot_painter.dart';
import 'package:ashadeep/core/theme/app_colors.dart';
import 'package:ashadeep/core/theme/app_typography.dart';

/// Sắc thái của thẻ trạng thái dùng chung cho inline error và dialog.
enum StatusTone { error, warning, info }

/// Thẻ trạng thái kèm linh vật sách, dùng được cả inline lẫn trong dialog.
///
/// Khác với [AppCardErrorWithRetry] (chỉ error + icon wifi), component này có
/// 3 tone và là đích đến mới cho các trạng thái lỗi/cảnh báo/thông tin.
/// Mascot là hỗ trợ nhẹ, nằm ngoài semantics để thông báo đọc bởi trình đọc
/// màn hình chỉ gồm tiêu đề, nội dung và nút Thử lại.
class AppStatusCard extends StatelessWidget {
  const AppStatusCard({
    super.key,
    required this.title,
    required this.message,
    this.tone = StatusTone.error,
    this.palette,
    this.onRetry,
    this.retryLabel = 'Thử lại',
    this.actionLabel,
    this.actionIcon,
    this.showMascot = true,
    this.mascotOnRight = false,
    this.level = EducationLevel.secondary,
  });

  final String title;
  final String message;
  final StatusTone tone;

  /// Override bảng màu vẽ mascot. Mặc định suy theo [Theme.brightness].
  final IntroPalette? palette;

  final VoidCallback? onRetry;
  final String retryLabel;

  /// Nhãn nút hành động. Khi null dùng [retryLabel] để giữ caller/test cũ.
  final String? actionLabel;

  /// Biểu tượng nút hành động. Khi null dùng biểu tượng Thử lại.
  final IconData? actionIcon;

  /// Ẩn hẳn mascot trong hộp thoại chặn; inline vẫn giữ mặc định.
  final bool showMascot;
  final bool mascotOnRight;

  /// Cấp học dùng cho [AppTypography]. Mặc định trung tính (Cấp 2).
  final EducationLevel level;

  static const double _compactWidth = 320;

  Color _accentOf(BuildContext context) => switch (tone) {
    StatusTone.error => AppColors.errorOf(context),
    StatusTone.warning => AppColors.warningTextOf(context),
    StatusTone.info => AppColors.primaryOf(context),
  };

  IntroPalette _paletteOf(BuildContext context) =>
      palette ??
      (Theme.of(context).brightness == Brightness.dark
          ? IntroPalette.dark
          : IntroPalette.standard);

  Widget _buildMascot(BuildContext context) {
    return ExcludeSemantics(
      child: SizedBox(
        width: 96,
        height: 114,
        child: FittedBox(
          fit: BoxFit.contain,
          child: SizedBox(
            // Không dùng khung 96x114 trực tiếp: scaleFor() sẽ co quá nhỏ và
            // cắt đầu sách vì top âm. Khung 200x180 cho s = 0.83 và top >= 0.
            width: 200,
            height: 180,
            child: CustomPaint(
              painter: BookMascotPainter(
                progress: const AlwaysStoppedAnimation<double>(0.55),
                palette: _paletteOf(context),
                handAngleDeg: tone == StatusTone.info ? -140 : -20,
                showWaveLines: tone == StatusTone.info,
                showGround: false,
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = _accentOf(context);
    final mascot = showMascot ? _buildMascot(context) : const SizedBox.shrink();
    final buttonLabel = actionLabel ?? retryLabel;

    final textBlock = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: AppTypography.title(
            level,
            fontSize: 20,
            fontWeight: FontWeight.w800,
            color: accent,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          message,
          style: AppTypography.body(
            level,
            fontSize: 14,
            color: AppColors.textSubOf(context),
          ),
        ),
        if (onRetry != null) ...[
          const SizedBox(height: 14),
          FilledButton.icon(
            onPressed: onRetry,
            style: FilledButton.styleFrom(
              backgroundColor: accent,
              foregroundColor: theme.colorScheme.onPrimary,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              minimumSize: const Size(88, 44),
            ),
            icon: Icon(actionIcon ?? Icons.refresh_rounded, size: 18),
            label: Text(
              buttonLabel,
              style: AppTypography.button(
                level,
                fontSize: 14,
                color: theme.colorScheme.onPrimary,
              ),
            ),
          ),
        ],
      ],
    );

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: AppColors.cardBorderRadius,
        border: Border.all(color: accent.withValues(alpha: 0.25), width: 1.5),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          if (!showMascot) {
            return Center(child: textBlock);
          }
          if (constraints.maxWidth < _compactWidth) {
            return Column(
              mainAxisSize: MainAxisSize.min,
              children: [mascot, const SizedBox(height: 16), textBlock],
            );
          }

          final children = [
            mascot,
            const SizedBox(width: 20),
            Expanded(child: textBlock),
          ];

          return Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: mascotOnRight ? children.reversed.toList() : children,
          );
        },
      ),
    );
  }
}
