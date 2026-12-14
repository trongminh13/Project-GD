import 'package:flutter/material.dart';
import 'package:ashadeep/core/enums/education_level.dart';
import 'package:ashadeep/core/theme/app_colors.dart';
import 'package:ashadeep/core/widgets/responsive_web_frame.dart';
import 'package:ashadeep/core/models/school_class.dart';

/// Helper thống nhất màu sắc nền, viền và chữ cho toàn bộ phân hệ Giáo viên
/// ở cả chế độ Sáng (viền đen sắc nét đồng bộ Student) và chế độ Tối.
class TeacherUiStyle {
  TeacherUiStyle._();

  static bool isDark(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark;

  static Color cardBg(BuildContext context) => isDark(context)
      ? Theme.of(context).colorScheme.surface
      : AppColors.cardBg;

  static Color surfaceAlt(BuildContext context) =>
      isDark(context) ? const Color(0xFF1E2430) : AppColors.surfaceAlt;

  static Color cardBorder(BuildContext context) =>
      isDark(context) ? Colors.white24 : AppColors.cardBorder;

  static Color subtleBorder(BuildContext context) =>
      isDark(context) ? Colors.white12 : AppColors.border;

  static Color textMain(BuildContext context) =>
      isDark(context) ? const Color(0xFFF5F5F5) : AppColors.textMainOf(context);

  static Color textSub(BuildContext context) =>
      isDark(context) ? const Color(0xFFB0B7C3) : AppColors.textSubOf(context);

  static Color primary(BuildContext context) =>
      isDark(context) ? const Color(0xFF7FA6FF) : AppColors.primary;

  /// Bọc nội dung phân hệ Giáo viên trong khung hiển thị cân đối trên Web
  static Widget wrapWebFrame(
    BuildContext context,
    Widget child, {
    double maxWidth = 1200,
  }) {
    return ResponsiveWebFrame.wrap(context, child, maxWidth: maxWidth);
  }
}

/// Thẻ nhận diện giáo viên: hiển thị lời chào theo buổi, thông tin lớp & phân công.
class TeacherIdentityCard extends StatelessWidget {
  final String teacherName;
  final String teacherId;
  final String schoolName;
  final SchoolClass? assignedClass;
  final List<String> assignedSubjects;
  final int pendingLeaveCount;
  final int todayLessonCount;
  final VoidCallback? onTapSettings;

  const TeacherIdentityCard({
    super.key,
    required this.teacherName,
    required this.teacherId,
    this.schoolName = '',
    this.assignedClass,
    this.assignedSubjects = const [],
    this.pendingLeaveCount = 0,
    this.todayLessonCount = 0,
    this.onTapSettings,
  });

  static String _timeGreeting(DateTime now) {
    final hour = now.hour;
    if (hour >= 5 && hour < 12) return 'Chào buổi sáng';
    if (hour >= 12 && hour < 18) return 'Chào buổi chiều';
    return 'Chào buổi tối';
  }

