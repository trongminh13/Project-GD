import 'package:material_ui/material_ui.dart';
import 'package:ashadeep/core/widgets/app_portal_drawer.dart';
import 'package:ashadeep/core/widgets/portal_cutout_bottom_bar.dart';
import 'package:ashadeep/core/widgets/responsive_web_frame.dart';
import 'package:ashadeep/utils/constants.dart';
import 'package:ashadeep/core/widgets/app_shell/app_shell_backdrop.dart';
import 'package:ashadeep/core/widgets/app_shell/desktop_horizontal_navigation.dart';
import 'package:ashadeep/core/widgets/app_shell/app_shell_header_identity.dart';
import 'package:ashadeep/core/widgets/app_shell/app_shell_header_brand.dart';
import 'package:ashadeep/core/widgets/app_shell/app_shell_header_search.dart';
import 'package:ashadeep/core/widgets/app_shell/app_shell_header_notifications.dart';

export 'package:ashadeep/core/widgets/app_shell/app_shell_backdrop.dart'
    show AppThemedBackdrop, PortalPaperBackdrop;
export 'package:ashadeep/core/widgets/app_shell/desktop_horizontal_navigation.dart'
    show DesktopHorizontalNavBar, DesktopHorizontalNavItem;

/// Báo hiệu cho các widget con (như [StudentPageFrame]) biết đang nằm trong
/// bố cục 2 sidebar có [AppShell.desktopSidebar] để tự động bỏ vỏ hộp trắng ngoài.
class AppShellSidebarScope extends InheritedWidget {
  final bool hasDesktopSidebar;

  const AppShellSidebarScope({
    super.key,
    required this.hasDesktopSidebar,
    required super.child,
  });

  static bool of(BuildContext context) {
    return context
            .dependOnInheritedWidgetOfExactType<AppShellSidebarScope>()
            ?.hasDesktopSidebar ??
        false;
  }

  @override
  bool updateShouldNotify(covariant AppShellSidebarScope oldWidget) {
    return oldWidget.hasDesktopSidebar != hasDesktopSidebar;
  }
}

/// Một đích đến chính của shell (sidebar desktop / bottom navigation mobile).
class AppShellDestination {
  const AppShellDestination({
    required this.icon,
    required this.label,
    this.selectedIcon,
    this.badgeCount,
  });

  final IconData icon;
  final IconData? selectedIcon;
  final String label;
  final int? badgeCount;
}

/// Chrome dùng chung cho phase 1.
///
/// Shell sở hữu: breakpoint, sidebar/top bar desktop, bottom nav + drawer mobile,
/// Scaffold/SafeArea, selected destination, content width và responsive behavior.
/// Screen chỉ cung cấp [body], cấu hình điều hướng và callback của chính nó.
class AppShell extends StatelessWidget {
  const AppShell({
    super.key,
    required this.title,
    required this.body,
    required this.destinations,
    required this.selectedIndex,
    required this.onDestinationSelected,
    required this.accountName,
    required this.accountSubtitle,
    required this.avatarIcon,
    required this.drawerItems,
    this.onLogout,
    this.logoutLabel = 'Đăng xuất',
    this.footerText,
    this.topBarActions = const <Widget>[],
    this.backgroundColor,
    this.drawerEdgeDragWidth = 60.0,
    this.showMobileBottomNavigation = true,
    this.searchHint,
    this.searchController,
    this.onSearchSubmitted,
    this.onSearchChanged,
    this.onClearSearch,
    this.navContextLabel,
    this.scaffoldKey,
    this.rightWebBanner,
    this.onAccountTap,
    this.onNotificationTap,
    this.onUtilityHelpTap,
    this.unreadNotificationCount,
    this.desktopBackdrop,
    this.floatingOverlay,
    this.desktopSidebar,
    this.mobileDrawer,
    this.suppressBottomSelection = false,
    this.bottomActiveBgColor,
    this.bottomActiveFgColor,
    this.floatingMobileHeader = false,
    this.mobileBackdrop,
    this.hidePinnedSidebar = false,
  });

  final String title;
  final Widget body;
  final List<AppShellDestination> destinations;
  final int selectedIndex;
  final ValueChanged<int> onDestinationSelected;

