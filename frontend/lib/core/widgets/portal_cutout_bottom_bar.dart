import 'package:material_ui/material_ui.dart';
import 'package:ashadeep/core/theme/app_colors.dart';

/// Mô tả một mục điều hướng trong [PortalCutoutBottomBar].
class PortalBottomBarItem {
  final IconData icon;
  final IconData? activeIcon;
  final String label;
  final int badgeCount;

  const PortalBottomBarItem({
    required this.icon,
    this.activeIcon,
    required this.label,
    this.badgeCount = 0,
  });
}

/// Bottom Navigation Bar phong cách tab khoét `#CCFFFF` dùng chung cho Mobile
/// (`< 960px`) ở Học sinh và Giáo viên, đồng bộ với [CollapsiblePortalSidebar].
class PortalCutoutBottomBar extends StatelessWidget {
  final List<PortalBottomBarItem> items;
  final int selectedIndex;
  final ValueChanged<int> onTap;
  final List<Color>? gradientColors;
  final Color? activeBgColor;
  final Color? activeFgColor;
  final String activeCutoutKeyPrefix;

  const PortalCutoutBottomBar({
    super.key,
    required this.items,
    required this.selectedIndex,
    required this.onTap,
    this.gradientColors,
    this.activeBgColor,
    this.activeFgColor,
    this.activeCutoutKeyPrefix = 'portal_bottom_active_cutout_',
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final resolvedActiveBg =
        activeBgColor ??
        (isDark ? const Color(0xFF0B2E33) : const Color(0xFFCCFFFF));
    final resolvedActiveFg =
        activeFgColor ??
        (isDark ? const Color(0xFF67E8F9) : const Color(0xFF0E3A4D));
    final colors =
        gradientColors ??
        (isDark
            ? const [
                Color(0xFF171A36),
                Color(0xFF1E2248),
                Color(0xFF12162E),
              ]
            : const [
                Color(0xFF24235E),
                Color(0xFF2E256F),
                Color(0xFF1C1F4D),
              ]);
    final labelFontSize = items.length >= 6 ? 10.5 : 11.5;

    return RepaintBoundary(
      child: ClipRect(
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.centerLeft,
              end: Alignment.centerRight,
              colors: colors,
            ),
          ),
          child: SafeArea(
            top: false,
            child: SizedBox(
              height: 62,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: List.generate(items.length, (index) {
                  final item = items[index];
                  final isSelected = index == selectedIndex;
                  final iconData = isSelected
                      ? (item.activeIcon ?? item.icon)
                      : item.icon;
                  final fgColor = isSelected
                      ? resolvedActiveFg
                      : Colors.white.withValues(alpha: 0.78);

                  Widget iconWidget = Icon(iconData, color: fgColor, size: 21);
                  if (item.badgeCount > 0) {
                    iconWidget = Badge.count(
                      count: item.badgeCount,
                      backgroundColor: AppColors.error,
                      child: iconWidget,
                    );
                  }

                  final content = Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 3,
                      vertical: 6,
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        iconWidget,
                        const SizedBox(height: 3),
                        Text(
                          item.label,
                          maxLines: 1,
                          softWrap: false,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: labelFontSize,
                            height: 1.15,
                            fontWeight: isSelected
                                ? FontWeight.w700
                                : FontWeight.w500,
                            color: fgColor,
                          ),
                        ),
                      ],
                    ),
                  );

                  return Expanded(
                    child: InkWell(
                      onTap: () => onTap(index),
                      splashColor: Colors.white.withValues(alpha: 0.14),
                      highlightColor: Colors.transparent,
                      child: isSelected
                          ? CustomPaint(
                              key: ValueKey('$activeCutoutKeyPrefix$index'),
                              painter: _ConnectedBottomTabPainter(
                                activeBgColor: resolvedActiveBg,
                              ),
                              child: content,
                            )
                          : content,
                    ),
                  );
                }),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Vẽ nền tab đang chọn bo tròn phía dưới và nối màu với 2 góc cong lõm ngược ở mép trên.
class _ConnectedBottomTabPainter extends CustomPainter {
  final Color activeBgColor;

  const _ConnectedBottomTabPainter({required this.activeBgColor});

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    const double bottomInset = 6.0;
    const double sideInset = 4.0;
    const double bottomRadius = 14.0;
    const double curveRadius = 10.0;
    final double bottomY = h - bottomInset;

    final path = Path()
      ..moveTo(sideInset - curveRadius, 0)
      ..quadraticBezierTo(sideInset, 0, sideInset, curveRadius)
      ..lineTo(sideInset, bottomY - bottomRadius)
      ..quadraticBezierTo(
        sideInset,
        bottomY,
        sideInset + bottomRadius,
        bottomY,
      )
      ..lineTo(w - sideInset - bottomRadius, bottomY)
      ..quadraticBezierTo(
        w - sideInset,
        bottomY,
        w - sideInset,
        bottomY - bottomRadius,
      )
      ..lineTo(w - sideInset, curveRadius)
      ..quadraticBezierTo(w - sideInset, 0, w - sideInset + curveRadius, 0)
      ..close();

    canvas.drawPath(
      path,
      Paint()
        ..color = activeBgColor
        ..style = PaintingStyle.fill,
    );
  }

  @override
  bool shouldRepaint(covariant _ConnectedBottomTabPainter oldDelegate) {
    return oldDelegate.activeBgColor != activeBgColor;
  }
}
