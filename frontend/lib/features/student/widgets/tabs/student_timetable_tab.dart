import 'package:ashadeep/core/config/feature_flags.dart';
import 'package:ashadeep/core/enums/education_level.dart';
import 'package:ashadeep/core/theme/app_colors.dart';
import 'package:ashadeep/core/widgets/app_empty_card.dart';
import 'package:ashadeep/core/widgets/responsive_web_frame.dart';
import 'package:ashadeep/core/widgets/student_segmented_tab_bar.dart';
import 'package:ashadeep/core/widgets/student_page_frame.dart';
import 'package:ashadeep/core/widgets/student_page_header.dart';
import 'package:ashadeep/features/student/widgets/tabs/student_home_tab.dart';
import 'package:ashadeep/utils/date_time_utils.dart';
import 'package:ashadeep/utils/format_utils.dart';
import 'package:flutter/material.dart';

enum _LessonStatus { completed, ongoing, upcoming }

const BorderRadius _timetableCardRadius = BorderRadius.all(Radius.circular(8));

/// Desktop (chỉ chế độ "Theo ngày"): thẻ tiết học cao gấp đôi hàng mobile
/// (hàng gọn đo thực tế 91px → 182px) để đủ chỗ cho 2 vùng thông tin.
const double _timetableDesktopCardMinHeight = 182;

/// Vùng phải cố định của thẻ desktop: nhãn + giá trị Giáo viên / Phòng học.
const double _timetableDesktopInfoWidth = 280;

/// Tab Lịch học (Thời khóa biểu) tối giản cho cả 3 cấp học:
/// - Thanh công cụ gọn: tiêu đề + chip tuần/học kỳ, điều hướng tuần, chuyển Theo ngày / Theo tuần.
/// - Thanh 5 ngày (Thứ 2 – Thứ 6) trong chế độ Theo ngày, tự nhận diện ngày hôm nay.
/// - Thẻ tiết học sạch, hiển thị trạng thái thực tế và tự chèn dải Giờ ra chơi khi nghỉ >= 15 phút.
class StudentTimetableTab extends StatelessWidget {
  final Map<String, dynamic>? profile;
  final int selectedDay;
  final int weekOffset;
  final bool isWeeklyView;
  final List<Map<String, String>> Function(int dayIndex, EducationLevel level)
  lessonsForDay;
  final Future<void> Function() onRefresh;
  final ValueChanged<int> onSelectDay;
  final ValueChanged<int> onChangeWeekOffset;
  final ValueChanged<bool> onToggleWeeklyView;
  final StudentLessonDetailCallback onOpenLessonDetail;

