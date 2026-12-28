import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:ashadeep/utils/constants.dart';
import 'package:ashadeep/core/config/feature_flags.dart';
import 'package:ashadeep/core/widgets/fade_in_list_item.dart';
import 'package:ashadeep/core/widgets/responsive_web_frame.dart';
import 'package:ashadeep/features/admin/screens/student_list_screen.dart';
import 'package:ashadeep/features/admin/screens/teacher_attendance_screen.dart';
import 'package:ashadeep/features/admin/screens/teacher_list_screen.dart';
import 'package:ashadeep/features/admin/screens/class_management_screen.dart';
import 'package:ashadeep/features/admin/screens/edit_timetable_screen.dart';
import 'package:ashadeep/features/admin/screens/send_notices_screen.dart';
import 'package:ashadeep/features/admin/screens/reports_dashboard_screen.dart';
import 'package:ashadeep/features/auth/screens/login_screen.dart';
import 'package:ashadeep/features/profile/screens/profile_screen.dart';
import 'package:ashadeep/core/services/auth_service.dart';
import 'package:ashadeep/core/network/api_timeout_policy.dart';
import 'package:ashadeep/core/widgets/app_portal_drawer.dart';
import 'package:ashadeep/core/widgets/app_shell.dart';
import 'package:ashadeep/core/widgets/app_card_error_with_retry.dart';
import 'package:ashadeep/core/widgets/app_shimmer.dart';
import 'package:ashadeep/core/widgets/demo_mode_banner.dart';
import 'package:ashadeep/features/admin/screens/bulk_import_screen.dart';
import 'package:ashadeep/features/admin/screens/academic_management_screen.dart';
import 'package:ashadeep/features/admin/screens/audit_log_screen.dart';
import 'package:ashadeep/features/admin/widgets/admin_collapsible_sidebar.dart';
import 'package:ashadeep/core/theme/theme_manager.dart';
import 'package:provider/provider.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  final _shellScaffoldKey = GlobalKey<ScaffoldState>();
  DateTime? _lastPressedAt;
  int _studentCount = 0;
  int _teacherCount = 0;
  bool _isLoadingStats = true;
  bool _statsError = false;
  String _adminName = 'Quản trị viên';

  @override
  void initState() {
    super.initState();
    _loadAllData();
  }

  Future<void> _loadAllData() async {
    setState(() {
      _isLoadingStats = true;
      _statsError = false;
    });

    if (ApiConstants.isDemoMode || FeatureFlags.useDemoFallback) {
      if (mounted) {
        setState(() {
          _studentCount = 1250;
          _teacherCount = 68;
          _adminName = 'Ban Quản Trị Hệ Thống';
          _isLoadingStats = false;
          _statsError = false;
        });
      }
      return;
    }

    try {
      await Future.wait([
        _fetchDashboardStats(),
        _fetchAdminProfile(),
      ]).timeout(ApiTimeoutPolicy.fastRead.duration);
    } catch (_) {
      if (mounted) {
        setState(() {
          _isLoadingStats = false;
          _statsError = true;
        });
      }
    }
  }

  Future<void> _fetchAdminProfile() async {
    try {
      final token = await AuthService().getToken();
      if (token == null) return;
      final url = Uri.parse('${ApiConstants.baseUrl}/profile');
      final response = await http.get(
        url,
        headers: {'Authorization': 'Bearer $token'},
      );
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (mounted) {
          setState(() => _adminName = data['name'] ?? 'Quản trị viên');
        }
      }
    } catch (e) {
      // ignore
    }
  }

  Future<void> _fetchDashboardStats() async {
    try {
      final token = await AuthService().getToken();
      if (token == null) {
        // Không có phiên đăng nhập cũng là trạng thái không tải được số liệu.
        if (mounted) {
          setState(() {
            _statsError = true;
            _isLoadingStats = false;
          });
        }
        return;
      }

      var hasError = false;

      // Fetch students count (paginated response)
      final studentsUrl = Uri.parse('${ApiConstants.baseUrl}/students?size=1');
      final studentsResponse = await http.get(
        studentsUrl,
        headers: {'Authorization': 'Bearer $token'},
      );

      if (studentsResponse.statusCode == 200) {
        final data = json.decode(studentsResponse.body);
        if (mounted) {
          setState(() {
            _studentCount = data['totalElements'] ?? 0;
          });
        }
      } else {
        hasError = true;
      }

      // Fetch teachers count (paginated response)
      final teachersUrl = Uri.parse('${ApiConstants.baseUrl}/teachers?size=1');
      final teachersResponse = await http.get(
        teachersUrl,
        headers: {'Authorization': 'Bearer $token'},
      );

      if (teachersResponse.statusCode == 200) {
        final data = json.decode(teachersResponse.body);
        if (mounted) {
          setState(() {
            _teacherCount = data['totalElements'] ?? 0;
          });
        }
      } else {
        hasError = true;
      }

      if (mounted) {
        setState(() {
          _statsError = hasError;
          _isLoadingStats = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _statsError = true;
          _isLoadingStats = false;
        });
      }
    }
  }

  Future<void> _handleLogout() async {
    await AuthService().logout();
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (context) => const LoginScreen()),
    );
  }

  void _handleRefresh() {
    _loadAllData();
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Đang làm mới dữ liệu...'),
        duration: Duration(seconds: 1),
      ),
    );
  }

  void _closeDrawerIfOpen() {
    if (_shellScaffoldKey.currentState?.isDrawerOpen ?? false) {
      Navigator.pop(context);
    }
  }

  ThemeManager? _tryReadThemeManager({bool listen = true}) {
    try {
      return Provider.of<ThemeManager>(context, listen: listen);
    } catch (_) {
      return null;
    }
  }

  void _pushFromSidebar(Widget page, {bool isDrawerMode = false}) {
    if (isDrawerMode) _closeDrawerIfOpen();
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));
  }

  Widget _buildAdminSidebar(
    ThemeManager? themeManager, {
    bool isDrawerMode = false,
  }) {
    return AdminCollapsibleSidebar(
      isDrawerMode: isDrawerMode,
      adminName: _adminName,
      adminSubtitle: 'admin@school.edu',
      themeManager: themeManager,
      onOpenDashboard: () {
        if (isDrawerMode) _closeDrawerIfOpen();
      },
      onOpenStudents: () =>
          _pushFromSidebar(const StudentListScreen(), isDrawerMode: isDrawerMode),
      onOpenTeachers: () =>
          _pushFromSidebar(const TeacherListScreen(), isDrawerMode: isDrawerMode),
      onOpenClasses: () =>
          _pushFromSidebar(const ClassManagementScreen(), isDrawerMode: isDrawerMode),
      onOpenAcademic: () =>
          _pushFromSidebar(const AcademicManagementScreen(), isDrawerMode: isDrawerMode),
      onOpenTimetable: () =>
          _pushFromSidebar(const EditTimetableScreen(), isDrawerMode: isDrawerMode),
      onOpenTeacherAttendance: () =>
          _pushFromSidebar(const TeacherAttendanceScreen(), isDrawerMode: isDrawerMode),
      onOpenReports: () =>
          _pushFromSidebar(const ReportsDashboardScreen(), isDrawerMode: isDrawerMode),
      onOpenNotices: () =>
          _pushFromSidebar(const SendNoticesScreen(), isDrawerMode: isDrawerMode),
      onOpenBulkImport: () =>
          _pushFromSidebar(const BulkImportScreen(), isDrawerMode: isDrawerMode),
      onOpenProfile: () =>
          _pushFromSidebar(const ProfileScreen(), isDrawerMode: isDrawerMode),
      onOpenAuditLog: () =>
          _pushFromSidebar(const AuditLogScreen(), isDrawerMode: isDrawerMode),
      onSyncData: () {
        if (isDrawerMode) _closeDrawerIfOpen();
        _handleRefresh();
      },
      onLogout: () {
        if (isDrawerMode) _closeDrawerIfOpen();
        _handleLogout();
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final drawerItems = <Widget>[
      AppPortalDrawerItem(
        style: AppPortalDrawerStyle.shell,
        icon: Icons.people_outline,
        title: 'Học sinh',
        subtitle: 'Danh sách và hồ sơ học sinh',
        onTap: () {
          _closeDrawerIfOpen();
          Navigator.of(context).push(
            MaterialPageRoute(builder: (context) => const StudentListScreen()),
          );
        },
      ),
      AppPortalDrawerItem(
        style: AppPortalDrawerStyle.shell,
        icon: Icons.school_outlined,
        title: 'Giáo viên',
        subtitle: 'Danh sách và hồ sơ giáo viên',
        onTap: () {
          _closeDrawerIfOpen();
          Navigator.of(context).push(
            MaterialPageRoute(builder: (context) => const TeacherListScreen()),
          );
        },
      ),
      AppPortalDrawerItem(
        style: AppPortalDrawerStyle.shell,
        icon: Icons.person_outline,
        title: 'Hồ sơ cá nhân',
        subtitle: 'Thông tin tài khoản quản trị',
        onTap: () {
          _closeDrawerIfOpen();
          Navigator.of(context).push(
            MaterialPageRoute(builder: (context) => const ProfileScreen()),
          );
        },
      ),
    ];

    final body = Column(
      children: [
        const DemoModeBanner(),
        Expanded(
          child: RefreshIndicator(
            onRefresh: _loadAllData,
            child: SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Tổng quan', style: AppTextStyles.heading2(context)),
                  const SizedBox(height: 16),
                  if (_statsError)
                    FadeInListItem(
                      index: 0,
                      child: AppCardErrorWithRetry(
                        title: 'Không thể tải tổng quan',
                        message:
                            'Không tải được số liệu học sinh và giáo viên.',
                        onRetry: _loadAllData,
                      ),
                    )
                  else
                    Row(
                      children: [
                        Expanded(
                          child: FadeInListItem(
                            index: 0,
                            child: _buildClickableStatCard(
                              context,
                              'Tổng số học sinh',
                              '$_studentCount',
                              Icons.people,
                              AppColors.primaryOf(context),
                              () {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (context) =>
                                        const StudentListScreen(),
                                  ),
                                );
                              },
                              isLoading: _isLoadingStats,
                            ),
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: FadeInListItem(
                            index: 1,
                            child: _buildClickableStatCard(
                              context,
                              'Tổng số giáo viên',
                              '$_teacherCount',
                              Icons.school,
                              AppColors.success,
                              () {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (context) =>
                                        const TeacherListScreen(),
                                  ),
                                );
                              },
                              isLoading: _isLoadingStats,
                            ),
                          ),
                        ),
                      ],
                    ),
                  const SizedBox(height: 24),

                  // Academic Management
                  FadeInListItem(
                    index: 3,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Quản lý học vụ',
                          style: AppTextStyles.heading2(context),
                        ),
                        const SizedBox(height: 16),
                        IntrinsicHeight(
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Expanded(
                                child: ConstrainedBox(
                                  constraints: const BoxConstraints(
                                    minHeight: 112,
                                  ),
                                  child: _buildActionCard(
                                    context,
                                    'Quản lý lớp học',
                                    Icons.meeting_room,
                                    AppColors.primaryOf(context),
                                    () {
                                      Navigator.push(
                                        context,
                                        MaterialPageRoute(
                                          builder: (context) =>
                                              const ClassManagementScreen(),
                                        ),
                                      );
                                    },
                                  ),
                                ),
                              ),
                              const SizedBox(width: 16),
                              Expanded(
                                child: ConstrainedBox(
                                  constraints: const BoxConstraints(
                                    minHeight: 112,
                                  ),
                                  child: _buildActionCard(
                                    context,
                                    'Quản lý thời khóa biểu',
                                    Icons.calendar_today,
                                    AppColors.primaryOf(context),
                                    () {
                                      Navigator.push(
                                        context,
                                        MaterialPageRoute(
                                          builder: (context) =>
                                              const EditTimetableScreen(),
                                        ),
                                      );
                                    },
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                  FadeInListItem(
                    index: 4,
                    child: Text(
                      'Thao tác nhanh',
                      style: AppTextStyles.heading2(context),
                    ),
                  ),
                  const SizedBox(height: 16),
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final cols = ResponsiveWebFrame.gridColumns(
                        constraints.maxWidth,
                        mobile: 2,
                        tablet: 3,
                        desktop: 4,
                      );
                      return GridView.count(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        crossAxisCount: cols,
                        crossAxisSpacing: 16,
                        mainAxisSpacing: 16,
                        childAspectRatio: cols >= 3 ? 1.35 : 1.2,
                        children: [
                          FadeInListItem(
                            index: 5,
                            child: _buildActionCard(
                              context,
                              'Quản lý học phí',
                              Icons.payment,
                              AppColors.primaryOf(context),
                              () {
                                Navigator.of(context).push(
                                  MaterialPageRoute(
                                    builder: (context) =>
                                        const StudentListScreen(),
                                  ),
                                );
                              },
                            ),
                          ),
                          FadeInListItem(
                            index: 6,
                            child: _buildActionCard(
                              context,
                              'Chấm công giáo viên',
                              Icons.edit_calendar,
                              AppColors.primaryOf(context),
                              () {
                                Navigator.of(context).push(
                                  MaterialPageRoute(
                                    builder: (context) =>
                                        const TeacherAttendanceScreen(),
                                  ),
                                );
                              },
                            ),
                          ),
                          FadeInListItem(
                            index: 7,
                            child: _buildActionCard(
                              context,
                              'Gửi thông báo',
                              Icons.message,
                              AppColors.primaryOf(context),
                              () {
                                Navigator.of(context).push(
                                  MaterialPageRoute(
                                    builder: (context) =>
                                        const SendNoticesScreen(),
                                  ),
                                );
                              },
                            ),
                          ),
                          FadeInListItem(
                            index: 8,
                            child: _buildActionCard(
                              context,
                              'Xem báo cáo',
                              Icons.bar_chart,
                              AppColors.primaryOf(context),
                              () {
                                Navigator.of(context).push(
                                  MaterialPageRoute(
                                    builder: (context) =>
                                        const ReportsDashboardScreen(),
                                  ),
                                );
                              },
                            ),
                          ),
                          FadeInListItem(
                            index: 9,
                            child: _buildActionCard(
                              context,
                              'Nhập Excel hàng loạt',
                              Icons.upload_file,
                              AppColors.primaryOf(context),
                              () {
                                Navigator.of(context).push(
                                  MaterialPageRoute(
                                    builder: (context) =>
                                        const BulkImportScreen(),
                                  ),
                                );
                              },
                            ),
                          ),
                          FadeInListItem(
                            index: 10,
                            child: _buildActionCard(
                              context,
                              'Quản lý học vụ',
                              Icons.school_outlined,
                              AppColors.primaryOf(context),
                              () {
                                Navigator.of(context).push(
                                  MaterialPageRoute(
                                    builder: (context) =>
                                        const AcademicManagementScreen(),
                                  ),
                                );
                              },
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );

    return ResponsiveWebFrame.wrap(
      context,
      PopScope(
        canPop: false,
        onPopInvokedWithResult: (bool didPop, dynamic result) {
          if (didPop) return;
          final now = DateTime.now();
          final maxDuration = const Duration(seconds: 2);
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
            } catch (e) {
              SystemNavigator.pop();
            }
          }
        },
        child: Builder(
          builder: (context) {
            final themeManager = _tryReadThemeManager(listen: true);
            final dockedSidebar =
                ResponsiveWebFrame.isDesktop(context) &&
                MediaQuery.sizeOf(context).width >=
                    ResponsiveWebFrame.webPinnedSidebarBreakpoint;
            final appShell = AppShell(
              scaffoldKey: _shellScaffoldKey,
              title: 'Bảng điều khiển Quản trị',
              body: body,
              destinations: const [
                AppShellDestination(
                  icon: Icons.dashboard_outlined,
                  selectedIcon: Icons.dashboard,
                  label: 'Tổng quan',
                ),
              ],
              selectedIndex: 0,
              onDestinationSelected: (_) {},
              accountName: _adminName,
              accountSubtitle: 'admin@school.edu',
              avatarIcon: Icons.person,
              drawerItems: drawerItems,
              mobileDrawer: Drawer(
                width: 264,
                child: _buildAdminSidebar(themeManager, isDrawerMode: true),
              ),
              hidePinnedSidebar: dockedSidebar,
              onLogout: _handleLogout,
              onAccountTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (context) => const ProfileScreen(),
                  ),
                );
              },
              topBarActions: [
                IconButton(
                  icon: const Icon(Icons.refresh),
                  tooltip: 'Làm mới dữ liệu',
                  onPressed: _handleRefresh,
                ),
                if (!ResponsiveWebFrame.isWebPinnedSidebar(context) &&
                    !dockedSidebar)
                  IconButton(
                    icon: const Icon(Icons.logout),
                    tooltip: 'Đăng xuất',
                    onPressed: _handleLogout,
                  ),
              ],
              showMobileBottomNavigation: false,
            );
            if (!dockedSidebar) return appShell;
            return Row(
              children: [
                _buildAdminSidebar(themeManager),
                Expanded(child: appShell),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildClickableStatCard(
    BuildContext context,
    String title,
    String value,
    IconData icon,
    Color color,
    VoidCallback onTap, {
    bool isLoading = false,
  }) {
    return Material(
      color: Theme.of(context).colorScheme.surface,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Icon(icon, color: color, size: 30),
                  Icon(
                    Icons.arrow_forward_ios,
                    color: AppColors.textTertiaryOf(context),
                    size: 16,
                  ),
                ],
              ),
              const SizedBox(height: 12),
              if (isLoading)
                const AppShimmer(
                  child: AppShimmerBox(
                    width: 96,
                    height: 32,
                    borderRadius: 6,
                  ),
                )
              else
                Text(
                  value,
                  style: AppTextStyles.heading2(context).copyWith(fontSize: 28),
                ),
              const SizedBox(height: 4),
              Text(
                title,
                style: AppTextStyles.body(context).copyWith(fontSize: 14),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildActionCard(
    BuildContext context,
    String title,
    IconData icon,
    Color color,
    VoidCallback onTap,
  ) {
    return Material(
      color: Theme.of(context).colorScheme.surface,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              CircleAvatar(
                radius: 24,
                backgroundColor: color.withValues(alpha: 0.1),
                child: Icon(icon, color: color, size: 28),
              ),
              const SizedBox(height: 12),
              Text(
                title,
                style: AppTextStyles.heading2(context).copyWith(fontSize: 16),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
