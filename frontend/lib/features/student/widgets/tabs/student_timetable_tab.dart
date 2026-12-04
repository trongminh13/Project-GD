import 'package:ashadeep/core/config/feature_flags.dart';
import 'package:ashadeep/core/enums/education_level.dart';
import 'package:ashadeep/core/theme/app_colors.dart';
import 'package:ashadeep/core/theme/primary_palette.dart';
import 'package:ashadeep/core/widgets/app_empty_card.dart';
import 'package:ashadeep/core/widgets/lesson_row.dart';
import 'package:ashadeep/features/student/widgets/tabs/student_home_tab.dart';
import 'package:ashadeep/utils/date_time_utils.dart';
import 'package:flutter/material.dart';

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
    final educationLevel = EducationLevelHelper.fromGrade(
      profile?['grade'],
      profile?['educationLevel'],
    );
    final isPrimary = educationLevel == EducationLevel.primary;
    final weekLabel = DateTimeUtils.getWeekLabel(weekOffset);
    final lessons = FeatureFlags.useDemoFallback
        ? lessonsForDay(selectedDay, educationLevel)
        : <Map<String, String>>[];

    return Column(
      children: [
        // Điều hướng tuần
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: const BoxDecoration(
            border: Border(bottom: BorderSide(color: AppColors.border)),
            color: Colors.white,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              IconButton(
                icon: const Icon(Icons.chevron_left, color: AppColors.textMain),
                onPressed: () =>
                    onChangeWeekOffset(weekOffset > -1 ? weekOffset - 1 : -1),
                tooltip: 'Tuần trước',
              ),
              Text(
                weekLabel,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textMain,
                ),
              ),
              IconButton(
                icon: const Icon(
                  Icons.chevron_right,
                  color: AppColors.textMain,
                ),
                onPressed: () =>
                    onChangeWeekOffset(weekOffset < 1 ? weekOffset + 1 : 1),
                tooltip: 'Tuần sau',
              ),
            ],
          ),
        ),

        // 2. Bộ chuyển đổi chế độ xem: Theo ngày vs Theo tuần (Flat Square Design cho Cấp 2/3, Bo tròn pastel cho Cấp 1)
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          color: Colors.white,
          child: Container(
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              color: isPrimary ? const Color(0xFFF0F7FF) : AppColors.surfaceAlt,
              border: Border.all(
                color: isPrimary
                    ? const Color(0xFF93C5FD)
                    : AppColors.cardBorder,
                width: isPrimary ? 1.5 : AppColors.cardBorderWidth,
              ),
              borderRadius: isPrimary
                  ? BorderRadius.circular(12)
                  : AppColors.cardBorderRadius,
            ),
            child: Row(
              children: [
                Expanded(
                  child: InkWell(
                    onTap: () => onToggleWeeklyView(false),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      color: !isWeeklyView
                          ? (isPrimary
                                ? const Color(0xFF3B82F6)
                                : AppColors.primary)
                          : Colors.transparent,
                      alignment: Alignment.center,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.view_day_outlined,
                            size: 16,
                            color: !isWeeklyView
                                ? Colors.white
                                : (isPrimary
                                      ? const Color(0xFF1E40AF)
                                      : AppColors.textSub),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            'Theo ngày',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: !isWeeklyView
                                  ? FontWeight.bold
                                  : FontWeight.w500,
                              color: !isWeeklyView
                                  ? Colors.white
                                  : (isPrimary
                                        ? const Color(0xFF1E40AF)
                                        : AppColors.textMain),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                Container(
                  width: 1,
                  height: 28,
                  color: isPrimary ? const Color(0xFF93C5FD) : AppColors.border,
                ),
                Expanded(
                  child: InkWell(
                    onTap: () => onToggleWeeklyView(true),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      color: isWeeklyView
                          ? (isPrimary
                                ? const Color(0xFF3B82F6)
                                : AppColors.primary)
                          : Colors.transparent,
                      alignment: Alignment.center,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.calendar_view_week_outlined,
                            size: 16,
                            color: isWeeklyView
                                ? Colors.white
                                : (isPrimary
                                      ? const Color(0xFF1E40AF)
                                      : AppColors.textSub),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            'Theo tuần (Toàn bộ)',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: isWeeklyView
                                  ? FontWeight.bold
                                  : FontWeight.w500,
                              color: isWeeklyView
                                  ? Colors.white
                                  : (isPrimary
                                        ? const Color(0xFF1E40AF)
                                        : AppColors.textMain),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),

        // 3. Nội dung theo chế độ xem
        if (!isWeeklyView) ...[
          // Tabs Thứ 2 – Thứ 6
          Container(
            decoration: BoxDecoration(
              color: isPrimary ? const Color(0xFFFCFDFE) : Colors.white,
              border: Border(
                bottom: BorderSide(
                  color: isPrimary
                      ? const Color(0xFF93C5FD).withValues(alpha: 0.5)
                      : AppColors.border,
                ),
              ),
            ),
            child: Row(
              children: List.generate(DateTimeUtils.schoolDays.length, (i) {
                final isSelected = selectedDay == i;
                final dayStyle = PrimaryPalette.getStyle(i);
                return Expanded(
                  child: InkWell(
                    onTap: () => onSelectDay(i),
                    child: Container(
                      height: 48,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: isPrimary && isSelected
                            ? dayStyle.bgColor
                            : Colors.white,
                        border: Border(
                          bottom: BorderSide(
                            color: isSelected
                                ? (isPrimary
                                      ? dayStyle.accentColor
                                      : AppColors.primary)
                                : (isPrimary
                                      ? Colors.transparent
                                      : AppColors.border),
                            width: isSelected ? 3.0 : 1.0,
                          ),
                        ),
                      ),
                      child: Text(
                        DateTimeUtils.schoolDays[i],
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: isSelected
                              ? FontWeight.bold
                              : FontWeight.normal,
                          color: isSelected
                              ? (isPrimary
                                    ? dayStyle.textColor
                                    : AppColors.primary)
                              : AppColors.textMain,
                        ),
                      ),
                    ),
                  ),
                );
              }),
            ),
          ),

          // Danh sách tiết học của ngày đã chọn
          Expanded(
            child: RefreshIndicator(
              color: AppColors.primary,
              onRefresh: onRefresh,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  if (lessons.isEmpty)
                    const AppEmptyCard(
                      title: 'Chưa có lịch học',
                      message:
                          'Thời khóa biểu cho ngày này chưa được cập nhật.',
                      icon: Icons.calendar_today_outlined,
                    )
                  else
                    Container(
                      clipBehavior: Clip.antiAlias,
                      decoration: BoxDecoration(
                        color: isPrimary
                            ? const Color(0xFFFCFDFE)
                            : Colors.white,
                        borderRadius: isPrimary
                            ? BorderRadius.circular(16)
                            : AppColors.cardBorderRadius,
                        border: Border.all(
                          color: isPrimary
                              ? const Color(0xFF93C5FD)
                              : AppColors.cardBorder,
                          width: isPrimary ? 1.5 : AppColors.cardBorderWidth,
                        ),
                        boxShadow: isPrimary
                            ? [
                                BoxShadow(
                                  color: const Color(
                                    0xFF93C5FD,
                                  ).withValues(alpha: 0.15),
                                  blurRadius: 8,
                                  offset: const Offset(0, 2),
                                ),
                              ]
                            : null,
                      ),
                      child: Column(
                        children: lessons.asMap().entries.map((entry) {
                          final i = entry.key;
                          final l = entry.value;
                          return LessonRow(
                            lessonIndex: i + 1,
                            subject: l['subj']!,
                            time: l['time']!,
                            teacher: l['teacher']!,
                            room: l['room']!,
                            isCompact: false,
                            isPrimary: isPrimary,
                            paletteIndex: i,
                            hasDivider: i < lessons.length - 1,
                            onTap: () => onOpenLessonDetail(
                              lessonIndex: i + 1,
                              subject: l['subj']!,
                              time: l['time']!,
                              teacher: l['teacher']!,
                              room: l['room']!,
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ] else ...[
          // Chế độ 2: Lịch theo tuần toàn bộ (Weekly Full View)
          Expanded(
            child: _buildWeeklyTimetable(
              context,
              educationLevel,
              isPrimary: isPrimary,
            ),
          ),
        ],
      ],
    );
  }

  /// Giao diện Lịch học toàn bộ tuần (Weekly Full View):
  /// Hiển thị 5 ngày từ Thứ 2 đến Thứ 6 dạng thẻ phẳng vuông vức (Cấp 2/3) hoặc 5 thẻ Pastel cầu vồng (Cấp 1),
  Widget _buildWeeklyTimetable(
    BuildContext context,
    EducationLevel educationLevel, {
    bool isPrimary = false,
  }) {
    final now = DateTime.now();
    final todayWeekday = now.weekday - 1; // 0: Thứ 2 ... 6: Chủ Nhật
    final base = DateTime(2026, 10, 12);

    return RefreshIndicator(
      color: AppColors.primary,
      onRefresh: onRefresh,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: List.generate(DateTimeUtils.schoolDays.length, (dayIndex) {
          final dayDate = base.add(Duration(days: 7 * weekOffset + dayIndex));
          final dateStr =
              '${dayDate.day.toString().padLeft(2, '0')}/${dayDate.month.toString().padLeft(2, '0')}/${dayDate.year}';
          final isToday = (todayWeekday == dayIndex && weekOffset == 0);
          final dayLessons = FeatureFlags.useDemoFallback
              ? lessonsForDay(dayIndex, educationLevel)
              : <Map<String, String>>[];
          final dayStyle = PrimaryPalette.getStyle(dayIndex);

          return Container(
            margin: const EdgeInsets.only(bottom: 16),
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              color: isPrimary ? dayStyle.bgColor : Colors.white,
              borderRadius: isPrimary
                  ? BorderRadius.circular(16)
                  : AppColors.cardBorderRadius,
              border: Border.all(
                color: isPrimary
                    ? (isToday ? dayStyle.accentColor : dayStyle.borderColor)
                    : (isToday ? AppColors.primary : AppColors.cardBorder),
                width: isToday
                    ? 2.0
                    : (isPrimary ? 1.5 : AppColors.cardBorderWidth),
              ),
              boxShadow: [
                BoxShadow(
                  color: isPrimary
                      ? dayStyle.borderColor.withValues(alpha: 0.20)
                      : Colors.black.withValues(alpha: 0.03),
                  blurRadius: isPrimary ? 8 : 6,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Header ngày
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: isPrimary
                        ? Colors.white.withValues(alpha: 0.85)
                        : (isToday
                              ? AppColors.primary.withValues(alpha: 0.08)
                              : AppColors.surfaceAlt),
                    border: Border(
                      bottom: BorderSide(
                        color: isPrimary
                            ? dayStyle.borderColor.withValues(alpha: 0.5)
                            : AppColors.border,
                        width: 1.0,
                      ),
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          Icon(
                            Icons.calendar_today_outlined,
                            size: 15,
                            color: isPrimary
                                ? dayStyle.accentColor
                                : (isToday
                                      ? AppColors.primary
                                      : AppColors.textSub),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            '${DateTimeUtils.dayNames[dayIndex].toUpperCase()} · $dateStr',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                              color: isPrimary
                                  ? dayStyle.textColor
                                  : (isToday
                                        ? AppColors.primary
                                        : AppColors.textMainOf(context)),
                            ),
                          ),
                        ],
                      ),
                      Row(
                        children: [
                          if (isToday) ...[
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 2.5,
                              ),
                              margin: const EdgeInsets.only(right: 8),
                              decoration: BoxDecoration(
                                color: isPrimary
                                    ? dayStyle.accentColor
                                    : AppColors.primary,
                                borderRadius: BorderRadius.circular(
                                  isPrimary ? 6 : 0,
                                ),
                              ),
                              child: Text(
                                isPrimary ? 'Hôm nay ✨' : 'Hôm nay',
                                style: const TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ],
                          Text(
                            '${dayLessons.length} tiết',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: isPrimary
                                  ? dayStyle.textColor.withValues(alpha: 0.85)
                                  : AppColors.textSub,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                // Danh sách tiết học của ngày
                if (dayLessons.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 16, vertical: 20),
                    child: Center(
                      child: Text(
                        'Không có tiết học nào được xếp lịch cho ngày này.',
                        style: TextStyle(
                          fontSize: 12.5,
                          color: AppColors.textSub,
                        ),
                      ),
                    ),
                  )
                else
                  ...dayLessons.asMap().entries.map((entry) {
                    final i = entry.key;
                    final l = entry.value;
                    return LessonRow(
                      lessonIndex: i + 1,
                      subject: l['subj']!,
                      time: l['time']!,
                      teacher: l['teacher']!,
                      room: l['room']!,
                      isCompact: true,
                      isPrimary: isPrimary,
                      paletteIndex: dayIndex,
                      hasDivider: i < dayLessons.length - 1,
                      onTap: () => onOpenLessonDetail(
                        lessonIndex: i + 1,
                        subject: l['subj']!,
                        time: l['time']!,
                        teacher: l['teacher']!,
                        room: l['room']!,
                      ),
                    );
                  }),
              ],
            ),
          );
        }),
      ),
    );
  }
}
