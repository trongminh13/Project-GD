import 'package:flutter/material.dart';
import 'package:ashadeep/core/enums/education_level.dart';
import 'package:ashadeep/core/theme/app_colors.dart';
import 'package:ashadeep/core/widgets/app_shell.dart';
import 'package:ashadeep/core/widgets/fade_in_list_item.dart';
import 'package:ashadeep/core/widgets/lesson_row.dart';
import 'package:ashadeep/core/widgets/responsive_web_frame.dart';
import 'package:ashadeep/features/teacher/screens/student_attendance_screen.dart';
import 'package:ashadeep/features/teacher/screens/teacher_homework_list_screen.dart';
import 'package:ashadeep/features/teacher/screens/teacher_leave_approval_screen.dart';
import 'package:ashadeep/features/teacher/screens/timetable_screen.dart';
import 'package:ashadeep/features/teacher/screens/upload_marks_screen.dart';
import 'package:ashadeep/features/teacher/widgets/teacher_identity_card.dart';
import 'package:ashadeep/core/models/school_class.dart';
import 'package:ashadeep/features/profile/screens/profile_screen.dart';
import 'package:ashadeep/utils/format_utils.dart';

/// 5 tab theo hệ thống mới: Trang chủ / Lớp của tôi / Điểm danh / Bài tập / Thêm.
/// Hỗ trợ Responsive Web, thích ứng Dark/Light mode và truyền đúng classId khi điểm danh.
class TeacherDashboardTabs extends StatefulWidget {
  final String teacherId;
  final String teacherName;
  final String schoolName;
  final SchoolClass? assignedClass;
  final List<SchoolClass> teachingClasses;
  final List<String> assignedSubjects;
  final List<Map<String, String>> todayLessons;
  final int pendingLeaveCount;
  final int pendingGradeCount;
  final Future<void> Function()? onRefresh;
  final VoidCallback? onOpenAppearanceSettings;

  const TeacherDashboardTabs({
    super.key,
    required this.teacherId,
    required this.teacherName,
    this.schoolName = '',
    this.assignedClass,
    this.teachingClasses = const [],
    this.assignedSubjects = const [],
    this.todayLessons = const [],
    this.pendingLeaveCount = 0,
    this.pendingGradeCount = 0,
    this.onRefresh,
    this.onOpenAppearanceSettings,
  });

  @override
  State<TeacherDashboardTabs> createState() => _TeacherDashboardTabsState();
}

class _TeacherDashboardTabsState extends State<TeacherDashboardTabs> {
  int _currentIndex = 0; // 0..4
  bool _hasAnimatedHomeTab = false;
  String? _selectedAttendanceClassId;

  void _selectTab(int index) {
    setState(() {
      if (index != 0) _hasAnimatedHomeTab = true;
      _currentIndex = index;
    });
  }

  static const List<String> _labels = [
    'Trang chủ',
    'Lớp của tôi',
    'Điểm danh',
    'Bài tập',
    'Thêm',
  ];
  static const List<IconData> _icons = [
    Icons.home_outlined,
    Icons.school_outlined,
    Icons.how_to_reg,
    Icons.assignment_outlined,
    Icons.more_horiz_outlined,
  ];
  static const List<IconData> _activeIcons = [
    Icons.home,
    Icons.school,
    Icons.how_to_reg,
    Icons.assignment,
    Icons.more_horiz,
  ];

  List<SchoolClass> get _availableClasses {
    if (widget.teachingClasses.isNotEmpty) return widget.teachingClasses;
    if (widget.assignedClass != null) return [widget.assignedClass!];
    return const [];
  }

  SchoolClass? get _activeAttendanceClass {
    final classes = _availableClasses;
    if (classes.isEmpty) return null;
    if (_selectedAttendanceClassId != null) {
      for (final c in classes) {
        if (c.id == _selectedAttendanceClassId) return c;
      }
    }
    return classes.first;
  }

  String _displayClassName(SchoolClass? sc) {
    if (sc == null) return 'Lớp 3A';
    return FormatUtils.formatClassName(
      grade: sc.grade,
      section: sc.section,
      fallback: 'Lớp ${sc.name}',
    );
  }

