import 'dart:async';

import 'package:material_ui/material_ui.dart';

/// Một tùy chọn trong menu trượt lên của [FloatingSupportDock].
class FloatingSupportAction {
  final Key? key;
  final IconData icon;
  final String title;
  final String? subtitle;
  final Color? accentColor;
  final String? badgeLabel;
  final VoidCallback onTap;

  const FloatingSupportAction({
    this.key,
    required this.icon,
    required this.title,
    this.subtitle,
    this.accentColor,
    this.badgeLabel,
    required this.onTap,
  });
}

/// Nút nổi "Tư vấn hỗ trợ" kích thước nổi bật, màu sắc rực rỡ ở góc dưới phải:
/// - Rê chuột trên Desktop sẽ trượt mở menu lên trên (trễ đóng 180ms để di chuột mượt).
/// - Hỗ trợ chạm/bấm bật-tắt trên màn hình cảm ứng và đóng khi bấm ra ngoài.
class FloatingSupportDock extends StatefulWidget {
  final String label;
  final IconData icon;
  final List<FloatingSupportAction> actions;
  final double menuWidth;

  const FloatingSupportDock({
    super.key,
    this.label = 'Tư vấn hỗ trợ',
    this.icon = Icons.headset_mic_rounded,
    required this.actions,
    this.menuWidth = 236.0,
  });

  @override
  State<FloatingSupportDock> createState() => _FloatingSupportDockState();
}

class _FloatingSupportDockState extends State<FloatingSupportDock> {
  bool _isOpen = false;
  Timer? _closeTimer;

  @override
  void dispose() {
    _closeTimer?.cancel();
    super.dispose();
  }

  void _openFromHover() {
    _closeTimer?.cancel();
    if (!_isOpen) {
      setState(() => _isOpen = true);
    }
  }

  void _scheduleClose() {
    _closeTimer?.cancel();
    _closeTimer = Timer(const Duration(milliseconds: 180), () {
      if (mounted && _isOpen) {
        setState(() => _isOpen = false);
      }
    });
  }

  void _toggleFromTap() {
    _closeTimer?.cancel();
    setState(() => _isOpen = !_isOpen);
  }

