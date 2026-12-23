import 'package:material_ui/material_ui.dart';
import 'package:ashadeep/utils/constants.dart';

class AppShellWebUtilityBar extends StatelessWidget {
  final VoidCallback? onNotificationTap;
  final VoidCallback? onUtilityHelpTap;
  final double maxWidth;

  const AppShellWebUtilityBar({
    super.key,
    required this.onNotificationTap,
    required this.onUtilityHelpTap,
    required this.maxWidth,
  });

  @override
  Widget build(BuildContext context) => _buildWebUtilityBar(context);

  Widget _buildWebUtilityBar(BuildContext context) {
    final theme = Theme.of(context);
    final textColor = AppColors.textSecondaryOf(context);
    final divider = Container(
      width: 1,
      height: 12,
      margin: const EdgeInsets.symmetric(horizontal: 12),
      color: theme.dividerColor,
    );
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
          constraints: BoxConstraints(maxWidth: maxWidth),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final showYear = constraints.maxWidth >= 780;
              final showHotline = constraints.maxWidth >= 960;
              final showEmail = constraints.maxWidth >= 1160;
              return Row(
                children: [
                  Text(
                    'CỔNG THÔNG TIN ĐẠI VIỆT',
                    style: TextStyle(
                      color: textColor,
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.7,
                    ),
                  ),
                  if (showYear) ...[
                    divider,
                    Icon(Icons.school_outlined, size: 13, color: textColor),
                    const SizedBox(width: 5),
                    Text(
                      'Năm học 2026–2027',
                      style: TextStyle(
                        color: textColor,
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                  if (showHotline) ...[
                    divider,
                    Icon(
                      Icons.phone_in_talk_outlined,
                      size: 13,
                      color: textColor,
                    ),
                    const SizedBox(width: 5),
                    Text(
                      'Hotline: 1900 8888',
                      style: TextStyle(
                        color: textColor,
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                  if (showEmail) ...[
                    divider,
                    Icon(
                      Icons.mail_outline_rounded,
                      size: 13,
                      color: textColor,
                    ),
                    const SizedBox(width: 5),
                    Text(
                      'hotro@daiviet.edu.vn',
                      style: TextStyle(
                        color: textColor,
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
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
              );
            },
          ),
        ),
      ),
    );
  }
}

class AppShellHeaderNotificationButton extends StatelessWidget {
  final VoidCallback? onNotificationTap;
  final int unreadCount;
  final bool matchIdentityHeight;

  const AppShellHeaderNotificationButton({
    super.key,
    required this.onNotificationTap,
    required this.unreadCount,
    required this.matchIdentityHeight,
  });

  @override
  Widget build(BuildContext context) => _buildNotificationBellButton(
    context,
    theme: Theme.of(context),
    unreadCount: unreadCount,
    matchIdentityHeight: matchIdentityHeight,
  );

  Widget _buildNotificationBellButton(
    BuildContext context, {
    required ThemeData theme,
    required int unreadCount,
    bool matchIdentityHeight = false,
  }) {
    final isDark = theme.brightness == Brightness.dark;
    if (matchIdentityHeight) {
      final surfaceBg = isDark
          ? Colors.white.withValues(alpha: 0.06)
          : const Color(0xFFF4F6FA);
      return Material(
        key: const Key('app_shell_header_bell'),
        color: surfaceBg,
        borderRadius: BorderRadius.circular(8),
        child: InkWell(
          onTap: onNotificationTap,
          borderRadius: BorderRadius.circular(8),
          child: Container(
            height: 54,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: theme.dividerColor.withValues(alpha: 0.9),
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.notifications_none_rounded,
                  size: 20,
                  color: AppColors.textPrimaryOf(context),
                ),
                const SizedBox(width: 8),
                Text(
                  'Thông báo',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimaryOf(context),
                  ),
                ),
                if (unreadCount > 0) ...[
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.error,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      unreadCount > 99 ? '99+' : '$unreadCount',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        height: 1.1,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      );
    }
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
