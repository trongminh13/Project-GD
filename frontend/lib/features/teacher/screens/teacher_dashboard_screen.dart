import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:ashadeep/core/config/feature_flags.dart';
import 'package:ashadeep/core/enums/education_level.dart';
import 'package:ashadeep/core/services/auth_service.dart';
import 'package:ashadeep/core/services/school_class_service.dart';
import 'package:ashadeep/core/services/teacher_portal_service.dart';
import 'package:ashadeep/core/theme/app_colors.dart';
import 'package:ashadeep/core/theme/theme_manager.dart';
import 'package:ashadeep/core/widgets/app_shell.dart';
import 'package:ashadeep/core/widgets/demo_mode_banner.dart';
import 'package:ashadeep/core/widgets/responsive_web_frame.dart';
import 'package:ashadeep/core/widgets/spokes_spinner.dart';
import 'package:ashadeep/features/teacher/widgets/teacher_collapsible_sidebar.dart';
import 'package:ashadeep/features/teacher/widgets/teacher_dashboard_tabs.dart';
import 'package:ashadeep/features/teacher/widgets/teacher_identity_card.dart';
import 'package:ashadeep/core/models/school_class.dart';
import 'package:ashadeep/features/auth/screens/login_screen.dart';
import 'package:ashadeep/features/teacher/screens/teacher_homework_list_screen.dart';
import 'package:ashadeep/features/teacher/screens/teacher_leave_approval_screen.dart';
import 'package:ashadeep/features/teacher/screens/timetable_screen.dart';

class TeacherDashboardScreen extends StatefulWidget {
  final String teacherId;
  final String teacherName;
  final Duration syncMinDuration;

  static const String demoTeacherId = 'GV-DEMO';
  static const String demoTeacherName = 'Lê Thu Hà';

  const TeacherDashboardScreen({
    super.key,
    this.teacherId = '',
    this.teacherName = '',
    this.syncMinDuration = const Duration(milliseconds: 500),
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
  List<Map<String, String>>? _todayLessons;
  String _displayName = '';
  String _resolvedTeacherId = '';
  String _schoolName = '';
  int _pendingLeaveCount = 0;
  int? _pendingGradeCount;
  int _selectedTabIndex = 0;
  int _previousTabIndex = 0;
  DateTime? _lastPressedAt;
  bool _isSyncing = false;
  bool _showSyncOverlay = false;
  int _syncVersion = 0;
  int _materialsRefreshVersion = 0;

  static const Duration _syncTimeout = Duration(seconds: 20);

  @override
  void initState() {
    super.initState();
    _displayName = widget.resolvedTeacherName;
    _resolvedTeacherId = widget.resolvedTeacherId;
    _initSyncDefaults();
    _isSyncing = true;
    _loadTeacherDataAsync(fromInit: true);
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

  void _showSyncSnackBar(
    String message, {
    Color? backgroundColor,
    SnackBarAction? action,
    Duration duration = const Duration(seconds: 3),
  }) {
    if (!mounted) return;
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return;
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          message,
          style: const TextStyle(color: Colors.white),
        ),
        backgroundColor: backgroundColor ?? AppColors.primary,
        behavior: SnackBarBehavior.floating,
        duration: duration,
        action: action,
      ),
    );
  }