  const StudentTimetableTab({
    super.key,
    required this.profile,
    required this.selectedDay,
    required this.weekOffset,
    required this.isWeeklyView,
    required this.lessonsForDay,
    required this.onRefresh,
    required this.onSelectDay,
    required this.onChangeWeekOffset,
    required this.onToggleWeeklyView,
    required this.onOpenLessonDetail,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final educationLevel = EducationLevelHelper.fromGrade(
      profile?['grade'],
      profile?['educationLevel'],
    );
    final weekLabel = DateTimeUtils.getWeekLabel(weekOffset);
    final lessons = FeatureFlags.useDemoFallback
        ? lessonsForDay(selectedDay, educationLevel)
        : <Map<String, String>>[];
    final className = FormatUtils.formatClassName(
      grade: profile?['grade']?.toString(),
      section: profile?['section']?.toString(),
      fallback: profile?['className']?.toString(),
    );

    final isDesktop = ResponsiveWebFrame.isDesktop(context);
    final now = DateTime.now();
    final semesterLabel = (now.month >= 1 && now.month <= 6)
        ? 'Học kỳ II'
        : 'Học kỳ I';
    final monday = DateTimeUtils.mondayOfWeek(
      now,
    ).add(Duration(days: 7 * weekOffset));
    final schoolWeekNumber = _estimateSchoolWeekNumber(monday);
    final semesterBadge = 'Tuần $schoolWeekNumber - $semesterLabel';

    final bodyContent = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Desktop: page frame dùng chung; mobile: title nằm trong toolbar như cũ.
        if (isDesktop)
          Padding(
            padding: const EdgeInsets.fromLTRB(22, 18, 22, 0),
            child: StudentPageHeader(
              icon: Icons.calendar_month_outlined,
              title: 'Lịch học của em',
              description:
                  'Thời khóa biểu của lớp $className, tự nhận diện tiết đang diễn ra.',
              tone: StudentPageTone.primary,
              metric: semesterBadge,
              metricLabel: 'Tuần học',
            ),
          ),
        _buildTopToolbar(
          context,
          theme: theme,
          weekLabel: weekLabel,
          semesterBadge: semesterBadge,
          isDesktop: isDesktop,
        ),
        if (!isWeeklyView) ...[
          _buildDaySelectorRow(monday: monday, now: now, isDesktop: isDesktop),
          Expanded(
            child: _buildDailyLessonList(
              context,
              theme: theme,
              lessons: lessons,
              className: className,
              now: now,
              isDesktop: isDesktop,
            ),
          ),
        ] else
          Expanded(
            child: _buildWeeklyTimetable(
              context,
              theme: theme,
              educationLevel: educationLevel,
              monday: monday,
              now: now,
              isDesktop: isDesktop,
            ),
          ),
      ],
    );

    if (!isDesktop) return bodyContent;