  final String accountName;
  final String accountSubtitle;
  final IconData avatarIcon;
  final List<Widget> drawerItems;
  final VoidCallback? onLogout;
  final String logoutLabel;
  final String? footerText;

  final List<Widget> topBarActions;
  final Color? backgroundColor;
  final double drawerEdgeDragWidth;
  final bool showMobileBottomNavigation;
  final String? searchHint;
  final TextEditingController? searchController;
  final ValueChanged<String>? onSearchSubmitted;
  final ValueChanged<String>? onSearchChanged;
  final VoidCallback? onClearSearch;
  final String? navContextLabel;
  final Key? scaffoldKey;
  final Widget? rightWebBanner;
  final VoidCallback? onAccountTap;
  final VoidCallback? onNotificationTap;
  final VoidCallback? onUtilityHelpTap;
  final int? unreadNotificationCount;
  final Widget? desktopBackdrop;
  final Widget? floatingOverlay;
  final Widget? desktopSidebar;
  final Widget? mobileDrawer;
  final bool suppressBottomSelection;
  final Color? bottomActiveBgColor;
  final Color? bottomActiveFgColor;
  final bool floatingMobileHeader;
  final Widget? mobileBackdrop;
  final bool hidePinnedSidebar;

  static const double desktopTopBarHeight = 56;
  static const double desktopContentMaxWidth = 1440;
  static const double desktopNavMaxWidth = 1240;

  AppPortalDrawer _buildDrawer({bool docked = false}) {
    return AppPortalDrawer(
      key: docked ? const Key('app_shell_pinned_sidebar') : null,
      accountName: accountName,
      accountSubtitle: accountSubtitle,
      avatarIcon: avatarIcon,
      menuItems: drawerItems,
      onLogout: onLogout,
      logoutLabel: logoutLabel,
      footerText: footerText,
      style: AppPortalDrawerStyle.shell,
      docked: docked,
    );
  }

  /// Nút mở drawer do shell sở hữu, dùng được ở cả desktop lẫn mobile.
  ///
  /// Phải nằm trong một [Builder] để `Scaffold.of` trỏ đúng Scaffold của shell.
  Widget _buildDrawerButton() {
    return Builder(
      builder: (scaffoldContext) => IconButton(
        icon: const Icon(Icons.menu),
        tooltip: 'Mở menu điều hướng',
        onPressed: () => Scaffold.of(scaffoldContext).openDrawer(),
      ),
    );
  }

  int get _resolvedUnreadCount {
    if (unreadNotificationCount != null) return unreadNotificationCount!;
    for (final d in destinations) {
      if (d.badgeCount != null && d.badgeCount! > 0) return d.badgeCount!;
    }
    return 0;
  }

  Widget _buildWebUtilityBar(BuildContext context) => AppShellWebUtilityBar(
    onNotificationTap: onNotificationTap,
    onUtilityHelpTap: onUtilityHelpTap,
    maxWidth: desktopContentMaxWidth,
  );

  Widget _buildHeaderBrandZone(
    BuildContext context,
    Color primary, {
    bool compact = false,
    bool hideMenuButton = false,
  }) => AppShellBrandZone(
    title: title,
    primary: primary,
    compact: compact,
    hideMenuButton: hideMenuButton,
    drawerButton: _buildDrawerButton(),
  );

  Widget _buildHeaderAccountZone(
    BuildContext context,
    ThemeData theme,
    Color primary, {
    bool compact = false,
    bool hideDrawerTrigger = false,
  }) => AppShellHeaderAccountZone(
    accountName: accountName,
    accountSubtitle: accountSubtitle,
    avatarIcon: avatarIcon,
    onAccountTap: onAccountTap,
    topBarActions: topBarActions,
    onLogout: onLogout,
    compact: compact,
    hideDrawerTrigger: hideDrawerTrigger,
  );

  Widget _buildNotificationBellButton(
    BuildContext context, {
    required ThemeData theme,
    required int unreadCount,
    bool matchIdentityHeight = false,
  }) => AppShellHeaderNotificationButton(
    onNotificationTap: onNotificationTap,
    unreadCount: unreadCount,
    matchIdentityHeight: matchIdentityHeight,
  );

