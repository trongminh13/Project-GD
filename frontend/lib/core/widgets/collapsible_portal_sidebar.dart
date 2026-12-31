import 'package:material_ui/material_ui.dart';
import 'package:ashadeep/core/theme/theme_manager.dart';
import 'package:ashadeep/core/widgets/spokes_spinner.dart';

/// Mô tả một mục điều hướng trong [CollapsiblePortalSidebar].
class PortalSidebarItem {
  final String id;
  final IconData icon;
  final IconData? activeIcon;
  final String label;
  final int badgeCount;
  final VoidCallback? onTap;
  final bool isLoading;
  final bool enabled;

  const PortalSidebarItem({
    required this.id,
    required this.icon,
    this.activeIcon,
    required this.label,
    this.badgeCount = 0,
    this.onTap,
    this.isLoading = false,
    this.enabled = true,
  });
}

/// Thanh điều hướng bên trái dùng chung cho Web Desktop (`>= 960px`) ở mọi vai trò.
///
/// Hỗ trợ mở mặc định (`220px`), thu gọn/mở rộng bằng nút ô vuông `<< / >>` (`68px`),
/// hiệu ứng chữ xuất hiện lần lượt, và tab đang chọn nối màu sang vùng nội dung bên phải.
class CollapsiblePortalSidebar extends StatefulWidget {
  final String accountName;
  final String accountSubtitle;
  final IconData avatarIcon;
  final List<PortalSidebarItem> primaryItems;
  final List<PortalSidebarItem> utilityItems;
  final String? selectedItemId;
  final ValueChanged<PortalSidebarItem>? onSelectItem;
  final ThemeManager? themeManager;
  final VoidCallback? onLogout;
  final String logoutLabel;
  final double collapsedWidth;
  final double expandedWidth;
  final List<Color>? gradientColors;
  final Key? sidebarKey;
  final Key? toggleButtonKey;
  final String activeCutoutKeyPrefix;
  final Color? activeBgColor;
  final Color? activeFgColor;
  final bool isDrawerMode;

  const CollapsiblePortalSidebar({
    super.key,
    required this.accountName,
    required this.accountSubtitle,
    required this.primaryItems,
    this.utilityItems = const [],
    this.avatarIcon = Icons.person_rounded,
    this.selectedItemId,
    this.onSelectItem,
    this.themeManager,
    this.onLogout,
    this.logoutLabel = 'Đăng xuất tài khoản',
    this.collapsedWidth = 68.0,
    this.expandedWidth = 220.0,
    this.gradientColors,
    this.sidebarKey,
    this.toggleButtonKey,
    this.activeCutoutKeyPrefix = 'portal_sidebar_active_cutout_',
    this.activeBgColor,
    this.activeFgColor,
    this.isDrawerMode = false,
  });

  @override
  State<CollapsiblePortalSidebar> createState() =>
      _CollapsiblePortalSidebarState();
}

