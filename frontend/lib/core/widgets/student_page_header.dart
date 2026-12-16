import 'package:ashadeep/core/theme/app_colors.dart';
import 'package:material_ui/material_ui.dart';

/// Sắc thái ngữ nghĩa cho [StudentPageHeader].
///
/// Dùng đúng nghĩa nghiệp vụ, không dùng màu trang trí:
/// - [neutral]: thông tin chung, không nhấn mạnh.
/// - [primary]: hành động/nội dung chính của tab.
/// - [success]: trạng thái hoàn tất, đã cập nhật.
/// - [warning]: cần chú ý (hạn nộp, việc còn lại).
/// - [error]: lỗi hoặc nội dung khẩn.
enum StudentPageTone { neutral, primary, success, warning, error }

/// Page frame dùng chung cho 6 tab Student.
///
/// Một header thống nhất thay cho các banner tự chế: icon, title, description,
/// tone semantic và metric tuỳ chọn. Sentence case, `letterSpacing: 0`,
/// radius 16 và màu lấy từ token theme-aware.
class StudentPageHeader extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? description;
  final StudentPageTone tone;

  /// Giá trị metric ngắn (ví dụ: `Tuần 12 - Học kỳ I`).
  final String? metric;

  /// Nhãn phụ của metric (ví dụ: `Tuần học`).
  final String? metricLabel;

  const StudentPageHeader({
    super.key,
    required this.icon,
    required this.title,
    this.description,
    this.tone = StudentPageTone.neutral,
    this.metric,
    this.metricLabel,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final palette = _HeaderPalette.of(context, tone, isDark);
    final hasMetric = (metric ?? '').trim().isNotEmpty;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: palette.background,
        borderRadius: AppColors.cardBorderRadius,
        border: Border.all(color: palette.border),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isNarrow = constraints.maxWidth < 520;

          final iconBox = Container(
            width: 42,
            height: 42,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: palette.accent.withValues(alpha: isDark ? 0.24 : 0.12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, size: 22, color: palette.accent),
          );

          final textBlock = Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0,
                  color: theme.colorScheme.onSurface,
                ),
              ),
              if ((description ?? '').trim().isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  description!,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w400,
                    height: 1.35,
                    letterSpacing: 0,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ],
          );

          final metricBadge = hasMetric
              ? _MetricBadge(
                  value: metric!,
                  label: metricLabel,
                  accent: palette.accent,
                  background: palette.metricBackground,
                )
              : null;

          if (isNarrow) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    iconBox,
                    const SizedBox(width: 12),
                    Expanded(child: textBlock),
                  ],
                ),
                if (metricBadge != null) ...[
                  const SizedBox(height: 12),
                  Align(alignment: Alignment.centerLeft, child: metricBadge),
                ],
              ],
            );
          }

          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              iconBox,
              const SizedBox(width: 12),
              Expanded(child: textBlock),
              if (metricBadge != null) ...[
                const SizedBox(width: 12),
                metricBadge,
              ],
            ],
          );
        },
      ),
    );
  }
}

class _MetricBadge extends StatelessWidget {
  final String value;
  final String? label;
  final Color accent;
  final Color background;

  const _MetricBadge({
    required this.value,
    required this.accent,
    required this.background,
    this.label,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final hasLabel = (label ?? '').trim().isNotEmpty;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: accent.withValues(alpha: 0.35)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (hasLabel)
            Text(
              label!,
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w600,
                letterSpacing: 0,
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          Text(
            value,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              letterSpacing: 0,
              color: theme.colorScheme.onSurface,
            ),
          ),
        ],
      ),
    );
  }
}

class _HeaderPalette {
  final Color background;
  final Color border;
  final Color accent;
  final Color metricBackground;

  const _HeaderPalette({
    required this.background,
    required this.border,
    required this.accent,
    required this.metricBackground,
  });

  static _HeaderPalette of(
    BuildContext context,
    StudentPageTone tone,
    bool isDark,
  ) {
    final theme = Theme.of(context);
    final divider = theme.dividerColor;

    switch (tone) {
      case StudentPageTone.neutral:
        return _HeaderPalette(
          background: theme.colorScheme.surface,
          border: divider,
          accent: theme.colorScheme.onSurfaceVariant,
          metricBackground: theme.colorScheme.surfaceContainerLowest,
        );
      case StudentPageTone.primary:
        final accent = AppColors.primaryOf(context);
        return _HeaderPalette(
          background: accent.withValues(alpha: isDark ? 0.16 : 0.05),
          border: accent.withValues(alpha: isDark ? 0.5 : 0.28),
          accent: accent,
          metricBackground: accent.withValues(alpha: isDark ? 0.2 : 0.1),
        );
      case StudentPageTone.success:
        final accent = AppColors.successOf(context);
        return _HeaderPalette(
          background: AppColors.successContainerOf(context),
          border: accent.withValues(alpha: isDark ? 0.5 : 0.3),
          accent: accent,
          metricBackground: accent.withValues(alpha: isDark ? 0.18 : 0.1),
        );
      case StudentPageTone.warning:
        final accent = AppColors.warningOf(context);
        return _HeaderPalette(
          background: AppColors.warningContainerOf(context),
          border: accent.withValues(alpha: isDark ? 0.5 : 0.3),
          accent: accent,
          metricBackground: accent.withValues(alpha: isDark ? 0.18 : 0.1),
        );
      case StudentPageTone.error:
        final accent = AppColors.errorOf(context);
        return _HeaderPalette(
          background: AppColors.errorContainerOf(context),
          border: accent.withValues(alpha: isDark ? 0.5 : 0.3),
          accent: accent,
          metricBackground: accent.withValues(alpha: isDark ? 0.18 : 0.1),
        );
    }
  }
}
