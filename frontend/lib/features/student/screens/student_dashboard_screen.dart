import 'dart:convert';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ashadeep/core/theme/theme_manager.dart';
import 'package:ashadeep/core/services/auth_service.dart';
import 'package:ashadeep/core/services/student_portal_service.dart';
import 'package:ashadeep/core/services/homework_service.dart';
import 'package:ashadeep/core/theme/app_colors.dart';
import 'package:ashadeep/core/widgets/app_portal_drawer.dart';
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
import 'package:ashadeep/features/student/widgets/sheets/student_theme_sheet.dart';

class StudentDashboardScreen extends StatefulWidget {
  const StudentDashboardScreen({super.key});

  @override
  State<StudentDashboardScreen> createState() => _StudentDashboardScreenState();
}

class _StudentDashboardScreenState extends State<StudentDashboardScreen> {
  final _portalService = StudentPortalService();
  final _homeworkService = HomeworkService();

  int _currentIndex =
      0; // 0: Trang chủ, 1: Lịch học, 2: Học liệu, 3: Bài tập, 4: Thêm
  bool _hasAnimatedHomeTab = false;
  bool _isLoading = true;
  bool _hasHomeworkError = false;
  bool _hasMaterialsError = false;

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

  StudentMarkbook? _markbook;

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
        setState(() {
          _profile = profileData;
          _isLoading = false; // Có profile là hiển thị khung trang chủ ngay
        });
        final level = EducationLevelHelper.fromGrade(
          _profile?['grade'],
          _profile?['educationLevel'],
        );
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
          _markbook =
              mb ??
              (FeatureFlags.useDemoFallback
                  ? _getAdaptiveMockMarkbook()
                  : null);
        });
      }
    } catch (_) {
      if (mounted && FeatureFlags.useDemoFallback) {
        setState(() {
          _marks = _getAdaptiveMockMarks(level);
          _markbook = _getAdaptiveMockMarkbook();
        });
      }
    }
  }

  Future<void> _loadHomework() async {
    final level = EducationLevelHelper.fromGrade(
      _profile?['grade'],
      _profile?['educationLevel'],
    );
    setState(() => _hasHomeworkError = false);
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
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          if (FeatureFlags.useDemoFallback) {
            _homework = _getAdaptiveMockHomework(level);
            _hasHomeworkError = false;
          } else {
            _homework = [];
            _hasHomeworkError = true;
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
    setState(() => _hasMaterialsError = false);
    try {
      final mat = await _portalService.getMyMaterials();
      if (mounted) {
        setState(() {
          if (mat.isNotEmpty) {
            _materials = mat;
          } else if (FeatureFlags.useDemoFallback) {
            _materials = _getAdaptiveMockMaterials(level);
          } else {
            _materials = [];
          }
          _hasMaterialsError = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          if (FeatureFlags.useDemoFallback) {
            _materials = _getAdaptiveMockMaterials(level);
            _hasMaterialsError = false;
          } else {
            _materials = [];
            _hasMaterialsError = true;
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
        });
      }
    } catch (_) {
      if (mounted && FeatureFlags.useDemoFallback) {
        setState(() => _notices = _getAdaptiveMockNotices(level));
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
    final bgImagePath = themeManager?.bgImagePath ?? 'images/school.jpg';

    final isDesktop = MediaQuery.sizeOf(context).width >= 900;
    final mainBody = SafeArea(
      child: Column(
        children: [
          const DemoModeBanner(),
          Expanded(
            child: _isLoading
                ? const Center(
                    child: CircularProgressIndicator(color: AppColors.primary),
                  )
                : _buildCurrentTab(),
          ),
        ],
      ),
    );

    final scaffold = Scaffold(
      backgroundColor: Colors.transparent,
      drawer: _buildStudentDrawer(),
      drawerEnableOpenDragGesture: true,
      drawerEdgeDragWidth: 60.0,
      body: isDesktop
          ? Row(
              children: [
                NavigationRail(
                  selectedIndex: _currentIndex,
                  onDestinationSelected: (index) => _selectTab(index),
                  backgroundColor: Colors.white,
                  labelType: NavigationRailLabelType.all,
                  selectedIconTheme: const IconThemeData(
                    color: AppColors.primary,
                  ),
                  unselectedIconTheme: const IconThemeData(
                    color: AppColors.textSub,
                  ),
                  selectedLabelTextStyle: const TextStyle(
                    color: AppColors.primary,
                    fontWeight: FontWeight.w600,
                    fontSize: 12,
                  ),
                  unselectedLabelTextStyle: const TextStyle(
                    color: AppColors.textSub,
                    fontSize: 12,
                  ),
                  destinations: [
                    const NavigationRailDestination(
                      icon: Icon(Icons.home_outlined),
                      selectedIcon: Icon(Icons.home),
                      label: Text('Trang chủ'),
                    ),
                    const NavigationRailDestination(
                      icon: Icon(Icons.calendar_today_outlined),
                      selectedIcon: Icon(Icons.calendar_today),
                      label: Text('Lịch học'),
                    ),
                    const NavigationRailDestination(
                      icon: Icon(Icons.menu_book_outlined),
                      selectedIcon: Icon(Icons.menu_book),
                      label: Text('Sách học'),
                    ),
                    const NavigationRailDestination(
                      icon: Icon(Icons.assignment_outlined),
                      selectedIcon: Icon(Icons.assignment),
                      label: Text('Bài tập'),
                    ),
                    const NavigationRailDestination(
                      icon: Icon(Icons.analytics_outlined),
                      selectedIcon: Icon(Icons.analytics),
                      label: Text('Bảng điểm'),
                    ),
                    NavigationRailDestination(
                      icon: _unreadNoticesCount > 0
                          ? Badge.count(
                              count: _unreadNoticesCount,
                              backgroundColor: AppColors.error,
                              child: const Icon(Icons.notifications_outlined),
                            )
                          : const Icon(Icons.notifications_outlined),
                      selectedIcon: _unreadNoticesCount > 0
                          ? Badge.count(
                              count: _unreadNoticesCount,
                              backgroundColor: AppColors.error,
                              child: const Icon(Icons.notifications),
                            )
                          : const Icon(Icons.notifications),
                      label: const Text('Thông báo'),
                    ),
                  ],
                ),
                const VerticalDivider(
                  width: 1,
                  thickness: 1,
                  color: AppColors.border,
                ),
                Expanded(child: mainBody),
              ],
            )
          : mainBody,
      bottomNavigationBar: isDesktop
          ? null
          : Container(
              decoration: const BoxDecoration(
                color: Colors.white,
                border: Border(
                  top: BorderSide(color: AppColors.border, width: 1.0),
                ),
              ),
              child: BottomNavigationBar(
                currentIndex: _currentIndex,
                onTap: (index) => _selectTab(index),
                type: BottomNavigationBarType.fixed,
                backgroundColor: Colors.white,
                selectedItemColor: AppColors.primary,
                unselectedItemColor: AppColors.textSub,
                selectedFontSize: 12,
                unselectedFontSize: 12,
                selectedLabelStyle: const TextStyle(
                  fontWeight: FontWeight.w600,
                ),
                elevation: 0,
                items: [
                  const BottomNavigationBarItem(
                    icon: Icon(Icons.home_outlined),
                    activeIcon: Icon(Icons.home),
                    label: 'Trang chủ',
                  ),
                  const BottomNavigationBarItem(
                    icon: Icon(Icons.calendar_today_outlined),
                    activeIcon: Icon(Icons.calendar_today),
                    label: 'Lịch học',
                  ),
                  const BottomNavigationBarItem(
                    icon: Icon(Icons.menu_book_outlined),
                    activeIcon: Icon(Icons.menu_book),
                    label: 'Sách học',
                  ),
                  const BottomNavigationBarItem(
                    icon: Icon(Icons.assignment_outlined),
                    activeIcon: Icon(Icons.assignment),
                    label: 'Bài tập',
                  ),
                  const BottomNavigationBarItem(
                    icon: Icon(Icons.analytics_outlined),
                    activeIcon: Icon(Icons.analytics),
                    label: 'Bảng điểm',
                  ),
                  BottomNavigationBarItem(
                    icon: _unreadNoticesCount > 0
                        ? Badge.count(
                            count: _unreadNoticesCount,
                            backgroundColor: AppColors.error,
                            child: const Icon(Icons.notifications_outlined),
                          )
                        : const Icon(Icons.notifications_outlined),
                    activeIcon: _unreadNoticesCount > 0
                        ? Badge.count(
                            count: _unreadNoticesCount,
                            backgroundColor: AppColors.error,
                            child: const Icon(Icons.notifications),
                          )
                        : const Icon(Icons.notifications),
                    label: 'Thông báo',
                  ),
                ],
              ),
            ),
    );

    // Giao diện App Mobile chứa hình nền học đường động với hiệu ứng Bokeh Blur
    final Widget mobileApp = ClipRRect(
      borderRadius: BorderRadius.zero,
      child: Stack(
        children: [
          // 1. Hình nền học đường được chọn bởi người dùng với hiệu ứng Mờ nhẹ Soft Focus (2px) trong trẻo, sắc nét
          Positioned.fill(
            child: ClipRect(
              child: ImageFiltered(
                imageFilter: ImageFilter.blur(sigmaX: 2.0, sigmaY: 2.0),
                child: Transform.scale(
                  scale:
                      1.02, // Giảm scale tối thiểu, tránh viền mờ màu trắng ở 4 góc cạnh
                  child: Image.asset(
                    bgImagePath,
                    fit: BoxFit.cover,
                    errorBuilder: (context, error, stackTrace) =>
                        Container(color: Colors.white),
                  ),
                ),
              ),
            ),
          ),
          // 2. Lớp phủ làm dịu mỏng nhẹ 8% trắng giúp ảnh trong trẻo rực rỡ và thẻ trắng nổi khối 3D
          Positioned.fill(
            child: Container(color: Colors.white.withValues(alpha: 0.08)),
          ),
          // 3. Toàn bộ nội dung giao diện Scaffold của học sinh
          scaffold,
        ],
      ),
    );

    // Khi chạy trên Desktop Web: Bọc khung 1200px cân đối; trên Mobile/Native giữ full màn hình
    return ResponsiveWebFrame.wrap(context, mobileApp);
  }

  Widget _buildStudentDrawer() {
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
    final educationLevel = EducationLevelHelper.fromGrade(
      _profile?['grade'],
      _profile?['educationLevel'],
    );
    final schoolName =
        _profile?['schoolName']?.toString() ??
        EducationLevelHelper.getSchoolName(educationLevel);
    final classTeacher = _profile?['classTeacher'] ?? 'Cô Lê Thu Hà';

    return AppPortalDrawer(
      accountName: studentName,
      accountSubtitle: 'Mã HS: $studentCode · $className · GVCN $classTeacher',
      avatarIcon: Icons.face,
      menuItems: [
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
          icon: Icons.palette_outlined,
          title: 'Cài đặt giao diện & Màu sắc',
          subtitle: 'Hình nền, màu chữ hiển thị',
          onTap: () {
            Navigator.of(context).pop();
            _showMoreBottomSheet();
          },
        ),
        AppPortalDrawerItem(
          icon: Icons.lock_reset_outlined,
          title: 'Đổi mật khẩu',
          subtitle: 'Bảo mật tài khoản học sinh',
          onTap: () {
            Navigator.of(context).pop();
            _showChangePasswordDialog();
          },
        ),
        AppPortalDrawerItem(
          icon: Icons.support_agent_outlined,
          title: 'Trợ giúp & Liên hệ nhà trường',
          subtitle: 'Hotline, phòng giáo vụ, email',
          onTap: () {
            Navigator.of(context).pop();
            _showSupportDialog();
          },
        ),
        const Divider(),
        AppPortalDrawerItem(
          icon: Icons.sync_outlined,
          title: 'Đồng bộ / Tải lại dữ liệu',
          subtitle: 'Cập nhật điểm, bài tập & thông báo',
          onTap: () {
            Navigator.of(context).pop();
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
      ],
      logoutLabel: 'Đăng xuất tài khoản',
      footerText: 'Đại Việt School Portal · v2.4 (Build 2026)',
      onLogout: () {
        Navigator.of(context).pop();
        _logout();
      },
    );
  }

  void _selectTab(int index) {
    setState(() {
      if (index != 0) _hasAnimatedHomeTab = true;
      _currentIndex = index;
    });
  }

  Widget _buildCurrentTab() {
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
          onRefresh: _loadAllData,
          onRetryHomework: _loadHomework,
          onRetryMaterials: _loadMaterials,
          onSwitchTab: _selectTab,
          onOpenMoreSheet: _showMoreBottomSheet,
          onLogout: _logout,
          onOpenTakeHomework: _onOpenTakeHomework,
          onOpenLessonDetail: _showLessonDetailModal,
          lessonsForDay: _getLessonsForDay,
          animateSections: !_hasAnimatedHomeTab,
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
          onRefresh: _loadAllData,
          onRetry: _loadHomework,
          onOpenTakeHomework: _onOpenTakeHomework,
          onOpenHomeworkResult: _onOpenHomeworkResult,
        );
      case 4:
        return _buildMarksTab();
      case 5:
        return StudentNoticesTab(
          profile: _profile,
          notices: _notices,
          unreadCount: _unreadNoticesCount,
          selectedAudience: _selectedNoticeAudience,
          onRefresh: _loadAllData,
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
          animateSections: !_hasAnimatedHomeTab,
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

  Widget _buildMarksTab() {
    final markbook = _markbook ?? _getAdaptiveMockMarkbook();
    final level = markbook.educationLevel;
    final classTeacher = _profile?['classTeacher'] ?? 'Cô Lê Thu Hà';
    return StudentMarksTab(
      markbook: markbook,
      level: level,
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

  void _showThemeCustomizationSheet() =>
      showStudentThemeCustomizationSheet(context);
}