class _CollapsiblePortalSidebarState extends State<CollapsiblePortalSidebar>
    with SingleTickerProviderStateMixin {
  bool _isExpanded = true;
  late final AnimationController _expandController;
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _expandController = AnimationController(
      vsync: this,
      value: 1.0,
      duration: const Duration(milliseconds: 420),
      reverseDuration: const Duration(milliseconds: 240),
    );
  }

  @override
  void dispose() {
    _scrollController.dispose();
    _expandController.dispose();
    super.dispose();
  }

  void _toggleExpanded() {
    setState(() {
      _isExpanded = !_isExpanded;
      if (_isExpanded) {
        _expandController.forward();
      } else {
        _expandController.reverse();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final activeBgColor = widget.activeBgColor ??
        (isDark
            ? Theme.of(context).colorScheme.surface
            : Colors.white.withValues(alpha: 0.94));
    final activeFgColor = widget.activeFgColor ??
        (isDark
            ? Theme.of(context).colorScheme.primary
            : const Color(0xFF24235E));
    final colors = widget.gradientColors ??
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

    final sidebarBody = Material(
        color: Colors.transparent,
        child: ClipRect(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: colors,
              ),
            ),
            child: Stack(
              children: [
                Positioned(
                  left: -26,
                  bottom: 120,
                  child: IgnorePointer(
                    child: Container(
                      width: 112,
                      height: 112,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.08),
                          width: 1.2,
                        ),
                      ),
                    ),
                  ),
                ),
                Positioned(
                  left: 28,
                  bottom: 62,
                  child: IgnorePointer(
                    child: Container(
                      width: 68,
                      height: 68,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.08),
                          width: 1.2,
                        ),
                      ),
                    ),
                  ),
                ),
                SafeArea(
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final isCompactHeight = constraints.maxHeight <= 620;
                      final listView = ListView(
                        controller: _scrollController,
                        padding: EdgeInsets.symmetric(
                          vertical: isCompactHeight ? 6 : 12,
                        ),
                        children: [
                          for (int i = 0; i < widget.primaryItems.length; i++)
                            _buildMenuItem(
                              item: widget.primaryItems[i],
                              staggerIndex: i,
                              activeBgColor: activeBgColor,
                              activeFgColor: activeFgColor,
                              compact: isCompactHeight,
                            ),
                          if (widget.themeManager != null ||
                              widget.utilityItems.isNotEmpty)
                            Padding(
                              padding: EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: isCompactHeight ? 4 : 8,
                              ),
                              child: Divider(
                                height: 1,
                                color: Colors.white.withValues(alpha: 0.14),
                              ),
                            ),
                          if (widget.themeManager != null)
                            _buildDarkModeItem(
                              staggerIndex: widget.primaryItems.length,
                              compact: isCompactHeight,
                            ),
                          for (int j = 0; j < widget.utilityItems.length; j++)
                            _buildMenuItem(
                              item: widget.utilityItems[j],
                              staggerIndex:
                                  widget.primaryItems.length +
                                  (widget.themeManager != null ? 1 : 0) +
                                  j,
                              activeBgColor: activeBgColor,
                              activeFgColor: activeFgColor,
                              compact: isCompactHeight,
                            ),
                        ],
                      );

                      return Column(
                        children: [
                          _buildHeader(compact: isCompactHeight),
                          Divider(
                            height: 1,
                            color: Colors.white.withValues(alpha: 0.12),
                          ),
                          Expanded(
                            child: Theme(
                              data: Theme.of(context).copyWith(
                                scrollbarTheme: ScrollbarThemeData(
                                  thumbColor: WidgetStatePropertyAll(
                                    Colors.white.withValues(alpha: 0.56),
                                  ),
                                ),
                              ),
                              child: Scrollbar(
                                controller: _scrollController,
                                thumbVisibility: isCompactHeight,
                                child: listView,
                              ),
                            ),
                          ),
                          if (widget.onLogout != null) ...[
                            Divider(
                              height: 1,
                              color: Colors.white.withValues(alpha: 0.12),
                            ),
                            _buildBottomLogoutPill(
                              staggerIndex:
                                  widget.primaryItems.length +
                                  widget.utilityItems.length +
                                  1,
                              compact: isCompactHeight,
                            ),
                          ],
                        ],
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      );

    if (widget.isDrawerMode) {
      return RepaintBoundary(
        child: SizedBox(
          key: widget.sidebarKey,
          width: widget.expandedWidth,
          height: double.infinity,
          child: sidebarBody,
        ),
      );
    }

    return AnimatedContainer(
      key: widget.sidebarKey,
      duration: const Duration(milliseconds: 400),
      curve: Curves.easeOutCubic,
      width: _isExpanded ? widget.expandedWidth : widget.collapsedWidth,
      height: double.infinity,
      child: sidebarBody,
    );
  }

  Widget _buildSquareToggleButton({double size = 32}) {
    return Tooltip(
      message: _isExpanded ? 'Thu gọn thanh bên' : 'Mở rộng thanh bên',
      child: InkWell(
        key: widget.toggleButtonKey,
        onTap: _toggleExpanded,
        borderRadius: BorderRadius.circular(8),
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.24),
              width: 1,
            ),
          ),
          child: Center(
            child: AnimatedRotation(
              turns: _isExpanded ? 0.0 : 0.5,
              duration: const Duration(milliseconds: 300),
              curve: Curves.easeOutCubic,
              child: const Icon(
                Icons.keyboard_double_arrow_left_rounded,
                color: Colors.white,
                size: 18,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeader({bool compact = false}) {
    if (!_isExpanded && !widget.isDrawerMode) {
      return Padding(
        padding: EdgeInsets.symmetric(vertical: compact ? 10 : 16),
        child: Center(child: _buildSquareToggleButton(size: 36)),
      );
    }

    final avatarSize = compact ? 32.0 : 38.0;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        12,
        compact ? 8 : 14,
        10,
        compact ? 8 : 12,
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        physics: const NeverScrollableScrollPhysics(),
        child: SizedBox(
          width: widget.expandedWidth - 22,
          child: Row(
            children: [
              Container(
                width: avatarSize,
                height: avatarSize,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.14),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.22),
                  ),
                ),
                child: Icon(
                  widget.avatarIcon,
                  color: Colors.white,
                  size: compact ? 18 : 20,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      widget.accountName,
                      maxLines: 1,
                      softWrap: false,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      widget.accountSubtitle,
                      maxLines: 1,
                      softWrap: false,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11,
                        color: Colors.white.withValues(alpha: 0.72),
                      ),
                    ),
                  ],
                ),
              ),
              if (!widget.isDrawerMode) ...[
                const SizedBox(width: 6),
                _buildSquareToggleButton(size: 30),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMenuItem({
    required PortalSidebarItem item,
    required int staggerIndex,
    required Color activeBgColor,
    required Color activeFgColor,
    bool compact = false,
  }) {
    final itemHeight = compact ? 40.0 : 44.0;
    final selected = widget.selectedItemId == item.id;
    final isDisabled = !item.enabled || item.isLoading;
    final fgColor = selected
        ? activeFgColor
        : Colors.white.withValues(alpha: isDisabled ? 0.56 : 0.88);
    final labelWidth = widget.expandedWidth - 58;

    Widget leadingIcon;
    if (item.isLoading) {
      leadingIcon = ExcludeSemantics(
        child: SpokesSpinner(size: 18, color: fgColor),
      );
    } else if (item.badgeCount > 0) {
      leadingIcon = Badge.count(
        count: item.badgeCount,
        child: Icon(
          selected ? (item.activeIcon ?? item.icon) : item.icon,
          size: 20,
          color: fgColor,
        ),
      );
    } else {
      leadingIcon = Icon(
        selected ? (item.activeIcon ?? item.icon) : item.icon,
        size: 20,
        color: fgColor,
      );
    }

    Widget content = Semantics(
      enabled: !isDisabled,
      button: true,
      label: item.isLoading ? '${item.label}, đang tải' : item.label,
      child: InkWell(
        onTap: isDisabled
            ? null
            : () {
                if (item.onTap != null) {
                  item.onTap!();
                } else {
                  widget.onSelectItem?.call(item);
                }
              },
        borderRadius: const BorderRadius.horizontal(left: Radius.circular(22)),
        child: SizedBox(
          height: itemHeight,
          child: Row(
            children: [
              const SizedBox(width: 10),
              SizedBox(
                width: 48,
                height: itemHeight,
                child: Center(child: leadingIcon),
              ),
              Expanded(
                child: _buildStaggeredLabel(
                  staggerIndex: staggerIndex,
                  maxLabelWidth: labelWidth,
                  child: Padding(
                    padding: const EdgeInsets.only(left: 2, right: 12),
                    child: Text(
                      item.label,
                      maxLines: 1,
                      softWrap: false,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                        color: fgColor,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );

    if (selected) {
      content = CustomPaint(
        key: Key('${widget.activeCutoutKeyPrefix}${item.label}'),
        painter: _ConnectedSidebarTabPainter(activeBgColor: activeBgColor),
        child: content,
      );
    }

    return Padding(
      padding: EdgeInsets.symmetric(vertical: compact ? 1 : 2),
      child: _isExpanded
          ? content
          : Tooltip(message: item.label, child: content),
    );
  }

  Widget _buildDarkModeItem({required int staggerIndex, bool compact = false}) {
    final itemHeight = compact ? 40.0 : 44.0;
    final tm = widget.themeManager!;
    final labelWidth = widget.expandedWidth - 58;
    final content = InkWell(
      onTap: () => tm.toggleTheme(),
      child: SizedBox(
        height: itemHeight,
        child: Row(
          children: [
            const SizedBox(width: 10),
            SizedBox(
              width: 48,
              height: itemHeight,
              child: Center(
                child: Icon(
                  tm.isDark ? Icons.dark_mode_rounded : Icons.light_mode_rounded,
                  size: 20,
                  color: Colors.white.withValues(alpha: 0.90),
                ),
              ),
            ),
            Expanded(
              child: _buildStaggeredLabel(
                staggerIndex: staggerIndex,
                maxLabelWidth: labelWidth,
                child: Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Chế độ Tối',
                        maxLines: 1,
                        softWrap: false,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          color: Colors.white,
                        ),
                      ),
                    ),
                    Transform.scale(
                      scale: 0.78,
                      child: Switch(
                        value: tm.isDark,
                        onChanged: (_) => tm.toggleTheme(),
                        activeThumbColor: const Color(0xFF24235E),
                        activeTrackColor: Colors.white,
                        inactiveThumbColor: Colors.white,
                        inactiveTrackColor: Colors.white24,
                      ),
                    ),
                    const SizedBox(width: 6),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );

    return Padding(
      padding: EdgeInsets.symmetric(vertical: compact ? 1 : 2),
      child: _isExpanded
          ? content
          : Tooltip(message: 'Chế độ Tối', child: content),
    );
  }

  Widget _buildBottomLogoutPill({
    required int staggerIndex,
    bool compact = false,
  }) {
    final pillHeight = compact ? 36.0 : 42.0;
    final labelWidth = widget.expandedWidth - 66;
    final button = InkWell(
      onTap: widget.onLogout,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        height: pillHeight,
        margin: EdgeInsets.symmetric(
          horizontal: 10,
          vertical: compact ? 6 : 10,
        ),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
        ),
        child: Row(
          children: [
            SizedBox(
              width: 46,
              height: pillHeight,
              child: const Center(
                child: Icon(
                  Icons.logout_rounded,
                  size: 19,
                  color: Colors.white,
                ),
              ),
            ),
            Expanded(
              child: _buildStaggeredLabel(
                staggerIndex: staggerIndex,
                maxLabelWidth: labelWidth,
                child: Padding(
                  padding: const EdgeInsets.only(right: 10),
                  child: Text(
                    widget.logoutLabel,
                    maxLines: 1,
                    softWrap: false,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );

    return _isExpanded
        ? button
        : Tooltip(message: widget.logoutLabel, child: button);
  }

  Widget _buildStaggeredLabel({
    required int staggerIndex,
    required double maxLabelWidth,
    required Widget child,
  }) {
    final double start = (staggerIndex * 0.04).clamp(0.0, 0.44);
    final double end = (start + 0.56).clamp(0.0, 1.0);
    final animation = CurvedAnimation(
      parent: _expandController,
      curve: Interval(start, end, curve: Curves.easeOutCubic),
      reverseCurve: Curves.easeInCubic,
    );

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      physics: const NeverScrollableScrollPhysics(),
      child: SizedBox(
        width: maxLabelWidth,
        child: FadeTransition(
          opacity: animation,
          child: SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(-0.14, 0),
              end: Offset.zero,
            ).animate(animation),
            child: child,
          ),
        ),
      ),
    );
  }
}

/// Vẽ nền tab đang chọn bo tròn bên trái và nối màu với 2 góc cong lõm ngược ở mép phải.
class _ConnectedSidebarTabPainter extends CustomPainter {
  final Color activeBgColor;

  const _ConnectedSidebarTabPainter({required this.activeBgColor});

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    const double left = 10.0;
    final double pillRadius = (h / 2).clamp(12.0, 22.0);
    const double curveRadius = 14.0;

    final path = Path()
      ..moveTo(w, -curveRadius)
      ..quadraticBezierTo(w, 0, w - curveRadius, 0)
      ..lineTo(left + pillRadius, 0)
      ..arcToPoint(
        Offset(left + pillRadius, h),
        radius: Radius.circular(pillRadius),
        clockwise: false,
      )
      ..lineTo(w - curveRadius, h)
      ..quadraticBezierTo(w, h, w, h + curveRadius)
      ..close();

    final paint = Paint()
      ..color = activeBgColor
      ..style = PaintingStyle.fill;

    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _ConnectedSidebarTabPainter oldDelegate) {
    return oldDelegate.activeBgColor != activeBgColor;
  }
}
