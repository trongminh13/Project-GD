import 'package:material_ui/material_ui.dart';
import 'package:ashadeep/utils/constants.dart';

class AppShellHeaderAccountZone extends StatelessWidget {
  final String accountName;
  final String accountSubtitle;
  final IconData avatarIcon;
  final VoidCallback? onAccountTap;
  final List<Widget> topBarActions;
  final VoidCallback? onLogout;
  final bool compact;
  final bool hideDrawerTrigger;

  const AppShellHeaderAccountZone({
    super.key,
    required this.accountName,
    required this.accountSubtitle,
    required this.avatarIcon,
    required this.onAccountTap,
    required this.topBarActions,
    required this.onLogout,
    required this.compact,
    required this.hideDrawerTrigger,
  });

  @override
  Widget build(BuildContext context) => _buildHeaderAccountZone(
    context,
    Theme.of(context),
    AppColors.primaryOf(context),
    compact: compact,
    hideDrawerTrigger: hideDrawerTrigger,
  );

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
            constraints: BoxConstraints(
              maxWidth: compact ? 230 : 272,
              minHeight: compact ? 54 : 0,
            ),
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
