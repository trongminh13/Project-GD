import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ashadeep/core/intro/live_chatbot_fab.dart';
import 'package:ashadeep/core/theme/theme_manager.dart';
import 'package:ashadeep/core/services/auth_service.dart';
import 'package:ashadeep/core/services/student_portal_service.dart';
import 'package:ashadeep/core/services/textbook_service.dart';
import 'package:ashadeep/core/services/homework_service.dart';
import 'package:ashadeep/core/theme/app_colors.dart';
import 'package:ashadeep/core/widgets/app_portal_drawer.dart';
import 'package:ashadeep/core/widgets/app_shell.dart';
import 'package:ashadeep/core/widgets/appearance_settings_modal.dart';
import 'package:ashadeep/core/widgets/fade_in_list_item.dart';
import 'package:ashadeep/core/widgets/floating_support_dialogs.dart';
import 'package:ashadeep/core/widgets/app_shimmer.dart';
import 'package:ashadeep/core/widgets/responsive_web_frame.dart';
import 'package:ashadeep/utils/format_utils.dart';
import 'package:ashadeep/features/student/screens/student_take_homework_screen.dart';
import 'package:ashadeep/features/student/screens/student_homework_result_screen.dart';
import 'package:ashadeep/core/config/feature_flags.dart';
import 'package:ashadeep/core/widgets/demo_mode_banner.dart';
import 'package:ashadeep/utils/constants.dart' show ApiConstants;
import 'package:ashadeep/features/auth/screens/login_screen.dart';
import 'package:ashadeep/core/enums/education_level.dart';
import 'package:ashadeep/features/student/data/student_demo_data.dart';
import 'package:ashadeep/core/models/markbook.dart';
import 'package:ashadeep/features/student/widgets/dashboard/student_dashboard_marks_content.dart';
import 'package:ashadeep/features/student/widgets/dashboard/student_dashboard_sidebar.dart';
import 'package:ashadeep/features/student/widgets/dashboard/student_dashboard_web_banner.dart';
import 'package:ashadeep/features/student/widgets/tabs/student_home_tab.dart';
import 'package:ashadeep/features/student/widgets/tabs/student_timetable_tab.dart';
import 'package:ashadeep/features/student/widgets/tabs/student_materials_tab.dart';
import 'package:ashadeep/features/student/widgets/tabs/student_homework_tab.dart';
import 'package:ashadeep/features/student/widgets/tabs/student_notices_tab.dart';
import 'package:ashadeep/features/student/widgets/sheets/student_account_dialogs.dart';
import 'package:ashadeep/features/student/widgets/sheets/student_attendance_sheet.dart';
import 'package:ashadeep/features/student/widgets/sheets/student_lesson_detail_modal.dart';
import 'package:ashadeep/features/student/widgets/sheets/student_more_sheet.dart';
import 'package:ashadeep/features/student/widgets/sheets/student_notice_detail_modal.dart';

class StudentDashboardScreen extends StatefulWidget {
  const StudentDashboardScreen({super.key});

  @override
  State<StudentDashboardScreen> createState() => _StudentDashboardScreenState();
}

class _StudentDashboardScreenState extends State<StudentDashboardScreen> {
  final _shellScaffoldKey = GlobalKey<ScaffoldState>();
  final _portalService = StudentPortalService();
  final _homeworkService = HomeworkService();

  int _currentIndex =
      0; // 0: Trang chủ, 1: Lịch học, 2: Học liệu, 3: Bài tập, 4: Thêm
  bool _showInlineAppearance = false;
  bool _isLoading = true;
  bool _hasHomeworkError = false;
  bool _hasMaterialsError = false;
  bool _hasNoticesError = false;

  /// Ngoại lệ gốc của từng vùng, dùng để hiện đúng 401/403/404/423.
  /// Demo fallback vẫn giữ hành vi cũ: có dữ liệu giả thì không hiện lỗi.
  Object? _homeworkError;
  Object? _materialsError;
  Object? _noticesError;
  Object? _marksError;

  // Dữ liệu từ Backend
  Map<String, dynamic>? _profile;
  List<Map<String, dynamic>> _attendance = [];
  List<Map<String, dynamic>> _marks = [];
  List<dynamic> _homework = [];
  List<dynamic> _materials = [];

  // Lịch học & thời khóa biểu
  int _selectedDay = 0; // 0: Thứ 2, 1: Thứ 3, ..., 4: Thứ 6
  int _weekOffset = 0; // 0: tuần này, -1: tuần trước, 1: tuần sau
  bool _isWeeklyView =
      false; // false: Lịch theo ngày, true: Lịch theo tuần toàn bộ

  // Bộ lọc môn học trong tab Học liệu
  String _selectedSubjectFilter = 'Tất cả';
  String _searchQuery = '';
  final TextEditingController _searchController = TextEditingController();

  StudentMarkbook? _markbook;
  bool _hasMarksError = false;

