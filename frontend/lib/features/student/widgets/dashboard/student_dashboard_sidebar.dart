import 'package:material_ui/material_ui.dart';
import 'package:ashadeep/core/theme/theme_manager.dart';
import 'package:ashadeep/core/widgets/collapsible_portal_sidebar.dart';

class StudentDashboardSidebar extends StatelessWidget {
  final ThemeManager? themeManager;
  final String studentName;
  final String studentCode;
  final String className;
  final int selectedIndex;
  final int unreadNoticesCount;
  final bool showInlineAppearance;
  final bool isDrawerMode;
  final VoidCallback onLogout;
  final ValueChanged<int> onSelectTab;
  final VoidCallback onOpenAppearance;
  final VoidCallback onChangePassword;
  final VoidCallback onSupport;
  final VoidCallback onSync;
  final VoidCallback onCloseDrawer;

  const StudentDashboardSidebar({
    super.key,
    required this.themeManager,
    required this.studentName,
    required this.studentCode,
    required this.className,
    required this.selectedIndex,
    required this.unreadNoticesCount,
    required this.showInlineAppearance,
    required this.isDrawerMode,
    required this.onLogout,
    required this.onSelectTab,
    required this.onOpenAppearance,
    required this.onChangePassword,
    required this.onSupport,
    required this.onSync,
    required this.onCloseDrawer,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = themeManager?.isDark ?? false;
    final isPaperEmerald =
        (themeManager?.bgImagePath ?? ThemeManager.paperBackdropKey) ==
        ThemeManager.paperBackdropKey;
    void runAction(VoidCallback action) {
      if (isDrawerMode) {
        onCloseDrawer();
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
      selectedItemId: showInlineAppearance
          ? 'appearance'
          : 'tab_$selectedIndex',
      themeManager: themeManager,
      onLogout: () => runAction(onLogout),
      primaryItems: [
        PortalSidebarItem(
          id: 'tab_0',
          icon: Icons.home_outlined,
          activeIcon: Icons.home_rounded,
          label: 'Trang chủ',
          onTap: () => runAction(() => onSelectTab(0)),
        ),
        PortalSidebarItem(
          id: 'tab_1',
          icon: Icons.calendar_today_outlined,
          activeIcon: Icons.calendar_today_rounded,
          label: 'Lịch học',
          onTap: () => runAction(() => onSelectTab(1)),
        ),
        PortalSidebarItem(
          id: 'tab_2',
          icon: Icons.menu_book_outlined,
          activeIcon: Icons.menu_book_rounded,
          label: 'Sách học',
          onTap: () => runAction(() => onSelectTab(2)),
        ),
        PortalSidebarItem(
          id: 'tab_3',
          icon: Icons.assignment_outlined,
          activeIcon: Icons.assignment_rounded,
          label: 'Bài tập',
          onTap: () => runAction(() => onSelectTab(3)),
        ),
        PortalSidebarItem(
          id: 'tab_4',
          icon: Icons.analytics_outlined,
          activeIcon: Icons.analytics_rounded,
          label: 'Bảng điểm',
          onTap: () => runAction(() => onSelectTab(4)),
        ),
        PortalSidebarItem(
          id: 'tab_5',
          icon: Icons.notifications_outlined,
          activeIcon: Icons.notifications_rounded,
          label: 'Thông báo',
          badgeCount: unreadNoticesCount,
          onTap: () => runAction(() => onSelectTab(5)),
        ),
      ],
      utilityItems: [
        PortalSidebarItem(
          id: 'appearance',
          icon: Icons.palette_outlined,
          activeIcon: Icons.palette_rounded,
          label: 'Giao diện & Màu sắc',
          onTap: () => runAction(onOpenAppearance),
        ),
        PortalSidebarItem(
          id: 'password',
          icon: Icons.lock_reset_outlined,
          label: 'Đổi mật khẩu',
          onTap: () => runAction(onChangePassword),
        ),
        PortalSidebarItem(
          id: 'support',
          icon: Icons.support_agent_outlined,
          label: 'Trợ giúp & Liên hệ',
          onTap: () => runAction(onSupport),
        ),
        PortalSidebarItem(
          id: 'sync',
          icon: Icons.sync_rounded,
          label: 'Đồng bộ dữ liệu',
          onTap: () => runAction(onSync),
        ),
      ],
    );
  }
}