  @override
  Widget build(BuildContext context) {
    final level = EducationLevelHelper.fromGrade(assignedClass?.grade);
    final resolvedSchool = schoolName.isNotEmpty
        ? schoolName
        : EducationLevelHelper.getSchoolName(level);
    final classLabel = assignedClass == null
        ? 'Chưa phân công lớp chủ nhiệm'
        : 'GVCN lớp ${assignedClass!.name}';
    final subjectLabel = assignedSubjects.isEmpty
        ? 'Chưa có môn phân công'
        : assignedSubjects.take(4).join(', ');
    final greeting = _timeGreeting(DateTime.now());

    final cardBg = TeacherUiStyle.cardBg(context);
    final border = TeacherUiStyle.cardBorder(context);
    final textMain = TeacherUiStyle.textMain(context);
    final textSub = TeacherUiStyle.textSub(context);
    final primary = TeacherUiStyle.primary(context);
    final isWideWeb = ResponsiveWebFrame.isDesktop(context);

    final webClassLabel = assignedClass == null
        ? 'CHƯA PHÂN CÔNG LỚP CHỦ NHIỆM'
        : 'GIÁO VIÊN CHỦ NHIỆM LỚP ${assignedClass!.name.toUpperCase()}';
    if (isWideWeb) {
      return _buildWebHeroCard(
        context,
        cardBg: cardBg,
        textMain: textMain,
        textSub: textSub,
        primary: primary,
        resolvedSchool: resolvedSchool,
        classLabel: webClassLabel,
        subjectLabel: subjectLabel,
        level: level,
      );
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: cardBg,
        border: Border.all(color: border, width: AppColors.cardBorderWidth),
        borderRadius: AppColors.cardBorderRadius,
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
          Row(
            children: [
              Text(
                greeting,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: primary,
                  letterSpacing: 0.3,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  resolvedSchool,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.end,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: textSub,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: TeacherUiStyle.surfaceAlt(context),
                  border: Border.all(
                    color: TeacherUiStyle.subtleBorder(context),
                  ),
                  borderRadius: AppColors.cardBorderRadius,
                ),
                child: Icon(Icons.badge_outlined, size: 26, color: primary),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      teacherName,
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                        color: textMain,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Giáo viên ${EducationLevelHelper.getShortTitle(level)}',
                      style: TextStyle(fontSize: 12.5, color: textSub),
                    ),
                  ],
                ),
              ),
              if (onTapSettings != null)
                IconButton(
                  onPressed: onTapSettings,
                  icon: Icon(Icons.tune_outlined, color: primary, size: 20),
                  tooltip: 'Cài đặt giao diện',
                ),
            ],
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _chip(context, Icons.school_outlined, classLabel),
              if (teacherId.isNotEmpty)
                _chip(context, Icons.badge_outlined, 'Mã GV: $teacherId'),
              if (todayLessonCount > 0)
                _chip(
                  context,
                  Icons.schedule_outlined,
                  '$todayLessonCount tiết hôm nay',
                ),
              if (pendingLeaveCount > 0)
                _chip(
                  context,
                  Icons.assignment_late_outlined,
                  '$pendingLeaveCount đơn chờ duyệt',
                  highlightColor: AppColors.warning,
                ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            'Môn phân công',
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: textSub,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            subjectLabel,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: textMain,
            ),
          ),
        ],
      ),
    );
  }

  Widget _chip(
    BuildContext context,
    IconData icon,
    String label, {
    Color? highlightColor,
  }) {
    final accent = highlightColor ?? TeacherUiStyle.primary(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: highlightColor != null
            ? highlightColor.withValues(alpha: 0.1)
            : TeacherUiStyle.surfaceAlt(context),
        border: Border.all(
          color: highlightColor != null
              ? highlightColor.withValues(alpha: 0.45)
              : TeacherUiStyle.subtleBorder(context),
        ),
        borderRadius: AppColors.cardBorderRadius,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: accent),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: highlightColor ?? TeacherUiStyle.textMain(context),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildWebHeroCard(
    BuildContext context, {
    required Color cardBg,
    required Color textMain,
    required Color textSub,
    required Color primary,
    required String resolvedSchool,
    required String classLabel,
    required String subjectLabel,
    required EducationLevel level,
  }) {
    final isDark = TeacherUiStyle.isDark(context);
    const blueAccent = Color(0xFF2563EB);
    const blueBg = Color(0xFFEFF6FF);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 22),
      decoration: BoxDecoration(
        color: cardBg,
        border: Border.all(
          color: isDark
              ? Colors.white12
              : const Color(0xFF3B82F6).withValues(alpha: 0.14),
        ),
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF3B82F6).withValues(alpha: isDark ? 0.08 : 0.06),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Stack(
            clipBehavior: Clip.none,
            children: [
              Container(
                width: 72,
                height: 72,
                decoration: BoxDecoration(
                  color: isDark ? primary.withValues(alpha: 0.16) : blueBg,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.school_rounded,
                  size: 34,
                  color: isDark ? primary : const Color(0xFF3B82F6),
                ),
              ),
              Positioned(
                right: 2,
                bottom: 2,
                child: Container(
                  width: 14,
                  height: 14,
                  decoration: BoxDecoration(
                    color: const Color(0xFF22C55E),
                    shape: BoxShape.circle,
                    border: Border.all(color: cardBg, width: 2),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(width: 20),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Chức danh chính',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: isDark ? primary : const Color(0xFF3B82F6),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  teacherName,
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                    color: textMain,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Giáo viên • ${EducationLevelHelper.getShortTitle(level)}',
                  style: TextStyle(fontSize: 13, color: textSub),
                ),
                const SizedBox(height: 12),
                _buildWebSegmentedStatsStrip(
                  context,
                  isDark: isDark,
                  primary: isDark ? primary : blueAccent,
                  textMain: textMain,
                  textSub: textSub,
                  classLabel: classLabel,
                ),
                const SizedBox(height: 12),
                RichText(
                  text: TextSpan(
                    style: TextStyle(fontSize: 13, color: textSub),
                    children: [
                      const TextSpan(text: 'Giảng dạy: '),
                      TextSpan(
                        text: subjectLabel,
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          color: textMain,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 16),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    resolvedSchool,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: textSub,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Icon(
                    Icons.account_balance_outlined,
                    size: 15,
                    color: isDark ? primary : blueAccent,
                  ),
                ],
              ),
              if (onTapSettings != null) ...[
                const SizedBox(height: 16),
                IconButton(
                  onPressed: onTapSettings,
                  icon: Icon(
                    Icons.apps_rounded,
                    color: isDark ? primary : blueAccent,
                    size: 22,
                  ),
                  tooltip: 'Cài đặt giao diện',
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildWebSegmentedStatsStrip(
    BuildContext context, {
    required bool isDark,
    required Color primary,
    required Color textMain,
    required Color textSub,
    required String classLabel,
  }) {
    final borderColor = isDark
        ? Colors.white.withValues(alpha: 0.14)
        : const Color(0xFFCBD5E1);
    final neutralBg = isDark
        ? TeacherUiStyle.surfaceAlt(context)
        : const Color(0xFFF8FAFC);

    final cells = <Widget>[
      _webRectCell(
        icon: Icons.school_outlined,
        label: classLabel,
        bg: primary,
        fg: Colors.white,
        iconColor: Colors.white,
        isHighlighted: true,
      ),
      if (teacherId.isNotEmpty)
        _webRectCell(
          icon: Icons.badge_outlined,
          label: 'Mã GV: $teacherId',
          bg: neutralBg,
          fg: textMain,
          iconColor: textSub,
        ),
      if (todayLessonCount > 0)
        _webRectCell(
          icon: Icons.schedule_outlined,
          label: '$todayLessonCount tiết hôm nay',
          bg: neutralBg,
          fg: textMain,
          iconColor: textSub,
        ),
      if (pendingLeaveCount > 0)
        _webRectCell(
          icon: Icons.assignment_late_outlined,
          label: '$pendingLeaveCount đơn chờ duyệt',
          bg: neutralBg,
          fg: textMain,
          iconColor: textSub,
        ),
    ];

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Container(
        key: const Key('teacher_web_stats_strip'),
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          border: Border.all(color: borderColor, width: 1),
          borderRadius: BorderRadius.circular(10),
        ),
        child: IntrinsicHeight(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (int i = 0; i < cells.length; i++) ...[
                if (i > 0) Container(width: 1, color: borderColor),
                cells[i],
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _webRectCell({
    required IconData icon,
    required String label,
    required Color bg,
    required Color fg,
    required Color iconColor,
    bool isHighlighted = false,
  }) {
    return Container(
      color: bg,
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: iconColor),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: isHighlighted ? FontWeight.w700 : FontWeight.w600,
              color: fg,
              letterSpacing: isHighlighted ? 0.2 : 0,
            ),
          ),
        ],
      ),
    );
  }
}
