import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:ashadeep/core/config/feature_flags.dart';
import 'package:ashadeep/core/enums/education_level.dart';
import 'package:ashadeep/core/services/auth_service.dart';
import 'package:ashadeep/core/services/school_class_service.dart';
import 'package:ashadeep/core/services/teacher_portal_service.dart';
import 'package:ashadeep/core/theme/app_colors.dart';
import 'package:ashadeep/core/theme/theme_manager.dart';
import 'package:ashadeep/core/widgets/app_portal_drawer.dart';
import 'package:ashadeep/core/widgets/app_shell.dart';
import 'package:ashadeep/core/widgets/demo_mode_banner.dart';
import 'package:ashadeep/core/widgets/responsive_web_frame.dart';
import 'package:ashadeep/features/teacher/widgets/teacher_collapsible_sidebar.dart';
import 'package:ashadeep/features/teacher/widgets/teacher_dashboard_tabs.dart';
import 'package:ashadeep/features/teacher/widgets/teacher_identity_card.dart';
import 'package:ashadeep/core/models/school_class.dart';
import 'package:ashadeep/features/auth/screens/login_screen.dart';
import 'package:ashadeep/features/profile/screens/profile_screen.dart';
import 'package:ashadeep/features/teacher/screens/teacher_homework_list_screen.dart';
import 'package:ashadeep/features/teacher/screens/teacher_leave_approval_screen.dart';
import 'package:ashadeep/features/teacher/screens/teacher_materials_screen.dart';
import 'package:ashadeep/features/teacher/screens/timetable_screen.dart';

class TeacherDashboardScreen extends StatefulWidget {
  final String teacherId;
  final String teacherName;

  static const String demoTeacherId = 'GV-DEMO';
  static const String demoTeacherName = 'Lê Thu Hà';

  const TeacherDashboardScreen({
    super.key,
    this.teacherId = '',
    this.teacherName = '',
  });

  String get resolvedTeacherId {
    final id = teacherId.trim();
    if (id.isNotEmpty) return id;
    return FeatureFlags.useDemoFallback ? demoTeacherId : '';
  }

  String get resolvedTeacherName {
    final name = teacherName.trim();
    if (name.isNotEmpty) return name;
    return FeatureFlags.useDemoFallback ? demoTeacherName : 'Giáo viên';
  }

  @override
  State<TeacherDashboardScreen> createState() => _TeacherDashboardScreenState();
}

class _TeacherDashboardScreenState extends State<TeacherDashboardScreen> {
  final _portalService = TeacherPortalService();

  SchoolClass? _assignedClass;
  List<SchoolClass> _teachingClasses = [];
  List<String> _assignedSubjects = [];
  List<Map<String, String>> _todayLessons = [];
  String _displayName = '';
  String _resolvedTeacherId = '';
  String _schoolName = '';
  int _pendingLeaveCount = 0;
  int _pendingGradeCount = 0;
  int _selectedTabIndex = 0;
  DateTime? _lastPressedAt;