    // Giữ nội dung tối đa 1240px và căn giữa, đồng bộ với trang chủ.
    return StudentPageFrame(
      frameKey: const Key('student_timetable_desktop_card'),
      child: bodyContent,
    );
  }

  Widget _buildTopToolbar(
    BuildContext context, {
    required ThemeData theme,
    required String weekLabel,
    required String semesterBadge,
    required bool isDesktop,
  }) {
    final primary = AppColors.primaryOf(context);
    final isDark = theme.brightness == Brightness.dark;

    final titleBlock = Wrap(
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

  Widget _buildDailyLessonList(
    BuildContext context, {
    required ThemeData theme,
    required List<Map<String, String>> lessons,
    required String className,
    required DateTime now,
    required bool isDesktop,
  }) {
    final hPad = isDesktop ? 22.0 : 12.0;

    return RefreshIndicator(
      color: AppColors.primaryOf(context),
      onRefresh: onRefresh,
      child: ListView(
        padding: EdgeInsets.fromLTRB(hPad, 10, hPad, 20),
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 12,
              runSpacing: 4,
              children: [
                Text(
                  'Danh sách tiết học',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: theme.colorScheme.onSurface,
                  ),
                ),
                if (FeatureFlags.useDemoFallback)
                  Text(
                    'Lịch học minh hoạ',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w500,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
              ],
            ),
          ),
          if (lessons.isEmpty)
            const AppEmptyCard(
              title: 'Chưa có lịch học',
              message: 'Thời khóa biểu cho ngày này chưa được cập nhật.',
              icon: Icons.calendar_today_outlined,
            )
          else
            ..._buildDailyLessonCardsWithBreaks(
              context,
              theme: theme,
              lessons: lessons,
              className: className,
              now: now,
              isDesktop: isDesktop,
            ),
        ],
      ),
    );
  }

  List<Widget> _buildDailyLessonCardsWithBreaks(
    BuildContext context, {
    required ThemeData theme,
    required List<Map<String, String>> lessons,
    required String className,
    required DateTime now,
    required bool isDesktop,
  }) {
    final items = <Widget>[];
    for (int i = 0; i < lessons.length; i++) {
      final lesson = lessons[i];
      if (i > 0) {
        final breakRange = _detectBreakRange(
          lessons[i - 1]['time'] ?? '',
          lesson['time'] ?? '',
        );
        if (breakRange != null) {
          items.add(_TimetableBreakDivider(timeRange: breakRange));
        }
      }

      final status = _resolveLessonStatus(
        lessonTime: lesson['time'] ?? '',
        dayIndex: selectedDay,
        now: now,
      );
      final rawRoom = lesson['room'] ?? '';
      final detailMeta = _formatLessonMeta(
        teacher: lesson['teacher'] ?? '',
        className: className,
        room: rawRoom,
      );

      items.add(
        Padding(
          padding: EdgeInsets.only(bottom: i == lessons.length - 1 ? 0 : 10),
          child: _TimetableLessonCard(
            lessonIndex: i + 1,
            subject: lesson['subj'] ?? 'Môn học',
            time: _formatSpacedTimeRange(lesson['time'] ?? ''),
            metaParts: detailMeta,
            teacher: lesson['teacher'] ?? '',
            room: rawRoom,
            status: status,
            compactLeftColumn: !isDesktop,
            onTap: () => onOpenLessonDetail(
              lessonIndex: i + 1,
              subject: lesson['subj'] ?? '',
              time: lesson['time'] ?? '',
              teacher: lesson['teacher'] ?? '',
              room: rawRoom,
            ),
          ),
        ),
      );
    }
    return items;
  }

  Widget _buildWeeklyTimetable(
    BuildContext context, {
    required ThemeData theme,
    required EducationLevel educationLevel,
    required DateTime monday,
    required DateTime now,
    required bool isDesktop,
  }) {
    final todayWeekday = now.weekday - 1;
    final primary = AppColors.primaryOf(context);
    final hPad = isDesktop ? 22.0 : 12.0;

    return RefreshIndicator(
      color: primary,
      onRefresh: onRefresh,
      child: ListView(
        padding: EdgeInsets.fromLTRB(hPad, 8, hPad, 16),
        children: [
          if (FeatureFlags.useDemoFallback)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Align(
                alignment: Alignment.centerRight,
                child: Text(
                  'Lịch học minh hoạ',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w500,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            ),
          ...List.generate(DateTimeUtils.schoolDays.length, (dayIndex) {
            final dayDate = monday.add(Duration(days: dayIndex));
            final dateStr =
                '${dayDate.day.toString().padLeft(2, '0')}/${dayDate.month.toString().padLeft(2, '0')}/${dayDate.year}';
            final isToday = (todayWeekday == dayIndex && weekOffset == 0);
            final dayLessons = FeatureFlags.useDemoFallback
                ? lessonsForDay(dayIndex, educationLevel)
                : <Map<String, String>>[];

            return Container(
              margin: const EdgeInsets.only(bottom: 12),
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                color: theme.colorScheme.surfaceContainerLowest,
                borderRadius: _timetableCardRadius,
                border: Border.all(
                  color: isToday ? primary : theme.dividerColor,
                  width: isToday ? 1.5 : 1.0,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: isToday
                          ? primary.withValues(alpha: 0.08)
                          : AppColors.timetableMutedPillBgOf(context),
                      border: Border(
                        bottom: BorderSide(color: theme.dividerColor),
                      ),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Row(
                            children: [
                              Icon(
                                Icons.calendar_today_outlined,
                                size: 14.5,
                                color: isToday
                                    ? primary
                                    : theme.colorScheme.onSurfaceVariant,
                              ),
                              const SizedBox(width: 8),
                              Flexible(
                                child: Text(
                                  '${DateTimeUtils.dayNames[dayIndex]}, $dateStr',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w700,
                                    color: isToday
                                        ? primary
                                        : theme.colorScheme.onSurface,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (isToday)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 2.5,
                                ),
                                margin: const EdgeInsets.only(right: 8),
                                decoration: BoxDecoration(
                                  color: primary,
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Text(
                                  'Hôm nay',
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w700,
                                    color: theme.colorScheme.onPrimary,
                                  ),
                                ),
                              ),
                            Text(
                              '${dayLessons.length} tiết',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  if (dayLessons.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 18,
                      ),
                      child: Center(
                        child: Text(
                          'Không có tiết học nào được xếp lịch cho ngày này.',
                          style: TextStyle(
                            fontSize: 12.5,
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                    )
                  else
                    ...dayLessons.asMap().entries.map((entry) {
                      final i = entry.key;
                      final l = entry.value;
                      return _WeeklyCompactLessonRow(
                        lessonIndex: i + 1,
                        subject: l['subj'] ?? 'Môn học',
                        time: l['time'] ?? '',
                        teacher: l['teacher'] ?? '',
                        room: l['room'] ?? '',
                        hasDivider: i < dayLessons.length - 1,
                        onTap: () => onOpenLessonDetail(
                          lessonIndex: i + 1,
                          subject: l['subj'] ?? '',
                          time: l['time'] ?? '',
                          teacher: l['teacher'] ?? '',
                          room: l['room'] ?? '',
                        ),
                      );
                    }),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }

  _LessonStatus _resolveLessonStatus({
    required String lessonTime,
    required int dayIndex,
    required DateTime now,
  }) {
    if (weekOffset < 0) return _LessonStatus.completed;
    if (weekOffset > 0) return _LessonStatus.upcoming;

    final todayWeekday = now.weekday - 1;
    if (dayIndex < todayWeekday) return _LessonStatus.completed;
    if (dayIndex > todayWeekday) return _LessonStatus.upcoming;

    final parts = DateTimeUtils.parseLessonTimeRange(lessonTime);
    final startMin = _toMinutes(parts.isNotEmpty ? parts[0] : '');
    final endMin = _toMinutes(parts.length > 1 ? parts[1] : '');
    if (startMin == null || endMin == null) return _LessonStatus.upcoming;

    final currentMin = now.hour * 60 + now.minute;
    if (currentMin >= endMin) return _LessonStatus.completed;
    if (currentMin >= startMin) return _LessonStatus.ongoing;
    return _LessonStatus.upcoming;
  }

  String? _detectBreakRange(String prevTime, String nextTime) {
    final prevParts = DateTimeUtils.parseLessonTimeRange(prevTime);
    final nextParts = DateTimeUtils.parseLessonTimeRange(nextTime);
    if (prevParts.length < 2 || nextParts.isEmpty) return null;

    final prevEndStr = prevParts[1].trim();
    final nextStartStr = nextParts[0].trim();
    final prevEndMin = _toMinutes(prevEndStr);
    final nextStartMin = _toMinutes(nextStartStr);
    if (prevEndMin == null || nextStartMin == null) return null;

    if (nextStartMin - prevEndMin >= 15) {
      return '$prevEndStr – $nextStartStr';
    }
    return null;
  }

  int? _toMinutes(String hhmm) {
    final pieces = hhmm.trim().split(':');
    if (pieces.length != 2) return null;
    final h = int.tryParse(pieces[0]);
    final m = int.tryParse(pieces[1]);
    if (h == null || m == null) return null;
    return h * 60 + m;
  }

  String _formatSpacedTimeRange(String raw) {
    final parts = DateTimeUtils.parseLessonTimeRange(raw);
    if (parts.length >= 2 && parts[1].isNotEmpty) {
      return '${parts[0]} – ${parts[1]}';
    }
    return raw;
  }

  List<String> _formatLessonMeta({
    required String teacher,
    required String className,
    required String room,
  }) {
    final parts = <String>[];
    if (teacher.trim().isNotEmpty) parts.add(teacher.trim());
    if (className.trim().isNotEmpty) parts.add(className.trim());
    final cleanRoom = room.trim();
    if (cleanRoom.isNotEmpty &&
        cleanRoom.toLowerCase() != className.trim().toLowerCase()) {
      parts.add(
        cleanRoom.toLowerCase().startsWith('phòng') ||
                cleanRoom.toLowerCase().startsWith('p.') ||
                cleanRoom.toLowerCase().startsWith('sân')
            ? cleanRoom
            : 'Phòng $cleanRoom',
      );
    }
    return parts;
  }

  int _estimateSchoolWeekNumber(DateTime monday) {
    // Tính tuần học tương đối từ đầu năm học (tháng 9), kẹp [1..35].
    final anchorYear = monday.month >= 8 ? monday.year : monday.year - 1;
    final schoolStart = DateTime(anchorYear, 9, 1);
    final diffDays = monday.difference(schoolStart).inDays;
    final week = (diffDays ~/ 7) + 1;
    return week.clamp(1, 35);
  }
}

class _TimetableLessonCard extends StatelessWidget {
  final int lessonIndex;
  final String subject;
  final String time;
  final List<String> metaParts;
  final String teacher;
  final String room;
  final _LessonStatus status;
  final bool compactLeftColumn;
  final VoidCallback onTap;

  const _TimetableLessonCard({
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
    final isOngoing = status == _LessonStatus.ongoing;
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
        _TimetableStatusBadge(status: status, compact: true),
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
                              _TimetableStatusBadge(status: status),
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

class _TimetableStatusBadge extends StatelessWidget {
  final _LessonStatus status;
  final bool compact;

  const _TimetableStatusBadge({required this.status, this.compact = false});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    late final String label;
    late final Color bg;
    late final Color fg;
    IconData? leadingIcon;

    switch (status) {
      case _LessonStatus.completed:
        label = 'Đã hoàn thành';
        bg = AppColors.successContainerOf(context);
        fg = AppColors.onSuccessContainerOf(context);
        leadingIcon = Icons.check_rounded;
      case _LessonStatus.ongoing:
        label = 'Đang diễn ra';
        bg = AppColors.warningContainerOf(context);
        fg = AppColors.onWarningContainerOf(context);
      case _LessonStatus.upcoming:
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

class _TimetableBreakDivider extends StatelessWidget {
  final String timeRange;

  const _TimetableBreakDivider({required this.timeRange});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      key: const Key('timetable_break_divider'),
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          Expanded(child: Divider(color: theme.dividerColor, height: 1)),
          Flexible(
            flex: 6,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.local_cafe_outlined,
                    size: 14,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      'Giờ ra chơi · $timeRange',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w500,
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          Expanded(child: Divider(color: theme.dividerColor, height: 1)),
        ],
      ),
    );
  }
}

class _WeeklyCompactLessonRow extends StatelessWidget {
  final int lessonIndex;
  final String subject;
  final String time;
  final String teacher;
  final String room;
  final bool hasDivider;
  final VoidCallback onTap;

  const _WeeklyCompactLessonRow({
    required this.lessonIndex,
    required this.subject,
    required this.time,
    required this.teacher,
    required this.room,
    required this.hasDivider,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final startTime = DateTimeUtils.parseLessonTimeRange(time).first;

    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7.5),
        decoration: BoxDecoration(
          border: hasDivider
              ? Border(bottom: BorderSide(color: theme.dividerColor))
              : null,
        ),
        child: Row(
          children: [
            SizedBox(
              width: 48,
              child: Text(
                startTime,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    subject,
                    style: TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                      color: theme.colorScheme.onSurface,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Wrap(
                    spacing: 12,
                    runSpacing: 2,
                    children: [
                      if (teacher.isNotEmpty)
                        Text(
                          teacher,
                          style: TextStyle(
                            fontSize: 12,
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      if (room.isNotEmpty)
                        Text(
                          room,
                          style: TextStyle(
                            fontSize: 12,
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            Text(
              'Tiết $lessonIndex',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: AppColors.primaryOf(context),
              ),
            ),
            const SizedBox(width: 6),
            Icon(
              Icons.chevron_right_rounded,
              size: 17,
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ],
        ),
      ),
    );
  }
}