  void _openAttendanceFor(SchoolClass? sc) {
    final classIdArg = (sc != null && sc.id.isNotEmpty) ? sc.id : '301';
    final classKey = sc != null ? sc.name : '3-A';
    _open(
      StudentAttendanceScreen(
        classId: classIdArg,
        classKey: classKey,
        className: _displayClassName(sc),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final navBg = TeacherUiStyle.cardBg(context);
    final navBorder = TeacherUiStyle.subtleBorder(context);
    final primary = TeacherUiStyle.primary(context);
    final sub = TeacherUiStyle.textSub(context);
    final isDesktop = ResponsiveWebFrame.isDesktop(context);

    final bodyContent = widget.onRefresh != null
        ? RefreshIndicator(
            color: primary,
            onRefresh: widget.onRefresh!,
            child: _buildTabBody(),
          )
        : _buildTabBody();

    if (isDesktop) {
      final isDark = Theme.of(context).brightness == Brightness.dark;
      final idleTextColor = isDark
          ? Theme.of(context).colorScheme.onSurface
          : const Color(0xFF444444);
      final classes = _availableClasses;
      final teacherContextLabel = classes.length > 1
          ? '${classes.length} lớp · ${_displayClassName(_activeAttendanceClass)}'
          : widget.assignedClass != null
          ? 'Chủ nhiệm ${_displayClassName(widget.assignedClass)}'
          : 'Năm học 2026–2027';

      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          DesktopHorizontalNavBar(
            navKey: const Key('teacher_desktop_top_nav'),
            items: [
              for (final label in _labels)
                DesktopHorizontalNavItem(label: label),
            ],
            selectedIndex: _currentIndex,
            onItemSelected: _selectTab,
            onHomePressed: () => _selectTab(0),
            homeTooltip: 'Trang chủ',
            primaryColor: primary,
            backgroundColor: navBg,
            borderColor: navBorder,
            idleTextColor: idleTextColor,
            contextLabel: teacherContextLabel,
          ),
          Expanded(
            child: Align(alignment: Alignment.topCenter, child: bodyContent),
          ),
        ],
      );
    }

    return Column(
      children: [
        Expanded(child: bodyContent),
        Container(
          decoration: BoxDecoration(
            color: navBg,
            border: Border(top: BorderSide(color: navBorder, width: 1.0)),
          ),
          child: BottomNavigationBar(
            currentIndex: _currentIndex,
            onTap: _selectTab,
            type: BottomNavigationBarType.fixed,
            backgroundColor: navBg,
            selectedItemColor: primary,
            unselectedItemColor: sub,
            selectedFontSize: 12,
            unselectedFontSize: 12,
            selectedLabelStyle: const TextStyle(fontWeight: FontWeight.w600),
            elevation: 0,
            items: List.generate(_labels.length, (index) {
              return BottomNavigationBarItem(
                icon: Icon(_icons[index]),
                activeIcon: Icon(_activeIcons[index]),
                label: _labels[index],
              );
            }),
          ),
        ),
      ],
    );
  }

  Widget _buildTabBody() {
    switch (_currentIndex) {
      case 1:
        return _buildClassTab();
      case 2:
        return _buildAttendanceTab();
      case 3:
        return _buildHomeworkTab();
      case 4:
        return _buildMoreTab();
      default:
        return _buildHomeTab();
    }
  }

  int _gridCrossAxisCount(double maxWidth) {
    if (maxWidth >= 1100) return 4;
    if (maxWidth >= 720) return 3;
    return 2;
  }

  double _gridAspectRatio(double maxWidth) {
    if (maxWidth >= 1100) return 2.2;
    if (maxWidth >= 720) return 2.1;
    return 1.45;
  }

