import 'dart:math' as math;
import 'dart:ui';

import 'package:material_ui/material_ui.dart';
import 'package:ashadeep/core/theme/theme_manager.dart';
import 'package:ashadeep/core/widgets/app_portal_drawer.dart';
import 'package:ashadeep/core/widgets/portal_cutout_bottom_bar.dart';
import 'package:ashadeep/core/widgets/responsive_web_frame.dart';
import 'package:ashadeep/utils/constants.dart';
import 'package:cached_network_image/cached_network_image.dart';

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

  static const double desktopTopBarHeight = 56;
  static const double desktopContentMaxWidth = 1440;
  static const double desktopNavMaxWidth = 1240;

  Widget _buildSidebarDesktopHeader(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final primary = AppColors.primaryOf(context);
    final headerBg = isDark
        ? theme.colorScheme.surface
        : Colors.white.withValues(alpha: 0.92);
    final borderColor = isDark ? Colors.white12 : const Color(0xFFE2E8F0);
    final activeDest = (selectedIndex >= 0 && selectedIndex < destinations.length)
        ? destinations[selectedIndex]
        : null;
    final currentLabel = activeDest?.label ?? title;
    final unread = _resolvedUnreadCount;
    final hasSearch = onSearchChanged != null || onSearchSubmitted != null;

    return Material(
      key: const Key('app_shell_desktop_header_inner'),
      color: headerBg,
      child: Container(
        height: 60,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: borderColor, width: 1)),
        ),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: primary,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(
                activeDest?.selectedIcon ?? activeDest?.icon ?? Icons.home_rounded,
                size: 20,
                color: Colors.white,
              ),
            ),
            const SizedBox(width: 14),
            Text(
              currentLabel,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: theme.colorScheme.onSurface,
              ),
            ),
            const SizedBox(width: 20),
            if (hasSearch)
              Expanded(
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 340),
                    child: SizedBox(
                      height: 38,
                      child: TextField(
                        controller: searchController,
                        onChanged: onSearchChanged,
                        onSubmitted: onSearchSubmitted,
                        style: const TextStyle(fontSize: 13),
                        decoration: InputDecoration(
                          hintText: searchHint ?? 'Tìm kiếm...',
                          hintStyle: TextStyle(
                            fontSize: 13,
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                          prefixIcon: const Icon(Icons.search_rounded, size: 18),
                          suffixIcon: (searchController?.text.isNotEmpty ?? false)
                              ? IconButton(
                                  icon: const Icon(Icons.close_rounded, size: 16),
                                  onPressed: onClearSearch,
                                )
                              : null,
                          filled: true,
                          fillColor: isDark
                              ? Colors.white.withValues(alpha: 0.06)
                              : const Color(0xFFF1F5F9),
                          contentPadding: const EdgeInsets.symmetric(vertical: 0),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(20),
                            borderSide: BorderSide.none,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              )
            else
              const Spacer(),
            if (navContextLabel != null && navContextLabel!.isNotEmpty) ...[
              const SizedBox(width: 12),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: primary.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  navContextLabel!,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: primary,
                  ),
                ),
              ),
            ],
            if (onNotificationTap != null) ...[
              const SizedBox(width: 8),
              IconButton(
                tooltip: 'Thông báo',
                onPressed: onNotificationTap,
                icon: unread > 0
                    ? Badge.count(
                        count: unread,
                        backgroundColor: AppColors.error,
                        child: const Icon(Icons.notifications_none_rounded),
                      )
                    : const Icon(Icons.notifications_none_rounded),
              ),
            ],
          ],
        ),
      ),
    );
  }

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

  Widget _buildWebUtilityBar(BuildContext context) {
    final theme = Theme.of(context);
    final textColor = AppColors.textSecondaryOf(context);
    return Container(
      key: const Key('app_shell_web_utility_bar'),
      height: 34,
      padding: const EdgeInsets.symmetric(horizontal: 24),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        border: Border(bottom: BorderSide(color: theme.dividerColor)),
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: desktopContentMaxWidth),
          child: Row(
            children: [
              Text(
                'CỔNG THÔNG TIN ĐẠI VIỆT',
                style: TextStyle(
                  color: textColor,
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.8,
                ),
              ),
              const Spacer(),
              if (onNotificationTap != null)
                _UtilityBarAction(
                  icon: Icons.notifications_none_rounded,
                  label: 'Thông báo',
                  onTap: onNotificationTap!,
                ),
              if (onUtilityHelpTap != null) ...[
                const SizedBox(width: 20),
                _UtilityBarAction(
                  icon: Icons.help_outline_rounded,
                  label: 'Trợ giúp',
                  onTap: onUtilityHelpTap!,
                ),
              ],
              const SizedBox(width: 20),
              Icon(Icons.language_rounded, size: 14, color: textColor),
              const SizedBox(width: 5),
              Text(
                'VI',
                style: TextStyle(
                  color: textColor,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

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
                const _PortalBrandEmblem(),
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
                alignment: Alignment.center,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 420),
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

  Widget _buildNotificationBellButton(
    BuildContext context, {
    required ThemeData theme,
    required int unreadCount,
  }) {
    final isDark = theme.brightness == Brightness.dark;
    return Material(
      key: const Key('app_shell_header_bell'),
      color: isDark
          ? Colors.white.withValues(alpha: 0.06)
          : const Color(0xFFF4F6FA),
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        onTap: onNotificationTap,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: theme.dividerColor.withValues(alpha: 0.9),
            ),
          ),
          child: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.center,
            children: [
              Icon(
                Icons.notifications_none_rounded,
                size: 21,
                color: AppColors.textPrimaryOf(context),
              ),
              if (unreadCount > 0)
                Positioned(
                  right: 5,
                  top: 5,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 4,
                      vertical: 1,
                    ),
                    constraints: const BoxConstraints(
                      minWidth: 16,
                      minHeight: 16,
                    ),
                    decoration: const BoxDecoration(
                      color: Color(0xFFE11D48),
                      shape: BoxShape.circle,
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      unreadCount > 99 ? '99+' : '$unreadCount',
                      style: const TextStyle(
                        fontSize: 9.5,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                        height: 1.0,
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

  Widget _buildHeaderBrandZone(
    BuildContext context,
    Color primary, {
    bool compact = false,
    bool hideMenuButton = false,
  }) {
    return Padding(
      padding: EdgeInsets.only(top: compact ? 0 : 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            height: compact ? 48 : 62,
            child: Row(
              children: [
                if (!hideMenuButton) ...[
                  _buildDrawerButton(),
                  const SizedBox(width: 4),
                ],
                Container(
                  width: compact ? 38 : 44,
                  height: compact ? 38 : 44,
                  decoration: BoxDecoration(
                    color: primary.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(
                    Icons.school_rounded,
                    color: primary,
                    size: compact ? 20 : 24,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'GIÁO DỤC ĐẠI VIỆT',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.9,
                          color: primary,
                        ),
                      ),
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textPrimaryOf(context),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          SizedBox(height: compact ? 5 : 9),
          Padding(
            padding: const EdgeInsets.only(left: 10),
            child: SizedBox(
              height: compact ? 22 : 26,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  'CỔNG THÔNG TIN & HỌC BẠ ĐIỆN TỬ',
                  maxLines: 1,
                  style: TextStyle(
                    fontSize: compact ? 14.5 : 17,
                    height: compact ? 22 / 14.5 : 26 / 17,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.2,
                    color: primary,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeaderAccountZone(
    BuildContext context,
    ThemeData theme,
    Color primary, {
    bool compact = false,
    bool hideDrawerTrigger = false,
  }) {
    final isDark = theme.brightness == Brightness.dark;
    final secondaryBtnColor = isDark
        ? const Color(0xFF474A57)
        : const Color(0xFF5A5866);

    if (hideDrawerTrigger) {
      final surfaceBg = isDark
          ? Colors.white.withValues(alpha: 0.08)
          : Colors.white.withValues(alpha: 0.92);
      final badgeBg = primary.withValues(alpha: isDark ? 0.22 : 0.10);
      final identityCard = Material(
        key: const Key('app_shell_header_identity_card'),
        color: surfaceBg,
        borderRadius: BorderRadius.circular(8),
        child: InkWell(
          onTap: onAccountTap,
          borderRadius: BorderRadius.circular(8),
          child: Container(
            constraints: BoxConstraints(maxWidth: compact ? 230 : 272),
            padding: EdgeInsets.symmetric(
              horizontal: compact ? 10 : 12,
              vertical: compact ? 6 : 8,
            ),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: theme.dividerColor.withValues(alpha: 0.9),
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircleAvatar(
                  radius: compact ? 15 : 17,
                  backgroundColor: primary.withValues(alpha: 0.14),
                  child: Icon(
                    avatarIcon,
                    size: compact ? 16 : 19,
                    color: primary,
                  ),
                ),
                const SizedBox(width: 10),
                Flexible(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        accountName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: compact ? 12.5 : 13.5,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimaryOf(context),
                        ),
                      ),
                      const SizedBox(height: 3),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: badgeBg,
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          accountSubtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: primary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                if (onAccountTap != null) ...[
                  const SizedBox(width: 6),
                  Icon(
                    Icons.chevron_right_rounded,
                    size: 16,
                    color: AppColors.textSecondaryOf(context),
                  ),
                ],
              ],
            ),
          ),
        ),
      );

      return Align(
        alignment: Alignment.centerRight,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Flexible(child: identityCard),
            if (topBarActions.isNotEmpty) ...[
              const SizedBox(width: 6),
              ...topBarActions,
            ],
          ],
        ),
      );
    }

    return Align(
      alignment: Alignment.centerRight,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          if (!hideDrawerTrigger) ...[
            Builder(
              builder: (ctx) => Material(
                color: isDark
                    ? Colors.white.withValues(alpha: 0.08)
                    : Colors.white.withValues(alpha: 0.85),
                borderRadius: BorderRadius.circular(6),
                child: InkWell(
                  onTap: () => Scaffold.of(ctx).openDrawer(),
                  borderRadius: BorderRadius.circular(6),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(
                        color: theme.dividerColor.withValues(alpha: 0.9),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'Tiện ích & Hỗ trợ',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textPrimaryOf(context),
                          ),
                        ),
                        const SizedBox(width: 8),
                        const CustomPaint(
                          size: Size(7, 11),
                          painter: _OrangeTrianglePainter(),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            SizedBox(width: compact ? 10 : 14),
          ],
          Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Builder(
                    builder: (ctx) => ConstrainedBox(
                      constraints: const BoxConstraints(
                        minWidth: 116,
                        maxWidth: 168,
                      ),
                      child: SizedBox(
                        height: 32,
                        child: ElevatedButton.icon(
                          onPressed: () {
                            if (!hideDrawerTrigger) {
                              Scaffold.of(ctx).openDrawer();
                            }
                          },
                          icon: const Icon(Icons.person, size: 15),
                          label: Text(
                            accountName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: primary,
                            foregroundColor: Colors.white,
                            elevation: 0,
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(4),
                            ),
                            textStyle: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  if (topBarActions.isNotEmpty) ...[
                    const SizedBox(width: 4),
                    ...topBarActions,
                  ] else if (onLogout != null) ...[
                    const SizedBox(width: 1),
                    SizedBox(
                      height: 32,
                      child: ElevatedButton(
                        onPressed: onLogout,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: secondaryBtnColor,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          minimumSize: const Size(112, 32),
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(4),
                          ),
                          textStyle: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        child: const Text('Đăng xuất'),
                      ),
                    ),
                  ],
                ],
              ),
              SizedBox(height: compact ? 6 : 10),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 230),
                    child: Text(
                      accountSubtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimaryOf(context),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    width: 28,
                    height: 28,
                    decoration: BoxDecoration(
                      color: primary.withValues(alpha: 0.14),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(avatarIcon, size: 16, color: primary),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildHeaderSearchField(
    BuildContext context,
    ThemeData theme,
    Color primary,
  ) {
    final isDark = theme.brightness == Brightness.dark;
    final borderColor = isDark ? theme.dividerColor : const Color(0xFF9C948B);

    Widget buildField(bool hasText) {
      return Semantics(
        textField: true,
        label: 'Tìm kiếm',
        child: SizedBox(
          key: const Key('app_shell_header_search'),
          height: 42,
          child: TextField(
            controller: searchController,
            onChanged: onSearchChanged,
            onSubmitted: onSearchSubmitted,
            textInputAction: TextInputAction.search,
            style: TextStyle(
              fontSize: 15.5,
              color: AppColors.textPrimaryOf(context),
            ),
            decoration: InputDecoration(
              hintText: searchHint ?? 'Tìm kiếm...',
              hintStyle: TextStyle(
                fontSize: 15.5,
                color: AppColors.textSecondaryOf(context),
              ),
              prefixIconConstraints: const BoxConstraints(
                minWidth: 38,
                maxHeight: 42,
              ),
              prefixIcon: Padding(
                padding: const EdgeInsets.only(left: 12, right: 6),
                child: Icon(
                  Icons.search,
                  size: 21,
                  color: AppColors.textSecondaryOf(context),
                ),
              ),
              suffixIcon: hasText
                  ? IconButton(
                      tooltip: 'Xóa tìm kiếm',
                      padding: EdgeInsets.zero,
                      icon: Icon(
                        Icons.close,
                        size: 16,
                        color: AppColors.textSecondaryOf(context),
                      ),
                      onPressed: () {
                        searchController?.clear();
                        onSearchChanged?.call('');
                        onClearSearch?.call();
                      },
                    )
                  : null,
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 10,
                vertical: 10,
              ),
              filled: true,
              fillColor: isDark
                  ? Colors.white.withValues(alpha: 0.08)
                  : Colors.white.withValues(alpha: 0.78),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(21),
                borderSide: BorderSide(color: borderColor, width: 1),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(21),
                borderSide: BorderSide(color: borderColor, width: 1),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(21),
                borderSide: BorderSide(color: primary, width: 1.4),
              ),
            ),
          ),
        ),
      );
    }

    if (searchController == null) {
      return buildField(false);
    }
    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: searchController!,
      builder: (context, value, _) => buildField(value.text.isNotEmpty),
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
      final headerWidget = pinnedSidebar
          ? _buildFullWidthPinnedHeader(context)
          : _buildDesktopPortalHeader(context, hideDrawerTriggers: false);
      final centerColumn = Column(
        children: [
          _buildDesktopHorizontalNavBar(
            context,
            fillContentWidth: pinnedSidebar,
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
        child: !pinnedSidebar && dockedCustomSidebar
            ? Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  desktopSidebar!,
                  Expanded(
                    child: Column(
                      children: [
                        _buildDesktopHorizontalNavBar(context),
                        _buildSidebarDesktopHeader(context),
                        Expanded(
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Expanded(
                                child: AppShellSidebarScope(
                                  hasDesktopSidebar: true,
                                  child: body,
                                ),
                              ),
                              if (showRightBanner) rightWebBanner!,
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              )
            : Column(
                children: [
                  if (webDesktop) _buildWebUtilityBar(context),
                  if (!pinnedSidebar && showRightBanner)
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
                    child: (pinnedSidebar || showRightBanner)
                        ? Row(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              if (pinnedSidebar) _buildDrawer(docked: true),
                              Expanded(
                                child: pinnedSidebar
                                    ? Padding(
                                        padding: const EdgeInsets.only(top: 12),
                                        child: centerColumn,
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
        drawer: pinnedSidebar ? null : _buildDrawer(),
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

class _PortalBrandEmblem extends StatelessWidget {
  const _PortalBrandEmblem();

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const Key('app_shell_brand_emblem'),
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF0E1F4D), Color(0xFF1E40AF)],
        ),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: const Color(0xFFF59E0B).withValues(alpha: 0.7),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF10204A).withValues(alpha: 0.16),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          const Icon(Icons.school_rounded, size: 21, color: Color(0xFFFBBF24)),
          Positioned(
            right: 5,
            bottom: 5,
            child: Container(
              width: 7,
              height: 7,
              decoration: const BoxDecoration(
                color: Color(0xFF38BDF8),
                shape: BoxShape.circle,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _OrangeTrianglePainter extends CustomPainter {
  const _OrangeTrianglePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xFFE8851A)
      ..style = PaintingStyle.fill;
    final path = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width, size.height / 2)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class PortalPaperBackdrop extends StatelessWidget {
  const PortalPaperBackdrop({super.key});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final colors = isDark
        ? const <Color>[
            Color(0xFF0B2E33),
            Color(0xFF0B2E33),
            Color(0xFF103D44),
            Color(0xFF103D44),
            Color(0xFF0D353B),
            Color(0xFF0D353B),
          ]
        : const <Color>[
            Color(0xFFCCFFFF),
            Color(0xFFCCFFFF),
            Color(0xFFB3F0F0),
            Color(0xFFB3F0F0),
            Color(0xFFCCFFFF),
            Color(0xFFCCFFFF),
          ];

    return IgnorePointer(
      child: RepaintBoundary(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final height =
                constraints.maxHeight.isFinite && constraints.maxHeight >= 320.0
                ? constraints.maxHeight
                : 320.0;
            return DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: colors,
                  stops: <double>[
                    0.0,
                    275.0 / height,
                    277.0 / height,
                    278.0 / height,
                    281.0 / height,
                    1.0,
                  ],
                ),
              ),
              child: CustomPaint(painter: _PaperGrainPainter(isDark: isDark)),
            );
          },
        ),
      ),
    );
  }
}

/// Widget nền dùng chung cho cả Desktop, Mobile và ô xem trước chọn hình nền:
/// nếu [bgImagePath] là [ThemeManager.paperBackdropKey] thì vẽ [PortalPaperBackdrop],
/// ngược lại hiển thị ảnh trường học từ `images/` kèm làm mờ/phủ dịu tùy chọn.
class AppThemedBackdrop extends StatelessWidget {
  const AppThemedBackdrop({
    super.key,
    required this.bgImagePath,
    this.blur = false,
    this.lightOverlayAlpha = 0.08,
    this.darkOverlayAlpha = 0.72,
  });

  final String bgImagePath;
  final bool blur;
  final double lightOverlayAlpha;
  final double darkOverlayAlpha;

  @override
  Widget build(BuildContext context) {
    if (bgImagePath == ThemeManager.paperBackdropKey) {
      return const PortalPaperBackdrop();
    }
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final resolvedPath = ApiConstants.buildPublicAssetUrl(bgImagePath);
    final isNetworkUrl =
        resolvedPath.startsWith('https://') || resolvedPath.startsWith('http://');
    final ImageProvider provider = isNetworkUrl
        ? CachedNetworkImageProvider(resolvedPath)
        : AssetImage(resolvedPath) as ImageProvider;

    final image = Image(
      image: provider,
      fit: BoxFit.cover,
      errorBuilder: (_, _, _) => const PortalPaperBackdrop(),
    );
    final layer = blur
        ? ClipRect(
            child: ImageFiltered(
              imageFilter: ImageFilter.blur(sigmaX: 2.0, sigmaY: 2.0),
              child: Transform.scale(scale: 1.02, child: image),
            ),
          )
        : image;

    final overlayAlpha = isDark ? darkOverlayAlpha : lightOverlayAlpha;
    if (overlayAlpha <= 0) return layer;

    return Stack(
      fit: StackFit.expand,
      children: [
        layer,
        DecoratedBox(
          decoration: BoxDecoration(
            color: (isDark ? Colors.black : Colors.white).withValues(
              alpha: overlayAlpha,
            ),
          ),
        ),
      ],
    );
  }
}

class _PaperGrainPainter extends CustomPainter {
  const _PaperGrainPainter({required this.isDark});

  final bool isDark;

  @override
  void paint(Canvas canvas, Size size) {
    final cloudStroke = Paint()
      ..color = (isDark ? const Color(0xFF67E8F9) : const Color(0xFF0F766E))
          .withValues(alpha: isDark ? 0.16 : 0.20)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final cloudSketchEcho = Paint()
      ..color = (isDark ? const Color(0xFFA7F3D0) : const Color(0xFF0284C7))
          .withValues(alpha: isDark ? 0.10 : 0.12)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final starStrokeGold = Paint()
      ..color = (isDark ? const Color(0xFFFDE68A) : const Color(0xFFD97706))
          .withValues(alpha: isDark ? 0.28 : 0.28)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final starFillGold = Paint()
      ..color = (isDark ? const Color(0xFFFDE68A) : const Color(0xFFF59E0B))
          .withValues(alpha: isDark ? 0.08 : 0.09)
      ..style = PaintingStyle.fill;

    final starStrokeTeal = Paint()
      ..color = (isDark ? const Color(0xFF6EE7B7) : const Color(0xFF0D9488))
          .withValues(alpha: isDark ? 0.24 : 0.24)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final dotPaint = Paint()
      ..color = (isDark ? const Color(0xFFA7F3D0) : const Color(0xFF0F766E))
          .withValues(alpha: isDark ? 0.20 : 0.18)
      ..style = PaintingStyle.fill;

    // 1. Vẽ nhiều cụm mây nét tay phác thảo trải khắp nền.
    const cloudStepX = 168.0;
    const cloudStepY = 132.0;
    var cloudRow = 0;
    for (double y = 38.0; y < size.height + 40; y += cloudStepY) {
      final offset = (cloudRow % 2) * 84.0;
      for (double x = 28.0 + offset; x < size.width + 40; x += cloudStepX) {
        final variant = ((x * 5 + y * 9).toInt()) % 3;
        final scale = variant == 0 ? 1.12 : (variant == 1 ? 0.92 : 0.78);
        _drawSketchyCloud(
          canvas,
          Offset(x, y + (variant - 1) * 10.0),
          scale,
          cloudStroke,
          cloudSketchEcho,
        );
      }
      cloudRow++;
    }

    // 2. Vẽ nhiều ngôi sao to 5 cánh nét vẽ tay + chấm sao lấp lánh xen kẽ.
    const starStepX = 94.0;
    const starStepY = 78.0;
    var starRow = 0;
    for (double y = 24.0; y < size.height; y += starStepY) {
      final offset = (starRow % 2) * 47.0;
      for (double x = 24.0 + offset; x < size.width; x += starStepX) {
        final seed = ((x * 13 + y * 19).toInt()) % 5;
        final angle = ((seed - 2) * 0.16);
        if (seed == 0 || seed == 2) {
          // Ngôi sao to 5 cánh vẽ tay (radius 13-16px)
          _drawSketchyFivePointStar(
            canvas,
            Offset(x, y),
            seed == 0 ? 15.5 : 12.5,
            angle,
            starStrokeGold,
            starFillGold,
          );
        } else if (seed == 1 || seed == 3) {
          // Ngôi sao 5 cánh cỡ vừa (radius 8-10px)
          _drawSketchyFivePointStar(
            canvas,
            Offset(x + 8.0, y + 6.0),
            seed == 1 ? 9.5 : 7.5,
            -angle,
            starStrokeTeal,
            null,
          );
        } else {
          // Cụm chấm sao nhỏ
          canvas.drawCircle(Offset(x, y), 2.0, dotPaint);
          canvas.drawCircle(Offset(x + 12.0, y - 7.0), 1.4, starFillGold..style = PaintingStyle.fill);
        }
      }
      starRow++;
    }
  }

  void _drawSketchyCloud(
    Canvas canvas,
    Offset origin,
    double scale,
    Paint primaryStroke,
    Paint echoStroke,
  ) {
    Path buildCloudPath(double dx, double dy) {
      final ox = origin.dx + dx;
      final oy = origin.dy + dy;
      final s = scale;
      return Path()
        ..moveTo(ox, oy)
        ..quadraticBezierTo(ox - 10 * s, oy - 12 * s, ox + 4 * s, oy - 17 * s)
        ..quadraticBezierTo(
          ox + 15 * s,
          oy - 29 * s,
          ox + 32 * s,
          oy - 19 * s,
        )
        ..quadraticBezierTo(
          ox + 48 * s,
          oy - 27 * s,
          ox + 58 * s,
          oy - 13 * s,
        )
        ..quadraticBezierTo(ox + 72 * s, oy - 9 * s, ox + 64 * s, oy + 2 * s)
        ..quadraticBezierTo(ox + 32 * s, oy + 6 * s, ox, oy);
    }

    canvas.drawPath(buildCloudPath(0, 0), primaryStroke);
    canvas.drawPath(buildCloudPath(1.6, 1.4), echoStroke);
    // Nét gạch chân mây mềm mại kiểu phác thảo
    canvas.drawLine(
      Offset(origin.dx + 8 * scale, origin.dy + 7 * scale),
      Offset(origin.dx + 52 * scale, origin.dy + 7 * scale),
      echoStroke,
    );
  }

  void _drawSketchyFivePointStar(
    Canvas canvas,
    Offset center,
    double outerRadius,
    double rotation,
    Paint strokePaint,
    Paint? fillPaint,
  ) {
    Path buildStarPath(double dx, double dy, double rScale) {
      final path = Path();
      final outer = outerRadius * rScale;
      final inner = outer * 0.42;
      for (int i = 0; i < 10; i++) {
        final r = i.isEven ? outer : inner;
        final theta = -math.pi / 2 + rotation + i * (math.pi / 5);
        final px = center.dx + dx + r * math.cos(theta);
        final py = center.dy + dy + r * math.sin(theta);
        if (i == 0) {
          path.moveTo(px, py);
        } else {
          path.lineTo(px, py);
        }
      }
      path.close();
      return path;
    }

    final mainPath = buildStarPath(0, 0, 1.0);
    if (fillPaint != null) {
      canvas.drawPath(mainPath, fillPaint);
    }
    canvas.drawPath(mainPath, strokePaint);
    // Nét vẽ phác thảo lệch nhẹ tạo cảm giác vẽ tay
    canvas.drawPath(buildStarPath(1.2, 0.9, 0.96), strokePaint);
  }

  @override
  bool shouldRepaint(covariant _PaperGrainPainter oldDelegate) =>
      oldDelegate.isDark != isDark;
}

/// Một mục trên thanh điều hướng ngang Desktop 50px.
class DesktopHorizontalNavItem {
  const DesktopHorizontalNavItem({required this.label, this.badgeCount});

  final String label;
  final int? badgeCount;
}

/// Thanh điều hướng ngang chuẩn Portal (cao `50px`, rộng tối đa `1240px`) dùng chung
/// cho cả [AppShell] (Học sinh / Quản trị) và [TeacherDashboardTabs] (Giáo viên).
class DesktopHorizontalNavBar extends StatelessWidget {
  const DesktopHorizontalNavBar({
    super.key,
    this.navKey,
    required this.items,
    required this.selectedIndex,
    required this.onItemSelected,
    required this.onHomePressed,
    this.homeTooltip = 'Trang chủ',
    required this.primaryColor,
    required this.backgroundColor,
    required this.borderColor,
    required this.idleTextColor,
    this.contextLabel,
    this.maxWidth = 1240,
    this.fillContentWidth = false,
  });

  final Key? navKey;
  final List<DesktopHorizontalNavItem> items;
  final int selectedIndex;
  final ValueChanged<int> onItemSelected;
  final VoidCallback onHomePressed;
  final String homeTooltip;
  final Color primaryColor;
  final Color backgroundColor;
  final Color borderColor;
  final Color idleTextColor;
  final String? contextLabel;
  final double maxWidth;
  final bool fillContentWidth;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final homeColor = isDark
        ? theme.colorScheme.onSurface
        : const Color(0xFF1E1E1E);
    final trimmedContext = contextLabel?.trim();

    // Nhánh pinned sidebar căn cạnh với nội dung portal (Padding 8px trong
    // StudentDesktopPortalHome); nhánh thường giữ 16px + cap 1240 để 960px
    // vẫn ẩn context pill đúng thiết kế.
    final horizontalPadding = fillContentWidth ? 8.0 : 16.0;
    return Center(
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: horizontalPadding),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: fillContentWidth ? double.infinity : maxWidth,
          ),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final showContextPill =
                  trimmedContext != null &&
                  trimmedContext.isNotEmpty &&
                  constraints.maxWidth >= 940;

              return Container(
                key: navKey,
                height: 50,
                decoration: BoxDecoration(
                  color: backgroundColor,
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(color: borderColor, width: 1),
                  boxShadow: isDark
                      ? null
                      : [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.04),
                            blurRadius: 6,
                            offset: const Offset(0, 2),
                          ),
                        ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(3),
                  child: Row(
                    children: [
                      Expanded(
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const SizedBox(width: 10),
                                IconButton(
                                  tooltip: homeTooltip,
                                  padding: EdgeInsets.zero,
                                  constraints: const BoxConstraints.tightFor(
                                    width: 32,
                                    height: 32,
                                  ),
                                  icon: Icon(
                                    Icons.home_rounded,
                                    size: 32,
                                    color: homeColor,
                                  ),
                                  onPressed: onHomePressed,
                                ),
                                const SizedBox(width: 16),
                                for (var i = 0; i < items.length; i++) ...[
                                  if (i > 0)
                                    Container(
                                      width: 1,
                                      height: 18,
                                      color: borderColor,
                                    ),
                                  _DesktopNavTabButton(
                                    label: items[i].label,
                                    badgeCount: items[i].badgeCount ?? 0,
                                    selected: i == selectedIndex,
                                    primary: primaryColor,
                                    idleColor: idleTextColor,
                                    onTap: () => onItemSelected(i),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                      ),
                      if (showContextPill)
                        Padding(
                          padding: const EdgeInsets.only(left: 12, right: 14),
                          child: _DesktopNavContextPill(
                            label: trimmedContext,
                            primary: primaryColor,
                            isDark: isDark,
                          ),
                        ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _DesktopNavTabButton extends StatefulWidget {
  const _DesktopNavTabButton({
    required this.label,
    required this.badgeCount,
    required this.selected,
    required this.primary,
    required this.idleColor,
    required this.onTap,
  });

  final String label;
  final int badgeCount;
  final bool selected;
  final Color primary;
  final Color idleColor;
  final VoidCallback onTap;

  @override
  State<_DesktopNavTabButton> createState() => _DesktopNavTabButtonState();
}

class _DesktopNavTabButtonState extends State<_DesktopNavTabButton> {
  bool _hovered = false;
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final activeColor = widget.selected || _hovered
        ? widget.primary
        : widget.idleColor;
    final bgColor = _focused
        ? widget.primary.withValues(alpha: 0.10)
        : (_hovered && !widget.selected)
        ? widget.primary.withValues(alpha: 0.06)
        : Colors.transparent;

    return Semantics(
      button: true,
      selected: widget.selected,
      label: widget.label,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: InkWell(
          onTap: widget.onTap,
          onFocusChange: (focused) => setState(() => _focused = focused),
          hoverColor: Colors.transparent,
          focusColor: widget.primary.withValues(alpha: 0.12),
          splashColor: widget.primary.withValues(alpha: 0.10),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 140),
            curve: Curves.easeOutCubic,
            height: 48,
            color: bgColor,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Stack(
              alignment: Alignment.center,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    AnimatedDefaultTextStyle(
                      duration: const Duration(milliseconds: 140),
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: activeColor,
                      ),
                      child: Text(widget.label),
                    ),
                    if (widget.badgeCount > 0) ...[
                      const SizedBox(width: 6),
                      Badge.count(
                        count: widget.badgeCount,
                        backgroundColor: AppColors.error,
                      ),
                    ],
                  ],
                ),
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 160),
                    curve: Curves.easeOutCubic,
                    height: 2.5,
                    color: widget.selected
                        ? widget.primary
                        : Colors.transparent,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DesktopNavContextPill extends StatelessWidget {
  const _DesktopNavContextPill({
    required this.label,
    required this.primary,
    required this.isDark,
  });

  final String label;
  final Color primary;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 260),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: primary.withValues(alpha: isDark ? 0.14 : 0.08),
          borderRadius: BorderRadius.circular(4),
          border: Border.all(
            color: primary.withValues(alpha: isDark ? 0.28 : 0.18),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.school_outlined, size: 13, color: primary),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: primary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _UtilityBarAction extends StatelessWidget {
  const _UtilityBarAction({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = AppColors.textSecondaryOf(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(4),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: color),
            const SizedBox(width: 5),
            Text(
              label,
              style: TextStyle(
                color: color,
                fontSize: 11,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
