import 'dart:ui';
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
import 'package:ashadeep/core/widgets/demo_mode_banner.dart';
import 'package:ashadeep/features/teacher/widgets/teacher_dashboard_tabs.dart';
import 'package:ashadeep/features/teacher/widgets/teacher_identity_card.dart';
import 'package:ashadeep/core/models/school_class.dart';
import 'package:ashadeep/features/auth/screens/login_screen.dart';
import 'package:ashadeep/features/profile/screens/profile_screen.dart';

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
    final bgImagePath = themeManager?.bgImagePath ?? 'images/school.jpg';

    final scaffold = Scaffold(
      backgroundColor: themeManager != null
          ? Colors.transparent
          : (isDark
                ? Theme.of(context).scaffoldBackgroundColor
                : AppColors.background),
      drawer: _buildTeacherDrawer(themeManager),
      appBar: AppBar(
        title: const Text('Bảng điều khiển giáo viên'),
        elevation: 0,
        backgroundColor: TeacherUiStyle.cardBg(context),
        foregroundColor: TeacherUiStyle.textMain(context),
        actions: [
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
                onOpenAppearanceSettings: themeManager != null
                    ? _showAppearanceBottomSheet
                    : null,
              ),
            ),
          ],
        ),
      ),
    );

    final Widget themedBody = themeManager != null
        ? Stack(
            children: [
              Positioned.fill(
                child: ClipRect(
                  child: ImageFiltered(
                    imageFilter: ImageFilter.blur(sigmaX: 2.0, sigmaY: 2.0),
                    child: Transform.scale(
                      scale: 1.02,
                      child: Image.asset(
                        bgImagePath,
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) => Container(
                          color: isDark
                              ? const Color(0xFF0A0A0A)
                              : Colors.white,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              Positioned.fill(
                child: Container(
                  color: isDark
                      ? Colors.black.withValues(alpha: 0.72)
                      : Colors.white.withValues(alpha: 0.14),
                ),
              ),
              scaffold,
            ],
          )
        : scaffold;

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

  Widget _buildTeacherDrawer(ThemeManager? themeManager) {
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

    return AppPortalDrawer(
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
          icon: Icons.palette_outlined,
          title: 'Giao diện & Màu sắc',
          subtitle: 'Hình nền, màu chữ hiển thị',
          onTap: () {
            Navigator.of(context).pop();
            _showAppearanceBottomSheet();
          },
        ),
        AppPortalDrawerItem(
          icon: Icons.person_outline,
          title: 'Hồ sơ cá nhân',
          onTap: () {
            Navigator.of(context).pop();
            Navigator.of(
              context,
            ).push(MaterialPageRoute(builder: (_) => const ProfileScreen()));
          },
        ),
        AppPortalDrawerItem(
          icon: Icons.sync_outlined,
          title: 'Đồng bộ dữ liệu',
          onTap: () {
            Navigator.of(context).pop();
            _loadTeacherDataAsync();
          },
        ),
      ],
      logoutLabel: 'Đăng xuất tài khoản',
      onLogout: () {
        Navigator.of(context).pop();
        _logout();
      },
    );
  }

  void _showAppearanceBottomSheet() {
    final themeManager = _tryReadThemeManager(listen: false);
    if (themeManager == null) return;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          final currentMode = themeManager.textColorMode;
          final currentBg = themeManager.bgImagePath;
          final bg = TeacherUiStyle.cardBg(ctx);
          final textMain = TeacherUiStyle.textMain(ctx);
          final textSub = TeacherUiStyle.textSub(ctx);
          final primary = TeacherUiStyle.primary(ctx);

          return Material(
            color: bg,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
            clipBehavior: Clip.antiAlias,
            child: SafeArea(
              top: false,
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.of(ctx).size.height * 0.85,
                ),
                child: Padding(
                  padding: const EdgeInsets.all(16),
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
                                      currentMode ==
                                      AppTextColorMode.defaultBlack,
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
                                  selected:
                                      currentMode == AppTextColorMode.green,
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
                                  selected:
                                      currentMode == AppTextColorMode.emerald,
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
                                  selected:
                                      currentMode == AppTextColorMode.pink,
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
                            const SizedBox(height: 8),
                            GridView.builder(
                              shrinkWrap: true,
                              physics: const NeverScrollableScrollPhysics(),
                              gridDelegate:
                                  const SliverGridDelegateWithFixedCrossAxisCount(
                                    crossAxisCount: 2,
                                    crossAxisSpacing: 10,
                                    mainAxisSpacing: 10,
                                    childAspectRatio: 1.5,
                                  ),
                              itemCount:
                                  ThemeManager.availableBackgrounds.length,
                              itemBuilder: (_, index) {
                                final item =
                                    ThemeManager.availableBackgrounds[index];
                                final selected = currentBg == item.assetPath;
                                return InkWell(
                                  onTap: () async {
                                    await themeManager.setBackgroundImage(
                                      item.assetPath,
                                    );
                                    setSheetState(() {});
                                  },
                                  child: Container(
                                    decoration: BoxDecoration(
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
                                        Image.asset(
                                          item.assetPath,
                                          fit: BoxFit.cover,
                                          errorBuilder: (_, _, _) => Container(
                                            color: TeacherUiStyle.surfaceAlt(
                                              ctx,
                                            ),
                                          ),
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
        },
      ),
    );
  }

  Widget _colorChip({
    required String label,
    required Color color,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return ChoiceChip(
      label: Text(label),
      avatar: CircleAvatar(backgroundColor: color, radius: 8),
      selected: selected,
      onSelected: (_) => onTap(),
    );
  }
}
