import 'package:flutter/material.dart';
import 'package:ashadeep/core/theme/theme_manager.dart';
import 'package:ashadeep/features/teacher/widgets/teacher_identity_card.dart';

/// Sidebar Website Giáo viên thu gọn (68px) mặc định và bung mở (220px) mượt mà
/// khi hover hoặc click ghim, kèm hiệu ứng nối màu (concave cutout) cho mục đang chọn.
class TeacherCollapsibleSidebar extends StatefulWidget {
  final String teacherName;
  final String teacherSubtitle;
  final int selectedTabIndex;
  final ThemeManager? themeManager;
  final ValueChanged<int> onSelectTab;
  final VoidCallback onOpenAppearance;
  final VoidCallback onOpenMaterials;
  final VoidCallback onSyncData;
  final VoidCallback onLogout;

  const TeacherCollapsibleSidebar({
    super.key,
    required this.teacherName,
    required this.teacherSubtitle,
    required this.selectedTabIndex,
    required this.onSelectTab,
    required this.onOpenAppearance,
    required this.onOpenMaterials,
    required this.onSyncData,
    required this.onLogout,
    this.themeManager,
  });

  static const double collapsedWidth = 68.0;
  static const double expandedWidth = 220.0;

  @override
  State<TeacherCollapsibleSidebar> createState() =>
      _TeacherCollapsibleSidebarState();
}

