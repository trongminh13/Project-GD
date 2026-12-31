import 'package:material_ui/material_ui.dart';
import 'package:ashadeep/core/theme/theme_manager.dart';
import 'package:ashadeep/core/widgets/collapsible_portal_sidebar.dart';

/// Cấu hình Sidebar Website Giáo viên kế thừa từ [CollapsiblePortalSidebar].
class TeacherCollapsibleSidebar extends StatelessWidget {
  final String teacherName;
  final String teacherSubtitle;
  final int selectedTabIndex;
  final ThemeManager? themeManager;
  final ValueChanged<int> onSelectTab;
  final VoidCallback onOpenAppearance;
  final VoidCallback onSyncData;
  final VoidCallback onLogout;
  final bool isDrawerMode;
  final bool isSyncing;

  const TeacherCollapsibleSidebar({
    super.key,
    required this.teacherName,
    required this.teacherSubtitle,
    required this.selectedTabIndex,
    required this.onSelectTab,
    required this.onOpenAppearance,
    required this.onSyncData,
    required this.onLogout,
    this.themeManager,
    this.isDrawerMode = false,
    this.isSyncing = false,
  });

  String? get _selectedItemId {
    if (selectedTabIndex == 7) {
      return 'appearance';
    }
    if (selectedTabIndex >= 0 && selectedTabIndex <= 6) {
      return 'tab_$selectedTabIndex';
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    return CollapsiblePortalSidebar(
      isDrawerMode: isDrawerMode,
      expandedWidth: isDrawerMode ? 264.0 : 220.0,
      sidebarKey: isDrawerMode
          ? const Key('teacher_mobile_drawer_sidebar')
          : const Key('teacher_pinned_sidebar'),
      toggleButtonKey: const Key('teacher_sidebar_toggle_btn'),
      activeCutoutKeyPrefix: isDrawerMode
          ? 'teacher_drawer_active_cutout_'
          : 'teacher_sidebar_active_cutout_',
      accountName: teacherName,
      accountSubtitle: teacherSubtitle,
      avatarIcon: Icons.person_rounded,
      selectedItemId: _selectedItemId,
      themeManager: themeManager,
      onLogout: onLogout,
      primaryItems: [
        PortalSidebarItem(
          id: 'tab_0',
          icon: Icons.home_outlined,
          activeIcon: Icons.home_rounded,
          label: 'Trang chủ',
          onTap: () => onSelectTab(0),
        ),
        PortalSidebarItem(
          id: 'tab_1',
          icon: Icons.class_outlined,
          activeIcon: Icons.class_rounded,
          label: 'Lớp của tôi',
          onTap: () => onSelectTab(1),
        ),
        PortalSidebarItem(
          id: 'tab_2',
          icon: Icons.how_to_reg_outlined,
          activeIcon: Icons.how_to_reg_rounded,
          label: 'Điểm danh',
          onTap: () => onSelectTab(2),
        ),
        PortalSidebarItem(
          id: 'tab_3',
          icon: Icons.assignment_outlined,
          activeIcon: Icons.assignment_rounded,
          label: 'Bài tập',
          onTap: () => onSelectTab(3),
        ),
        PortalSidebarItem(
          id: 'tab_4',
          icon: Icons.apps_outlined,
          activeIcon: Icons.apps_rounded,
          label: 'Thêm',
          onTap: () => onSelectTab(4),
        ),
      ],
      utilityItems: [
        PortalSidebarItem(
          id: 'appearance',
          icon: Icons.palette_outlined,
          activeIcon: Icons.palette_rounded,
          label: 'Giao diện & Màu sắc',
          onTap: onOpenAppearance,
        ),
        PortalSidebarItem(
          id: 'tab_5',
          icon: Icons.person_outline_rounded,
          activeIcon: Icons.person_rounded,
          label: 'Hồ sơ cá nhân',
          onTap: () => onSelectTab(5),
        ),
        PortalSidebarItem(
          id: 'tab_6',
          icon: Icons.menu_book_outlined,
          activeIcon: Icons.menu_book_rounded,
          label: 'Tài liệu & Sách PDF',
          onTap: () => onSelectTab(6),
        ),
        PortalSidebarItem(
          id: 'sync',
          icon: Icons.sync_rounded,
          label: 'Đồng bộ dữ liệu',
          isLoading: isSyncing,
          enabled: !isSyncing,
          onTap: onSyncData,
        ),
      ],
    );
  }
}