  Widget _buildHeaderSearchField(
    BuildContext context,
    ThemeData theme,
    Color primary,
  ) => AppShellHeaderSearchField(
    searchController: searchController,
    searchHint: searchHint,
    onSearchChanged: onSearchChanged,
    onSearchSubmitted: onSearchSubmitted,
    onClearSearch: onClearSearch,
  );

  Widget _buildFullWidthPinnedHeader(BuildContext context) {
    final theme = Theme.of(context);
    final primary = AppColors.primaryOf(context);
    final isDark = theme.brightness == Brightness.dark;
    final hasSearch = onSearchChanged != null || onSearchSubmitted != null;
    final unread = _resolvedUnreadCount;

    return Container(
      key: const Key('app_shell_desktop_header_inner'),
      height: 72,
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 20),
      decoration: BoxDecoration(
        color: isDark ? theme.colorScheme.surface : Colors.white,
        border: Border(bottom: BorderSide(color: theme.dividerColor)),
        boxShadow: isDark
            ? null
            : [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.03),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 320),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const AppShellBrandEmblem(),
                const SizedBox(width: 12),
                Flexible(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title.toUpperCase(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.4,
                          color: isDark
                              ? theme.colorScheme.onSurface
                              : const Color(0xFF10204A),
                        ),
                      ),
                      const SizedBox(height: 1),
                      Text(
                        'Cổng thông tin & Học bạ điện tử',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w500,
                          color: AppColors.textSecondaryOf(context),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (hasSearch) ...[
            const SizedBox(width: 20),
            Expanded(
              child: Align(
                alignment: Alignment.centerLeft,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 640),
                  child: _buildHeaderSearchField(context, theme, primary),
                ),
              ),
            ),
            const SizedBox(width: 20),
          ] else
            const Spacer(),
          if (onNotificationTap != null || unread > 0) ...[
            _buildNotificationBellButton(
              context,
              theme: theme,
              unreadCount: unread,
              matchIdentityHeight: true,
            ),
            const SizedBox(width: 10),
          ],
          _buildHeaderAccountZone(
            context,
            theme,
            primary,
            compact: true,
            hideDrawerTrigger: true,
          ),
        ],
      ),
    );
  }

  Widget _buildDesktopPortalHeader(
    BuildContext context, {
    bool hideDrawerTriggers = false,
  }) {
    final theme = Theme.of(context);
    final primary = AppColors.primaryOf(context);
    final hasSearch = onSearchChanged != null || onSearchSubmitted != null;

    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: ConstrainedBox(
          key: const Key('app_shell_desktop_header_inner'),
          constraints: const BoxConstraints(maxWidth: desktopNavMaxWidth),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final isWide =
                  constraints.maxWidth >= (hideDrawerTriggers ? 760 : 1140);
              if (isWide) {
                return SizedBox(
                  height: 108,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                        width: hideDrawerTriggers ? 340 : 415,
                        child: _buildHeaderBrandZone(
                          context,
                          primary,
                          hideMenuButton: hideDrawerTriggers,
                        ),
                      ),
                      if (hasSearch) ...[
                        const SizedBox(width: 16),
                        Expanded(
                          child: Align(
                            alignment: Alignment.topCenter,
                            child: ConstrainedBox(
                              constraints: BoxConstraints(
                                maxWidth: hideDrawerTriggers ? 290 : 320,
                              ),
                              child: Padding(
                                padding: const EdgeInsets.only(top: 22),
                                child: _buildHeaderSearchField(
                                  context,
                                  theme,
                                  primary,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ] else
                        const Spacer(),
                      const SizedBox(width: 16),
                      _buildHeaderAccountZone(
                        context,
                        theme,
                        primary,
                        hideDrawerTrigger: hideDrawerTriggers,
                      ),
                    ],
                  ),
                );
              }

              return Padding(
                padding: const EdgeInsets.only(top: 6, bottom: 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _buildHeaderBrandZone(
                      context,
                      primary,
                      compact: true,
                      hideMenuButton: hideDrawerTriggers,
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        if (hasSearch) ...[
                          SizedBox(
                            width: 300,
                            child: _buildHeaderSearchField(
                              context,
                              theme,
                              primary,
                            ),
                          ),
                          const SizedBox(width: 12),
                        ],
                        Expanded(
                          child: _buildHeaderAccountZone(
                            context,
                            theme,
                            primary,
                            compact: true,
                            hideDrawerTrigger: hideDrawerTriggers,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildDesktopHorizontalNavBar(
    BuildContext context, {
    bool fillContentWidth = false,
  }) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final primary = AppColors.primaryOf(context);
    final idleColor = isDark
        ? theme.colorScheme.onSurface
        : const Color(0xFF444444);

    return DesktopHorizontalNavBar(
      navKey: const Key('app_shell_desktop_nav'),
      items: [
        for (final destination in destinations)
          DesktopHorizontalNavItem(
            label: destination.label,
            badgeCount: destination.badgeCount,
          ),
      ],
      selectedIndex: selectedIndex,
      onItemSelected: onDestinationSelected,
      onHomePressed: () => onDestinationSelected(0),
      homeTooltip: destinations.isNotEmpty
          ? destinations.first.label
          : 'Trang chủ',
      primaryColor: primary,
      backgroundColor: theme.colorScheme.surface,
      borderColor: theme.dividerColor.withValues(alpha: isDark ? 0.8 : 0.7),
      idleTextColor: idleColor,
      contextLabel: navContextLabel,
      maxWidth: desktopNavMaxWidth,
      fillContentWidth: fillContentWidth,
    );
  }

  Widget _buildFloatingMobileHeader(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final pillBg = isDark
        ? theme.colorScheme.surface.withValues(alpha: 0.48)
        : Colors.white.withValues(alpha: 0.50);
    final pillBorder = isDark
        ? Colors.white.withValues(alpha: 0.14)
        : Colors.black.withValues(alpha: 0.10);
    final fg = AppColors.textPrimaryOf(context);

    return Row(
      key: const Key('app_shell_floating_mobile_header'),
      children: [
        Builder(
          builder: (scaffoldContext) => Material(
            color: pillBg,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: BorderSide(color: pillBorder),
            ),
            child: InkWell(
              onTap: () => Scaffold.of(scaffoldContext).openDrawer(),
              borderRadius: BorderRadius.circular(12),
              child: SizedBox(
                width: 38,
                height: 36,
                child: Icon(Icons.menu, size: 20, color: fg),
              ),
            ),
          ),
        ),
        const Expanded(child: IgnorePointer(child: SizedBox.shrink())),
        if (topBarActions.isNotEmpty) ...topBarActions,
      ],
    );
  }

  Widget _buildMobileHeader(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      height: desktopTopBarHeight,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        border: Border(bottom: BorderSide(color: theme.dividerColor, width: 1)),
      ),
      child: Row(
        children: [
          _buildDrawerButton(),
          Expanded(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimaryOf(context),
              ),
            ),
          ),
          if (topBarActions.isNotEmpty) ...topBarActions,
        ],
      ),
    );
  }

  Widget _buildBottomBar(BuildContext context) {
    return PortalCutoutBottomBar(
      selectedIndex: suppressBottomSelection ? -1 : selectedIndex,
      onTap: onDestinationSelected,
      activeBgColor: bottomActiveBgColor,
      activeFgColor: bottomActiveFgColor,
      activeCutoutKeyPrefix: 'student_bottom_active_cutout_',
      items: destinations
          .map(
            (destination) => PortalBottomBarItem(
              icon: destination.icon,
              activeIcon: destination.selectedIcon,
              label: destination.label,
              badgeCount: destination.badgeCount ?? 0,
            ),
          )
          .toList(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final desktop = ResponsiveWebFrame.isDesktop(context);
    final webDesktop = ResponsiveWebFrame.isWebDesktop(context);
    final pinnedSidebar = ResponsiveWebFrame.isWebPinnedSidebar(context);
    final showRightBanner =
        rightWebBanner != null &&
        ResponsiveWebFrame.isWebRightBannerVisible(context);
    final maxContentWidth = webDesktop
        ? desktopContentMaxWidth
        : double.infinity;
    // Sidebar tuỳ biến (student/teacher) chỉ dock từ ngưỡng web pinned. Dưới
    // ngưỡng này desktop dùng header + nav ngang để nội dung không bị chật.
    final dockedCustomSidebar =
        desktopSidebar != null &&
        MediaQuery.sizeOf(context).width >=
            ResponsiveWebFrame.webPinnedSidebarBreakpoint;

    if (desktop) {
      final usePaperBackdrop =
          backgroundColor == null || backgroundColor == Colors.transparent;
      final isDark = theme.brightness == Brightness.dark;
      final desktopBg = usePaperBackdrop
          ? (isDark ? const Color(0xFF16171D) : const Color(0xFFECE2C9))
          : backgroundColor;
      final usePinnedFullHeader = pinnedSidebar || dockedCustomSidebar;
      final headerWidget = usePinnedFullHeader
          ? _buildFullWidthPinnedHeader(context)
          : _buildDesktopPortalHeader(context, hideDrawerTriggers: false);
      final centerColumn = Column(
        children: [
          _buildDesktopHorizontalNavBar(
            context,
            fillContentWidth: usePinnedFullHeader,
          ),
          Expanded(
            child: Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: maxContentWidth),
                child: body,
              ),
            ),
          ),
        ],
      );
      final desktopContent = SafeArea(
        top: true,
        bottom: false,
        left: false,
        right: false,
        child: Column(
          children: [
            if (webDesktop) _buildWebUtilityBar(context),
            if (!usePinnedFullHeader && showRightBanner)
              Row(
                children: [
                  Expanded(child: headerWidget),
                  SizedBox(
                    width: ResponsiveWebFrame.webRightBannerWidth(context),
                  ),
                ],
              )
            else
              headerWidget,
            Expanded(
              child: (usePinnedFullHeader || showRightBanner)
                  ? Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (dockedCustomSidebar)
                          desktopSidebar!
                        else if (pinnedSidebar && !hidePinnedSidebar)
                          _buildDrawer(docked: true),
                        Expanded(
                          child: usePinnedFullHeader
                              ? Padding(
                                  padding: const EdgeInsets.only(top: 12),
                                  child: AppShellSidebarScope(
                                    hasDesktopSidebar: true,
                                    child: centerColumn,
                                  ),
                                )
                              : centerColumn,
                        ),
                        if (showRightBanner) rightWebBanner!,
                      ],
                    )
                  : centerColumn,
            ),
          ],
        ),
      );

      return Scaffold(
        key: scaffoldKey,
        backgroundColor: desktopBg,
        drawer: (pinnedSidebar && !hidePinnedSidebar) ? null : _buildDrawer(),
        body: (usePaperBackdrop || floatingOverlay != null)
            ? Stack(
                children: [
                  if (usePaperBackdrop)
                    Positioned.fill(
                      key: const Key('app_shell_desktop_backdrop'),
                      child: desktopBackdrop ?? const PortalPaperBackdrop(),
                    ),
                  desktopContent,
                  if (floatingOverlay != null)
                    Positioned(
                      right: showRightBanner ? 22 : 24,
                      bottom: showRightBanner ? 26 : 24,
                      child: floatingOverlay!,
                    ),
                ],
              )
            : desktopContent,
      );
    }

    final Widget mobileColumn = SafeArea(
      top: true,
      bottom: false,
      left: false,
      right: false,
      child: floatingMobileHeader
          ? Stack(
              children: [
                Positioned.fill(child: body),
                Positioned(
                  top: 6,
                  left: 10,
                  right: 10,
                  child: _buildFloatingMobileHeader(context),
                ),
              ],
            )
          : Column(
              children: [
                _buildMobileHeader(context),
                Expanded(child: body),
              ],
            ),
    );

    return Scaffold(
      key: scaffoldKey,
      backgroundColor: backgroundColor ?? theme.colorScheme.surface,
      drawer: mobileDrawer ?? _buildDrawer(),
      drawerEnableOpenDragGesture: true,
      drawerEdgeDragWidth: drawerEdgeDragWidth,
      body: mobileBackdrop != null
          ? Stack(
              children: [
                Positioned.fill(child: mobileBackdrop!),
                mobileColumn,
              ],
            )
          : mobileColumn,
      bottomNavigationBar: showMobileBottomNavigation
          ? _buildBottomBar(context)
          : null,
    );
  }
}