  Future<void> _loadTeacherDataAsync({
    bool fromInit = false,
    bool showOverlay = false,
    bool showFeedback = false,
    bool forceRefresh = false,
  }) async {
    if (!fromInit) {
      if (_isSyncing) {
        _showSyncSnackBar(
          'Đang đồng bộ dữ liệu, vui lòng đợi...',
          duration: const Duration(seconds: 2),
        );
        return;
      }
      setState(() {
        _isSyncing = true;
        _showSyncOverlay = showOverlay;
      });
    }

    final startedAt = DateTime.now();
    try {
      final ctx = await _portalService
          .fetchTeacherContext(
            teacherId: widget.resolvedTeacherId,
            teacherName: widget.resolvedTeacherName,
            forceRefresh: forceRefresh,
          )
          .timeout(_syncTimeout);
      if (!mounted) return;

      final isFullSuccess =
          !ctx.isTotalFailure && !ctx.hasPartialError && !ctx.hasUnauthorized;

      if (showOverlay && isFullSuccess && widget.syncMinDuration > Duration.zero) {
        final elapsed = DateTime.now().difference(startedAt);
        final remaining = widget.syncMinDuration - elapsed;
        if (remaining > Duration.zero) {
          await Future.delayed(remaining);
          if (!mounted) return;
        }
      }

      if (ctx.hasUnauthorized) {
        _showSyncSnackBar(
          'Phiên đăng nhập hết hạn. Vui lòng đăng nhập lại.',
          backgroundColor: AppColors.errorOf(context),
          duration: const Duration(seconds: 6),
          action: SnackBarAction(
            label: 'Đăng nhập lại',
            textColor: Colors.white,
            onPressed: _logout,
          ),
        );
        return;
      }

      if (ctx.isTotalFailure) {
        if (showFeedback || showOverlay) {
          _showSyncSnackBar(
            'Không thể đồng bộ dữ liệu. Vui lòng kiểm tra kết nối và thử lại.',
            backgroundColor: AppColors.errorOf(context),
            duration: const Duration(seconds: 4),
          );
        }
        return;
      }

      final failed = ctx.failedEndpoints.toSet();
      final profileOk = !failed.contains('/profile');
      final teacherOk = !failed.contains('/teachers/me');
      final classesOk = !failed.contains('/classes');
      final assignmentsOk = !failed.contains('/teaching-assignments/me');
      final leavesOk = !failed.contains('/leave-requests/pending');
      final timetableOk = !failed.contains('/timetable/teacher/me');

      setState(() {
        if (teacherOk || profileOk) {
          if (widget.teacherName.trim().isEmpty && ctx.isDemo) {
            // Giữ tên ngắn chuẩn widget test nếu caller không truyền tên riêng
            _displayName = widget.resolvedTeacherName;
          } else {
            _displayName = ctx.teacherName;
          }
        }
        if (teacherOk && ctx.teacherId.isNotEmpty) {
          _resolvedTeacherId = ctx.teacherId;
        }
        if (profileOk) {
          _schoolName = ctx.schoolName;
        }
        if (classesOk && ctx.assignedClass != null) {
          _assignedClass = ctx.assignedClass;
        }
        if ((classesOk || assignmentsOk) && ctx.teachingClasses.isNotEmpty) {
          _teachingClasses = ctx.teachingClasses;
        }
        if (assignmentsOk && ctx.assignedSubjects.isNotEmpty) {
          _assignedSubjects = ctx.assignedSubjects;
        }
        if (timetableOk) {
          _todayLessons = ctx.todayLessons;
        }
        if (ctx.isDemo) {
          _pendingGradeCount = ctx.pendingGradeCount;
        } else if (isFullSuccess) {
          _pendingGradeCount = null;
        }
        if (showFeedback || showOverlay) {
          _materialsRefreshVersion++;
          if (isFullSuccess) {
            _syncVersion++;
          }
        }
        if (leavesOk) {
          _pendingLeaveCount = ctx.pendingLeaveCount;
        }
      });

      final tm = _tryReadThemeManager(listen: false);
      if (tm != null && _assignedClass != null) {
        final level = EducationLevelHelper.fromGrade(_assignedClass?.grade);
        if (tm.educationLevel != level) {
          tm.setEducationLevel(level);
        }
      }

      if (showFeedback || showOverlay) {
        if (ctx.hasPartialError) {
          final missing = ctx.friendlyFailedNames.join(', ');
          _showSyncSnackBar(
            'Đã đồng bộ một phần. Chưa tải được: $missing.',
            backgroundColor: AppColors.warningTextOf(context),
            duration: const Duration(seconds: 5),
          );
        } else {
          _showSyncSnackBar('Đã đồng bộ dữ liệu mới nhất.');
        }
      }
    } on TimeoutException {
      debugPrint(
        '[TeacherDashboardScreen] Sync timed out after ${_syncTimeout.inSeconds}s',
      );
      if (mounted && (showFeedback || showOverlay)) {
        _showSyncSnackBar(
          'Đồng bộ dữ liệu quá thời gian chờ. Vui lòng thử lại.',
          backgroundColor: AppColors.errorOf(context),
          duration: const Duration(seconds: 4),
        );
      }
    } catch (e) {
      debugPrint(
        '[TeacherDashboardScreen] Sync failed unexpectedly: ${e.runtimeType}',
      );
      if (mounted && (showFeedback || showOverlay)) {
        _showSyncSnackBar(
          'Không thể đồng bộ dữ liệu. Vui lòng thử lại.',
          backgroundColor: AppColors.errorOf(context),
          duration: const Duration(seconds: 4),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isSyncing = false;
          _showSyncOverlay = false;
        });
      }
    }
  }

  Widget _buildSyncLoadingOverlay(BuildContext context) {
    final isDark = TeacherUiStyle.isDark(context);
    final primary = TeacherUiStyle.primary(context);
    final cardBg = TeacherUiStyle.cardBg(context);
    final textMain = TeacherUiStyle.textMain(context);
    final textSub = TeacherUiStyle.textSub(context);
    final borderColor = TeacherUiStyle.subtleBorder(context);

    return Positioned.fill(
      key: const Key('teacher_sync_loading_overlay'),
      child: Stack(
        children: [
          ModalBarrier(
            dismissible: false,
            color: (isDark ? Colors.black : const Color(0xFF0F172A))
                .withValues(alpha: isDark ? 0.56 : 0.36),
          ),
          Center(
            child: Semantics(
              key: const Key('teacher_sync_loading_semantics'),
              liveRegion: true,
              label: 'Đang đồng bộ dữ liệu. Vui lòng đợi trong giây lát.',
              child: Material(
                color: Colors.transparent,
                child: Container(
                  constraints: const BoxConstraints(maxWidth: 300),
                  margin: const EdgeInsets.symmetric(horizontal: 24),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 24,
                    vertical: 22,
                  ),
                  decoration: BoxDecoration(
                    color: cardBg,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: borderColor),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.18),
                        blurRadius: 24,
                        offset: const Offset(0, 10),
                      ),
                    ],
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      ExcludeSemantics(
                        child: SpokesSpinner(size: 32, color: primary),
                      ),
                      const SizedBox(height: 14),
                      Text(
                        'Đang đồng bộ dữ liệu...',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w700,
                          color: textMain,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Vui lòng đợi trong giây lát',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 13, color: textSub),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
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
    final totalNotificationBadge =
        _pendingLeaveCount + (_pendingGradeCount ?? 0);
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
          drawerEdgeDragWidth: 60.0,
          body: SafeArea(
            bottom: false,
            child: Stack(
              children: [
                Positioned.fill(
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
                          syncVersion: _syncVersion,
                          materialsRefreshVersion: _materialsRefreshVersion,
                          onRefresh: () => _loadTeacherDataAsync(
                            showOverlay: false,
                            showFeedback: true,
                            forceRefresh: true,
                          ),
                          selectedIndex: _selectedTabIndex,
                          onTabChanged: (idx) => setState(() {
                            _selectedTabIndex = idx;
                            if (idx != 7) _previousTabIndex = idx;
                          }),
                          onExitAppearance: () => setState(
                            () => _selectedTabIndex = _previousTabIndex,
                          ),
                          onOpenAppearanceSettings: themeManager != null
                              ? _showAppearanceBottomSheet
                              : null,
                          themeManager: themeManager,
                        ),
                      ),
                    ],
                  ),
                ),
                if (!isDesktop && !isUltraNarrow)
                  Positioned(
                    top: 6,
                    left: 10,
                    right: 10,
                    child: _buildTeacherFloatingMobileHeader(
                      context,
                      isDark: isDark,
                      totalNotificationBadge: totalNotificationBadge,
                      themeManager: themeManager,
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );

    // Chỉ dock sidebar từ ngưỡng web pinned; dưới ngưỡng này dùng full width
    // để nội dung teacher không bị chật (nav ngang vẫn nằm trong scaffold).
    final dockedSidebar =
        isDesktop &&
        MediaQuery.sizeOf(context).width >=
            ResponsiveWebFrame.webPinnedSidebarBreakpoint;
    final Widget desktopOrMobileBody = dockedSidebar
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
        if (_selectedTabIndex == 7) {
          setState(() => _selectedTabIndex = _previousTabIndex);
          return;
        }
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
      child: Stack(
        children: [
          responsiveContent,
          if (_showSyncOverlay) _buildSyncLoadingOverlay(context),
        ],
      ),
    );
  }

  Widget _buildTeacherFloatingMobileHeader(
    BuildContext context, {
    required bool isDark,
    required int totalNotificationBadge,
    required ThemeManager? themeManager,
  }) {
    final pillBg = isDark
        ? Theme.of(context).colorScheme.surface.withValues(alpha: 0.48)
        : Colors.white.withValues(alpha: 0.50);
    final pillBorder = isDark
        ? Colors.white.withValues(alpha: 0.14)
        : Colors.black.withValues(alpha: 0.10);
    final fg = TeacherUiStyle.textMain(context);

    Widget buildPillButton({
      Key? key,
      required Widget child,
      required String tooltip,
      required VoidCallback onTap,
    }) {
      return Tooltip(
        message: tooltip,
        child: Material(
          key: key,
          color: pillBg,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(color: pillBorder),
          ),
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(12),
            child: SizedBox(width: 38, height: 36, child: Center(child: child)),
          ),
        ),
      );
    }

    return Row(
      key: const Key('teacher_floating_mobile_header'),
      children: [
        Builder(
          builder: (scaffoldContext) => buildPillButton(
            tooltip: 'Mở menu điều hướng',
            onTap: () => Scaffold.of(scaffoldContext).openDrawer(),
            child: Icon(Icons.menu, size: 20, color: fg),
          ),
        ),
        const Expanded(child: IgnorePointer(child: SizedBox.shrink())),
        buildPillButton(
          key: const Key('teacher_mobile_notification_bell'),
          tooltip: 'Thông báo & Nhắc việc',
          onTap: _showMobileNotificationsSheet,
          child: totalNotificationBadge > 0
              ? Badge.count(
                  count: totalNotificationBadge,
                  backgroundColor: AppColors.error,
                  child: Icon(
                    Icons.notifications_none_rounded,
                    size: 20,
                    color: fg,
                  ),
                )
              : Icon(Icons.notifications_none_rounded, size: 20, color: fg),
        ),
        if (themeManager != null) ...[
          const SizedBox(width: 8),
          buildPillButton(
            tooltip: 'Giao diện & Màu sắc',
            onTap: _showAppearanceBottomSheet,
            child: Icon(Icons.palette_outlined, size: 20, color: fg),
          ),
        ],
      ],
    );
  }

  Widget _buildTeacherDrawer(
    ThemeManager? themeManager, {
    bool docked = false,
  }) {
    final name = _displayName.isNotEmpty
        ? _displayName
        : widget.resolvedTeacherName;
    final classText = _assignedClass != null
        ? 'GVCN lớp ${_assignedClass!.name}'
        : 'Giáo viên bộ môn';
    final resolvedId = _resolvedTeacherId.isNotEmpty
        ? _resolvedTeacherId
        : (widget.resolvedTeacherId.isEmpty ? 'N/A' : widget.resolvedTeacherId);

    void closeDrawerIfModal() {
      if (!docked && Navigator.of(context).canPop()) {
        Navigator.of(context).pop();
      }
    }

    if (docked) {
      return TeacherCollapsibleSidebar(
        teacherName: name,
        teacherSubtitle: 'Mã GV: $resolvedId | $classText',
        selectedTabIndex: _selectedTabIndex,
        themeManager: themeManager,
        isSyncing: _isSyncing,
        onSelectTab: (idx) => setState(() {
          _selectedTabIndex = idx;
          if (idx != 7) _previousTabIndex = idx;
        }),
        onOpenAppearance: _showAppearanceBottomSheet,
        onSyncData: () => _loadTeacherDataAsync(
          showOverlay: true,
          showFeedback: true,
          forceRefresh: true,
        ),
        onLogout: _logout,
      );
    }

    return Drawer(
      width: 264,
      backgroundColor: Colors.transparent,
      elevation: 0,
      child: TeacherCollapsibleSidebar(
        isDrawerMode: true,
        teacherName: name,
        teacherSubtitle: 'Mã GV: $resolvedId | $classText',
        selectedTabIndex: _selectedTabIndex,
        themeManager: themeManager,
        isSyncing: _isSyncing,
        onSelectTab: (idx) {
          closeDrawerIfModal();
          setState(() {
            _selectedTabIndex = idx;
            if (idx != 7) _previousTabIndex = idx;
          });
        },
        onOpenAppearance: () {
          closeDrawerIfModal();
          _showAppearanceBottomSheet();
        },
        onSyncData: () {
          closeDrawerIfModal();
          _loadTeacherDataAsync(
            showOverlay: true,
            showFeedback: true,
            forceRefresh: true,
          );
        },
        onLogout: () {
          closeDrawerIfModal();
          _logout();
        },
      ),
    );
  }

  void _showAppearanceBottomSheet() {
    final themeManager = _tryReadThemeManager(listen: false);
    if (themeManager == null) return;
    setState(() {
      if (_selectedTabIndex != 7) {
        _previousTabIndex = _selectedTabIndex;
      }
      _selectedTabIndex = 7;
    });
  }

  void _showMobileNotificationsSheet() {
    final textMain = TeacherUiStyle.textMain(context);
    final textSub = TeacherUiStyle.textSub(context);
    final primary = TeacherUiStyle.primary(context);
    final borderColor = TeacherUiStyle.subtleBorder(context);
    final totalBadge = _pendingLeaveCount + (_pendingGradeCount ?? 0);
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
                  subtitle: _pendingGradeCount == null
                      ? 'Chưa có số liệu bài chờ chấm'
                      : (_pendingGradeCount! > 0
                            ? 'Có $_pendingGradeCount bài nộp đang chờ chấm'
                            : 'Tất cả bài nộp đã được xử lý'),
                  badgeCount: _pendingGradeCount ?? 0,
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
                  subtitle: _todayLessons == null
                      ? 'Chưa có dữ liệu lịch dạy hôm nay'
                      : (_todayLessons!.isNotEmpty
                            ? 'Hôm nay có ${_todayLessons!.length} tiết giảng dạy'
                            : 'Hôm nay không có tiết dạy'),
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
}
