import 'package:ashadeep/core/config/feature_flags.dart';
import 'package:ashadeep/core/enums/education_level.dart';
import 'package:ashadeep/core/theme/app_colors.dart';
import 'package:ashadeep/core/widgets/app_empty_card.dart';
import 'package:ashadeep/core/widgets/responsive_web_frame.dart';
import 'package:ashadeep/features/student/widgets/student_page_frame.dart';
import 'package:ashadeep/features/student/widgets/tabs/student_home_tab.dart';
import 'package:ashadeep/utils/date_time_utils.dart';
import 'package:ashadeep/utils/format_utils.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ashadeep/features/student/widgets/timetable/student_timetable_header.dart';
import 'package:ashadeep/features/student/widgets/timetable/timetable_lesson_card.dart';
import 'package:ashadeep/features/student/widgets/timetable/timetable_weekly_lesson_row.dart';

const BorderRadius _timetableCardRadius = BorderRadius.all(Radius.circular(8));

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
    final monday = DateTimeUtils.mondayOfWeek(now)
        .add(Duration(days: 7 * weekOffset));
    final schoolWeekNumber = _estimateSchoolWeekNumber(monday);
    final semesterBadge = 'Tuần $schoolWeekNumber - $semesterLabel';

    final bodyContent = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        StudentTimetableToolbar(
          weekLabel: weekLabel,
          semesterBadge: semesterBadge,
          weekOffset: weekOffset,
          isDesktop: isDesktop,
          isWeeklyView: isWeeklyView,
          onChangeWeekOffset: onChangeWeekOffset,
          onToggleWeeklyView: onToggleWeeklyView,
        ),
        if (!isWeeklyView) ...[
          StudentTimetableDaySelector(
            monday: monday,
            now: now,
            isDesktop: isDesktop,
            weekOffset: weekOffset,
            selectedDay: selectedDay,
            onSelectDay: onSelectDay,
          ),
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
          items.add(TimetableBreakDivider(timeRange: breakRange));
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
          child: TimetableLessonCard(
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
                      return TimetableWeeklyCompactLessonRow(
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

  TimetableLessonStatus _resolveLessonStatus({
    required String lessonTime,
    required int dayIndex,
    required DateTime now,
  }) {
    if (weekOffset < 0) {
      return TimetableLessonStatus.completed;
    }
    if (weekOffset > 0) {
      return TimetableLessonStatus.upcoming;
    }

    final todayWeekday = now.weekday - 1;
    if (dayIndex < todayWeekday) {
      return TimetableLessonStatus.completed;
    }
    if (dayIndex > todayWeekday) {
      return TimetableLessonStatus.upcoming;
    }

    final parts = DateTimeUtils.parseLessonTimeRange(lessonTime);
    final startMin = _toMinutes(parts.isNotEmpty ? parts[0] : '');
    final endMin = _toMinutes(parts.length > 1 ? parts[1] : '');
    if (startMin == null || endMin == null) {
      return TimetableLessonStatus.upcoming;
    }

    final currentMin = now.hour * 60 + now.minute;
    if (currentMin >= endMin) return TimetableLessonStatus.completed;
    if (currentMin >= startMin) return TimetableLessonStatus.ongoing;
    return TimetableLessonStatus.upcoming;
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