  // Thông báo
  String _selectedNoticeAudience = 'Tất cả';
  List<Map<String, dynamic>> _notices = [];

  @override
  void initState() {
    super.initState();
    // 1. Nạp dữ liệu khởi tạo tức thì (0ms Fast Render đồng bộ trước frame build đầu tiên)
    _profile = _getAdaptiveMockProfileSync();
    final initialLevel = EducationLevelHelper.fromGrade(
      _profile?['grade'],
      _profile?['educationLevel'],
    );
    _attendance = _getMockAttendance();
    _marks = _getAdaptiveMockMarks(initialLevel);
    _homework = _getAdaptiveMockHomework(initialLevel);
    _materials = _getAdaptiveMockMaterials(initialLevel);
    _notices = _getAdaptiveMockNotices(initialLevel);
    // Dữ liệu mô phỏng chỉ nạp khi cờ demo bật; ngoài demo, học bạ null phải
    // hiển thị empty/error state thay vì fallback giả.
    if (FeatureFlags.useDemoFallback) {
      _markbook = _getAdaptiveMockMarkbook();
    }
    _isLoading = false;

    // 2. Đưa việc cập nhật Theme Provider và đồng bộ ngầm sau khi frame đầu đã hoàn tất dựng
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final level = EducationLevelHelper.fromGrade(
        _profile?['grade'],
        _profile?['educationLevel'],
      );
      Future.microtask(() {
        if (!mounted) return;
        try {
          final theme = Provider.of<ThemeManager>(context, listen: false);
          if (theme.educationLevel != level) {
            theme.setEducationLevel(level);
          }
        } catch (_) {}
      });
      _loadAllData();
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _clearSearch() {
    _searchController.clear();
    if (_searchQuery.isNotEmpty) {
      setState(() => _searchQuery = '');
    }
  }

  void _safeUpdateThemeEducationLevel(EducationLevel level) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      Future.microtask(() {
        if (!mounted) return;
        try {
          final theme = Provider.of<ThemeManager>(context, listen: false);
          if (theme.educationLevel != level) {
            theme.setEducationLevel(level);
          }
        } catch (_) {}
      });
    });
  }

  /// Tải dữ liệu toàn diện theo mô hình Progressive Rendering:
  /// Khởi chạy song song nhưng độc lập, phần nào có dữ liệu kết xuất ngay phần đó.
  Future<void> _loadAllData() async {
    // Nếu môi trường thuần Demo tĩnh (chạy không có máy chủ backend thật)
    if (ApiConstants.isDemoMode) {
      _syncProfileWithStoredSession();
      return;
    }

    // Đồng bộ ngầm với Backend (Progressive Live Sync)
    // Phần nào có API thật trả về sẽ cập nhật đè lên giao diện; nếu offline, giữ nguyên fallback an toàn.
    try {
      await Future.wait([
        _loadProfile(),
        _loadAttendance(),
        _loadMarks(),
        _loadHomework(),
        _loadMaterials(),
        _loadNotices(),
      ]);
    } catch (_) {}

    if (mounted) {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _loadProfile() async {
    try {
      final p = await _portalService.getMyProfile();
      Map<String, dynamic>? profileData = p;
      if (profileData == null && FeatureFlags.useDemoFallback) {
        profileData = _getAdaptiveMockProfileSync();
      }
      if (!mounted) return;
      if (profileData != null) {
        final level = EducationLevelHelper.fromGrade(
          profileData['grade'],
          profileData['educationLevel'],
        );
        setState(() {
          _profile = profileData;
          if (_markbook == null && FeatureFlags.useDemoFallback) {
            _markbook = _getAdaptiveMockMarkbook();
          } else if (_markbook != null &&
              _markbook!.subjects.isEmpty &&
              FeatureFlags.useDemoFallback) {
            _markbook = _getAdaptiveMockMarkbook();
          }
          _isLoading = false; // Có profile là hiển thị khung trang chủ ngay
        });
        _safeUpdateThemeEducationLevel(level);
      }
    } catch (_) {
      if (FeatureFlags.useDemoFallback) {
        final mock = _getAdaptiveMockProfileSync();
        if (!mounted) return;
        setState(() {
          _profile = mock;
          _isLoading = false;
        });
        final level = EducationLevelHelper.fromGrade(
          _profile?['grade'],
          _profile?['educationLevel'],
        );
        _safeUpdateThemeEducationLevel(level);
      }
    }
  }

  Future<void> _loadAttendance() async {
    try {
      final att = await _portalService.getMyAttendance();
      if (mounted) {
        setState(() {
          _attendance = att.isNotEmpty
              ? att
              : (FeatureFlags.useDemoFallback ? _getMockAttendance() : []);
        });
      }
    } catch (_) {
      if (mounted && FeatureFlags.useDemoFallback) {
        setState(() => _attendance = _getMockAttendance());
      }
    }
  }

  Future<void> _loadMarks() async {
    final level = EducationLevelHelper.fromGrade(
      _profile?['grade'],
      _profile?['educationLevel'],
    );
    if (mounted) {
      setState(() {
        _hasMarksError = false;
        _marksError = null;
      });
    }
    try {
      final futures = await Future.wait([
        _portalService.getMyMarks(),
        _portalService.getMyMarkbook(),
      ]);
      final m = futures[0] as List<Map<String, dynamic>>;
      final mb = futures[1] as StudentMarkbook?;
      if (mounted) {
        setState(() {
          _marks = m.isNotEmpty
              ? m
              : (FeatureFlags.useDemoFallback
                    ? _getAdaptiveMockMarks(level)
                    : []);
          final hasRealMarkbook = mb != null && mb.subjects.isNotEmpty;
          _markbook = hasRealMarkbook
              ? mb
              : (FeatureFlags.useDemoFallback
                    ? _getAdaptiveMockMarkbook()
                    : mb);
          _hasMarksError = false;
          _marksError = null;
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        if (FeatureFlags.useDemoFallback) {
          _marks = _getAdaptiveMockMarks(level);
          _markbook = _getAdaptiveMockMarkbook();
          _hasMarksError = false;
          _marksError = null;
        } else {
          _markbook = null;
          _hasMarksError = true;
          _marksError = e;
        }
      });
    }
  }

  Future<void> _loadHomework() async {
    final level = EducationLevelHelper.fromGrade(
      _profile?['grade'],
      _profile?['educationLevel'],
    );
    setState(() {
      _hasHomeworkError = false;
      _homeworkError = null;
    });
    try {
      final hw = await _homeworkService.getStudentAssignments();
      if (mounted) {
        setState(() {
          if (hw.isNotEmpty) {
            _homework = hw;
          } else if (FeatureFlags.useDemoFallback) {
            _homework = _getAdaptiveMockHomework(level);
          } else {
            _homework = [];
          }
          _hasHomeworkError = false;
          _homeworkError = null;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          if (FeatureFlags.useDemoFallback) {
            _homework = _getAdaptiveMockHomework(level);
            _hasHomeworkError = false;
            _homeworkError = null;
          } else {
            _homework = [];
            _hasHomeworkError = true;
            _homeworkError = e;
          }
        });
      }
    }
  }

  Future<void> _loadMaterials() async {
    final level = EducationLevelHelper.fromGrade(
      _profile?['grade'],
      _profile?['educationLevel'],
    );
    setState(() {
      _hasMaterialsError = false;
      _materialsError = null;
    });
    try {
      final results = await Future.wait([
        _portalService.getMyMaterials(),
        TextbookService().getStudentTextbooks(),
      ]);
      final mat = results[0];
      final textbooks = results[1]
          .map(
            (book) => <String, dynamic>{
              ...book,
              'teacherName': book['publisher'] ?? 'Bộ GD&ĐT',
              'fileType': 'PDF',
              'fileSize': book['fileSizeLabel'] ?? 'SGK Điện tử',
              'isTextbook': true,
            },
          )
          .toList();
      final merged = [...textbooks, ...mat];
      if (mounted) {
        setState(() {
          if (merged.isNotEmpty) {
            _materials = merged;
          } else if (FeatureFlags.useDemoFallback) {
            _materials = _getAdaptiveMockMaterials(level);
          } else {
            _materials = [];
          }
          _hasMaterialsError = false;
          _materialsError = null;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          if (FeatureFlags.useDemoFallback) {
            _materials = _getAdaptiveMockMaterials(level);
            _hasMaterialsError = false;
            _materialsError = null;
          } else {
            _materials = [];
            _hasMaterialsError = true;
            _materialsError = e;
          }
        });
      }
    }
  }

  Future<void> _loadNotices() async {
    final level = EducationLevelHelper.fromGrade(
      _profile?['grade'],
      _profile?['educationLevel'],
    );
    setState(() {
      _hasNoticesError = false;
      _noticesError = null;
    });
    try {
      final list = await _portalService.getMyNotices();
      if (mounted) {
        setState(() {
          if (list.isNotEmpty) {
            _notices = list;
          } else if (FeatureFlags.useDemoFallback) {
            _notices = _getAdaptiveMockNotices(level);
          } else {
            _notices = [];
          }
          _hasNoticesError = false;
          _noticesError = null;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          if (FeatureFlags.useDemoFallback) {
            _notices = _getAdaptiveMockNotices(level);
            _hasNoticesError = false;
            _noticesError = null;
          } else {
            _notices = [];
            _hasNoticesError = true;
            _noticesError = e;
          }
        });
      }
    }
  }

  String _extractDobDMY(Map<String, dynamic>? profile) {
    if (profile == null) return '20102026';
    final raw = profile['dob'] ?? profile['dateOfBirth'];
    if (raw == null) return '20102026';
    final s = raw.toString().trim();
    final isoMatch = RegExp(r'^(\d{4})-(\d{1,2})-(\d{1,2})').firstMatch(s);
    if (isoMatch != null) {
      final y = isoMatch.group(1)!;
      final m = isoMatch.group(2)!.padLeft(2, '0');
      final d = isoMatch.group(3)!.padLeft(2, '0');
      return '$d/$m/$y';
    }
    return s;
  }

  EducationLevel get _currentEducationLevel => EducationLevelHelper.fromGrade(
    _profile?['grade'],
    _profile?['educationLevel'],
  );

  Map<String, dynamic> _getAdaptiveMockProfileSync() {
    return StudentDemoData.buildAdaptiveProfile(
      sessionUser: AuthService.currentSessionUser,
    );
  }

  Future<void> _syncProfileWithStoredSession() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final str = prefs.getString('user_data');
      if (str != null && str.isNotEmpty) {
        final userData = jsonDecode(str) as Map<String, dynamic>;
        AuthService.currentSessionUser = userData;
        final updatedMock = _getAdaptiveMockProfileSync();
        if (mounted &&
            (_profile?['educationLevel'] != updatedMock['educationLevel'] ||
                _profile?['name'] != updatedMock['name'])) {
          final level = EducationLevelHelper.fromGrade(
            updatedMock['grade'],
            updatedMock['educationLevel'],
          );
          setState(() {
            _profile = updatedMock;
            if (FeatureFlags.useDemoFallback) {
              _marks = _getAdaptiveMockMarks(level);
              _markbook = _getAdaptiveMockMarkbook();
              _homework = _getAdaptiveMockHomework(level);
              _materials = _getAdaptiveMockMaterials(level);
              _notices = _getAdaptiveMockNotices(level);
            }
          });
          _safeUpdateThemeEducationLevel(level);
        }
      }
      // Nạp ngầm dữ liệu thật từ Backend Spring Boot nếu đang có phiên đăng nhập
      _loadProfile();
    } catch (_) {}
  }

  List<Map<String, dynamic>> _getAdaptiveMockMarks([EducationLevel? level]) =>
      StudentDemoData.buildAdaptiveMarks(level ?? _currentEducationLevel);

  StudentMarkbook _getAdaptiveMockMarkbook() =>
      StudentDemoData.buildAdaptiveMarkbook(_profile);

  List<Map<String, dynamic>> _getMockAttendance() =>
      StudentDemoData.buildMockAttendance();

  List<dynamic> _getAdaptiveMockHomework([EducationLevel? level]) =>
      StudentDemoData.buildAdaptiveHomework(level ?? _currentEducationLevel);

  List<dynamic> _getAdaptiveMockMaterials([EducationLevel? level]) =>
      StudentDemoData.buildAdaptiveMaterials(level ?? _currentEducationLevel);

  List<Map<String, dynamic>> _getAdaptiveMockNotices([EducationLevel? level]) =>
      StudentDemoData.buildAdaptiveNotices(level ?? _currentEducationLevel);

  void _logout() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppColors.cardRadius),
          side: const BorderSide(color: AppColors.cardBorder, width: 1),
        ),
        title: const Text(
          'Đăng xuất?',
          style: TextStyle(
            fontWeight: FontWeight.bold,
            color: AppColors.textMain,
          ),
        ),
        content: const Text(
          'Em có chắc chắn muốn đăng xuất khỏi hệ thống không?',
          style: TextStyle(color: AppColors.textMain),
        ),
        actions: [
          TextButton(
            style: TextButton.styleFrom(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppColors.cardRadius),
              ),
            ),
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text(
              'Hủy',
              style: TextStyle(color: AppColors.textSub),
            ),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.error,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppColors.cardRadius),
              ),
            ),
            child: const Text('Đăng xuất'),
          ),
        ],
      ),
    );

    if (confirm == true) {
      await AuthService().logout();
      if (!mounted) return;
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const LoginScreen()),
        (route) => false,
      );
    }
  }

  void _showChangePasswordDialog() => showStudentChangePasswordDialog(context);

  void _showSupportDialog() => showStudentSupportDialog(context);

  // Danh sách bài tập Cần làm & Đã nộp
  List<dynamic> get _todoHomework {
    return _homework.where((h) {
      final status = (h['submissionStatus'] ?? h['status'] ?? '')
          .toString()
          .toLowerCase();
      return status != 'submitted' && status != 'graded';
    }).toList();
  }

  List<dynamic> get _submittedHomework {
    return _homework.where((h) {
      final status = (h['submissionStatus'] ?? h['status'] ?? '')
          .toString()
          .toLowerCase();
      return status == 'submitted' || status == 'graded';
    }).toList();
  }

  // Danh sách tiết học mẫu (theo chuẩn GDPT 2018 tương ứng từng cấp học)
  List<Map<String, String>> _getLessonsForDay(
    int dayIndex, [
    EducationLevel? level,
  ]) => StudentDemoData.buildLessonsForDay(
    dayIndex: dayIndex,
    eduLevel: level ?? _currentEducationLevel,
  );

  void _onOpenTakeHomework(dynamic hw) {
    final assignmentId = hw['assignmentId'] ?? hw['id'];
    if (assignmentId != null) {
      Navigator.of(context)
          .push(
            MaterialPageRoute(
              builder: (_) => StudentTakeHomeworkScreen(
                assignmentId: int.parse(assignmentId.toString()),
              ),
            ),
          )
          .then((_) => _loadAllData());
    }
  }

  void _onOpenHomeworkResult(dynamic hw) {
    final aId = hw['assignmentId'] ?? hw['id'];
    if (aId != null) {
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => StudentHomeworkResultScreen(
            assignmentId: int.parse(aId.toString()),
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    ThemeManager? themeManager;
    try {
      themeManager = Provider.of<ThemeManager>(context);
    } catch (_) {
      themeManager = null;
    }
    final bgImagePath =
        themeManager?.bgImagePath ?? ThemeManager.paperBackdropKey;
    final isDesktop = ResponsiveWebFrame.isDesktop(context);

    final contentColumn = Column(
      children: [
        const DemoModeBanner(),
        Expanded(
          child: _isLoading
              ? const _StudentDashboardSkeleton()
              : FadeInListItem.portal(
                  key: ValueKey('student_tab_$_currentIndex'),
                  index: 0,
                  child: _buildCurrentTab(),
                ),
        ),
      ],
    );

    final body = Stack(
      fit: StackFit.expand,
      children: [
        contentColumn,
        if (_currentIndex == 0 && !_showInlineAppearance)
          const LiveChatbotFab(leftOffset: 16, bottomOffset: 16),
      ],
    );

    final destinations = <AppShellDestination>[
      const AppShellDestination(
        icon: Icons.home_outlined,
        selectedIcon: Icons.home,
        label: 'Trang chủ',
      ),
      const AppShellDestination(
        icon: Icons.calendar_today_outlined,
        selectedIcon: Icons.calendar_today,
        label: 'Lịch học',
      ),
      const AppShellDestination(
        icon: Icons.menu_book_outlined,
        selectedIcon: Icons.menu_book,
        label: 'Sách học',
      ),
      const AppShellDestination(
        icon: Icons.assignment_outlined,
        selectedIcon: Icons.assignment,
        label: 'Bài tập',
      ),
      const AppShellDestination(
        icon: Icons.analytics_outlined,
        selectedIcon: Icons.analytics,
        label: 'Bảng điểm',
      ),
      AppShellDestination(
        icon: Icons.notifications_outlined,
        selectedIcon: Icons.notifications,
        label: 'Thông báo',
        badgeCount: _unreadNoticesCount > 0 ? _unreadNoticesCount : null,
      ),
    ];

    final studentName = _profile?['name'] ?? 'Nguyễn Minh Anh';
    final studentCode =
        _profile?['studentCode'] ??
        _profile?['id']?.toString() ??
        'HS-2026-089';
    final className = FormatUtils.formatClassName(
      grade: _profile?['grade']?.toString(),
      section: _profile?['section']?.toString(),
      fallback: _profile?['className']?.toString(),
    );

    return PopScope(
      canPop: !_showInlineAppearance,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _showInlineAppearance) {
          setState(() => _showInlineAppearance = false);
        }
      },
      child: ResponsiveWebFrame.wrap(
        context,
        AppShell(
          scaffoldKey: _shellScaffoldKey,
          title: 'Cổng học sinh',
          body: body,
          destinations: destinations,
          selectedIndex: _currentIndex,
          suppressBottomSelection: _showInlineAppearance,
          onDestinationSelected: _selectTab,
          accountName: studentName,
          accountSubtitle: 'Mã HS: $studentCode · $className',
          avatarIcon: Icons.face,
          drawerItems: _buildStudentDrawerItems(),
          mobileDrawer: Drawer(
            width: 264,
            backgroundColor: Colors.transparent,
            elevation: 0,
            child: _buildStudentDesktopSidebar(
              themeManager,
              studentName: studentName,
              studentCode: studentCode,
              className: className,
              isDrawerMode: true,
            ),
          ),
          desktopSidebar: _buildStudentDesktopSidebar(
            themeManager,
            studentName: studentName,
            studentCode: studentCode,
            className: className,
          ),
          logoutLabel: 'Đăng xuất tài khoản',
          footerText: 'Đại Việt School Portal · v2.4 (Build 2026)',
          onLogout: _logout,
          floatingMobileHeader: true,
          backgroundColor: Colors.transparent,
          mobileBackdrop: !isDesktop
              ? AppThemedBackdrop(
                  bgImagePath: bgImagePath,
                  blur: true,
                  lightOverlayAlpha: 0.08,
                  darkOverlayAlpha: 0.65,
                )
              : null,
          desktopBackdrop: isDesktop
              ? AppThemedBackdrop(
                  bgImagePath: bgImagePath,
                  blur: true,
                  lightOverlayAlpha: 0.14,
                  darkOverlayAlpha: 0.70,
                )
              : null,
          searchHint: 'Tìm bài tập, sách học, lịch...',
          searchController: _searchController,
          onClearSearch: _clearSearch,
          navContextLabel: '$className · HK I',
          rightWebBanner: StudentDashboardWebBanner(
            onOpenLibrary: () => _selectTab(2),
            onOpenChallenges: () => _selectTab(3),
          ),
          onAccountTap: _showMoreBottomSheet,
          onNotificationTap: () => _selectTab(5),
          onUtilityHelpTap: _showSupportDialog,
          unreadNotificationCount: _unreadNoticesCount,
          floatingOverlay: isDesktop
              ? buildStandardSupportDock(
                  context,
                  initialName: studentName,
                  consultationSubtitle: 'Giải đáp học tập & lộ trình',
                  thirdTitle: 'Hotline & Giáo vụ',
                  thirdSubtitle: 'Tổng đài 1900 8888 · GVCN',
                  menuWidth: ResponsiveWebFrame.isWebRightBannerVisible(context)
                      ? (ResponsiveWebFrame.webRightBannerWidth(context) - 28)
                            .clamp(168.0, 220.0)
                      : 228.0,
                  onThirdTap: _showSupportDialog,
                )
              : null,
          onSearchChanged: (value) => setState(() {
            _searchQuery = value;
            if (value.trim().isNotEmpty && _currentIndex != 0) {
              _currentIndex = 0;
            }
          }),
          onSearchSubmitted: (value) {
            setState(() {
              _searchQuery = value;
              if (_currentIndex != 0) _currentIndex = 0;
            });
          },
        ),
      ),
    );
  }

  void _closeDrawerIfOpen() {
    if (_shellScaffoldKey.currentState?.isDrawerOpen ?? false) {
      Navigator.of(context).pop();
    }
  }

  List<Widget> _buildStudentDrawerItems() {
    final educationLevel = EducationLevelHelper.fromGrade(
      _profile?['grade'],
      _profile?['educationLevel'],
    );
    final schoolName =
        _profile?['schoolName']?.toString() ??
        EducationLevelHelper.getSchoolName(educationLevel);
    final classTeacher = _profile?['classTeacher']?.toString();
    final className = FormatUtils.formatClassName(
      grade: _profile?['grade']?.toString(),
      section: _profile?['section']?.toString(),
      fallback: _profile?['className']?.toString(),
    );

    return [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
        child: Text(
          schoolName,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: AppColors.primaryOf(context),
          ),
        ),
      ),
      AppPortalDrawerItem(
        style: AppPortalDrawerStyle.shell,
        icon: Icons.home_outlined,
        title: 'Trang chủ',
        selected: _currentIndex == 0,
        onTap: () {
          _closeDrawerIfOpen();
          _selectTab(0);
        },
      ),
      AppPortalDrawerItem(
        style: AppPortalDrawerStyle.shell,
        icon: Icons.analytics_outlined,
        title: 'Xem bảng điểm chi tiết',
        subtitle: 'Sổ điểm & nhận xét môn học',
        selected: _currentIndex == 4,
        onTap: () {
          _closeDrawerIfOpen();
          _selectTab(4);
        },
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 6),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: AppColors.primaryOf(context).withValues(alpha: 0.07),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: AppColors.primaryOf(context).withValues(alpha: 0.2),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.class_rounded,
                    size: 14,
                    color: AppColors.primaryOf(context),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'THÔNG TIN LỚP HỌC',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.6,
                        color: AppColors.primaryOf(context),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                '$className · Năm học 2025–2026',
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
              if (classTeacher != null && classTeacher.isNotEmpty) ...[
                const SizedBox(height: 2),
                Text(
                  'GVCN: $classTeacher',
                  style: TextStyle(
                    fontSize: 12,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
      AppPortalDrawerItem(
        style: AppPortalDrawerStyle.shell,
        icon: Icons.palette_outlined,
        title: 'Cài đặt giao diện & Màu sắc',
        subtitle: 'Hình nền, màu chữ hiển thị · $className',
        onTap: () {
          _closeDrawerIfOpen();
          _showMoreBottomSheet();
        },
      ),
      AppPortalDrawerItem(
        style: AppPortalDrawerStyle.shell,
        icon: Icons.lock_reset_outlined,
        title: 'Đổi mật khẩu',
        subtitle: 'Bảo mật tài khoản học sinh',
        onTap: () {
          _closeDrawerIfOpen();
          _showChangePasswordDialog();
        },
      ),
      AppPortalDrawerItem(
        style: AppPortalDrawerStyle.shell,
        icon: Icons.support_agent_outlined,
        title: 'Trợ giúp & Liên hệ nhà trường',
        subtitle: (classTeacher == null || classTeacher.isEmpty)
            ? 'Hotline, phòng giáo vụ, email'
            : 'Hotline, phòng giáo vụ, email · GVCN $classTeacher',
        onTap: () {
          _closeDrawerIfOpen();
          _showSupportDialog();
        },
      ),
      const Divider(),
      AppPortalDrawerItem(
        style: AppPortalDrawerStyle.shell,
        icon: Icons.sync_outlined,
        title: 'Đồng bộ / Tải lại dữ liệu',
        subtitle: 'Cập nhật điểm, bài tập & thông báo',
        onTap: () {
          _closeDrawerIfOpen();
          _loadAllData();
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Đang đồng bộ dữ liệu mới nhất...',
                style: TextStyle(color: Colors.white),
              ),
              backgroundColor: AppColors.primary,
              duration: Duration(seconds: 2),
              behavior: SnackBarBehavior.floating,
            ),
          );
        },
      ),
    ];
  }

  Widget _buildStudentDesktopSidebar(
    ThemeManager? themeManager, {
    required String studentName,
    required String studentCode,
    required String className,
    bool isDrawerMode = false,
  }) => StudentDashboardSidebar(
    themeManager: themeManager,
    studentName: studentName,
    studentCode: studentCode,
    className: className,
    selectedIndex: _currentIndex,
    unreadNoticesCount: _unreadNoticesCount,
    showInlineAppearance: _showInlineAppearance,
    isDrawerMode: isDrawerMode,
    onLogout: _logout,
    onSelectTab: _selectTab,
    onOpenAppearance: _showThemeCustomizationSheet,
    onChangePassword: _showChangePasswordDialog,
    onSupport: _showSupportDialog,
    onSync: _loadAllData,
    onCloseDrawer: _closeDrawerIfOpen,
  );

  void _selectTab(int index) {
    setState(() {
      _currentIndex = index;
      _showInlineAppearance = false;
    });
  }

  Widget _buildCurrentTab() {
    if (_showInlineAppearance) {
      ThemeManager? tm;
      try {
        tm = Provider.of<ThemeManager>(context, listen: true);
      } catch (_) {
        tm = null;
      }
      if (tm != null) {
        final isDesktop = ResponsiveWebFrame.isDesktop(context);
        return SingleChildScrollView(
          padding: EdgeInsets.all(isDesktop ? 8 : 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (!isDesktop)
                Padding(
                  padding: const EdgeInsets.only(left: 44, bottom: 10),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: FilledButton.tonalIcon(
                      key: const Key('student_mobile_appearance_back_btn'),
                      onPressed: () =>
                          setState(() => _showInlineAppearance = false),
                      icon: const Icon(Icons.arrow_back_rounded, size: 18),
                      label: const Text('Quay lại'),
                    ),
                  ),
                ),
              RepaintBoundary(
                child: AppearanceSettingsView(
                  key: const Key('student_web_appearance_inline'),
                  themeManager: tm,
                  embedded: true,
                ),
              ),
            ],
          ),
        );
      }
    }
    switch (_currentIndex) {
      case 0:
        return StudentHomeTab(
          profile: _profile,
          greeting: _getTimeGreeting(),
          dobDisplay: _extractDobDMY(_profile),
          todoHomework: _todoHomework,
          materials: _materials,
          hasHomeworkError: _hasHomeworkError,
          hasMaterialsError: _hasMaterialsError,
          homeworkError: _homeworkError,
          materialsError: _materialsError,
          onRefresh: _loadAllData,
          onRetryHomework: _loadHomework,
          onRetryMaterials: _loadMaterials,
          onSwitchTab: _selectTab,
          onOpenMoreSheet: _showMoreBottomSheet,
          onLogout: _logout,
          onOpenTakeHomework: _onOpenTakeHomework,
          onOpenLessonDetail: _showLessonDetailModal,
          lessonsForDay: _getLessonsForDay,
          animateSections: true,
          searchQuery: _searchQuery,
          onClearSearch: _clearSearch,
        );
      case 1:
        return StudentTimetableTab(
          profile: _profile,
          selectedDay: _selectedDay,
          weekOffset: _weekOffset,
          isWeeklyView: _isWeeklyView,
          lessonsForDay: _getLessonsForDay,
          onRefresh: _loadAllData,
          onSelectDay: (day) => setState(() => _selectedDay = day),
          onChangeWeekOffset: (offset) => setState(() => _weekOffset = offset),
          onToggleWeeklyView: (isWeekly) =>
              setState(() => _isWeeklyView = isWeekly),
          onOpenLessonDetail: _showLessonDetailModal,
        );
      case 2:
        return StudentMaterialsTab(
          profile: _profile,
          materials: _materials,
          selectedSubjectFilter: _selectedSubjectFilter,
          hasError: _hasMaterialsError,
          error: _materialsError,
          onRefresh: _loadAllData,
          onRetry: _loadMaterials,
          onSubjectFilterChanged: (subj) =>
              setState(() => _selectedSubjectFilter = subj),
        );
      case 3:
        return StudentHomeworkTab(
          profile: _profile,
          todoHomework: _todoHomework,
          submittedHomework: _submittedHomework,
          hasError: _hasHomeworkError,
          error: _homeworkError,
          onRefresh: _loadAllData,
          onRetry: _loadHomework,
          onOpenTakeHomework: _onOpenTakeHomework,
          onOpenHomeworkResult: _onOpenHomeworkResult,
        );
      case 4:
        return StudentDashboardMarksContent(
          currentMarkbook: _markbook,
          hasMarksError: _hasMarksError,
          error: _marksError,
          profile: _profile,
          marks: _marks,
          onRefresh: _loadAllData,
          onRetry: _loadMarks,
        );
      case 5:
        return StudentNoticesTab(
          profile: _profile,
          notices: _notices,
          unreadCount: _unreadNoticesCount,
          selectedAudience: _selectedNoticeAudience,
          hasError: _hasNoticesError,
          error: _noticesError,
          onRefresh: _loadAllData,
          onRetry: _loadNotices,
          onAudienceChanged: (aud) =>
              setState(() => _selectedNoticeAudience = aud),
          onOpenNoticeDetail: _showNoticeDetailModal,
        );
      default:
        return StudentHomeTab(
          profile: _profile,
          greeting: _getTimeGreeting(),
          dobDisplay: _extractDobDMY(_profile),
          todoHomework: _todoHomework,
          materials: _materials,
          hasHomeworkError: _hasHomeworkError,
          hasMaterialsError: _hasMaterialsError,
          onRefresh: _loadAllData,
          onRetryHomework: _loadHomework,
          onRetryMaterials: _loadMaterials,
          onSwitchTab: _selectTab,
          onOpenMoreSheet: _showMoreBottomSheet,
          onLogout: _logout,
          onOpenTakeHomework: _onOpenTakeHomework,
          onOpenLessonDetail: _showLessonDetailModal,
          lessonsForDay: _getLessonsForDay,
          animateSections: true,
          searchQuery: _searchQuery,
          onClearSearch: _clearSearch,
        );
    }
  }

  String _getTimeGreeting([DateTime? time]) {
    final hour = (time ?? DateTime.now()).hour;
    if (hour >= 5 && hour < 12) {
      return 'Chào buổi sáng ☀️';
    } else if (hour >= 12 && hour < 18) {
      return 'Chào buổi chiều 🌤️';
    } else {
      return 'Chào buổi tối 🌙';
    }
  }

  int get _unreadNoticesCount =>
      _notices.where((n) => n['isRead'] == false).length;

  // ===================== TAB 5: THÔNG BÁO =====================

  void _showNoticeDetailModal(Map<String, dynamic> n) =>
      showStudentNoticeDetailModal(
        context: context,
        n: n,
        portalService: _portalService,
        onMarkedRead: () => setState(() => n['isRead'] = true),
      );

  void _showMoreBottomSheet() => showStudentMoreBottomSheet(
    context: context,
    profile: _profile,
    onSwitchTab: (index) => _selectTab(index),
    onOpenThemeSheet: _showThemeCustomizationSheet,
    onOpenAttendanceSheet: _showAttendanceBottomSheet,
    onReloadData: _loadAllData,
    onLogout: _logout,
  );

  void _showAttendanceBottomSheet() => showStudentAttendanceBottomSheet(
    context: context,
    attendance: _attendance,
  );

  void _showLessonDetailModal({
    required int lessonIndex,
    required String subject,
    required String time,
    required String teacher,
    required String room,
  }) => showStudentLessonDetailModal(
    context: context,
    lessonIndex: lessonIndex,
    subject: subject,
    time: time,
    teacher: teacher,
    room: room,
  );

  void _showThemeCustomizationSheet() {
    setState(() => _showInlineAppearance = true);
  }
}

/// Skeleton cho tab Trang chủ theo shape: tiêu đề + thẻ thống kê + danh sách bài học.
class _StudentDashboardSkeleton extends StatelessWidget {
  const _StudentDashboardSkeleton();

  @override
  Widget build(BuildContext context) {
    return AppShimmer(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const AppShimmerBox(width: 160, height: 20),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: AppShimmerBox(
                    width: double.infinity,
                    height: 84,
                    borderRadius: 8,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: AppShimmerBox(
                    width: double.infinity,
                    height: 84,
                    borderRadius: 8,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            const AppShimmerBox(width: 120, height: 16),
            const SizedBox(height: 12),
            AppShimmerBox(
              width: double.infinity,
              height: 72,
              borderRadius: 8,
            ),
            const SizedBox(height: 10),
            AppShimmerBox(
              width: double.infinity,
              height: 72,
              borderRadius: 8,
            ),
            const SizedBox(height: 10),
            AppShimmerBox(
              width: double.infinity,
              height: 72,
              borderRadius: 8,
            ),
          ],
        ),
      ),
    );
  }
}
