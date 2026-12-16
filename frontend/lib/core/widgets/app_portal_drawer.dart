import 'package:material_ui/material_ui.dart';
import 'package:ashadeep/utils/constants.dart';

/// Kiểu hiển thị của [AppPortalDrawer].
///
/// `classic` là mặc định, giữ nguyên 100% hành vi/diện mạo cho mọi màn ngoài
/// phase 1. `shell` là cấu hình opt-in dùng bởi shell mới.
enum AppPortalDrawerStyle { classic, shell }

/// Mục menu chuẩn bên trong [AppPortalDrawer].
class AppPortalDrawerItem extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? subtitle;
  final VoidCallback onTap;

  /// Opt-in. Mặc định `classic` để không đổi màn ngoài scope.
  final AppPortalDrawerStyle style;
  final bool selected;

  const AppPortalDrawerItem({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    required this.onTap,
    this.style = AppPortalDrawerStyle.classic,
    this.selected = false,
  });

  @override
  Widget build(BuildContext context) {
    if (style == AppPortalDrawerStyle.shell) {
      final theme = Theme.of(context);
      final isDark = theme.brightness == Brightness.dark;
      final primary = AppColors.primaryOf(context);
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
        child: ListTile(
          selected: selected,
          selectedTileColor: primary.withValues(alpha: isDark ? 0.20 : 0.10),
          dense: true,
          visualDensity: VisualDensity.compact,
          minLeadingWidth: 26,
          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
          leading: Icon(
            icon,
            size: 20,
            color: selected ? primary : AppColors.textSecondaryOf(context),
          ),
          title: Text(
            title,
            style: TextStyle(
              fontSize: 14,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              color: selected ? primary : AppColors.textPrimaryOf(context),
            ),
          ),
          subtitle: subtitle != null
              ? Text(
                  subtitle!,
                  style: TextStyle(
                    fontSize: 12,
                    color: AppColors.textSecondaryOf(context),
                  ),
                )
              : null,
          onTap: onTap,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        ),
      );
    }

    return ListTile(
      leading: Icon(icon),
      title: Text(title),
      subtitle: subtitle != null ? Text(subtitle!) : null,
      onTap: onTap,
    );
  }
}

/// Drawer dùng chung cho cả 4 vai trò (Admin, Giáo viên, Học sinh, Phụ huynh),
/// kế thừa thiết kế Material 3 bo góc với header gradient xanh indigo và avatar tròn.
class AppPortalDrawer extends StatelessWidget {
  final String accountName;
  final String accountSubtitle;
  final IconData avatarIcon;
  final List<Widget> menuItems;
  final VoidCallback? onLogout;
  final String logoutLabel;
  final String? footerText;

  /// Opt-in. Mặc định `classic` — mọi caller cũ giữ nguyên diện mạo/hành vi.
  final AppPortalDrawerStyle style;

  /// Khi `true`, hiển thị cố định dạng sidebar phẳng bên trái (Web Desktop >= 1200px)
  /// thay vì modal `Drawer`. Mặc định `false` để Mobile & Native giữ nguyên Drawer.
  static const double defaultDockedWidth = 256.0;

  final bool docked;
  final double dockedWidth;

  const AppPortalDrawer({
    super.key,
    required this.accountName,
    required this.accountSubtitle,
    this.avatarIcon = Icons.person,
    required this.menuItems,
    this.onLogout,
    this.logoutLabel = 'Đăng xuất',
    this.footerText,
    this.style = AppPortalDrawerStyle.classic,
    this.docked = false,
    this.dockedWidth = defaultDockedWidth,
  });

  Widget _buildClassicHeader(BuildContext context) {
    return RepaintBoundary(
      child: UserAccountsDrawerHeader(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [AppColors.lightPrimary, AppColors.darkPrimary],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        accountName: Text(
          accountName,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: Colors.white,
          ),
        ),
        accountEmail: Text(
          accountSubtitle,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(color: Colors.white70),
        ),
        currentAccountPicture: CircleAvatar(
          backgroundColor: Colors.white,
          child: Icon(
            avatarIcon,
            size: 40,
            color: AppColors.primaryOf(context),
          ),
        ),
      ),
    );
  }

  Widget _buildShellHeader(BuildContext context) {
    final primary = AppColors.primaryOf(context);
    return Builder(
      builder: (context) => Container(
        padding: const EdgeInsets.fromLTRB(16, 20, 16, 16),
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(color: Theme.of(context).dividerColor, width: 1),
          ),
        ),
        child: Row(
          children: [
            CircleAvatar(
              radius: 20,
              backgroundColor: primary.withValues(alpha: 0.10),
              child: Icon(avatarIcon, size: 20, color: primary),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    accountName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimaryOf(context),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    accountSubtitle,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      color: AppColors.textSecondaryOf(context),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget? _buildFooter(BuildContext context) {
    if (onLogout == null && footerText == null) return null;

    if (style == AppPortalDrawerStyle.shell) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Divider(height: 1),
          if (onLogout != null)
            ListTile(
              dense: true,
              visualDensity: VisualDensity.compact,
              contentPadding: const EdgeInsets.symmetric(horizontal: 16),
              leading: Icon(
                Icons.logout,
                size: 20,
                color: AppColors.primaryOf(context),
              ),
              title: Text(
                logoutLabel,
                style: TextStyle(
                  fontSize: 14,
                  color: AppColors.textPrimaryOf(context),
                ),
              ),
              onTap: onLogout,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
          if (footerText != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
              child: Text(
                footerText!,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 11,
                  color: AppColors.textSecondaryOf(context),
                ),
              ),
            ),
        ],
      );
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (onLogout != null) ...[
          const Divider(height: 1),
          ListTile(
            leading: const Icon(Icons.logout),
            title: Text(logoutLabel),
            onTap: onLogout,
          ),
        ],
        if (footerText != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
            child: Text(
              footerText!,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 11,
                color: Theme.of(context).textTheme.bodySmall?.color,
              ),
            ),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final header = style == AppPortalDrawerStyle.shell
        ? _buildShellHeader(context)
        : _buildClassicHeader(context);
    final footer = _buildFooter(context);

    final content = LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxHeight < 480) {
          return SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [header, ...menuItems, ?footer],
            ),
          );
        }

        return Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [header, ...menuItems],
                ),
              ),
            ),
            ?footer,
          ],
        );
      },
    );

    if (docked) {
      final isDark = theme.brightness == Brightness.dark;
      final primary = AppColors.primaryOf(context);
      return SizedBox(
        width: dockedWidth,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 0, 16),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: theme.colorScheme.surface,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: theme.dividerColor),
              boxShadow: isDark
                  ? null
                  : [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.04),
                        blurRadius: 10,
                        offset: const Offset(0, 3),
                      ),
                    ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(9),
              child: Material(
                type: MaterialType.transparency,
                child: SafeArea(
                  top: false,
                  right: false,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Container(height: 3, color: primary),
                      Expanded(child: content),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Drawer(child: content);
  }
}