  void _closeImmediately() {
    _closeTimer?.cancel();
    if (_isOpen) {
      setState(() => _isOpen = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final isCompact = widget.menuWidth < 200;

    return TapRegion(
      onTapOutside: (_) => _closeImmediately(),
      child: MouseRegion(
        onEnter: (_) => _openFromHover(),
        onExit: (_) => _scheduleClose(),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            AnimatedSize(
              duration: const Duration(milliseconds: 180),
              curve: Curves.easeOutCubic,
              alignment: Alignment.bottomRight,
              child: _isOpen
                  ? Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Container(
                          key: const Key('floating_support_menu'),
                          width: widget.menuWidth,
                          decoration: BoxDecoration(
                            color: theme.colorScheme.surfaceContainerLowest,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: const Color(
                                0xFF3B82F6,
                              ).withValues(alpha: isDark ? 0.45 : 0.30),
                              width: 1.2,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: const Color(
                                  0xFF1D4ED8,
                                ).withValues(alpha: isDark ? 0.32 : 0.18),
                                blurRadius: 18,
                                offset: const Offset(0, 8),
                              ),
                            ],
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(13),
                            child: Material(
                              type: MaterialType.transparency,
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Container(
                                    width: double.infinity,
                                    padding: EdgeInsets.symmetric(
                                      horizontal: isCompact ? 10 : 12,
                                      vertical: 8,
                                    ),
                                    decoration: const BoxDecoration(
                                      gradient: LinearGradient(
                                        colors: [
                                          Color(0xFF1E3A8A),
                                          Color(0xFF2563EB),
                                          Color(0xFF0284C7),
                                        ],
                                        begin: Alignment.centerLeft,
                                        end: Alignment.centerRight,
                                      ),
                                    ),
                                    child: Row(
                                      children: [
                                        const Icon(
                                          Icons.auto_awesome_rounded,
                                          size: 14,
                                          color: Color(0xFFFDE047),
                                        ),
                                        const SizedBox(width: 6),
                                        Expanded(
                                          child: Text(
                                            'Hỗ trợ & Gói học',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontSize: isCompact ? 11.5 : 12,
                                              fontWeight: FontWeight.w800,
                                              color: Colors.white,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  for (
                                    int i = 0;
                                    i < widget.actions.length;
                                    i++
                                  ) ...[
                                    if (i > 0)
                                      Divider(
                                        height: 1,
                                        color: theme.dividerColor,
                                      ),
                                    _SupportActionRow(
                                      action: widget.actions[i],
                                      compact: isCompact,
                                      onPressed: () {
                                        _closeImmediately();
                                        widget.actions[i].onTap();
                                      },
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ),
                        ),
                        // Đệm trong suốt nằm trong cùng MouseRegion để không tụt hover khi di lên menu.
                        Container(height: 8, width: 160, color: Colors.transparent),
                      ],
                    )
                  : const SizedBox.shrink(),
            ),
            ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: isCompact ? widget.menuWidth : double.infinity,
              ),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: _isOpen
                        ? const [
                            Color(0xFF1E3A8A),
                            Color(0xFF4338CA),
                          ]
                        : const [
                            Color(0xFF1D4ED8),
                            Color(0xFF2563EB),
                            Color(0xFF0EA5E9),
                          ],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.35),
                    width: 1.2,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF1D4ED8).withValues(alpha: 0.34),
                      blurRadius: 16,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: Material(
                  key: const Key('floating_support_trigger'),
                  type: MaterialType.transparency,
                  borderRadius: BorderRadius.circular(14),
                  child: InkWell(
                    onTap: _toggleFromTap,
                    borderRadius: BorderRadius.circular(14),
                    child: SizedBox(
                      height: 52,
                      child: Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: isCompact ? 10 : 16,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Stack(
                              clipBehavior: Clip.none,
                              children: [
                                Container(
                                  width: isCompact ? 28 : 32,
                                  height: isCompact ? 28 : 32,
                                  decoration: BoxDecoration(
                                    gradient: const LinearGradient(
                                      colors: [
                                        Color(0xFFF59E0B),
                                        Color(0xFFFBBF24),
                                      ],
                                      begin: Alignment.topLeft,
                                      end: Alignment.bottomRight,
                                    ),
                                    borderRadius: BorderRadius.circular(9),
                                  ),
                                  child: Icon(
                                    widget.icon,
                                    size: isCompact ? 16 : 18,
                                    color: const Color(0xFF0F172A),
                                  ),
                                ),
                                Positioned(
                                  right: -2,
                                  top: -2,
                                  child: Container(
                                    width: 9,
                                    height: 9,
                                    decoration: BoxDecoration(
                                      color: const Color(0xFF22C55E),
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                        color: Colors.white,
                                        width: 1.5,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            SizedBox(width: isCompact ? 7 : 10),
                            Flexible(
                              child: Text(
                                widget.label,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: isCompact ? 12.5 : 14.5,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 0.2,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                            SizedBox(width: isCompact ? 3 : 6),
                            AnimatedRotation(
                              turns: _isOpen ? 0.5 : 0.0,
                              duration: const Duration(milliseconds: 160),
                              child: Icon(
                                Icons.keyboard_arrow_up_rounded,
                                size: isCompact ? 18 : 20,
                                color: Colors.white.withValues(alpha: 0.95),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SupportActionRow extends StatelessWidget {
  final FloatingSupportAction action;
  final bool compact;
  final VoidCallback onPressed;

  const _SupportActionRow({
    required this.action,
    required this.compact,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final accent = action.accentColor ?? const Color(0xFF2563EB);

    return InkWell(
      key: action.key,
      onTap: onPressed,
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: compact ? 10 : 12,
          vertical: compact ? 9 : 10,
        ),
        child: Row(
          children: [
            Container(
              width: compact ? 28 : 32,
              height: compact ? 28 : 32,
              decoration: BoxDecoration(
                color: accent.withValues(alpha: isDark ? 0.24 : 0.14),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: accent.withValues(alpha: isDark ? 0.45 : 0.30),
                ),
              ),
              child: Icon(
                action.icon,
                size: compact ? 15 : 17,
                color: accent,
              ),
            ),
            SizedBox(width: compact ? 8 : 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          action.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: compact ? 12 : 13,
                            fontWeight: FontWeight.w700,
                            color: theme.colorScheme.onSurface,
                          ),
                        ),
                      ),
                      if (action.badgeLabel != null &&
                          action.badgeLabel!.isNotEmpty) ...[
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 5,
                            vertical: 1.5,
                          ),
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              colors: [Color(0xFFEA580C), Color(0xFFF59E0B)],
                            ),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            action.badgeLabel!,
                            style: const TextStyle(
                              fontSize: 9,
                              fontWeight: FontWeight.w900,
                              color: Colors.white,
                              height: 1.0,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  if (!compact &&
                      action.subtitle != null &&
                      action.subtitle!.trim().isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      action.subtitle!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11,
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 4),
            Icon(
              Icons.chevron_right_rounded,
              size: 16,
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ],
        ),
      ),
    );
  }
}
