import 'package:ashadeep/core/config/feature_flags.dart';
import 'package:ashadeep/core/enums/education_level.dart';
import 'package:ashadeep/core/theme/app_colors.dart';
import 'package:ashadeep/core/widgets/app_card_error_with_retry.dart';
import 'package:ashadeep/core/widgets/app_empty_card.dart';
import 'package:ashadeep/features/student/widgets/app_section_header.dart';
import 'package:ashadeep/core/widgets/fade_in_list_item.dart';
import 'package:ashadeep/core/widgets/homework_card.dart';
import 'package:ashadeep/core/widgets/lesson_row.dart';
import 'package:ashadeep/core/widgets/material_card.dart';
import 'package:ashadeep/core/widgets/responsive_web_frame.dart';
import 'package:ashadeep/features/student/widgets/games/student_portal_games_section.dart';
import 'package:ashadeep/features/student/widgets/mascot/primary_animal_identity_card.dart';
import 'package:ashadeep/features/student/widgets/tabs/student_desktop_portal_home.dart';
import 'package:ashadeep/utils/date_time_utils.dart';
import 'package:ashadeep/utils/format_utils.dart';
import 'package:material_ui/material_ui.dart';

typedef StudentLessonDetailCallback =
    void Function({
      required int lessonIndex,
      required String subject,
      required String time,
      required String teacher,
      required String room,
    });

class StudentHomeTab extends StatelessWidget {
  final Map<String, dynamic>? profile;
  final String greeting;
  final String dobDisplay;
  final List<dynamic> todoHomework;
  final List<dynamic> materials;
  final bool hasHomeworkError;
  final bool hasMaterialsError;
  final Object? homeworkError;
  final Object? materialsError;
  final Future<void> Function() onRefresh;
  final VoidCallback onRetryHomework;
  final VoidCallback onRetryMaterials;
  final ValueChanged<int> onSwitchTab;
  final VoidCallback onOpenMoreSheet;
  final VoidCallback onLogout;
  final ValueChanged<dynamic> onOpenTakeHomework;
  final StudentLessonDetailCallback onOpenLessonDetail;
  final List<Map<String, String>> Function(int dayIndex, EducationLevel level)
  lessonsForDay;
  final bool animateSections;
  final String searchQuery;
  final VoidCallback? onClearSearch;

  const StudentHomeTab({
    super.key,
    required this.profile,
    required this.greeting,
    required this.dobDisplay,
    required this.todoHomework,
    required this.materials,
    required this.hasHomeworkError,
    required this.hasMaterialsError,
    this.homeworkError,
    this.materialsError,
    required this.onRefresh,
    required this.onRetryHomework,
    required this.onRetryMaterials,
    required this.onSwitchTab,
    required this.onOpenMoreSheet,
    required this.onLogout,
    required this.onOpenTakeHomework,
    required this.onOpenLessonDetail,
    required this.lessonsForDay,
    this.animateSections = true,
    this.searchQuery = '',
    this.onClearSearch,
  });

