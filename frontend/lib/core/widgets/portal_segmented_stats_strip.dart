import 'package:material_ui/material_ui.dart';

/// Một ô thông tin trong dải [PortalSegmentedStatsStrip].
class PortalStatCell {
  final IconData icon;
  final String label;
  final bool highlighted;

  const PortalStatCell({
    required this.icon,
    required this.label,
    this.highlighted = false,
  });
}

/// Dải các ô chữ nhật nối sát nhau dùng cho Hero Card trên Web ở mọi vai trò.
/// Ô có `highlighted: true` (thường là ô đầu tiên) hiển thị nền màu chủ đạo nổi bật.
class PortalSegmentedStatsStrip extends StatelessWidget {
  final List<PortalStatCell> cells;
  final Color? highlightColor;
  final Color? neutralBgColor;
  final Color? textMainColor;
  final Color? textSubColor;
  final Color? borderColor;

  const PortalSegmentedStatsStrip({
    super.key,
    required this.cells,
    this.highlightColor,
    this.neutralBgColor,
    this.textMainColor,
    this.textSubColor,
    this.borderColor,
  });

  @override
  Widget build(BuildContext context) {
    if (cells.isEmpty) return const SizedBox.shrink();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final resolvedHighlight = highlightColor ??
        (isDark ? Theme.of(context).colorScheme.primary : const Color(0xFF2563EB));
    final resolvedBorder = borderColor ??
        (isDark
            ? Colors.white.withValues(alpha: 0.14)
            : const Color(0xFFCBD5E1));
    final resolvedNeutralBg = neutralBgColor ??
        (isDark ? const Color(0xFF1E2430) : const Color(0xFFF8FAFC));
    final resolvedTextMain = textMainColor ??
        (isDark ? const Color(0xFFF5F5F5) : const Color(0xFF202124));
    final resolvedTextSub = textSubColor ??
        (isDark ? const Color(0xFFB0B7C3) : const Color(0xFF5F6368));

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          border: Border.all(color: resolvedBorder, width: 1),
          borderRadius: BorderRadius.circular(10),
        ),
        child: IntrinsicHeight(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (int i = 0; i < cells.length; i++) ...[
                if (i > 0) Container(width: 1, color: resolvedBorder),
                _buildCell(
                  cells[i],
                  highlightBg: resolvedHighlight,
                  neutralBg: resolvedNeutralBg,
                  textMain: resolvedTextMain,
                  textSub: resolvedTextSub,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCell(
    PortalStatCell cell, {
    required Color highlightBg,
    required Color neutralBg,
    required Color textMain,
    required Color textSub,
  }) {
    final bg = cell.highlighted ? highlightBg : neutralBg;
    final fg = cell.highlighted ? Colors.white : textMain;
    final iconColor = cell.highlighted ? Colors.white : textSub;

    return Container(
      color: bg,
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(cell.icon, size: 15, color: iconColor),
          const SizedBox(width: 6),
          Text(
            cell.label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: cell.highlighted ? FontWeight.w700 : FontWeight.w600,
              color: fg,
              letterSpacing: cell.highlighted ? 0.2 : 0,
            ),
          ),
        ],
      ),
    );
  }
}
