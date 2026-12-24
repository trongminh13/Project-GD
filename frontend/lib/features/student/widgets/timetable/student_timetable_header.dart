import 'package:material_ui/material_ui.dart';
import 'package:ashadeep/core/theme/app_colors.dart';
import 'package:ashadeep/utils/date_time_utils.dart';
import 'package:ashadeep/features/student/widgets/student_segmented_tab_bar.dart';

const BorderRadius _timetableCardRadius = BorderRadius.all(Radius.circular(8));

class StudentTimetableToolbar extends StatelessWidget {
  final String weekLabel;
  final String semesterBadge;
  final int weekOffset;
  final bool isDesktop;
  final bool isWeeklyView;
  final ValueChanged<int> onChangeWeekOffset;
  final ValueChanged<bool> onToggleWeeklyView;

  const StudentTimetableToolbar({
    super.key,
    required this.weekLabel,
    required this.semesterBadge,
    required this.weekOffset,
    required this.isDesktop,
    required this.isWeeklyView,
    required this.onChangeWeekOffset,
    required this.onToggleWeeklyView,
  });

  @override
  Widget build(BuildContext context) => _buildTopToolbar(
    context,
    theme: Theme.of(context),
    weekLabel: weekLabel,
    semesterBadge: semesterBadge,
    isDesktop: isDesktop,
  );

  Widget _buildTopToolbar(
    BuildContext context, {
    required ThemeData theme,
    required String weekLabel,
    required String semesterBadge,
    required bool isDesktop,
  }) {
    final primary = AppColors.primaryOf(context);
    final isDark = theme.brightness == Brightness.dark;

    final titleBlock = Padding(
      padding: EdgeInsets.only(left: isDesktop ? 0 : 42),
      child: Wrap(
        spacing: 10,
        runSpacing: 6,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text(
            'Lịch học của em',
            style: TextStyle(
              fontSize: isDesktop ? 16 : 15,
              fontWeight: FontWeight.w800,
              color: theme.colorScheme.onSurface,
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: AppColors.timetableMutedPillBgOf(context),
              borderRadius: BorderRadius.circular(999),
              border: Border.all(
                color: theme.dividerColor.withValues(alpha: isDark ? 0.5 : 0.7),
              ),
            ),
            child: Text(
              semesterBadge,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        ],
      ),
    );

    final weekSelector = LayoutBuilder(
      builder: (context, weekConstraints) {
        final stretchWeekText = weekConstraints.hasBoundedWidth;
        final weekText = Text(
          weekLabel,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
            color: theme.colorScheme.onSurface,
          ),
        );
        return Container(
          key: const Key('timetable_week_selector'),
          height: 36,
          decoration: BoxDecoration(
            color: theme.colorScheme.surfaceContainerLowest,
            borderRadius: _timetableCardRadius,
            border: Border.all(color: theme.dividerColor),
          ),
          child: Row(
            mainAxisSize: stretchWeekText ? MainAxisSize.max : MainAxisSize.min,
            children: [
              IconButton(
                icon: const Icon(Icons.chevron_left_rounded, size: 18),
                color: theme.colorScheme.onSurfaceVariant,
                padding: const EdgeInsets.symmetric(horizontal: 6),
                constraints: const BoxConstraints(minWidth: 32, minHeight: 34),
                onPressed: () =>
                    onChangeWeekOffset(weekOffset > -1 ? weekOffset - 1 : -1),
                tooltip: 'Tuần trước',
              ),
              Icon(
                Icons.calendar_today_outlined,
                size: 13.5,
                color: theme.colorScheme.onSurfaceVariant,
              ),
              const SizedBox(width: 6),
              if (stretchWeekText)
                Expanded(child: weekText)
              else
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 210),
                  child: weekText,
                ),
              IconButton(
                icon: const Icon(Icons.chevron_right_rounded, size: 18),
                color: theme.colorScheme.onSurfaceVariant,
                padding: const EdgeInsets.symmetric(horizontal: 6),
                constraints: const BoxConstraints(minWidth: 32, minHeight: 34),
                onPressed: () =>
                    onChangeWeekOffset(weekOffset < 1 ? weekOffset + 1 : 1),
                tooltip: 'Tuần sau',
              ),
            ],
          ),
        );
      },
    );

    final viewToggle = LayoutBuilder(
      builder: (context, toggleConstraints) {
        final useExpandedTabs =
            toggleConstraints.hasBoundedWidth &&
            toggleConstraints.maxWidth < 480;
        return Container(
          key: const Key('timetable_view_toggle'),
          height: 36,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: theme.colorScheme.surfaceContainerLowest,
            borderRadius: _timetableCardRadius,
            border: Border.all(color: theme.dividerColor),
          ),
          child: Row(
            mainAxisSize: useExpandedTabs ? MainAxisSize.max : MainAxisSize.min,
            children: [
              _buildToggleButton(
                context,
                label: 'Theo ngày',
                icon: !isWeeklyView
                    ? Icons.check_rounded
                    : Icons.view_day_outlined,
                selected: !isWeeklyView,
                primary: primary,
                expand: useExpandedTabs,
                onTap: () => onToggleWeeklyView(false),
              ),
              Container(width: 1, height: 34, color: theme.dividerColor),
              _buildToggleButton(
                context,
                label: 'Theo tuần (Toàn bộ)',
                icon: Icons.calendar_view_week_outlined,
                selected: isWeeklyView,
                primary: primary,
                expand: useExpandedTabs,
                onTap: () => onToggleWeeklyView(true),
              ),
            ],
          ),
        );
      },
    );

    return Container(
      padding: EdgeInsets.fromLTRB(
        isDesktop ? 22 : 14,
        isDesktop ? 18 : 12,
        isDesktop ? 22 : 14,
        12,
      ),
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(
            color: theme.dividerColor.withValues(alpha: isDark ? 0.5 : 0.65),
          ),
        ),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          if (constraints.maxWidth >= 960) {
            return Row(
              children: [
                if (!isDesktop) ...[
                  Expanded(child: titleBlock),
                  const SizedBox(width: 12),
                ],
                weekSelector,
                const Spacer(),
                const SizedBox(width: 12),
                viewToggle,
              ],
            );
          }
          if (constraints.maxWidth >= 600) {
            if (isDesktop) {
              return Row(
                children: [
                  weekSelector,
                  const Spacer(),
                  const SizedBox(width: 12),
                  viewToggle,
                ],
              );
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(child: titleBlock),
                    const SizedBox(width: 12),
                    viewToggle,
                  ],
                ),
                const SizedBox(height: 8),
                Align(alignment: Alignment.centerLeft, child: weekSelector),
              ],
            );
          }
          return Wrap(
            alignment: WrapAlignment.spaceBetween,
            runAlignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 12,
            runSpacing: 10,
            children: [if (!isDesktop) titleBlock, weekSelector, viewToggle],
          );
        },
      ),
    );
  }

  Widget _buildToggleButton(
    BuildContext context, {
    required String label,
    required IconData icon,
    required bool selected,
    required Color primary,
    required bool expand,
    required VoidCallback onTap,
  }) {
    final theme = Theme.of(context);
    final textWidget = Text(
      label,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        fontSize: 12.5,
        fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
        color: selected
            ? theme.colorScheme.onPrimary
            : theme.colorScheme.onSurface,
      ),
    );
    final button = InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        height: 34,
        color: selected ? primary : Colors.transparent,
        alignment: Alignment.center,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 15,
              color: selected
                  ? theme.colorScheme.onPrimary
                  : theme.colorScheme.onSurfaceVariant,
            ),
            const SizedBox(width: 6),
            if (expand) Flexible(child: textWidget) else textWidget,
          ],
        ),
      ),
    );
    return expand ? Expanded(child: button) : button;
  }
}

