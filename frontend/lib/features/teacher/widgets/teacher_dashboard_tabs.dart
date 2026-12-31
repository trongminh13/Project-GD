import 'package:material_ui/material_ui.dart';
import 'package:ashadeep/core/enums/education_level.dart';
import 'package:ashadeep/core/theme/app_colors.dart';
import 'package:ashadeep/core/theme/theme_manager.dart';
import 'package:ashadeep/core/widgets/appearance_settings_modal.dart';
import 'package:ashadeep/core/widgets/fade_in_list_item.dart';
import 'package:ashadeep/core/widgets/lesson_row.dart';
import 'package:ashadeep/core/widgets/portal_cutout_bottom_bar.dart';
import 'package:ashadeep/core/widgets/responsive_web_frame.dart';
import 'package:ashadeep/features/teacher/screens/student_attendance_screen.dart';
import 'package:ashadeep/features/teacher/screens/teacher_homework_list_screen.dart';
import 'package:ashadeep/features/teacher/screens/teacher_leave_approval_screen.dart';
import 'package:ashadeep/features/teacher/screens/teacher_materials_screen.dart';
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
  final List<Map<String, String>>? todayLessons;
  final int pendingLeaveCount;
  final int? pendingGradeCount;
  final Future<void> Function()? onRefresh;
  final VoidCallback? onOpenAppearanceSettings;
  final ThemeManager? themeManager;
  final int? selectedIndex;
  final ValueChanged<int>? onTabChanged;
  final VoidCallback? onExitAppearance;
  final int syncVersion;
  final int materialsRefreshVersion;

  const TeacherDashboardTabs({
    super.key,
    required this.teacherId,
    required this.teacherName,
    this.schoolName = '',
    this.assignedClass,
    this.teachingClasses = const [],
    this.assignedSubjects = const [],
    this.todayLessons,
    this.pendingLeaveCount = 0,
    this.pendingGradeCount,
    this.onRefresh,
    this.onOpenAppearanceSettings,
    this.themeManager,
    this.selectedIndex,
    this.onTabChanged,
    this.onExitAppearance,
    this.syncVersion = 0,
    this.materialsRefreshVersion = 0,
  });

  @override
  State<TeacherDashboardTabs> createState() => _TeacherDashboardTabsState();
}

class _TeacherDashboardTabsState extends State<TeacherDashboardTabs> {
  int _currentIndex = 0; // 0..4
  String? _selectedAttendanceClassId;

  int get _activeTabIndex => widget.selectedIndex ?? _currentIndex;

  void _selectTab(int index) {
    setState(() {
      _currentIndex = index;
    });
    widget.onTabChanged?.call(index);
  }