  @override
  Widget build(BuildContext context) {
    final studentName = profile?['name'] ?? 'Nguyễn Minh Anh';
    final studentCode =
        profile?['studentCode']?.toString() ??
        profile?['id']?.toString() ??
        'HS-2026-089';
    final className = FormatUtils.formatClassName(
      grade: profile?['grade']?.toString(),
      section: profile?['section']?.toString(),
      fallback: profile?['className']?.toString(),
    );
    final educationLevel = EducationLevelHelper.fromGrade(
      profile?['grade'],
      profile?['educationLevel'],
    );
    final levelShortTitle = EducationLevelHelper.getShortTitle(educationLevel);
    final schoolName =
        profile?['schoolName']?.toString() ??
        EducationLevelHelper.getSchoolName(educationLevel);
    final classTeacher =
        profile?['homeroomTeacherName'] ??
        profile?['classTeacher'] ??
        (educationLevel == EducationLevel.primary
            ? 'Cô Nguyễn Thị Lan'
            : 'Cô Lê Thu Hà');
    final now = DateTime.now();
    final timeGreeting = greeting;
    final todayWeekday = now.weekday - 1; // 0: Thứ 2 ... 4: Thứ 6
    final todayLessons = FeatureFlags.useDemoFallback
        ? lessonsForDay(
            todayWeekday >= 0 && todayWeekday < 5 ? todayWeekday : 0,
            educationLevel,
          )
        : <Map<String, String>>[];

    if (ResponsiveWebFrame.isDesktop(context)) {
      return StudentDesktopPortalHome(
        studentName: studentName,
        studentCode: studentCode,
        className: className,
        levelShortTitle: levelShortTitle,
        schoolName: schoolName,
        classTeacher: classTeacher,
        greeting: timeGreeting,
        dobDisplay: dobDisplay,
        educationLevel: educationLevel,
        todoHomework: todoHomework,
        materials: materials,
        todayLessons: todayLessons,
        hasHomeworkError: hasHomeworkError,
        hasMaterialsError: hasMaterialsError,
        onRefresh: onRefresh,
        onRetryHomework: onRetryHomework,
        onRetryMaterials: onRetryMaterials,
        onSwitchTab: onSwitchTab,
        onOpenMoreSheet: onOpenMoreSheet,
        onLogout: onLogout,
        onOpenTakeHomework: onOpenTakeHomework,
        onOpenLessonDetail: onOpenLessonDetail,
        searchQuery: searchQuery,
        onClearSearch: onClearSearch,
      );
    }

    return RefreshIndicator(
      color: AppColors.primary,
      onRefresh: onRefresh,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 20, 16, 0),
        children: [
          // Header cá nhân học sinh: Cấp 1 hiển thị Thẻ Con Vật Nhận Diện; Cấp 2 & Cấp 3 giữ Card học thuật
          FadeInListItem(
            index: 0,
            duration: const Duration(milliseconds: 400),
            offset: 24.0,
            animate: animateSections,
            child: educationLevel == EducationLevel.primary
                ? PrimaryAnimalIdentityCard(
                    studentName: studentName,
                    className: className,
                    dateStr:
                        '${now.day.toString().padLeft(2, '0')}/${now.month.toString().padLeft(2, '0')}/${now.year}',
                    dobDMY: dobDisplay,
                    teacherName: classTeacher,
                    timeOverride: now,
                    onTapMore: onOpenMoreSheet,
                    onLogout: onLogout,
                  )
                : Container(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: AppColors.cardBorderRadius,
                      border: Border.all(
                        color: AppColors.cardBorder,
                        width: AppColors.cardBorderWidth,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.05),
                          blurRadius: 10,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Vùng thông tin học sinh: Có sự kiện click mở Cài đặt & Tiện ích
                        InkWell(
                          onTap: onOpenMoreSheet,
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                // Lời chào theo thời gian
                                Row(
                                  children: [
                                    Text(
                                      timeGreeting,
                                      style: const TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w600,
                                        color: AppColors.primary,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  crossAxisAlignment: CrossAxisAlignment.center,
                                  children: [
                                    Expanded(
                                      child: Text(
                                        studentName,
                                        style: const TextStyle(
                                          fontSize: 19,
                                          fontWeight: FontWeight.bold,
                                          color: AppColors.textMain,
                                        ),
                                      ),
                                    ),
                                    Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 8,
                                            vertical: 3,
                                          ),
                                          decoration: BoxDecoration(
                                            color: Colors.white,
                                            border: Border.all(
                                              color: AppColors.primary,
                                            ),
                                            borderRadius:
                                                AppColors.cardBorderRadius,
                                          ),
                                          child: Text(
                                            levelShortTitle,
                                            style: const TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.bold,
                                              color: AppColors.primary,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 4),
                                        const Icon(
                                          Icons.chevron_right,
                                          size: 18,
                                          color: AppColors.textSub,
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 5),
                                Text(
                                  '$className, $schoolName, GVCN $classTeacher',
                                  style: const TextStyle(
                                    fontSize: 13,
                                    color: AppColors.textSub,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'Hôm nay: ${DateTimeUtils.formatVietnameseFullDate(now)}',
                                  style: const TextStyle(
                                    fontSize: 12.5,
                                    color: AppColors.textSub,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const Divider(
                          height: 1,
                          thickness: 1,
                          color: AppColors.border,
                        ),
                        // Thanh tác vụ cá nhân: Cài đặt & Đăng xuất (Flat Square Design)
                        Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 10,
                          ),
                          child: Align(
                            alignment: Alignment.centerRight,
                            child: Wrap(
                              alignment: WrapAlignment.end,
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                InkWell(
                                  onTap: onOpenMoreSheet,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 6,
                                    ),
                                    decoration: BoxDecoration(
                                      color: AppColors.surfaceAlt,
                                      border: Border.all(
                                        color: AppColors.cardBorder,
                                        width: AppColors.cardBorderWidth,
                                      ),
                                      borderRadius: AppColors.cardBorderRadius,
                                    ),
                                    child: const Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          Icons.settings_outlined,
                                          size: 15,
                                          color: AppColors.textMain,
                                        ),
                                        SizedBox(width: 6),
                                        Text(
                                          'Cài đặt & Tiện ích',
                                          style: TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w600,
                                            color: AppColors.textMain,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                                InkWell(
                                  onTap: onLogout,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 6,
                                    ),
                                    decoration: BoxDecoration(
                                      color: AppColors.error.withValues(
                                        alpha: 0.06,
                                      ),
                                      border: Border.all(
                                        color: AppColors.error.withValues(
                                          alpha: 0.3,
                                        ),
                                      ),
                                      borderRadius: AppColors.cardBorderRadius,
                                    ),
                                    child: const Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          Icons.logout,
                                          size: 15,
                                          color: AppColors.error,
                                        ),
                                        SizedBox(width: 6),
                                        Text(
                                          'Đăng xuất',
                                          style: TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w600,
                                            color: AppColors.error,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
          ),
          const SizedBox(height: 20),

          // Section 1 & 2: Sách đọc mới + Bài tập cần làm (2 cột trên Desktop, 1 cột trên Mobile)
          Builder(
            builder: (context) {
              final booksSection = FadeInListItem(
                index: 1,
                duration: const Duration(milliseconds: 400),
                offset: 24.0,
                animate: animateSections,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    AppSectionHeader(
                      title: 'Sách đọc mới',
                      linkLabel: 'Xem tất cả',
                      onLink: () => onSwitchTab(2),
                    ),
                    const SizedBox(height: 8),
                    if (hasMaterialsError)
                      AppCardErrorWithRetry(
                        title: 'Không thể tải sách đọc mới',
                        onRetry: onRetryMaterials,
                        error: materialsError,
                      )
                    else if (materials.isEmpty)
                      const AppEmptyCard(
                        title: 'Chưa có sách đọc mới',
                        message: 'Thầy cô chưa chia sẻ sách đọc mới cho lớp.',
                        icon: Icons.menu_book_outlined,
                      )
                    else
                      ...materials
                          .take(2)
                          .toList()
                          .asMap()
                          .entries
                          .map(
                            (entry) => MaterialCard(
                              data: Map<String, dynamic>.from(
                                entry.value as Map,
                              ),
                            ),
                          ),
                  ],
                ),
              );

              final homeworkSection = FadeInListItem(
                index: 2,
                duration: const Duration(milliseconds: 400),
                offset: 24.0,
                animate: animateSections,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    AppSectionHeader(
                      title: 'Bài tập cần làm',
                      linkLabel: 'Xem tất cả',
                      onLink: () => onSwitchTab(3),
                    ),
                    const SizedBox(height: 8),
                    if (hasHomeworkError)
                      AppCardErrorWithRetry(
                        title: 'Không thể tải bài tập về nhà',
                        onRetry: onRetryHomework,
                        error: homeworkError,
                      )
                    else if (todoHomework.isEmpty)
                      const AppEmptyCard(
                        title: 'Không còn bài cần làm',
                        message: 'Em đã nộp tất cả bài tập được giao.',
                        icon: Icons.check_circle_outline,
                      )
                    else
                      ...todoHomework
                          .take(3)
                          .toList()
                          .asMap()
                          .entries
                          .map(
                            (entry) => HomeworkCard(
                              data: Map<String, dynamic>.from(
                                entry.value as Map,
                              ),
                              mode: HomeworkCardMode.studentTake,
                              isPrimary:
                                  educationLevel == EducationLevel.primary,
                              paletteIndex: entry.key,
                              onPrimaryAction: () =>
                                  onOpenTakeHomework(entry.value),
                              onCardTap: () => onOpenTakeHomework(entry.value),
                            ),
                          ),
                  ],
                ),
              );

              return LayoutBuilder(
                builder: (context, constraints) {
                  if (constraints.maxWidth >= 760) {
                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(child: booksSection),
                        const SizedBox(width: 20),
                        Expanded(child: homeworkSection),
                      ],
                    );
                  }
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      booksSection,
                      const SizedBox(height: 20),
                      homeworkSection,
                    ],
                  );
                },
              );
            },
          ),
          const SizedBox(height: 20),

          // Section 3: Lịch học hôm nay
          FadeInListItem(
            index: 3,
            duration: const Duration(milliseconds: 400),
            offset: 24.0,
            animate: animateSections,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AppSectionHeader(
                  title: 'Lịch học hôm nay',
                  linkLabel: 'Xem tuần',
                  onLink: () => onSwitchTab(1),
                ),
                const SizedBox(height: 8),
                if (todayLessons.isEmpty)
                  const AppEmptyCard(
                    title: 'Hôm nay không có tiết',
                    message: 'Không có tiết học nào được xếp lịch cho hôm nay.',
                    icon: Icons.event_available_outlined,
                  )
                else
                  Container(
                    clipBehavior: Clip.antiAlias,
                    decoration: BoxDecoration(
                      color: educationLevel == EducationLevel.primary
                          ? const Color(0xFFFCFDFE)
                          : Colors.white,
                      borderRadius: educationLevel == EducationLevel.primary
                          ? BorderRadius.circular(16)
                          : AppColors.cardBorderRadius,
                      border: Border.all(
                        color: educationLevel == EducationLevel.primary
                            ? const Color(0xFF93C5FD)
                            : AppColors.cardBorder,
                        width: educationLevel == EducationLevel.primary
                            ? 1.5
                            : AppColors.cardBorderWidth,
                      ),
                      boxShadow: educationLevel == EducationLevel.primary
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
                      children: todayLessons.asMap().entries.map((entry) {
                        final i = entry.key;
                        final l = entry.value;
                        return LessonRow(
                          lessonIndex: i + 1,
                          subject: l['subj']!,
                          time: l['time']!,
                          teacher: l['teacher']!,
                          room: l['room']!,
                          isCompact: true,
                          isPrimary: educationLevel == EducationLevel.primary,
                          paletteIndex: i,
                          hasDivider: i < todayLessons.length - 1,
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
          const SizedBox(height: 20),
          FadeInListItem(
            index: 4,
            duration: const Duration(milliseconds: 400),
            offset: 24.0,
            animate: animateSections,
            child: LayoutBuilder(
              builder: (context, constraints) {
                const spacing = 12.0;
                final itemWidth = (constraints.maxWidth - spacing) / 2;
                return StudentPortalGamesSection(
                  primary: AppColors.primaryOf(context),
                  itemWidth: itemWidth,
                  spacing: spacing,
                );
              },
            ),
          ),
          const SizedBox(height: 24),
          // Footer Trang Chủ: Đăng xuất tài khoản
          FadeInListItem(
            index: 5,
            duration: const Duration(milliseconds: 400),
            offset: 24.0,
            animate: animateSections,
            child: Padding(
              padding: const EdgeInsets.only(top: 8, bottom: 16),
              child: Column(
                children: [
                  InkWell(
                    onTap: onLogout,
                    borderRadius: AppColors.cardBorderRadius,
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        vertical: 12,
                        horizontal: 12,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        border: Border.all(
                          color: AppColors.cardBorder,
                          width: AppColors.cardBorderWidth,
                        ),
                        borderRadius: AppColors.cardBorderRadius,
                      ),
                      alignment: Alignment.center,
                      child: const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.logout, size: 16, color: AppColors.error),
                          SizedBox(width: 8),
                          Text(
                            'Đăng xuất tài khoản',
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.bold,
                              color: AppColors.error,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Đại Việt School Portal, Giáo dục Đại Việt',
                    style: TextStyle(fontSize: 11, color: AppColors.textSub),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ===================== TAB 1: LỊCH HỌC =====================
}