class StudentTimetableDaySelector extends StatelessWidget {
  final DateTime monday;
  final DateTime now;
  final bool isDesktop;
  final int weekOffset;
  final int selectedDay;
  final ValueChanged<int> onSelectDay;

  const StudentTimetableDaySelector({
    super.key,
    required this.monday,
    required this.now,
    required this.isDesktop,
    required this.weekOffset,
    required this.selectedDay,
    required this.onSelectDay,
  });

  @override
  Widget build(BuildContext context) =>
      _buildDaySelectorRow(monday: monday, now: now, isDesktop: isDesktop);

  Widget _buildDaySelectorRow({
    required DateTime monday,
    required DateTime now,
    required bool isDesktop,
  }) {
    final todayWeekday = now.weekday - 1;
    final hPad = isDesktop ? 22.0 : 12.0;
    final tabs = List.generate(DateTimeUtils.schoolDays.length, (i) {
      final dayDate = monday.add(Duration(days: i));
      final dateLabel =
          '${dayDate.day.toString().padLeft(2, '0')}/${dayDate.month.toString().padLeft(2, '0')}';
      final isToday = weekOffset == 0 && todayWeekday == i;
      return StudentSegmentedTab(
        value: '$i',
        label: DateTimeUtils.schoolDays[i],
        supportingLabel: isToday ? 'Hôm nay' : dateLabel,
        highlightSupportingLabel: isToday,
      );
    });

    return Padding(
      padding: EdgeInsets.fromLTRB(hPad, 14, hPad, 6),
      child: StudentSegmentedTabBar(
        tabs: tabs,
        selectedValue: selectedDay.toString(),
        keyPrefix: 'timetable_day_tab_',
        minTabWidth: 56,
        equalWidth: true,
        onChanged: (value) => onSelectDay(int.parse(value)),
      ),
    );
  }
}
