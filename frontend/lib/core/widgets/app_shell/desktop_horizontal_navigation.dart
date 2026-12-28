import 'package:material_ui/material_ui.dart';
import 'package:ashadeep/utils/constants.dart';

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