  @override
  void initState() {
    super.initState();
    _displayName = widget.resolvedTeacherName;
    _resolvedTeacherId = widget.resolvedTeacherId;
    _initSyncDefaults();
    _loadTeacherDataAsync();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      Future.microtask(() {
        if (!mounted) return;
        final tm = _tryReadThemeManager(listen: false);
        if (tm != null) {
          final level = EducationLevelHelper.fromGrade(_assignedClass?.grade);
          if (tm.educationLevel != level) {
            tm.setEducationLevel(level);
          }
        }
      });
    });
  }

  ThemeManager? _tryReadThemeManager({bool listen = true}) {
    try {
      return Provider.of<ThemeManager>(context, listen: listen);
    } catch (_) {
      return null;
    }
  }

  /// Nạp đồng bộ trạng thái ban đầu cho cache cục bộ / Demo Mode để render ngay khung đầu tiên.
  void _initSyncDefaults() {
    final classService = ClassService();
    final teacherId = widget.resolvedTeacherId;
    final teacherName = widget.resolvedTeacherName;

    _assignedClass = classService.getClassByClassTeacherId(teacherId);
    if (_assignedClass == null && FeatureFlags.useDemoFallback) {
      _assignedClass = SchoolClass(
        id: '301',
        grade: '3',
        section: 'A',
        classTeacherId: teacherId,
        classTeacherName: teacherName,
        subjects: const ['Toán', 'Tiếng Việt', 'Đạo đức'],
        subjectTeachers: {
          'Toán': teacherName,
          'Tiếng Việt': teacherName,
          'Đạo đức': teacherName,
        },
        timetable: const {
          'Thứ 2': ['Toán', 'Tiếng Việt', 'Đạo đức'],
          'Thứ 3': ['Đạo đức', 'Toán'],
        },
      );
      _teachingClasses = [_assignedClass!];
      _pendingLeaveCount = 2;
      _pendingGradeCount = 4;
      _schoolName = 'Trường Tiểu học Đại Việt';
    }

    final schedule = classService.getTeacherSchedule(teacherName);
    final subjectSet = <String>{};
    for (final slot in schedule) {
      subjectSet.add('${slot['subject']} (${slot['class']})');
    }
    if (subjectSet.isEmpty && FeatureFlags.useDemoFallback) {
      subjectSet.addAll(const [
        'Toán (3-A)',
        'Tiếng Việt (3-A)',
        'Đạo đức (3-A)',
      ]);
    }
    _assignedSubjects = subjectSet.toList();
  }

  Future<void> _loadTeacherDataAsync() async {
    final ctx = await _portalService.fetchTeacherContext(
      teacherId: widget.resolvedTeacherId,
      teacherName: widget.resolvedTeacherName,
    );
    if (!mounted) return;

    setState(() {
      if (widget.teacherName.trim().isEmpty && ctx.isDemo) {
        // Giữ tên ngắn chuẩn widget test nếu caller không truyền tên riêng
        _displayName = widget.resolvedTeacherName;
      } else {
        _displayName = ctx.teacherName;
      }
      if (ctx.teacherId.isNotEmpty) {
        _resolvedTeacherId = ctx.teacherId;
      }
      _schoolName = ctx.schoolName;
      if (ctx.assignedClass != null) {
        _assignedClass = ctx.assignedClass;
      }
      if (ctx.teachingClasses.isNotEmpty) {
        _teachingClasses = ctx.teachingClasses;
      }
      if (ctx.assignedSubjects.isNotEmpty) {
        _assignedSubjects = ctx.assignedSubjects;
      }
      _todayLessons = ctx.todayLessons;
      _pendingLeaveCount = ctx.pendingLeaveCount;
      _pendingGradeCount = ctx.pendingGradeCount;
    });

    final tm = _tryReadThemeManager(listen: false);
    if (tm != null && _assignedClass != null) {
      final level = EducationLevelHelper.fromGrade(_assignedClass?.grade);
      if (tm.educationLevel != level) {
        tm.setEducationLevel(level);
      }
    }
  }

  Future<void> _logout() async {
    await AuthService().logout();
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (context) => const LoginScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final themeManager = _tryReadThemeManager(listen: true);
    final isDark = TeacherUiStyle.isDark(context);
    final isDesktop = ResponsiveWebFrame.isDesktop(context);
    final totalNotificationBadge = _pendingLeaveCount + _pendingGradeCount;
    final bgImagePath =
        themeManager?.bgImagePath ?? ThemeManager.paperBackdropKey;

    final scaffold = LayoutBuilder(
      builder: (context, constraints) {
        final isUltraNarrow = constraints.maxWidth < 260;
        return Scaffold(
          backgroundColor: themeManager != null
              ? Colors.transparent
              : (isDark
                    ? Theme.of(context).scaffoldBackgroundColor
                    : AppColors.background),
          drawer: isDesktop ? null : _buildTeacherDrawer(themeManager),
          appBar: isDesktop
              ? null
              : AppBar(
                  automaticallyImplyLeading: !isUltraNarrow,
                  title: isUltraNarrow
                      ? null
                      : const Text(
                          'Bảng điều khiển giáo viên',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                  elevation: 0,
                  backgroundColor: TeacherUiStyle.cardBg(context),
                  foregroundColor: TeacherUiStyle.textMain(context),
                  actions: isUltraNarrow
                      ? const []
                      : [
                          IconButton(
                            key: const Key('teacher_mobile_notification_bell'),
                            tooltip: 'Thông báo & Nhắc việc',
                            onPressed: _showMobileNotificationsSheet,
                            icon: totalNotificationBadge > 0
                                ? Badge.count(
                                    count: totalNotificationBadge,
                                    backgroundColor: AppColors.error,
                                    child: const Icon(
                                      Icons.notifications_none_rounded,
                                    ),
                                  )
                                : const Icon(Icons.notifications_none_rounded),
                          ),
                          if (themeManager != null)
                            IconButton(
                              icon: const Icon(Icons.palette_outlined),
                              tooltip: 'Giao diện & Màu sắc',
                              onPressed: _showAppearanceBottomSheet,
                            ),
                          IconButton(
                            icon: const Icon(Icons.logout),
                            tooltip: 'Đăng xuất',
                            onPressed: _logout,
                          ),
                        ],
                ),
      body: SafeArea(
        child: Column(
          children: [
            const DemoModeBanner(),
            Expanded(
              child: TeacherDashboardTabs(
                teacherId: _resolvedTeacherId.isNotEmpty
                    ? _resolvedTeacherId
                    : widget.resolvedTeacherId,
                teacherName: _displayName.isNotEmpty
                    ? _displayName
                    : widget.resolvedTeacherName,
                schoolName: _schoolName,
                assignedClass: _assignedClass,
                teachingClasses: _teachingClasses,
                assignedSubjects: _assignedSubjects,
                todayLessons: _todayLessons,
                pendingLeaveCount: _pendingLeaveCount,
                pendingGradeCount: _pendingGradeCount,
                onRefresh: _loadTeacherDataAsync,
                selectedIndex: _selectedTabIndex,
                onTabChanged: (idx) => setState(() => _selectedTabIndex = idx),
                onOpenAppearanceSettings: themeManager != null
                    ? _showAppearanceBottomSheet
                    : null,
              ),
            ),
          ],
        ),
      ),
    );
      },
    );

    final Widget desktopOrMobileBody = isDesktop
        ? Row(
            children: [
              _buildTeacherDrawer(themeManager, docked: true),
              Expanded(child: scaffold),
            ],
          )
        : scaffold;

    final Widget themedBody = themeManager != null
        ? Stack(
            children: [
              Positioned.fill(
                child: AppThemedBackdrop(
                  bgImagePath: bgImagePath,
                  blur: true,
                  lightOverlayAlpha: 0.14,
                  darkOverlayAlpha: 0.72,
                ),
              ),
              desktopOrMobileBody,
            ],
          )
        : desktopOrMobileBody;

    final Widget responsiveContent = TeacherUiStyle.wrapWebFrame(
      context,
      themedBody,
    );

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (bool didPop, dynamic result) {
        if (didPop) return;
        final now = DateTime.now();
        const maxDuration = Duration(seconds: 2);
        final isWarning =
            _lastPressedAt == null ||
            now.difference(_lastPressedAt!) > maxDuration;

        if (isWarning) {
          _lastPressedAt = DateTime.now();
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Nhấn quay lại lần nữa để thoát'),
              duration: Duration(seconds: 2),
            ),
          );
        } else {
          const platform = MethodChannel('com.school.backend/appRetain');
          try {
            platform.invokeMethod('sendToBackground');
          } catch (_) {
            SystemNavigator.pop();
          }
        }
      },
      child: responsiveContent,
    );
  }

  Widget _buildTeacherDrawer(ThemeManager? themeManager, {bool docked = false}) {
    final name = _displayName.isNotEmpty
        ? _displayName
        : widget.resolvedTeacherName;
    final classText = _assignedClass != null
        ? 'GVCN lớp ${_assignedClass!.name}'
        : 'Giáo viên bộ môn';
    final resolvedId = _resolvedTeacherId.isNotEmpty
        ? _resolvedTeacherId
        : (widget.resolvedTeacherId.isEmpty ? 'N/A' : widget.resolvedTeacherId);
    final primary = TeacherUiStyle.primary(context);
    final itemStyle = docked
        ? AppPortalDrawerStyle.shell
        : AppPortalDrawerStyle.classic;

    void closeDrawerIfModal() {
      if (!docked && Navigator.of(context).canPop()) {
        Navigator.of(context).pop();
      }
    }

    if (docked) {
      return TeacherCollapsibleSidebar(
        teacherName: name,
        teacherSubtitle: 'Mã GV: $resolvedId • $classText',
        selectedTabIndex: _selectedTabIndex,
        themeManager: themeManager,
        onSelectTab: (idx) => setState(() => _selectedTabIndex = idx),
        onOpenAppearance: _showAppearanceBottomSheet,
        onSyncData: _loadTeacherDataAsync,
        onLogout: _logout,
      );
    }

    return AppPortalDrawer(
      key: docked ? const Key('teacher_pinned_sidebar') : null,
      style: itemStyle,
      docked: docked,
      accountName: name,
      accountSubtitle: 'Mã GV: $resolvedId • $classText',
      avatarIcon: Icons.school,
      menuItems: [
        if (themeManager != null)
          SwitchListTile(
            value: themeManager.isDark,
            onChanged: (_) => themeManager.toggleTheme(),
            secondary: Icon(
              themeManager.isDark ? Icons.dark_mode : Icons.light_mode,
              color: primary,
            ),
            title: const Text('Chế độ Tối (Dark Mode)'),
          ),
        AppPortalDrawerItem(
          style: itemStyle,
          icon: Icons.palette_outlined,
          title: 'Giao diện & Màu sắc',
          subtitle: 'Hình nền, màu chữ hiển thị',
          onTap: () {
            closeDrawerIfModal();
            _showAppearanceBottomSheet();
          },
        ),
        AppPortalDrawerItem(
          style: itemStyle,
          icon: Icons.person_outline,
          title: 'Hồ sơ cá nhân',
          onTap: () {
            closeDrawerIfModal();
            Navigator.of(
              context,
            ).push(MaterialPageRoute(builder: (_) => const ProfileScreen()));
          },
        ),
        AppPortalDrawerItem(
          style: itemStyle,
          icon: Icons.menu_book_outlined,
          title: 'Tài liệu & Sách PDF',
          subtitle: 'Tải lên & quản lý học liệu',
          onTap: () {
            closeDrawerIfModal();
            Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const TeacherMaterialsScreen()),
            );
          },
        ),
        AppPortalDrawerItem(
          style: itemStyle,
          icon: Icons.sync_outlined,
          title: 'Đồng bộ dữ liệu',
          onTap: () {
            closeDrawerIfModal();
            _loadTeacherDataAsync();
          },
        ),
      ],
      logoutLabel: 'Đăng xuất tài khoản',
      onLogout: () {
        closeDrawerIfModal();
        _logout();
      },
    );
  }

  void _showAppearanceBottomSheet() {
    final themeManager = _tryReadThemeManager(listen: false);
    if (themeManager == null) return;
    final isDesktop = ResponsiveWebFrame.isDesktop(context);

    if (isDesktop) {
      showDialog<void>(
        context: context,
        builder: (ctx) => Dialog(
          key: const Key('teacher_web_appearance_dialog'),
          backgroundColor: Colors.transparent,
          insetPadding: const EdgeInsets.symmetric(
            horizontal: 24,
            vertical: 24,
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640, maxHeight: 580),
            child: StatefulBuilder(
              builder: (ctx, setSheetState) => _buildAppearancePickerSurface(
                ctx,
                setSheetState,
                themeManager,
                isDesktopDialog: true,
              ),
            ),
          ),
        ),
      );
      return;
    }

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => _buildAppearancePickerSurface(
          ctx,
          setSheetState,
          themeManager,
          isDesktopDialog: false,
        ),
      ),
    );
  }

  Widget _buildAppearancePickerSurface(
    BuildContext ctx,
    StateSetter setSheetState,
    ThemeManager themeManager, {
    required bool isDesktopDialog,
  }) {
    final currentMode = themeManager.textColorMode;
    final currentBg = themeManager.bgImagePath;
    final bg = TeacherUiStyle.cardBg(ctx);
    final textMain = TeacherUiStyle.textMain(ctx);
    final textSub = TeacherUiStyle.textSub(ctx);
    final primary = TeacherUiStyle.primary(ctx);

    return Material(
      color: bg,
      borderRadius: isDesktopDialog
          ? BorderRadius.circular(20)
          : const BorderRadius.vertical(top: Radius.circular(16)),
      clipBehavior: Clip.antiAlias,
      child: SafeArea(
        top: false,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: isDesktopDialog
                ? 580
                : MediaQuery.of(ctx).size.height * 0.85,
          ),
          child: Padding(
            padding: EdgeInsets.all(isDesktopDialog ? 22 : 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.palette_outlined, color: primary),
                        const SizedBox(width: 8),
                        Text(
                          'Giao diện & Cá nhân hóa',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: textMain,
                          ),
                        ),
                      ],
                    ),
                    IconButton(
                      icon: Icon(Icons.close, color: textSub),
                      onPressed: () => Navigator.of(ctx).pop(),
                    ),
                  ],
                ),
                const Divider(),
                Expanded(
                  child: ListView(
                    children: [
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(
                          'Chế độ Tối (Dark Mode)',
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            color: textMain,
                          ),
                        ),
                        value: themeManager.isDark,
                        onChanged: (_) async {
                          await themeManager.toggleTheme();
                          setSheetState(() {});
                        },
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'MÀU CHỮ GIAO DIỆN',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: textSub,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          _colorChip(
                            label: 'Mặc định',
                            color: const Color(0xFF202124),
                            selected:
                                currentMode == AppTextColorMode.defaultBlack,
                            onTap: () async {
                              await themeManager.setTextColorMode(
                                AppTextColorMode.defaultBlack,
                              );
                              setSheetState(() {});
                            },
                          ),
                          _colorChip(
                            label: 'Xanh lá',
                            color: const Color(0xFF1B5E20),
                            selected: currentMode == AppTextColorMode.green,
                            onTap: () async {
                              await themeManager.setTextColorMode(
                                AppTextColorMode.green,
                              );
                              setSheetState(() {});
                            },
                          ),
                          _colorChip(
                            label: 'Xanh lục',
                            color: const Color(0xFF004D40),
                            selected: currentMode == AppTextColorMode.emerald,
                            onTap: () async {
                              await themeManager.setTextColorMode(
                                AppTextColorMode.emerald,
                              );
                              setSheetState(() {});
                            },
                          ),
                          _colorChip(
                            label: 'Hồng',
                            color: const Color(0xFFAD1457),
                            selected: currentMode == AppTextColorMode.pink,
                            onTap: () async {
                              await themeManager.setTextColorMode(
                                AppTextColorMode.pink,
                              );
                              setSheetState(() {});
                            },
                          ),
                        ],
                      ),
                      const SizedBox(height: 18),
                      Text(
                        'HÌNH NỀN HỌC ĐƯỜNG',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: textSub,
                        ),
                      ),
                      const SizedBox(height: 10),
                      GridView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: isDesktopDialog ? 3 : 2,
                          crossAxisSpacing: 10,
                          mainAxisSpacing: 10,
                          childAspectRatio: 1.5,
                        ),
                        itemCount: ThemeManager.availableBackgrounds.length,
                        itemBuilder: (_, index) {
                          final item = ThemeManager.availableBackgrounds[index];
                          final selected = currentBg == item.assetPath;
                          return InkWell(
                            borderRadius: BorderRadius.circular(10),
                            onTap: () async {
                              await themeManager.setBackgroundImage(
                                item.assetPath,
                              );
                              setSheetState(() {});
                            },
                            child: Container(
                              clipBehavior: Clip.antiAlias,
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: selected
                                      ? primary
                                      : TeacherUiStyle.cardBorder(ctx),
                                  width: selected ? 2.5 : 1.0,
                                ),
                              ),
                              child: Stack(
                                fit: StackFit.expand,
                                children: [
                                  AppThemedBackdrop(
                                    bgImagePath: item.assetPath,
                                    lightOverlayAlpha: 0.0,
                                    darkOverlayAlpha: 0.0,
                                  ),
                                  Positioned(
                                    left: 0,
                                    right: 0,
                                    bottom: 0,
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 4,
                                      ),
                                      color: Colors.black.withValues(
                                        alpha: 0.65,
                                      ),
                                      child: Text(
                                        item.nameVi,
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.bold,
                                        ),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showMobileNotificationsSheet() {
    final textMain = TeacherUiStyle.textMain(context);
    final textSub = TeacherUiStyle.textSub(context);
    final primary = TeacherUiStyle.primary(context);
    final borderColor = TeacherUiStyle.subtleBorder(context);
    final totalBadge = _pendingLeaveCount + _pendingGradeCount;
    final resolvedId = _resolvedTeacherId.isNotEmpty
        ? _resolvedTeacherId
        : widget.resolvedTeacherId;
    final resolvedName = _displayName.isNotEmpty
        ? _displayName
        : widget.resolvedTeacherName;
    final classes = _teachingClasses.isNotEmpty
        ? _teachingClasses
        : (_assignedClass != null ? [_assignedClass!] : const <SchoolClass>[]);

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: TeacherUiStyle.cardBg(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return SafeArea(
          key: const Key('teacher_mobile_notification_sheet'),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 18),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: textSub.withValues(alpha: 0.35),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Icon(
                      Icons.notifications_active_outlined,
                      size: 22,
                      color: primary,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Thông báo & Nhắc việc',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                          color: textMain,
                        ),
                      ),
                    ),
                    if (totalBadge > 0)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.error.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          '$totalBadge mới',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: AppColors.error,
                          ),
                        ),
                      ),
                    IconButton(
                      icon: Icon(Icons.close, color: textSub),
                      tooltip: 'Đóng',
                      onPressed: () => Navigator.of(ctx).pop(),
                    ),
                  ],
                ),
                Divider(color: borderColor),
                const SizedBox(height: 6),
                _buildMobileNotificationTile(
                  context: ctx,
                  icon: Icons.event_note_rounded,
                  accent: const Color(0xFFDC2626),
                  title: 'Đơn xin nghỉ phép',
                  subtitle: _pendingLeaveCount > 0
                      ? 'Có $_pendingLeaveCount đơn đang chờ giáo viên duyệt'
                      : 'Không có đơn xin nghỉ mới',
                  badgeCount: _pendingLeaveCount,
                  textMain: textMain,
                  textSub: textSub,
                  borderColor: borderColor,
                  onTap: () {
                    Navigator.of(ctx).pop();
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => const TeacherLeaveApprovalScreen(),
                      ),
                    );
                  },
                ),
                const SizedBox(height: 10),
                _buildMobileNotificationTile(
                  context: ctx,
                  icon: Icons.assignment_turned_in_outlined,
                  accent: const Color(0xFFEA580C),
                  title: 'Bài tập & Chấm điểm',
                  subtitle: _pendingGradeCount > 0
                      ? 'Có $_pendingGradeCount bài nộp đang chờ chấm'
                      : 'Tất cả bài nộp đã được xử lý',
                  badgeCount: _pendingGradeCount,
                  textMain: textMain,
                  textSub: textSub,
                  borderColor: borderColor,
                  onTap: () {
                    Navigator.of(ctx).pop();
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => const TeacherHomeworkListScreen(),
                      ),
                    );
                  },
                ),
                const SizedBox(height: 10),
                _buildMobileNotificationTile(
                  context: ctx,
                  icon: Icons.schedule_rounded,
                  accent: const Color(0xFF2563EB),
                  title: 'Lịch dạy hôm nay',
                  subtitle: _todayLessons.isNotEmpty
                      ? 'Hôm nay có ${_todayLessons.length} tiết giảng dạy'
                      : 'Hôm nay không có tiết dạy',
                  badgeCount: 0,
                  textMain: textMain,
                  textSub: textSub,
                  borderColor: borderColor,
                  onTap: () {
                    Navigator.of(ctx).pop();
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => TimetableScreen(
                          teacherId: resolvedId,
                          teacherName: resolvedName,
                          teachingClasses: classes,
                        ),
                      ),
                    );
                  },
                ),
                const SizedBox(height: 14),
                OutlinedButton.icon(
                  onPressed: () {
                    Navigator.of(ctx).pop();
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => const TeacherLeaveApprovalScreen(),
                      ),
                    );
                  },
                  icon: const Icon(Icons.arrow_forward_rounded, size: 18),
                  label: const Text('Xem tất cả đơn nghỉ phép'),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildMobileNotificationTile({
    required BuildContext context,
    required IconData icon,
    required Color accent,
    required String title,
    required String subtitle,
    required int badgeCount,
    required Color textMain,
    required Color textSub,
    required Color borderColor,
    required VoidCallback onTap,
  }) {
    return Material(
      color: TeacherUiStyle.surfaceAlt(context),
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            border: Border.all(color: borderColor),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                ),
                child: badgeCount > 0
                    ? Badge.count(
                        count: badgeCount,
                        backgroundColor: AppColors.error,
                        child: Icon(icon, size: 20, color: accent),
                      )
                    : Icon(icon, size: 20, color: accent),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                        color: textMain,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      subtitle,
                      style: TextStyle(fontSize: 12.5, color: textSub),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: textSub),
            ],
          ),
        ),
      ),
    );
  }

  Widget _colorChip({
    required String label,
    required Color color,
    required bool selected,
    required VoidCallback onTap,
  }) {
    final isDark = TeacherUiStyle.isDark(context);
    final activeAccent = (isDark && color == const Color(0xFF202124))
        ? TeacherUiStyle.primary(context)
        : color;

    return ChoiceChip(
      label: Text(
        label,
        style: TextStyle(
          color: selected ? activeAccent : TeacherUiStyle.textMain(context),
          fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
        ),
      ),
      avatar: CircleAvatar(backgroundColor: color, radius: 8),
      selected: selected,
      selectedColor: activeAccent.withValues(alpha: 0.14),
      backgroundColor: TeacherUiStyle.surfaceAlt(context),
      checkmarkColor: activeAccent,
      side: BorderSide(
        color: selected ? activeAccent : TeacherUiStyle.subtleBorder(context),
        width: selected ? 1.5 : 1.0,
      ),
      onSelected: (_) => onTap(),
    );
  }
}