  Widget _staggeredBlock({
    required int tabIndex,
    required int itemIndex,
    required Widget child,
  }) {
    return FadeInListItem(
      key: ValueKey('teacher_tab_${tabIndex}_block_$itemIndex'),
      index: itemIndex,
      duration: const Duration(milliseconds: 400),
      offset: 24.0,
      child: child,
    );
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
    final primary = TeacherUiStyle.primary(context);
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
          _buildMockupDesktopHeader(
            context,
            isDark: isDark,
            primary: primary,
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
        PortalCutoutBottomBar(
          selectedIndex: (_activeTabIndex >= 0 && _activeTabIndex <= 4)
              ? _activeTabIndex
              : -1,
          onTap: _selectTab,
          activeCutoutKeyPrefix: 'teacher_bottom_active_cutout_',
          items: List.generate(
            _labels.length,
            (index) => PortalBottomBarItem(
              icon: _icons[index],
              activeIcon: _activeIcons[index],
              label: _labels[index],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildMockupDesktopHeader(
    BuildContext context, {
    required bool isDark,
    required Color primary,
    required Color idleTextColor,
    required String contextLabel,
  }) {
    const blue = Color(0xFF2563EB);
    const blueBg = Color(0xFFEFF6FF);
    final headerBg = isDark
        ? Theme.of(context).colorScheme.surface
        : Colors.white.withValues(alpha: 0.92);
    final borderColor = isDark ? Colors.white12 : const Color(0xFFE2E8F0);
    final activeColor = isDark ? primary : blue;

    return Material(
      key: const Key('teacher_desktop_top_nav'),
      color: headerBg,
      child: Container(
        height: 60,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: borderColor, width: 1)),
        ),
        child: Row(
          children: [
            Tooltip(
              message: 'Trang chủ',
              child: InkWell(
                onTap: () => _selectTab(0),
                borderRadius: BorderRadius.circular(10),
                child: Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: activeColor,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(
                    Icons.home_rounded,
                    size: 21,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 20),
            Expanded(
              child: widget.onTabChanged != null
                  ? Text(
                      _activeTabIndex == 6
                          ? 'Tài liệu & Sách PDF'
                          : _activeTabIndex == 5
                          ? 'Hồ sơ cá nhân'
                          : _labels[_activeTabIndex.clamp(
                              0,
                              _labels.length - 1,
                            )],
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: TeacherUiStyle.textMain(context),
                      ),
                    )
                  : SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: List.generate(_labels.length, (index) {
                          final selected = _activeTabIndex == index;
                          final isMore = index == _labels.length - 1;
                          return InkWell(
                            onTap: () => _selectTab(index),
                            borderRadius: BorderRadius.circular(8),
                            child: Container(
                              height: 60,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                              ),
                              decoration: BoxDecoration(
                                border: Border(
                                  bottom: BorderSide(
                                    color: selected
                                        ? activeColor
                                        : Colors.transparent,
                                    width: 2.5,
                                  ),
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    _labels[index],
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: selected
                                          ? FontWeight.w700
                                          : FontWeight.w500,
                                      color: selected
                                          ? activeColor
                                          : idleTextColor,
                                    ),
                                  ),
                                  if (isMore) ...[
                                    const SizedBox(width: 2),
                                    Icon(
                                      Icons.keyboard_arrow_down_rounded,
                                      size: 18,
                                      color: selected
                                          ? activeColor
                                          : idleTextColor,
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          );
                        }),
                      ),
                    ),
            ),
            const SizedBox(width: 12),
            InkWell(
              onTap: () => _selectTab(1),
              borderRadius: BorderRadius.circular(20),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 7,
                ),
                decoration: BoxDecoration(
                  color: isDark ? activeColor.withValues(alpha: 0.16) : blueBg,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: activeColor.withValues(alpha: 0.22),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.group_outlined, size: 16, color: activeColor),
                    const SizedBox(width: 6),
                    Text(
                      widget.pendingLeaveCount > 0
                          ? '${widget.pendingLeaveCount} đơn, ${_displayClassName(_activeAttendanceClass)}'
                          : contextLabel,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: activeColor,
                      ),
                    ),
                    const SizedBox(width: 2),
                    Icon(
                      Icons.keyboard_arrow_down_rounded,
                      size: 16,
                      color: activeColor,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 8),
            _buildNotificationPopoverButton(
              context,
              isDark: isDark,
              activeColor: activeColor,
              idleTextColor: idleTextColor,
            ),
            if (widget.onOpenAppearanceSettings != null)
              IconButton(
                tooltip: 'Giao diện & Màu sắc',
                onPressed: widget.onOpenAppearanceSettings,
                icon: Icon(
                  Icons.fullscreen_rounded,
                  color: idleTextColor,
                  size: 22,
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildNotificationPopoverButton(
    BuildContext context, {
    required bool isDark,
    required Color activeColor,
    required Color idleTextColor,
  }) {
    final totalBadge =
        widget.pendingLeaveCount + (widget.pendingGradeCount ?? 0);
    final textMain = TeacherUiStyle.textMain(context);
    final textSub = TeacherUiStyle.textSub(context);
    final cardBg = TeacherUiStyle.cardBg(context);
    final border = isDark ? Colors.white12 : const Color(0xFFE2E8F0);

    return PopupMenuButton<String>(
      key: const Key('teacher_web_notification_bell'),
      tooltip: 'Thông báo & Nhắc việc',
      offset: const Offset(0, 48),
      elevation: 10,
      color: cardBg,
      surfaceTintColor: Colors.transparent,
      constraints: const BoxConstraints(minWidth: 340, maxWidth: 380),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: border),
      ),
      icon: totalBadge > 0
          ? Badge.count(
              count: totalBadge,
              backgroundColor: const Color(0xFFDC2626),
              child: Icon(
                Icons.notifications_none_rounded,
                color: idleTextColor,
                size: 22,
              ),
            )
          : Icon(
              Icons.notifications_none_rounded,
              color: idleTextColor,
              size: 22,
            ),
      onSelected: (value) {
        switch (value) {
          case 'leave':
          case 'all_leave':
            _open(const TeacherLeaveApprovalScreen());
            break;
          case 'grade':
            _open(const TeacherHomeworkListScreen());
            break;
          case 'schedule':
            _openTimetable();
            break;
        }
      },
      itemBuilder: (ctx) => [
        PopupMenuItem<String>(
          enabled: false,
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: Row(
            children: [
              Icon(
                Icons.notifications_active_outlined,
                size: 18,
                color: activeColor,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Thông báo & Nhắc việc',
                  style: TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                    color: textMain,
                  ),
                ),
              ),
              if (totalBadge > 0)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: activeColor.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    '$totalBadge mới',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: activeColor,
                    ),
                  ),
                ),
            ],
          ),
        ),
        const PopupMenuDivider(height: 1),
        PopupMenuItem<String>(
          value: 'leave',
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: _buildPopoverRow(
            icon: Icons.event_note_rounded,
            accent: const Color(0xFFDC2626),
            title: 'Đơn xin nghỉ phép',
            subtitle: widget.pendingLeaveCount > 0
                ? 'Có ${widget.pendingLeaveCount} đơn đang chờ giáo viên duyệt'
                : 'Không có đơn xin nghỉ mới',
            textMain: textMain,
            textSub: textSub,
          ),
        ),
        PopupMenuItem<String>(
          value: 'grade',
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: _buildPopoverRow(
            icon: Icons.assignment_turned_in_outlined,
            accent: const Color(0xFFEA580C),
            title: 'Bài tập & Chấm điểm',
            subtitle: widget.pendingGradeCount == null
                ? 'Chưa có số liệu bài chờ chấm'
                : (widget.pendingGradeCount! > 0
                      ? 'Có ${widget.pendingGradeCount} bài nộp đang chờ chấm'
                      : 'Tất cả bài nộp đã được xử lý'),
            textMain: textMain,
            textSub: textSub,
          ),
        ),
        PopupMenuItem<String>(
          value: 'schedule',
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: _buildPopoverRow(
            icon: Icons.schedule_rounded,
            accent: const Color(0xFF2563EB),
            title: 'Lịch dạy hôm nay',
            subtitle: widget.todayLessons == null
                ? 'Chưa có dữ liệu lịch dạy hôm nay'
                : (widget.todayLessons!.isNotEmpty
                      ? 'Hôm nay có ${widget.todayLessons!.length} tiết giảng dạy'
                      : 'Hôm nay không có tiết dạy'),
            textMain: textMain,
            textSub: textSub,
          ),
        ),
        const PopupMenuDivider(height: 1),
        PopupMenuItem<String>(
          value: 'all_leave',
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Center(
            child: Text(
              'Xem tất cả đơn nghỉ phép →',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: activeColor,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildPopoverRow({
    required IconData icon,
    required Color accent,
    required String title,
    required String subtitle,
    required Color textMain,
    required Color textSub,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            color: accent.withValues(alpha: 0.12),
            shape: BoxShape.circle,
          ),
          child: Icon(icon, size: 18, color: accent),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                title,
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  color: textMain,
                ),
              ),
              const SizedBox(height: 2),
              Text(subtitle, style: TextStyle(fontSize: 12, color: textSub)),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildTabBody() {
    switch (_activeTabIndex) {
      case 1:
        return _buildClassTab();
      case 2:
        return _buildAttendanceTab();
      case 3:
        return _buildHomeworkTab();
      case 4:
        return _buildMoreTab();
      case 5:
        return ProfileScreen(
          key: ValueKey('teacher_profile_${widget.syncVersion}'),
          embedded: true,
        );
      case 6:
        // Không gắn syncVersion key cho TeacherMaterialsScreen để tránh hủy
        // trạng thái upload/form dở dang khi người dùng bấm Đồng bộ dữ liệu.
        return TeacherMaterialsScreen(
          embedded: true,
          refreshVersion: widget.materialsRefreshVersion,
        );
      case 7:
        if (widget.themeManager != null) {
          final isDesktop = ResponsiveWebFrame.isDesktop(context);
          final view = RepaintBoundary(
            child: AppearanceSettingsView(
              key: const Key('teacher_web_appearance_inline'),
              themeManager: widget.themeManager!,
              embedded: true,
            ),
          );
          if (isDesktop) {
            return view;
          }
          return SingleChildScrollView(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.only(left: 44, bottom: 10),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: FilledButton.tonalIcon(
                      key: const Key('teacher_mobile_appearance_back_btn'),
                      onPressed:
                          widget.onExitAppearance ??
                          () => widget.onTabChanged?.call(0),
                      icon: const Icon(Icons.arrow_back_rounded, size: 18),
                      label: const Text('Quay lại'),
                    ),
                  ),
                ),
                view,
              ],
            ),
          );
        }
        return _buildHomeTab();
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
    final textSub = TeacherUiStyle.textSub(context);
    final primary = TeacherUiStyle.primary(context);
    final isWideWeb = ResponsiveWebFrame.isDesktop(context);

    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth;
        final cols = _gridCrossAxisCount(w);
        final ratio = _gridAspectRatio(w);
        return SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _staggeredBlock(
                tabIndex: 0,
                itemIndex: 0,
                child: TeacherIdentityCard(
                  teacherName: widget.teacherName,
                  teacherId: widget.teacherId,
                  schoolName: widget.schoolName,
                  assignedClass: assignedClass,
                  assignedSubjects: widget.assignedSubjects,
                  pendingLeaveCount: widget.pendingLeaveCount,
                  todayLessonCount: widget.todayLessons?.length ?? 0,
                  onTapSettings: widget.onOpenAppearanceSettings,
                ),
              ),
              if (widget.todayLessons == null) ...[
                const SizedBox(height: 16),
                _staggeredBlock(
                  tabIndex: 0,
                  itemIndex: 1,
                  child: _sectionCard(
                    icon: Icons.schedule_rounded,
                    title: 'Lịch dạy hôm nay',
                    value: 'Chưa có dữ liệu',
                  ),
                ),
              ] else if (widget.todayLessons!.isNotEmpty) ...[
                const SizedBox(height: 20),
                _staggeredBlock(
                  tabIndex: 0,
                  itemIndex: 1,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (isWideWeb)
                        Row(
                          children: [
                            Container(
                              width: 28,
                              height: 28,
                              decoration: const BoxDecoration(
                                color: Color(0xFF2563EB),
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.schedule,
                                size: 16,
                                color: Colors.white,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              'Lịch dạy hôm nay',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w700,
                                color: textMain,
                              ),
                            ),
                            const Spacer(),
                            TextButton(
                              onPressed: _openTimetable,
                              child: const Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    'Xem tất cả',
                                    style: TextStyle(
                                      color: Color(0xFF2563EB),
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  SizedBox(width: 4),
                                  Icon(
                                    Icons.arrow_forward,
                                    size: 16,
                                    color: Color(0xFF2563EB),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        )
                      else
                        Text(
                          'Lịch dạy hôm nay',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            color: textMain,
                          ),
                        ),
                      const SizedBox(height: 10),
                      if (isWideWeb)
                        Column(
                          children: [
                            for (
                              int i = 0;
                              i < widget.todayLessons!.length;
                              i++
                            )
                              _buildWebLessonCard(
                                context,
                                widget.todayLessons![i],
                                i,
                                primary: primary,
                                textMain: textMain,
                                textSub: textSub,
                              ),
                          ],
                        )
                      else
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
                              for (
                                int i = 0;
                                i < widget.todayLessons!.length;
                                i++
                              )
                                LessonRow(
                                  lessonIndex:
                                      int.tryParse(
                                        widget.todayLessons![i]['period'] ?? '',
                                      ) ??
                                      (i + 1),
                                  subject:
                                      widget.todayLessons![i]['subject'] ?? '',
                                  time: widget.todayLessons![i]['time'] ?? '',
                                  teacher:
                                      widget.todayLessons![i]['className'] ??
                                      '',
                                  room: widget.todayLessons![i]['room'] ?? '',
                                  isCompact: true,
                                  hasDivider:
                                      i < widget.todayLessons!.length - 1,
                                ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 24),
              _staggeredBlock(
                tabIndex: 0,
                itemIndex: 2,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        if (isWideWeb) ...[
                          Icon(Icons.bolt_rounded, size: 20, color: primary),
                          const SizedBox(width: 6),
                        ],
                        Text(
                          'Thao tác nhanh',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            color: textMain,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    if (isWideWeb)
                      GridView.count(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        crossAxisCount: w >= 960 ? 3 : 2,
                        crossAxisSpacing: 14,
                        mainAxisSpacing: 14,
                        childAspectRatio: 3.1,
                        children: [
                          _webActionCard(
                            'Điểm danh',
                            'Quản lý điểm danh học sinh',
                            Icons.how_to_reg_rounded,
                            () => _openAttendanceFor(assignedClass),
                            accent: const Color(0xFF2563EB),
                            iconBg: const Color(0xFFEFF6FF),
                          ),
                          _webActionCard(
                            'Nhập điểm',
                            'Nhập và quản lý điểm',
                            Icons.edit_rounded,
                            _openUploadMarks,
                            accent: const Color(0xFF7C3AED),
                            iconBg: const Color(0xFFF5F3FF),
                          ),
                          _webActionCard(
                            'Thời khóa biểu',
                            'Xem thời khóa biểu lớp',
                            Icons.schedule_rounded,
                            _openTimetable,
                            accent: const Color(0xFF16A34A),
                            iconBg: const Color(0xFFECFDF5),
                          ),
                          _webActionCard(
                            'Bài tập & LMS',
                            'Giao bài và quản lý bài tập',
                            Icons.laptop_chromebook_rounded,
                            () => _open(const TeacherHomeworkListScreen()),
                            accent: const Color(0xFFEA580C),
                            iconBg: const Color(0xFFFFF7ED),
                          ),
                          _webActionCard(
                            'Duyệt đơn nghỉ',
                            'Xử lý đơn xin nghỉ',
                            Icons.event_note_rounded,
                            () => _open(const TeacherLeaveApprovalScreen()),
                            accent: const Color(0xFFDC2626),
                            iconBg: const Color(0xFFFEF2F2),
                            badgeCount: widget.pendingLeaveCount,
                          ),
                          _webActionCard(
                            'Hồ sơ cá nhân',
                            'Xem và chỉnh sửa thông tin',
                            Icons.people_alt_rounded,
                            () => widget.onTabChanged != null
                                ? _selectTab(5)
                                : _open(const ProfileScreen()),
                            accent: const Color(0xFF0D9488),
                            iconBg: const Color(0xFFF0FDFA),
                          ),
                        ],
                      )
                    else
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

  Widget _buildTabSectionTitle(String title, Color textMain) {
    final isDesktop = ResponsiveWebFrame.isDesktop(context);
    return Padding(
      padding: EdgeInsets.only(left: isDesktop ? 0 : 42),
      child: Text(
        title,
        style: TextStyle(
          fontSize: 20,
          fontWeight: FontWeight.w700,
          color: textMain,
        ),
      ),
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
          _staggeredBlock(
            tabIndex: 1,
            itemIndex: 0,
            child: _buildTabSectionTitle('Lớp của tôi', textMain),
          ),
          const SizedBox(height: 12),
          _staggeredBlock(
            tabIndex: 1,
            itemIndex: 1,
            child: _sectionCard(
              icon: Icons.school_outlined,
              title: 'Lớp chủ nhiệm',
              value: assignedClass == null
                  ? 'Chưa phân công lớp chủ nhiệm'
                  : '${assignedClass.name} · ${EducationLevelHelper.getShortTitle(level)}',
            ),
          ),
          const SizedBox(height: 10),
          if (_availableClasses.length > 1) ...[
            _staggeredBlock(
              tabIndex: 1,
              itemIndex: 2,
              child: _sectionCard(
                icon: Icons.groups_outlined,
                title: 'Các lớp phụ trách giảng dạy',
                value: _availableClasses.map(_displayClassName).join(', '),
              ),
            ),
            const SizedBox(height: 10),
          ],
          _staggeredBlock(
            tabIndex: 1,
            itemIndex: 3,
            child: _sectionCard(
              icon: Icons.book_outlined,
              title: 'Môn đang giảng dạy',
              value: widget.assignedSubjects.isEmpty
                  ? 'Chưa có môn phân công'
                  : widget.assignedSubjects.join(', '),
            ),
          ),
          const SizedBox(height: 10),
          _staggeredBlock(
            tabIndex: 1,
            itemIndex: 4,
            child: _sectionCard(
              icon: Icons.schedule,
              title: 'Thời khóa biểu',
              value: timetable.isEmpty
                  ? 'Chưa có thời khóa biểu'
                  : timetable.entries
                        .map((e) => '${e.key}: ${e.value.join(', ')}')
                        .join('\n'),
            ),
          ),
          const SizedBox(height: 12),
          _staggeredBlock(
            tabIndex: 1,
            itemIndex: 5,
            child: _outlineButton('Xem thời khóa biểu đầy đủ', _openTimetable),
          ),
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
          _staggeredBlock(
            tabIndex: 2,
            itemIndex: 0,
            child: _buildTabSectionTitle('Điểm danh lớp học', textMain),
          ),
          const SizedBox(height: 12),
          if (classes.length > 1) ...[
            _staggeredBlock(
              tabIndex: 2,
              itemIndex: 1,
              child: Wrap(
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
            ),
            const SizedBox(height: 12),
          ],
          _staggeredBlock(
            tabIndex: 2,
            itemIndex: 2,
            child: _sectionCard(
              icon: Icons.how_to_reg,
              title: activeClass == null
                  ? 'Chưa có lớp được phân công'
                  : _displayClassName(activeClass),
              value:
                  'Theo dõi chuyên cần và ghi nhận trạng thái từng học sinh.',
            ),
          ),
          const SizedBox(height: 12),
          _staggeredBlock(
            tabIndex: 2,
            itemIndex: 3,
            child: _outlineButton(
              'Mở trang điểm danh',
              () => _openAttendanceFor(activeClass),
            ),
          ),
          const SizedBox(height: 10),
          _staggeredBlock(
            tabIndex: 2,
            itemIndex: 4,
            child: _outlineButton(
              'Duyệt đơn xin nghỉ phép (${widget.pendingLeaveCount})',
              () => _open(const TeacherLeaveApprovalScreen()),
            ),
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
          _staggeredBlock(
            tabIndex: 3,
            itemIndex: 0,
            child: _buildTabSectionTitle('Kho bài tập giáo viên', textMain),
          ),
          const SizedBox(height: 12),
          _staggeredBlock(
            tabIndex: 3,
            itemIndex: 1,
            child: _sectionCard(
              icon: Icons.menu_book_outlined,
              title: 'Soạn bài & giao bài',
              value: widget.pendingGradeCount == null
                  ? 'Quản lý bài tập đã giao (chưa có số liệu bài chờ chấm).'
                  : (widget.pendingGradeCount! > 0
                        ? 'Quản lý bài tập đã giao và ${widget.pendingGradeCount} bài nộp chờ chấm.'
                        : 'Quản lý bài tập đã giao và bài nộp của học sinh.'),
            ),
          ),
          const SizedBox(height: 12),
          _staggeredBlock(
            tabIndex: 3,
            itemIndex: 2,
            child: _outlineButton(
              'Mở kho bài tập',
              () => _open(const TeacherHomeworkListScreen()),
            ),
          ),
          const SizedBox(height: 10),
          _staggeredBlock(
            tabIndex: 3,
            itemIndex: 3,
            child: _outlineButton('Nhập điểm', _openUploadMarks),
          ),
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
              _staggeredBlock(
                tabIndex: 4,
                itemIndex: 0,
                child: _buildTabSectionTitle('Tiện ích giáo viên', textMain),
              ),
              const SizedBox(height: 12),
              _staggeredBlock(
                tabIndex: 4,
                itemIndex: 1,
                child: GridView.count(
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
                    _actionTile(
                      'Thời khóa biểu',
                      Icons.schedule,
                      _openTimetable,
                    ),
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

  Widget _buildWebLessonCard(
    BuildContext context,
    Map<String, String> lesson,
    int index, {
    required Color primary,
    required Color textMain,
    required Color textSub,
  }) {
    final period = lesson['period'] ?? '${index + 1}';
    final time = lesson['time'] ?? '';
    final subject = lesson['subject'] ?? '';
    final className = lesson['className'] ?? '';
    final room = lesson['room'] ?? '';
    final subtitle = [
      if (className.isNotEmpty) className,
      if (room.isNotEmpty) room,
    ].join(' | ');

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: TeacherUiStyle.cardBg(context),
        border: Border.all(
          color: TeacherUiStyle.cardBorder(context),
          width: AppColors.cardBorderWidth,
        ),
        borderRadius: BorderRadius.circular(14),
        boxShadow: [
          BoxShadow(
            color: primary.withValues(alpha: 0.04),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
            decoration: BoxDecoration(
              color: primary.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              time.isNotEmpty ? time : 'Tiết $period',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: primary,
              ),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  subject,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: textMain,
                  ),
                ),
                if (subtitle.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: TextStyle(fontSize: 12.5, color: textSub),
                  ),
                ],
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: primary.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Text(
              'Tiết $period',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: primary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _webActionCard(
    String title,
    String subtitle,
    IconData icon,
    VoidCallback onTap, {
    required Color accent,
    required Color iconBg,
    int badgeCount = 0,
  }) {
    final cardBg = TeacherUiStyle.cardBg(context);
    final isDark = TeacherUiStyle.isDark(context);
    final textMain = TeacherUiStyle.textMain(context);
    final textSub = TeacherUiStyle.textSub(context);

    return Material(
      color: cardBg,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(
            border: Border.all(
              color: TeacherUiStyle.cardBorder(context),
              width: AppColors.cardBorderWidth,
            ),
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: isDark ? 0.12 : 0.03),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: isDark ? accent.withValues(alpha: 0.18) : iconBg,
                  shape: BoxShape.circle,
                ),
                child: badgeCount > 0
                    ? Badge.count(
                        count: badgeCount,
                        backgroundColor: accent,
                        child: Icon(icon, size: 22, color: accent),
                      )
                    : Icon(icon, size: 22, color: accent),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                        color: textMain,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 12, color: textSub),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.chevron_right_rounded,
                color: isDark ? textSub : const Color(0xFF94A3B8),
                size: 22,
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
