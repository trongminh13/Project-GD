import 'package:material_ui/material_ui.dart';
import 'package:ashadeep/core/theme/theme_manager.dart';
import 'package:ashadeep/core/widgets/collapsible_portal_sidebar.dart';

/// Cấu hình Sidebar Website Quản trị viên (Admin) kế thừa từ [CollapsiblePortalSidebar].
///
/// Đồng bộ giao diện (mở 220px / thu gọn 68px, nút `<< / >>`, hiệu ứng cutout)
/// với Sidebar Giáo viên và Học sinh.
class AdminCollapsibleSidebar extends StatelessWidget {
  final String adminName;
  final String adminSubtitle;
  final ThemeManager? themeManager;
  final VoidCallback onOpenDashboard;
  final VoidCallback onOpenStudents;
  final VoidCallback onOpenTeachers;
  final VoidCallback onOpenClasses;
  final VoidCallback onOpenAcademic;
  final VoidCallback onOpenTimetable;
  final VoidCallback onOpenTeacherAttendance;
  final VoidCallback onOpenReports;
  final VoidCallback onOpenNotices;
  final VoidCallback onOpenBulkImport;
  final VoidCallback? onOpenAppearance;
  final VoidCallback onOpenProfile;
  final VoidCallback onOpenAuditLog;
  final VoidCallback onSyncData;
  final VoidCallback onLogout;
  final bool isDrawerMode;

  const AdminCollapsibleSidebar({
    super.key,
    required this.adminName,
    required this.adminSubtitle,
    required this.onOpenDashboard,
    required this.onOpenStudents,
    required this.onOpenTeachers,
    required this.onOpenClasses,
    required this.onOpenAcademic,
    required this.onOpenTimetable,
    required this.onOpenTeacherAttendance,
    required this.onOpenReports,
    required this.onOpenNotices,
    required this.onOpenBulkImport,
    required this.onOpenProfile,
    required this.onOpenAuditLog,
    required this.onSyncData,
    required this.onLogout,
    this.onOpenAppearance,
    this.themeManager,
    this.isDrawerMode = false,
  });

  @override
  Widget build(BuildContext context) {
    return CollapsiblePortalSidebar(
      isDrawerMode: isDrawerMode,
      expandedWidth: isDrawerMode ? 264.0 : 220.0,
      sidebarKey: isDrawerMode
          ? const Key('admin_mobile_drawer_sidebar')
          : const Key('admin_pinned_sidebar'),
      toggleButtonKey: const Key('admin_sidebar_toggle_btn'),
      activeCutoutKeyPrefix: isDrawerMode
          ? 'admin_drawer_active_cutout_'
          : 'admin_sidebar_active_cutout_',
      accountName: adminName,
      accountSubtitle: adminSubtitle,
      avatarIcon: Icons.admin_panel_settings_rounded,
      selectedItemId: 'tab_0',
      themeManager: themeManager,
      onLogout: onLogout,
      primaryItems: [
        PortalSidebarItem(
          id: 'tab_0',
          icon: Icons.dashboard_outlined,
          activeIcon: Icons.dashboard_rounded,
          label: 'Tổng quan',
          onTap: onOpenDashboard,
        ),
        PortalSidebarItem(
          id: 'students',
          icon: Icons.people_outline,
          activeIcon: Icons.people_rounded,
          label: 'Học sinh',
          onTap: onOpenStudents,
        ),
        PortalSidebarItem(
          id: 'teachers',
          icon: Icons.school_outlined,
          activeIcon: Icons.school_rounded,
          label: 'Giáo viên',
          onTap: onOpenTeachers,
        ),
        PortalSidebarItem(
          id: 'classes',
          icon: Icons.class_outlined,
          activeIcon: Icons.class_rounded,
          label: 'Lớp & Môn học',
          onTap: onOpenClasses,
        ),
        PortalSidebarItem(
          id: 'academic',
          icon: Icons.calendar_month_outlined,
          activeIcon: Icons.calendar_month_rounded,
          label: 'Năm học & Học kỳ',
          onTap: onOpenAcademic,
        ),
        PortalSidebarItem(
          id: 'timetable',
          icon: Icons.schedule_outlined,
          activeIcon: Icons.schedule_rounded,
          label: 'Thời khóa biểu',
          onTap: onOpenTimetable,
        ),
        PortalSidebarItem(
          id: 'teacher_attendance',
          icon: Icons.how_to_reg_outlined,
          activeIcon: Icons.how_to_reg_rounded,
          label: 'Điểm danh GV',
          onTap: onOpenTeacherAttendance,
        ),
        PortalSidebarItem(
          id: 'reports',
          icon: Icons.bar_chart_outlined,
          activeIcon: Icons.bar_chart_rounded,
          label: 'Báo cáo',
          onTap: onOpenReports,
        ),
        PortalSidebarItem(
          id: 'notices',
          icon: Icons.campaign_outlined,
          activeIcon: Icons.campaign_rounded,
          label: 'Thông báo',
          onTap: onOpenNotices,
        ),
      ],
      utilityItems: [
        PortalSidebarItem(
          id: 'bulk_import',
          icon: Icons.upload_file_outlined,
          activeIcon: Icons.upload_file_rounded,
          label: 'Nhập dữ liệu Excel',
          onTap: onOpenBulkImport,
        ),
        if (onOpenAppearance != null)
          PortalSidebarItem(
            id: 'appearance',
            icon: Icons.palette_outlined,
            activeIcon: Icons.palette_rounded,
            label: 'Giao diện & Màu sắc',
            onTap: onOpenAppearance,
          ),
        PortalSidebarItem(
          id: 'profile',
          icon: Icons.person_outline_rounded,
          activeIcon: Icons.person_rounded,
          label: 'Hồ sơ cá nhân',
          onTap: onOpenProfile,
        ),
        PortalSidebarItem(
          id: 'audit_log',
          icon: Icons.history_rounded,
          label: 'Nhật ký hệ thống',
          onTap: onOpenAuditLog,
        ),
        PortalSidebarItem(
          id: 'sync',
          icon: Icons.sync_rounded,
          label: 'Đồng bộ dữ liệu',
          onTap: onSyncData,
        ),
      ],
    );
  }
}
