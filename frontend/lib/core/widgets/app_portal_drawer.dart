import 'package:flutter/material.dart';
import 'package:ashadeep/utils/constants.dart';

/// Mục menu chuẩn bên trong [AppPortalDrawer].
class AppPortalDrawerItem extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? subtitle;
  final VoidCallback onTap;

  const AppPortalDrawerItem({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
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

  const AppPortalDrawer({
    super.key,
    required this.accountName,
    required this.accountSubtitle,
    this.avatarIcon = Icons.person,
    required this.menuItems,
    this.onLogout,
    this.logoutLabel = 'Đăng xuất',
    this.footerText,
  });

  @override
  Widget build(BuildContext context) {
    final header = RepaintBoundary(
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

    final footer = (onLogout != null || footerText != null)
        ? Column(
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
          )
        : null;

    return Drawer(
      child: LayoutBuilder(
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
      ),
    );
  }
}
