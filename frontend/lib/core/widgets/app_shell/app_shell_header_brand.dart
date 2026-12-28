import 'package:material_ui/material_ui.dart';
import 'package:ashadeep/core/widgets/app_brand_logo.dart';
import 'package:ashadeep/utils/constants.dart';

class AppShellBrandZone extends StatelessWidget {
  final String title;
  final Color primary;
  final bool compact;
  final bool hideMenuButton;
  final Widget drawerButton;

  const AppShellBrandZone({
    super.key,
    required this.title,
    required this.primary,
    required this.compact,
    required this.hideMenuButton,
    required this.drawerButton,
  });

  @override
  Widget build(BuildContext context) => _buildHeaderBrandZone(
    context,
    primary,
    compact: compact,
    hideMenuButton: hideMenuButton,
  );

  Widget _buildHeaderBrandZone(
    BuildContext context,
    Color primary, {
    bool compact = false,
    bool hideMenuButton = false,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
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
                  drawerButton,
                  const SizedBox(width: 4),
                ],
                AppBrandLogo(
                  size: compact ? 38 : 44,
                  borderRadius: BorderRadius.circular(8),
                  backgroundColor: isDark
                      ? Colors.white.withValues(alpha: 0.95)
                      : primary.withValues(alpha: 0.12),
                  padding: const EdgeInsets.all(4),
                  fit: BoxFit.contain,
                  fallbackIconColor: primary,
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
}

class AppShellBrandEmblem extends StatelessWidget {
  const AppShellBrandEmblem({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const Key('app_shell_brand_emblem'),
      width: 40,
      height: 40,
      decoration: BoxDecoration(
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
      child: ClipRRect(
        borderRadius: BorderRadius.circular(9),
        child: AppBrandLogo(
          size: 40,
          borderRadius: BorderRadius.circular(9),
          backgroundColor: Colors.white,
          padding: const EdgeInsets.all(4),
          fit: BoxFit.contain,
          showFallbackDot: true,
        ),
      ),
    );
  }
}
