import 'package:material_ui/material_ui.dart';
import 'package:ashadeep/core/theme/app_colors.dart';

enum TimetableLessonStatus { completed, ongoing, upcoming }

const BorderRadius _timetableCardRadius = BorderRadius.all(Radius.circular(8));

/// Desktop (chỉ chế độ "Theo ngày"): thẻ tiết học cao gấp đôi hàng mobile
/// (hàng gọn đo thực tế 91px → 182px) để đủ chỗ cho 2 vùng thông tin.
const double _timetableDesktopCardMinHeight = 182;

/// Vùng phải cố định của thẻ desktop: nhãn + giá trị Giáo viên / Phòng học.
const double _timetableDesktopInfoWidth = 280;

class TimetableLessonCard extends StatelessWidget {
  final int lessonIndex;
  final String subject;
  final String time;
  final List<String> metaParts;
  final String teacher;
  final String room;
  final TimetableLessonStatus status;
  final bool compactLeftColumn;
  final VoidCallback onTap;

  const TimetableLessonCard({
    super.key,
    required this.lessonIndex,
    required this.subject,
    required this.time,
    required this.metaParts,
    required this.teacher,
    required this.room,
    required this.status,
    required this.compactLeftColumn,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isOngoing = status == TimetableLessonStatus.ongoing;
    final borderColor = isOngoing
        ? AppColors.warningOf(context).withValues(alpha: 0.55)
        : theme.dividerColor;
    return Material(
      color: theme.colorScheme.surfaceContainerLowest,
      borderRadius: _timetableCardRadius,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        borderRadius: _timetableCardRadius,
        child: Container(
          padding: compactLeftColumn
              ? const EdgeInsets.symmetric(horizontal: 12, vertical: 14)
              : EdgeInsets.zero,
          decoration: const BoxDecoration(borderRadius: _timetableCardRadius),
          foregroundDecoration: BoxDecoration(
            borderRadius: _timetableCardRadius,
            border: Border.all(color: borderColor, width: isOngoing ? 1.3 : 1),
          ),
          child: compactLeftColumn
              ? _buildCompactContent(context, theme)
              : _buildDesktopContent(context, theme),
        ),
      ),
    );
  }

  /// Mobile: giữ nguyên hàng gọn (giờ, môn + meta, badge, chevron).
  Widget _buildCompactContent(BuildContext context, ThemeData theme) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        SizedBox(
          width: 86,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              _buildPeriodBadge(context),
              const SizedBox(height: 6),
              Text(
                time,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: theme.colorScheme.onSurface,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                subject,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: theme.colorScheme.onSurface,
                ),
              ),
              if (metaParts.isNotEmpty) ...[
                const SizedBox(height: 4),
                Wrap(
                  spacing: 12,
                  runSpacing: 2,
                  children: [
                    for (final part in metaParts)
                      Text(
                        part,
                        style: TextStyle(
                          fontSize: 12.5,
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                  ],
                ),
              ],
            ],
          ),
        ),
        const SizedBox(width: 8),
        TimetableStatusBadge(status: status, compact: true),
        Icon(
          Icons.chevron_right_rounded,
          size: 18,
          color: theme.colorScheme.onSurfaceVariant,
        ),
      ],
    );
  }

  /// Desktop: 2 vùng có kẻ dọc. Trái (nền pastel ổn định): tiết + giờ, môn,
  /// trạng thái. Phải: Giáo viên + Phòng học luôn hiện, không cần mở modal.
  Widget _buildDesktopContent(BuildContext context, ThemeData theme) {
    return ConstrainedBox(
      constraints: const BoxConstraints(
        minHeight: _timetableDesktopCardMinHeight,
      ),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: ColoredBox(
                color: AppColors.lessonTintOf(context, subject, lessonIndex),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 16,
                  ),
                  child: Center(
                    child: Row(
                      children: [
                        SizedBox(
                          width: 104,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              _buildPeriodBadge(context),
                              const SizedBox(height: 8),
                              Text(
                                time,
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: theme.colorScheme.onSurface,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 18),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                subject,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.w700,
                                  height: 1.25,
                                  color: theme.colorScheme.onSurface,
                                ),
                              ),
                              const SizedBox(height: 12),
                              TimetableStatusBadge(status: status),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            VerticalDivider(width: 1, thickness: 1, color: theme.dividerColor),
            SizedBox(
              width: _timetableDesktopInfoWidth,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(18, 14, 6, 14),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildInfoLine(
                      context,
                      icon: Icons.person_outline_rounded,
                      label: 'Giáo viên',
                      value: teacher,
                    ),
                    const SizedBox(height: 12),
                    _buildInfoLine(
                      context,
                      icon: Icons.meeting_room_outlined,
                      label: 'Phòng học',
                      value: room,
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(right: 10),
              child: Icon(
                Icons.chevron_right_rounded,
                size: 20,
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPeriodBadge(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: AppColors.timetablePeriodBadgeBgOf(context),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(
        'Tiết $lessonIndex',
        style: TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.w800,
          color: AppColors.timetablePeriodBadgeTextOf(context),
        ),
      ),
    );
  }

  Widget _buildInfoLine(
    BuildContext context, {
    required IconData icon,
    required String label,
    required String value,
  }) {
    final theme = Theme.of(context);
    final trimmed = value.trim();
    final hasValue = trimmed.isNotEmpty;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 1),
          child: Icon(
            icon,
            size: 16,
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                hasValue ? trimmed : '—',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: hasValue ? FontWeight.w600 : FontWeight.w500,
                  color: hasValue
                      ? theme.colorScheme.onSurface
                      : theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class TimetableStatusBadge extends StatelessWidget {
  final TimetableLessonStatus status;
  final bool compact;

  const TimetableStatusBadge({
    super.key,
    required this.status,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    late final String label;
    late final Color bg;
    late final Color fg;
    IconData? leadingIcon;

    switch (status) {
      case TimetableLessonStatus.completed:
        label = 'Đã hoàn thành';
        bg = AppColors.successContainerOf(context);
        fg = AppColors.onSuccessContainerOf(context);
        leadingIcon = Icons.check_rounded;
      case TimetableLessonStatus.ongoing:
        label = 'Đang diễn ra';
        bg = AppColors.warningContainerOf(context);
        fg = AppColors.onWarningContainerOf(context);
      case TimetableLessonStatus.upcoming:
        label = 'Sắp diễn ra';
        bg = AppColors.timetableMutedPillBgOf(context);
        fg = theme.colorScheme.onSurfaceVariant;
    }

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 8 : 10,
        vertical: compact ? 4 : 5,
      ),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (leadingIcon != null && !compact) ...[
            Icon(leadingIcon, size: 13, color: fg),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: TextStyle(
              fontSize: compact ? 10.5 : 11.5,
              fontWeight: FontWeight.w600,
              color: fg,
            ),
          ),
        ],
      ),
    );
  }
}
