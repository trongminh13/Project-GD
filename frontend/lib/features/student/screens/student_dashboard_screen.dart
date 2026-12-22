import 'dart:convert';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ashadeep/core/theme/theme_manager.dart';
import 'package:ashadeep/core/services/auth_service.dart';
import 'package:ashadeep/core/services/student_portal_service.dart';
import 'package:ashadeep/core/services/textbook_service.dart';
import 'package:ashadeep/core/services/homework_service.dart';
import 'package:ashadeep/core/theme/app_colors.dart';
import 'package:ashadeep/core/widgets/app_portal_drawer.dart';
import 'package:ashadeep/core/widgets/app_shell.dart';
import 'package:ashadeep/core/widgets/appearance_settings_modal.dart';
import 'package:ashadeep/core/widgets/collapsible_portal_sidebar.dart';
import 'package:ashadeep/core/widgets/fade_in_list_item.dart';
import 'package:ashadeep/core/widgets/floating_support_dialogs.dart';
import 'package:ashadeep/core/widgets/app_card_error_with_retry.dart';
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
import 'package:ashadeep/features/student/widgets/marks/student_marks_tab.dart';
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
          .map((book) => <String, dynamic>{
                ...book,
                'teacherName': book['publisher'] ?? 'Bộ GD&ĐT',
                'fileType': 'PDF',
                'fileSize': book['fileSizeLabel'] ?? 'SGK Điện tử',
                'isTextbook': true,
              })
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
    final theme = Theme.of(context);
    final isDesktop = ResponsiveWebFrame.isDesktop(context);

    final contentColumn = Column(
      children: [
        const DemoModeBanner(),
        Expanded(
          child: _isLoading
              ? Center(
                  child: CircularProgressIndicator(
                    color: AppColors.primaryOf(context),
                  ),
                )
              : FadeInListItem.portal(
                  key: ValueKey('student_tab_$_currentIndex'),
                  index: 0,
                  child: _buildCurrentTab(),
                ),
        ),
      ],
    );

    final body = contentColumn;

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
        rightWebBanner: _buildStudentWebRightAdBanner(context, theme),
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

  Widget _buildStudentWebRightAdBanner(BuildContext context, ThemeData theme) {
    final bannerWidth = ResponsiveWebFrame.webRightBannerWidth(context);
    final isDark = theme.brightness == Brightness.dark;
    return SizedBox(
      key: const Key('student_web_right_ad_banner'),
      width: bannerWidth,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(0, 12, 0, 16),
        child: Container(
          key: const Key('student_web_right_ad_card'),
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFF0E1F4D), Color(0xFF173B8F), Color(0xFF2457C5)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: const BorderRadius.only(
              topLeft: Radius.circular(10),
              bottomLeft: Radius.circular(10),
            ),
            border: Border(
              top: BorderSide(
                color: Colors.white.withValues(alpha: isDark ? 0.14 : 0.24),
              ),
              left: BorderSide(
                color: Colors.white.withValues(alpha: isDark ? 0.14 : 0.24),
              ),
              bottom: BorderSide(
                color: Colors.white.withValues(alpha: isDark ? 0.14 : 0.24),
              ),
            ),
            boxShadow: isDark
                ? null
                : [
                    BoxShadow(
                      color: const Color(0xFF0E1F4D).withValues(alpha: 0.16),
                      blurRadius: 12,
                      offset: const Offset(-2, 4),
                    ),
                  ],
          ),
          child: Stack(
            children: [
              // Hiệu ứng vầng sáng và sao lấp lánh nhẹ ở nền sidebar
              Positioned(
                top: -26,
                right: -24,
                child: IgnorePointer(
                  child: Container(
                    width: 110,
                    height: 110,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RadialGradient(
                        colors: [
                          const Color(0xFFFBBF24).withValues(alpha: 0.22),
                          Colors.transparent,
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              Positioned(
                bottom: 42,
                left: -30,
                child: IgnorePointer(
                  child: Container(
                    width: 120,
                    height: 120,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RadialGradient(
                        colors: [
                          const Color(0xFF38BDF8).withValues(alpha: 0.20),
                          Colors.transparent,
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              Positioned(
                top: 14,
                right: 12,
                child: IgnorePointer(
                  child: Icon(
                    Icons.auto_awesome_rounded,
                    size: 16,
                    color: const Color(0xFFFDE68A).withValues(alpha: 0.72),
                  ),
                ),
              ),
              LayoutBuilder(
                builder: (context, constraints) => SingleChildScrollView(
                  padding: const EdgeInsets.all(14),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      minHeight: (constraints.maxHeight - 28).clamp(
                        0.0,
                        double.infinity,
                      ),
                    ),
                    child: IntrinsicHeight(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.start,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Align(
                            alignment: Alignment.centerLeft,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF59E0B),
                                borderRadius: BorderRadius.circular(5),
                              ),
                              child: const Text(
                                'KHUYẾN HỌC 2026–2027',
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 0.3,
                                  color: Color(0xFF0F172A),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 12),
                          const Text(
                            'Thư viện Học liệu Số 24/7',
                            style: TextStyle(
                              fontSize: 15.5,
                              fontWeight: FontWeight.w800,
                              height: 1.25,
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Kho SGK Chân trời sáng tạo, bài tập ôn luyện theo từng lớp và đề thi học kỳ miễn phí.',
                            style: TextStyle(
                              fontSize: 12.5,
                              height: 1.45,
                              color: Colors.white.withValues(alpha: 0.86),
                            ),
                          ),
                          const SizedBox(height: 14),
                          const Row(
                            children: [
                              Icon(
                                Icons.check_rounded,
                                size: 16,
                                color: Color(0xFF4ADE80),
                              ),
                              SizedBox(width: 7),
                              Expanded(
                                child: Text(
                                  'Sách mới hàng tuần',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          const Row(
                            children: [
                              Icon(
                                Icons.check_rounded,
                                size: 16,
                                color: Color(0xFF4ADE80),
                              ),
                              SizedBox(width: 7),
                              Expanded(
                                child: Text(
                                  'Đồng bộ lịch & bài tập',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          Padding(
                            padding: const EdgeInsets.only(top: 20),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                ElevatedButton(
                                  key: const Key('student_web_right_ad_cta'),
                                  onPressed: () => _selectTab(2),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: Colors.white,
                                    foregroundColor: const Color(0xFF0E1F4D),
                                    elevation: 0,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 11,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    textStyle: const TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  child: const Text('Mở Thư viện SGK →'),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  'Miễn phí theo tài khoản học sinh',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: Colors.white.withValues(alpha: 0.78),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 16),
                          Divider(
                            height: 1,
                            color: Colors.white.withValues(alpha: 0.16),
                          ),
                          const SizedBox(height: 14),
                          const Row(
                            children: [
                              Icon(
                                Icons.auto_awesome_rounded,
                                size: 14,
                                color: Color(0xFFFCD34D),
                              ),
                              SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  'ĐIỂM NHẤN TUẦN HỌC',
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 0.5,
                                    color: Color(0xFFFDE68A),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          _buildRightSidebarSparkTile(
                            icon: Icons.local_fire_department_rounded,
                            iconColor: const Color(0xFFFBBF24),
                            title: 'Chuỗi học tập',
                            subtitle: 'Duy trì mỗi ngày · +50 điểm',
                          ),
                          const SizedBox(height: 8),
                          _buildRightSidebarSparkTile(
                            icon: Icons.sports_esports_rounded,
                            iconColor: const Color(0xFF38BDF8),
                            title: 'Ôn luyện & Thử thách',
                            subtitle: 'Làm bài tập tương tác nhanh',
                            onTap: () => _selectTab(3),
                          ),
                          const Spacer(),
                          const SizedBox(height: 14),
                          Container(
                            key: const Key('student_web_right_sparkle_footer'),
                            padding: const EdgeInsets.all(11),
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                colors: [
                                  Colors.white.withValues(alpha: 0.14),
                                  const Color(0xFF38BDF8).withValues(alpha: 0.12),
                                ],
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                              ),
                              borderRadius: BorderRadius.circular(9),
                              border: Border.all(
                                color: const Color(0xFFFDE68A).withValues(alpha: 0.30),
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Row(
                                  children: [
                                    Icon(
                                      Icons.workspace_premium_rounded,
                                      size: 15,
                                      color: Color(0xFFFCD34D),
                                    ),
                                    SizedBox(width: 6),
                                    Expanded(
                                      child: Text(
                                        'Mục tiêu tuần · 85%',
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w800,
                                          color: Colors.white,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(99),
                                  child: LinearProgressIndicator(
                                    value: 0.85,
                                    minHeight: 5,
                                    backgroundColor:
                                        Colors.white.withValues(alpha: 0.18),
                                    valueColor:
                                        const AlwaysStoppedAnimation<Color>(
                                          Color(0xFFFBBF24),
                                        ),
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  'Học bạ số 4.0 · Chuẩn Bộ GD&ĐT',
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w600,
                                    color: Colors.white.withValues(alpha: 0.82),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildRightSidebarSparkTile({
    required IconData icon,
    required Color iconColor,
    required String title,
    required String subtitle,
    VoidCallback? onTap,
  }) {
    final content = Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.white.withValues(alpha: 0.16)),
      ),
      child: Row(
        children: [
          Container(
            width: 26,
            height: 26,
            decoration: BoxDecoration(
              color: iconColor.withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(7),
            ),
            child: Icon(icon, size: 15, color: iconColor),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                    height: 1.2,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: TextStyle(
                    fontSize: 10.5,
                    color: Colors.white.withValues(alpha: 0.78),
                    height: 1.2,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
    if (onTap == null) return content;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: content,
    );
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
  }) {
    final isDark = themeManager?.isDark ?? false;
    final isPaperEmerald =
        (themeManager?.bgImagePath ?? ThemeManager.paperBackdropKey) ==
            ThemeManager.paperBackdropKey;
    void runAction(VoidCallback action) {
      if (isDrawerMode) {
        _closeDrawerIfOpen();
      }
      action();
    }

    return CollapsiblePortalSidebar(
      isDrawerMode: isDrawerMode,
      expandedWidth: isDrawerMode ? 264.0 : 220.0,
      sidebarKey: isDrawerMode
          ? const Key('student_mobile_drawer_sidebar')
          : const Key('student_pinned_sidebar'),
      toggleButtonKey: const Key('student_sidebar_toggle_btn'),
      activeCutoutKeyPrefix: isDrawerMode
          ? 'student_drawer_active_cutout_'
          : 'student_sidebar_active_cutout_',
      activeBgColor: isPaperEmerald
          ? (isDark ? const Color(0xFF0B2E33) : const Color(0xFFCCFFFF))
          : null,
      activeFgColor: isPaperEmerald
          ? (isDark ? const Color(0xFF67E8F9) : const Color(0xFF0E3A4D))
          : null,
      accountName: studentName,
      accountSubtitle: 'Mã HS: $studentCode · $className',
      avatarIcon: Icons.face_rounded,
      selectedItemId: _showInlineAppearance ? 'appearance' : 'tab_$_currentIndex',
      themeManager: themeManager,
      onLogout: () => runAction(_logout),
      primaryItems: [
        PortalSidebarItem(
          id: 'tab_0',
          icon: Icons.home_outlined,
          activeIcon: Icons.home_rounded,
          label: 'Trang chủ',
          onTap: () => runAction(() => _selectTab(0)),
        ),
        PortalSidebarItem(
          id: 'tab_1',
          icon: Icons.calendar_today_outlined,
          activeIcon: Icons.calendar_today_rounded,
          label: 'Lịch học',
          onTap: () => runAction(() => _selectTab(1)),
        ),
        PortalSidebarItem(
          id: 'tab_2',
          icon: Icons.menu_book_outlined,
          activeIcon: Icons.menu_book_rounded,
          label: 'Sách học',
          onTap: () => runAction(() => _selectTab(2)),
        ),
        PortalSidebarItem(
          id: 'tab_3',
          icon: Icons.assignment_outlined,
          activeIcon: Icons.assignment_rounded,
          label: 'Bài tập',
          onTap: () => runAction(() => _selectTab(3)),
        ),
        PortalSidebarItem(
          id: 'tab_4',
          icon: Icons.analytics_outlined,
          activeIcon: Icons.analytics_rounded,
          label: 'Bảng điểm',
          onTap: () => runAction(() => _selectTab(4)),
        ),
        PortalSidebarItem(
          id: 'tab_5',
          icon: Icons.notifications_outlined,
          activeIcon: Icons.notifications_rounded,
          label: 'Thông báo',
          badgeCount: _unreadNoticesCount,
          onTap: () => runAction(() => _selectTab(5)),
        ),
      ],
      utilityItems: [
        PortalSidebarItem(
          id: 'appearance',
          icon: Icons.palette_outlined,
          activeIcon: Icons.palette_rounded,
          label: 'Giao diện & Màu sắc',
          onTap: () => runAction(_showThemeCustomizationSheet),
        ),
        PortalSidebarItem(
          id: 'password',
          icon: Icons.lock_reset_outlined,
          label: 'Đổi mật khẩu',
          onTap: () => runAction(_showChangePasswordDialog),
        ),
        PortalSidebarItem(
          id: 'support',
          icon: Icons.support_agent_outlined,
          label: 'Trợ giúp & Liên hệ',
          onTap: () => runAction(_showSupportDialog),
        ),
        PortalSidebarItem(
          id: 'sync',
          icon: Icons.sync_rounded,
          label: 'Đồng bộ dữ liệu',
          onTap: () => runAction(_loadAllData),
        ),
      ],
    );
  }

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
        return _buildMarksTab(error: _marksError);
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

  Widget _buildMarksTab({Object? error}) {
    final markbook = _markbook;
    if (markbook == null) {
      // Nếu có error từ dashboard (401/403/404/423), hiện card lỗi ngay.
      if (error != null) {
        return Center(
          child: AppCardErrorWithRetry(
            title: 'Không thể tải học bạ',
            onRetry: _loadMarks,
            error: error,
          ),
        );
      }
      // Không có học bạ thật: phân biệt lỗi request với chưa có dữ liệu.
      // Lỗi tải giữ nguyên thẻ lỗi + thử lại; chưa có dữ liệu thì vẫn hiển thị
      // sổ điểm (lưới mặc định) với dữ liệu rỗng để không mất khung bảng.
      if (_hasMarksError) {
        return RefreshIndicator(
          color: AppColors.primary,
          onRefresh: _loadAllData,
          child: ListView(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
            children: [
              AppCardErrorWithRetry(
                title: 'Không thể tải học bạ',
                message: 'Không thể kết nối máy chủ để tải học bạ của em.',
                onRetry: _loadMarks,
              ),
            ],
          ),
        );
      }

      final profile = _profile;
      final emptyMarkbook = StudentMarkbook(
        studentId: (profile?['studentId'] as num?)?.toInt() ?? 0,
        studentName: profile?['fullName']?.toString() ?? 'Học sinh',
        educationLevel: profile?['educationLevel']?.toString() ?? 'PRIMARY',
        educationLevelDisplayName:
            profile?['educationLevelDisplayName']?.toString() ?? 'Tiểu học',
        className: profile?['className']?.toString(),
        schoolName: profile?['schoolName']?.toString(),
        subjects: const [],
      );
      final classTeacher = profile?['classTeacher']?.toString() ?? '';

      return Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.06),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppColors.primary.withValues(alpha: 0.2)),
              ),
              child: const Row(
                children: [
                  Icon(Icons.info_outline, size: 16, color: AppColors.primary),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Chưa có dữ liệu học bạ. Nhà trường chưa cập nhật điểm.',
                      style: TextStyle(fontSize: 12, color: AppColors.textSub),
                    ),
                  ),
                ],
              ),
            ),
          ),
          Expanded(
            child: StudentMarksTab(
              markbook: emptyMarkbook,
              level: emptyMarkbook.educationLevel,
              classTeacher: classTeacher,
              rawMarks: _marks,
              onRefresh: _loadAllData,
            ),
          ),
        ],
      );
    }
    final classTeacher = _profile?['classTeacher']?.toString() ?? '';
    return StudentMarksTab(
      markbook: markbook,
      level: markbook.educationLevel,
      classTeacher: classTeacher,
      rawMarks: _marks,
      onRefresh: _loadAllData,
    );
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