class _TeacherCollapsibleSidebarState extends State<TeacherCollapsibleSidebar>
    with SingleTickerProviderStateMixin {
  bool _isHovered = false;
  bool _isPinnedExpanded = false;
  late final AnimationController _expandController;

  bool get _isExpanded => _isHovered || _isPinnedExpanded;

  @override
  void initState() {
    super.initState();
    _expandController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 420),
      reverseDuration: const Duration(milliseconds: 240),
    );
  }

  @override
  void dispose() {
    _expandController.dispose();
    super.dispose();
  }

  void _syncAnimation() {
    if (_isExpanded) {
      _expandController.forward();
    } else {
      _expandController.reverse();
    }
  }

  void _setHovered(bool hovered) {
    if (_isHovered == hovered) return;
    setState(() {
      _isHovered = hovered;
      _syncAnimation();
    });
  }

  void _togglePinned() {
    setState(() {
      _isPinnedExpanded = !_isPinnedExpanded;
      if (!_isPinnedExpanded) {
        _isHovered = false;
      }
      _syncAnimation();
    });
  }

  @override
  Widget build(BuildContext context) {
    final isDark = TeacherUiStyle.isDark(context);
    final activeBgColor = isDark
        ? Theme.of(context).colorScheme.surface
        : Colors.white.withValues(alpha: 0.94);
    final activeFgColor = isDark
        ? TeacherUiStyle.primary(context)
        : const Color(0xFF24235E);

    return MouseRegion(
      onEnter: (_) => _setHovered(true),
      onExit: (_) => _setHovered(false),
      child: AnimatedContainer(
        key: const Key('teacher_pinned_sidebar'),
        duration: const Duration(milliseconds: 400),
        curve: Curves.easeOutCubic,
        width: _isExpanded
            ? TeacherCollapsibleSidebar.expandedWidth
            : TeacherCollapsibleSidebar.collapsedWidth,
        height: double.infinity,
        child: Material(
          color: Colors.transparent,
          child: ClipRect(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: isDark
                      ? const [
                          Color(0xFF171A36),
                          Color(0xFF1E2248),
                          Color(0xFF12162E),
                        ]
                      : const [
                          Color(0xFF24235E),
                          Color(0xFF2E256F),
                          Color(0xFF1C1F4D),
                        ],
                ),
              ),
              child: Stack(
                children: [
                  // Họa tiết vòng tròn trang trí góc dưới giống ảnh mẫu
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
                    child: Column(
                      children: [
                        _buildHeader(),
                        Divider(
                          height: 1,
                          color: Colors.white.withValues(alpha: 0.12),
                        ),
                        Expanded(
                          child: ListView(
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            children: [
                              _buildMenuItem(
                                staggerIndex: 0,
                                icon: Icons.home_outlined,
                                activeIcon: Icons.home_rounded,
                                label: 'Trang chủ',
                                selected: widget.selectedTabIndex == 0,
                                activeBgColor: activeBgColor,
                                activeFgColor: activeFgColor,
                                onTap: () => widget.onSelectTab(0),
                              ),
                              _buildMenuItem(
                                staggerIndex: 1,
                                icon: Icons.class_outlined,
                                activeIcon: Icons.class_rounded,
                                label: 'Lớp của tôi',
                                selected: widget.selectedTabIndex == 1,
                                activeBgColor: activeBgColor,
                                activeFgColor: activeFgColor,
                                onTap: () => widget.onSelectTab(1),
                              ),
                              _buildMenuItem(
                                staggerIndex: 2,
                                icon: Icons.how_to_reg_outlined,
                                activeIcon: Icons.how_to_reg_rounded,
                                label: 'Điểm danh',
                                selected: widget.selectedTabIndex == 2,
                                activeBgColor: activeBgColor,
                                activeFgColor: activeFgColor,
                                onTap: () => widget.onSelectTab(2),
                              ),
                              _buildMenuItem(
                                staggerIndex: 3,
                                icon: Icons.assignment_outlined,
                                activeIcon: Icons.assignment_rounded,
                                label: 'Bài tập',
                                selected: widget.selectedTabIndex == 3,
                                activeBgColor: activeBgColor,
                                activeFgColor: activeFgColor,
                                onTap: () => widget.onSelectTab(3),
                              ),
                              _buildMenuItem(
                                staggerIndex: 4,
                                icon: Icons.apps_outlined,
                                activeIcon: Icons.apps_rounded,
                                label: 'Thêm',
                                selected: widget.selectedTabIndex == 4,
                                activeBgColor: activeBgColor,
                                activeFgColor: activeFgColor,
                                onTap: () => widget.onSelectTab(4),
                              ),
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 8,
                                ),
                                child: Divider(
                                  height: 1,
                                  color: Colors.white.withValues(alpha: 0.14),
                                ),
                              ),
                              if (widget.themeManager != null)
                                _buildDarkModeItem(staggerIndex: 5),
                              _buildMenuItem(
                                staggerIndex: 6,
                                icon: Icons.palette_outlined,
                                activeIcon: Icons.palette_rounded,
                                label: 'Giao diện & Màu sắc',
                                selected: false,
                                activeBgColor: activeBgColor,
                                activeFgColor: activeFgColor,
                                onTap: widget.onOpenAppearance,
                              ),
                              _buildMenuItem(
                                staggerIndex: 7,
                                icon: Icons.person_outline_rounded,
                                activeIcon: Icons.person_rounded,
                                label: 'Hồ sơ cá nhân',
                                selected: widget.selectedTabIndex == 5,
                                activeBgColor: activeBgColor,
                                activeFgColor: activeFgColor,
                                onTap: () => widget.onSelectTab(5),
                              ),
                              _buildMenuItem(
                                staggerIndex: 8,
                                icon: Icons.menu_book_outlined,
                                activeIcon: Icons.menu_book_rounded,
                                label: 'Tài liệu & Sách PDF',
                                selected: false,
                                activeBgColor: activeBgColor,
                                activeFgColor: activeFgColor,
                                onTap: widget.onOpenMaterials,
                              ),
                              _buildMenuItem(
                                staggerIndex: 9,
                                icon: Icons.sync_rounded,
                                activeIcon: Icons.sync_rounded,
                                label: 'Đồng bộ dữ liệu',
                                selected: false,
                                activeBgColor: activeBgColor,
                                activeFgColor: activeFgColor,
                                onTap: widget.onSyncData,
                              ),
                            ],
                          ),
                        ),
                        Divider(
                          height: 1,
                          color: Colors.white.withValues(alpha: 0.12),
                        ),
                        _buildBottomLogoutPill(staggerIndex: 10),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 14, 10, 12),
      child: Row(
        children: [
          Tooltip(
            message: _isPinnedExpanded ? 'Thu gọn thanh bên' : 'Ghim mở rộng',
            child: InkWell(
              key: const Key('teacher_sidebar_toggle_btn'),
              onTap: _togglePinned,
              borderRadius: BorderRadius.circular(22),
              child: Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.14),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.22),
                  ),
                ),
                child: Icon(
                  _isExpanded
                      ? (_isPinnedExpanded
                            ? Icons.menu_open_rounded
                            : Icons.person_rounded)
                      : Icons.menu_rounded,
                  color: Colors.white,
                  size: 22,
                ),
              ),
            ),
          ),
          Expanded(
            child: _buildStaggeredLabel(
              staggerIndex: 0,
              maxLabelWidth: 156,
              child: Padding(
                padding: const EdgeInsets.only(left: 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      widget.teacherName,
                      maxLines: 1,
                      softWrap: false,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      widget.teacherSubtitle,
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
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMenuItem({
    required int staggerIndex,
    required IconData icon,
    required IconData activeIcon,
    required String label,
    required bool selected,
    required Color activeBgColor,
    required Color activeFgColor,
    required VoidCallback onTap,
  }) {
    final fgColor = selected
        ? activeFgColor
        : Colors.white.withValues(alpha: 0.88);

    Widget content = InkWell(
      onTap: onTap,
      borderRadius: const BorderRadius.horizontal(left: Radius.circular(22)),
      child: SizedBox(
        height: 44,
        child: Row(
          children: [
            const SizedBox(width: 10),
            SizedBox(
              width: 48,
              height: 44,
              child: Center(
                child: Icon(
                  selected ? activeIcon : icon,
                  size: 20,
                  color: fgColor,
                ),
              ),
            ),
            Expanded(
              child: _buildStaggeredLabel(
                staggerIndex: staggerIndex,
                maxLabelWidth: 162,
                child: Padding(
                  padding: const EdgeInsets.only(left: 2, right: 12),
                  child: Text(
                    label,
                    maxLines: 1,
                    softWrap: false,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: selected
                          ? FontWeight.w700
                          : FontWeight.w500,
                      color: fgColor,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );

    if (selected) {
      content = CustomPaint(
        key: Key('teacher_sidebar_active_cutout_$label'),
        painter: _ConnectedSidebarTabPainter(activeBgColor: activeBgColor),
        child: content,
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: _isExpanded ? content : Tooltip(message: label, child: content),
    );
  }

  Widget _buildDarkModeItem({required int staggerIndex}) {
    final tm = widget.themeManager!;
    final content = InkWell(
      onTap: () => tm.toggleTheme(),
      child: SizedBox(
        height: 44,
        child: Row(
          children: [
            const SizedBox(width: 10),
            SizedBox(
              width: 48,
              height: 44,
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
                maxLabelWidth: 162,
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
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: _isExpanded
          ? content
          : Tooltip(message: 'Chế độ Tối', child: content),
    );
  }

  Widget _buildBottomLogoutPill({required int staggerIndex}) {
    final button = InkWell(
      onTap: widget.onLogout,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        height: 42,
        margin: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
        ),
        child: Row(
          children: [
            const SizedBox(
              width: 46,
              height: 42,
              child: Center(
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
                maxLabelWidth: 154,
                child: const Padding(
                  padding: EdgeInsets.only(right: 10),
                  child: Text(
                    'Đăng xuất tài khoản',
                    maxLines: 1,
                    softWrap: false,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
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
        : Tooltip(message: 'Đăng xuất tài khoản', child: button);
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