  Widget _buildHomeTab() {
    final assignedClass = widget.assignedClass;
    final textMain = TeacherUiStyle.textMain(context);

    return LayoutBuilder(
      builder: (context, constraints) {
        final cols = _gridCrossAxisCount(constraints.maxWidth);
        final ratio = _gridAspectRatio(constraints.maxWidth);
        return SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              FadeInListItem(
                index: 0,
                duration: const Duration(milliseconds: 400),
                offset: 24.0,
                animate: !_hasAnimatedHomeTab,
                child: TeacherIdentityCard(
                  teacherName: widget.teacherName,
                  teacherId: widget.teacherId,
                  schoolName: widget.schoolName,
                  assignedClass: assignedClass,
                  assignedSubjects: widget.assignedSubjects,
                  pendingLeaveCount: widget.pendingLeaveCount,
                  todayLessonCount: widget.todayLessons.length,
                  onTapSettings: widget.onOpenAppearanceSettings,
                ),
              ),
              if (widget.todayLessons.isNotEmpty) ...[
                const SizedBox(height: 20),
                FadeInListItem(
                  index: 1,
                  duration: const Duration(milliseconds: 400),
                  offset: 24.0,
                  animate: !_hasAnimatedHomeTab,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Lịch dạy hôm nay',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          color: textMain,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Container(
                        decoration: BoxDecoration(
                          color: TeacherUiStyle.cardBg(context),
                          border: Border.all(
                            color: TeacherUiStyle.cardBorder(context),
                            width: AppColors.cardBorderWidth,
                          ),
                          borderRadius: AppColors.cardBorderRadius,
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: Column(
                          children: [
                            for (int i = 0; i < widget.todayLessons.length; i++)
                              LessonRow(
                                lessonIndex:
                                    int.tryParse(
                                      widget.todayLessons[i]['period'] ?? '',
                                    ) ??
                                    (i + 1),
                                subject:
                                    widget.todayLessons[i]['subject'] ?? '',
                                time: widget.todayLessons[i]['time'] ?? '',
                                teacher:
                                    widget.todayLessons[i]['className'] ?? '',
                                room: widget.todayLessons[i]['room'] ?? '',
                                isCompact: true,
                                hasDivider: i < widget.todayLessons.length - 1,
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 24),
              FadeInListItem(
                index: 2,
                duration: const Duration(milliseconds: 400),
                offset: 24.0,
                animate: !_hasAnimatedHomeTab,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Thao tác nhanh',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: textMain,
                      ),
                    ),
                    const SizedBox(height: 12),
                    GridView.count(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      crossAxisCount: cols,
                      crossAxisSpacing: 12,
                      mainAxisSpacing: 12,
                      childAspectRatio: ratio,
                      children: [
                        _actionTile(
                          'Điểm danh',
                          Icons.how_to_reg,
                          () => _openAttendanceFor(assignedClass),
                        ),
                        _actionTile(
                          'Nhập điểm',
                          Icons.edit_outlined,
                          _openUploadMarks,
                        ),
                        _actionTile(
                          'Thời khóa biểu',
                          Icons.schedule,
                          _openTimetable,
                        ),
                        _actionTile(
                          'Bài tập & LMS',
                          Icons.menu_book_outlined,
                          () => _open(const TeacherHomeworkListScreen()),
                        ),
                        _actionTile(
                          'Duyệt đơn nghỉ',
                          Icons.assignment_late_rounded,
                          () => _open(const TeacherLeaveApprovalScreen()),
                          badgeCount: widget.pendingLeaveCount,
                        ),
                        _actionTile(
                          'Hồ sơ cá nhân',
                          Icons.person_outline,
                          () => _open(const ProfileScreen()),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildClassTab() {
    final assignedClass = widget.assignedClass;
    final level = EducationLevelHelper.fromGrade(assignedClass?.grade);
    final timetable =
        assignedClass?.timetable ?? const <String, List<String>>{};
    final textMain = TeacherUiStyle.textMain(context);

    return SingleChildScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Lớp của tôi',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w700,
              color: textMain,
            ),
          ),
          const SizedBox(height: 12),
          _sectionCard(
            icon: Icons.school_outlined,
            title: 'Lớp chủ nhiệm',
            value: assignedClass == null
                ? 'Chưa phân công lớp chủ nhiệm'
                : '${assignedClass.name} · ${EducationLevelHelper.getShortTitle(level)}',
          ),
          const SizedBox(height: 10),
          if (_availableClasses.length > 1) ...[
            _sectionCard(
              icon: Icons.groups_outlined,
              title: 'Các lớp phụ trách giảng dạy',
              value: _availableClasses.map(_displayClassName).join(', '),
            ),
            const SizedBox(height: 10),
          ],
          _sectionCard(
            icon: Icons.book_outlined,
            title: 'Môn đang giảng dạy',
            value: widget.assignedSubjects.isEmpty
                ? 'Chưa có môn phân công'
                : widget.assignedSubjects.join(', '),
          ),
          const SizedBox(height: 10),
          _sectionCard(
            icon: Icons.schedule,
            title: 'Thời khóa biểu',
            value: timetable.isEmpty
                ? 'Chưa có thời khóa biểu'
                : timetable.entries
                      .map((e) => '${e.key}: ${e.value.join(', ')}')
                      .join('\n'),
          ),
          const SizedBox(height: 12),
          _outlineButton('Xem thời khóa biểu đầy đủ', _openTimetable),
        ],
      ),
    );
  }

  Widget _buildAttendanceTab() {
    final classes = _availableClasses;
    final activeClass = _activeAttendanceClass ?? widget.assignedClass;
    final textMain = TeacherUiStyle.textMain(context);

    return SingleChildScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Điểm danh lớp học',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w700,
              color: textMain,
            ),
          ),
          const SizedBox(height: 12),
          if (classes.length > 1) ...[
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: classes.map((c) {
                final isSelected = activeClass?.id == c.id;
                return ChoiceChip(
                  label: Text(_displayClassName(c)),
                  selected: isSelected,
                  onSelected: (_) {
                    setState(() => _selectedAttendanceClassId = c.id);
                  },
                );
              }).toList(),
            ),
            const SizedBox(height: 12),
          ],
          _sectionCard(
            icon: Icons.how_to_reg,
            title: activeClass == null
                ? 'Chưa có lớp được phân công'
                : _displayClassName(activeClass),
            value: 'Theo dõi chuyên cần và ghi nhận trạng thái từng học sinh.',
          ),
          const SizedBox(height: 12),
          _outlineButton(
            'Mở trang điểm danh',
            () => _openAttendanceFor(activeClass),
          ),
          const SizedBox(height: 10),
          _outlineButton(
            'Duyệt đơn xin nghỉ phép (${widget.pendingLeaveCount})',
            () => _open(const TeacherLeaveApprovalScreen()),
          ),
        ],
      ),
    );
  }

  Widget _buildHomeworkTab() {
    final textMain = TeacherUiStyle.textMain(context);
    return SingleChildScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Kho bài tập giáo viên',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w700,
              color: textMain,
            ),
          ),
          const SizedBox(height: 12),
          _sectionCard(
            icon: Icons.menu_book_outlined,
            title: 'Soạn bài & giao bài',
            value: widget.pendingGradeCount > 0
                ? 'Quản lý bài tập đã giao và ${widget.pendingGradeCount} bài nộp chờ chấm.'
                : 'Quản lý bài tập đã giao và bài nộp của học sinh.',
          ),
          const SizedBox(height: 12),
          _outlineButton(
            'Mở kho bài tập',
            () => _open(const TeacherHomeworkListScreen()),
          ),
          const SizedBox(height: 10),
          _outlineButton('Nhập điểm', _openUploadMarks),
        ],
      ),
    );
  }

  Widget _buildMoreTab() {
    final textMain = TeacherUiStyle.textMain(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final cols = _gridCrossAxisCount(constraints.maxWidth);
        final ratio = _gridAspectRatio(constraints.maxWidth);
        return SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Tiện ích giáo viên',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: textMain,
                ),
              ),
              const SizedBox(height: 12),
              GridView.count(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisCount: cols,
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
                childAspectRatio: ratio,
                children: [
                  _actionTile(
                    'Duyệt đơn nghỉ',
                    Icons.assignment_late_rounded,
                    () => _open(const TeacherLeaveApprovalScreen()),
                    badgeCount: widget.pendingLeaveCount,
                  ),
                  _actionTile('Thời khóa biểu', Icons.schedule, _openTimetable),
                  _actionTile(
                    'Hồ sơ cá nhân',
                    Icons.person_outline,
                    () => _open(const ProfileScreen()),
                  ),
                  _actionTile(
                    'Nhập điểm',
                    Icons.edit_outlined,
                    _openUploadMarks,
                  ),
                  if (widget.onOpenAppearanceSettings != null)
                    _actionTile(
                      'Giao diện & Màu sắc',
                      Icons.palette_outlined,
                      widget.onOpenAppearanceSettings!,
                    ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _actionTile(
    String label,
    IconData icon,
    VoidCallback onTap, {
    int badgeCount = 0,
  }) {
    final cardBg = TeacherUiStyle.cardBg(context);
    final border = TeacherUiStyle.cardBorder(context);
    final primary = TeacherUiStyle.primary(context);

    return Material(
      color: cardBg,
      borderRadius: AppColors.cardBorderRadius,
      child: InkWell(
        onTap: onTap,
        borderRadius: AppColors.cardBorderRadius,
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            border: Border.all(color: border, width: AppColors.cardBorderWidth),
            borderRadius: AppColors.cardBorderRadius,
          ),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: TeacherUiStyle.surfaceAlt(context),
                  border: Border.all(
                    color: TeacherUiStyle.subtleBorder(context),
                  ),
                  borderRadius: AppColors.cardBorderRadius,
                ),
                child: badgeCount > 0
                    ? Badge.count(
                        count: badgeCount,
                        backgroundColor: AppColors.error,
                        child: Icon(icon, size: 22, color: primary),
                      )
                    : Icon(icon, size: 22, color: primary),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: TeacherUiStyle.textMain(context),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _sectionCard({
    required IconData icon,
    required String title,
    required String value,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: TeacherUiStyle.cardBg(context),
        border: Border.all(
          color: TeacherUiStyle.cardBorder(context),
          width: AppColors.cardBorderWidth,
        ),
        borderRadius: AppColors.cardBorderRadius,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 22, color: TeacherUiStyle.primary(context)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: TeacherUiStyle.textMain(context),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  value,
                  style: TextStyle(
                    fontSize: 13,
                    color: TeacherUiStyle.textSub(context),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _outlineButton(String label, VoidCallback onTap) {
    final primary = TeacherUiStyle.primary(context);
    return SizedBox(
      width: double.infinity,
      child: OutlinedButton.icon(
        onPressed: onTap,
        icon: const Icon(Icons.arrow_forward_outlined, size: 18),
        label: Text(label),
        style: OutlinedButton.styleFrom(
          foregroundColor: primary,
          backgroundColor: TeacherUiStyle.cardBg(context),
          side: BorderSide(color: primary),
          minimumSize: const Size.fromHeight(44),
          shape: const RoundedRectangleBorder(
            borderRadius: AppColors.cardBorderRadius,
          ),
        ),
      ),
    );
  }

  Future<void> _openUploadMarks() async {
    final targetClass = widget.assignedClass ?? _availableClasses.firstOrNull;
    final defaultSubject = (targetClass?.subjects.isNotEmpty ?? false)
        ? targetClass!.subjects.first
        : (widget.assignedSubjects.isNotEmpty
              ? widget.assignedSubjects.first.split('(').first.trim()
              : 'Toán');

    await _open(
      UploadMarksScreen(
        teacherId: widget.teacherId,
        teacherName: widget.teacherName,
        initialClass: targetClass?.name ?? '3-A',
        initialSubject: defaultSubject,
      ),
    );
  }

  Future<void> _openTimetable() async {
    await _open(
      TimetableScreen(
        teacherId: widget.teacherId,
        teacherName: widget.teacherName,
        teachingClasses: _availableClasses,
      ),
    );
  }

  Future<void> _open(Widget screen) async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => screen));
    if (mounted) {
      await widget.onRefresh?.call();
    }
  }
}
