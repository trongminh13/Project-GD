import 'package:material_ui/material_ui.dart';

import 'dart:math' as math;

import 'package:ashadeep/utils/constants.dart';
import 'package:ashadeep/features/student/screens/student_book_detail_screen.dart';
import 'package:ashadeep/features/student/widgets/games/student_portal_games_section.dart';

class PortalHeroStatRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  const PortalHeroStatRow({
    super.key,
    required this.icon,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 16, color: Colors.white70),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            label,
            style: const TextStyle(fontSize: 12.5, color: Colors.white70),
          ),
        ),
        Text(
          value,
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: Colors.white,
          ),
        ),
      ],
    );
  }
}

class PortalShortcutCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final Color accent;
  final Widget? trailingIllustration;
  final VoidCallback onTap;

  const PortalShortcutCard({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.accent,
    this.trailingIllustration,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: theme.colorScheme.surfaceContainerLowest,
      borderRadius: BorderRadius.circular(8),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: theme.dividerColor),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Icon(icon, size: 22, color: accent),
                  ),
                  ?trailingIllustration,
                ],
              ),
              const SizedBox(height: 14),
              Text(
                title,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimaryOf(context),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                subtitle,
                style: TextStyle(
                  fontSize: 12.5,
                  height: 1.45,
                  color: AppColors.textSecondaryOf(context),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class PortalNumberedFeedItem extends StatefulWidget {
  final int number;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const PortalNumberedFeedItem({
    super.key,
    required this.number,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  State<PortalNumberedFeedItem> createState() => _NumberedFeedItemState();
}

class _NumberedFeedItemState extends State<PortalNumberedFeedItem> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final circleColor = isDark
        ? const Color(0xFFA0A0A0)
        : const Color(0xFF858585);
    final linkColor = isDark
        ? const Color(0xFF4CC3DE)
        : const Color(0xFF0B84A0);

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: widget.onTap,
          hoverColor: Colors.transparent,
          splashColor: linkColor.withValues(alpha: 0.12),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            curve: Curves.easeOutCubic,
            constraints: const BoxConstraints(minHeight: 54),
            padding: const EdgeInsets.fromLTRB(6, 8, 6, 8),
            decoration: BoxDecoration(
              color: _hovered
                  ? linkColor.withValues(alpha: isDark ? 0.14 : 0.08)
                  : Colors.transparent,
              border: Border(
                top: BorderSide(color: theme.dividerColor),
                left: BorderSide(
                  color: _hovered ? linkColor : Colors.transparent,
                  width: 3,
                ),
              ),
            ),
            child: Row(
              children: [
                AnimatedContainer(
                  duration: const Duration(milliseconds: 150),
                  width: 24,
                  height: 24,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: _hovered ? linkColor : Colors.transparent,
                    border: Border.all(
                      color: _hovered ? linkColor : circleColor,
                      width: 2,
                    ),
                  ),
                  child: Text(
                    '${widget.number}',
                    style: TextStyle(
                      fontSize: 13.5,
                      height: 1.0,
                      fontWeight: FontWeight.w700,
                      color: _hovered ? Colors.white : circleColor,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        widget.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12.5,
                          height: 18 / 12.5,
                          fontWeight: FontWeight.w700,
                          color: _hovered
                              ? (isDark
                                    ? const Color(0xFF7DD3FC)
                                    : const Color(0xFF07596C))
                              : linkColor,
                          decoration: _hovered
                              ? TextDecoration.underline
                              : TextDecoration.none,
                          decorationColor: linkColor,
                        ),
                      ),
                      Text(
                        widget.subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11,
                          height: 16 / 11,
                          color: _hovered
                              ? AppColors.textPrimaryOf(context)
                              : AppColors.textSecondaryOf(context),
                        ),
                      ),
                    ],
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

class DesktopBookShowcaseCard extends StatefulWidget {
  final Map<String, dynamic> data;

  const DesktopBookShowcaseCard({super.key, required this.data});

  @override
  State<DesktopBookShowcaseCard> createState() =>
      _DesktopBookShowcaseCardState();
}

class _DesktopBookShowcaseCardState extends State<DesktopBookShowcaseCard> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final data = widget.data;
    final title = (data['title'] ?? 'Sách học').toString().trim();
    final subject = (data['subjectName'] ?? data['subject'] ?? 'Học liệu')
        .toString()
        .trim();
    final teacher = (data['teacherName'] ?? '').toString().trim();
    final files = data['files'];
    final firstFile = (files is List && files.isNotEmpty && files.first is Map)
        ? Map<String, dynamic>.from(files.first as Map)
        : null;
    final pageCount =
        (data['pageCount'] ?? firstFile?['pageCount'])?.toString().trim() ?? '';
    final (startColor, endColor) = subjectGradient(subject);

    final metaParts = <String>[
      if (teacher.isNotEmpty) teacher,
      if (pageCount.isNotEmpty) '$pageCount trang',
    ];
    final metaLine = metaParts.isNotEmpty
        ? metaParts.join(', ')
        : 'Sách giáo khoa điện tử';

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => StudentBookDetailScreen(data: data),
            ),
          ),
          borderRadius: BorderRadius.circular(10),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOutCubic,
            decoration: BoxDecoration(
              color: theme.colorScheme.surface,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: _hovered ? startColor : theme.dividerColor,
                width: _hovered ? 1.5 : 1.0,
              ),
              boxShadow: [
                BoxShadow(
                  color: _hovered
                      ? startColor.withValues(alpha: 0.18)
                      : Colors.black.withValues(alpha: isDark ? 0.2 : 0.05),
                  blurRadius: _hovered ? 18 : 8,
                  offset: Offset(0, _hovered ? 6 : 3),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(9),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(
                    height: 118,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        AnimatedScale(
                          scale: _hovered ? 1.04 : 1.0,
                          duration: const Duration(milliseconds: 200),
                          child: Container(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                colors: [startColor, endColor],
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                              ),
                            ),
                          ),
                        ),
                        // Gáy sách dọc bên trái tạo chiều sâu thị giác
                        Positioned(
                          top: 0,
                          bottom: 0,
                          left: 0,
                          width: 11,
                          child: Container(
                            color: Colors.black.withValues(alpha: 0.22),
                          ),
                        ),
                        Positioned(
                          right: -8,
                          bottom: -10,
                          child: Icon(
                            Icons.menu_book_rounded,
                            size: 74,
                            color: Colors.white.withValues(alpha: 0.20),
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(20, 12, 12, 12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Flexible(
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 3,
                                      ),
                                      decoration: BoxDecoration(
                                        color: Colors.white.withValues(
                                          alpha: 0.22,
                                        ),
                                        borderRadius: BorderRadius.circular(4),
                                      ),
                                      child: Text(
                                        subject.toUpperCase(),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontSize: 10,
                                          fontWeight: FontWeight.w800,
                                          color: Colors.white,
                                        ),
                                      ),
                                    ),
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 6,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: Colors.black.withValues(
                                        alpha: 0.25,
                                      ),
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                    child: const Text(
                                      'SGK SỐ',
                                      style: TextStyle(
                                        fontSize: 9.5,
                                        fontWeight: FontWeight.w700,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              Text(
                                subject,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w800,
                                  height: 1.2,
                                  color: Colors.white,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(13),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: _hovered
                                ? startColor
                                : AppColors.textPrimaryOf(context),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                metaLine,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 12,
                                  color: AppColors.textSecondaryOf(context),
                                ),
                              ),
                            ),
                            Icon(
                              Icons.arrow_forward_ios_rounded,
                              size: 12,
                              color: _hovered
                                  ? startColor
                                  : AppColors.textSecondaryOf(context),
                            ),
                          ],
                        ),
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
}

/// Watermark họa tiết trống đồng Đông Sơn đồng tâm tinh tế trên banner navy.
class BronzeDrumWatermarkPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width * 0.68, size.height * 0.50);
    final ringPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.15
      ..color = const Color(0xFFFFFFFF).withValues(alpha: 0.14);
    final softPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.85
      ..color = const Color(0xFFD6E6FF).withValues(alpha: 0.10);

    const radii = [26.0, 46.0, 66.0, 88.0, 112.0, 138.0];
    for (int i = 0; i < radii.length; i++) {
      canvas.drawCircle(center, radii[i], i.isEven ? ringPaint : softPaint);
    }

    // Ngôi sao 12 cánh cách điệu ở tâm trống đồng
    const rayCount = 12;
    for (int i = 0; i < rayCount; i++) {
      final angle = (2 * math.pi * i) / rayCount;
      final start = Offset(
        center.dx + 10 * math.cos(angle),
        center.dy + 10 * math.sin(angle),
      );
      final end = Offset(
        center.dx + 44 * math.cos(angle),
        center.dy + 44 * math.sin(angle),
      );
      canvas.drawLine(start, end, ringPaint);
    }

    // Họa tiết vạch nhịp đồng tâm giữa vòng ngoài
    const tickCount = 36;
    for (int i = 0; i < tickCount; i++) {
      final angle = (2 * math.pi * i) / tickCount;
      final p1 = Offset(
        center.dx + 88 * math.cos(angle),
        center.dy + 88 * math.sin(angle),
      );
      final p2 = Offset(
        center.dx + 112 * math.cos(angle),
        center.dy + 112 * math.sin(angle),
      );
      canvas.drawLine(p1, p2, softPaint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Minh họa lưới thời khóa biểu thu nhỏ đặt góc phải thẻ lối tắt.
class MiniTimetableIllustration extends StatelessWidget {
  const MiniTimetableIllustration({super.key});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      key: const Key('shortcut_timetable_illustration'),
      width: 96,
      height: 52,
      padding: const EdgeInsets.all(5),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1F2633) : const Color(0xFFF6F8FC),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(
          color: isDark ? const Color(0xFF333E52) : const Color(0xFFE0E6F0),
        ),
      ),
      child: Column(
        children: [
          Row(
            children: List.generate(
              4,
              (i) => Expanded(
                child: Container(
                  height: 6,
                  margin: EdgeInsets.only(right: i == 3 ? 0 : 3),
                  decoration: BoxDecoration(
                    color: i == 1
                        ? const Color(0xFF1A56DB).withValues(alpha: 0.72)
                        : (isDark
                              ? const Color(0xFF3A465C)
                              : const Color(0xFFD6DFED)),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 4),
          Expanded(
            child: Row(
              children: [
                _slot(const Color(0xFFDAE6FF), const Color(0xFF284378)),
                const SizedBox(width: 3),
                _slot(const Color(0xFFDDF3E8), const Color(0xFF1F5138)),
                const SizedBox(width: 3),
                _slot(const Color(0xFFFFF0D9), const Color(0xFF5C421C)),
                const SizedBox(width: 3),
                _slot(const Color(0xFFECEFF6), const Color(0xFF2F384A)),
              ],
            ),
          ),
          const SizedBox(height: 3),
          Expanded(
            child: Row(
              children: [
                _slot(const Color(0xFFECEFF6), const Color(0xFF2F384A)),
                const SizedBox(width: 3),
                _slot(const Color(0xFFFFE5E8), const Color(0xFF5A2631)),
                const SizedBox(width: 3),
                _slot(const Color(0xFFDAE6FF), const Color(0xFF284378)),
                const SizedBox(width: 3),
                _slot(const Color(0xFFDDF3E8), const Color(0xFF1F5138)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _slot(Color lightColor, Color darkColor) {
    return Expanded(
      child: Builder(
        builder: (context) {
          final isDark = Theme.of(context).brightness == Brightness.dark;
          return Container(
            decoration: BoxDecoration(
              color: isDark ? darkColor : lightColor,
              borderRadius: BorderRadius.circular(2),
            ),
          );
        },
      ),
    );
  }
}

/// Minh họa 3 cuốn SGK thu nhỏ xếp cạnh nhau cho thẻ Kho Sách SGK điện tử.
class MiniTextbookStackIllustration extends StatelessWidget {
  const MiniTextbookStackIllustration({super.key});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      key: const Key('shortcut_books_illustration'),
      width: 96,
      height: 52,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.end,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          _miniBook(
            bg: const Color(0xFFE6F0FF),
            spine: const Color(0xFF1D4ED8),
            label: 'Toán',
          ),
          const SizedBox(width: 4),
          _miniBook(
            bg: const Color(0xFFE7F7EF),
            spine: const Color(0xFF047857),
            label: 'Văn',
          ),
          const SizedBox(width: 4),
          _miniBook(
            bg: const Color(0xFFFFF4DC),
            spine: const Color(0xFFD97706),
            label: 'Anh',
          ),
        ],
      ),
    );
  }

  Widget _miniBook({
    required Color bg,
    required Color spine,
    required String label,
  }) {
    return Container(
      width: 28,
      height: 44,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: spine.withValues(alpha: 0.35), width: 1),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF0B1C3D).withValues(alpha: 0.08),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 4,
            decoration: BoxDecoration(
              color: spine,
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(3),
                bottomLeft: Radius.circular(3),
              ),
            ),
          ),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 7,
                    fontWeight: FontWeight.w800,
                    color: spine,
                    height: 1.0,
                  ),
                ),
                const SizedBox(height: 3),
                Container(
                  width: 12,
                  height: 2,
                  decoration: BoxDecoration(
                    color: spine.withValues(alpha: 0.45),
                    borderRadius: BorderRadius.circular(1),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Minh họa thẻ bảng điểm & biểu đồ cột thu nhỏ cho thẻ Bảng điểm TT22 & TT27.
class MiniMarksIllustration extends StatelessWidget {
  const MiniMarksIllustration({super.key});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      key: const Key('shortcut_marks_illustration'),
      width: 96,
      height: 52,
      padding: const EdgeInsets.all(5),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF28221A) : const Color(0xFFFFFBF4),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(
          color: isDark ? const Color(0xFF4A3B28) : const Color(0xFFF2DFC4),
        ),
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                decoration: BoxDecoration(
                  color: const Color(0xFFE8851A).withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(3),
                ),
                child: const Text(
                  'TT22',
                  style: TextStyle(
                    fontSize: 6.5,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFFE8851A),
                    height: 1.1,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                decoration: BoxDecoration(
                  color: const Color(0xFF10B981).withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(3),
                ),
                child: const Text(
                  '10',
                  style: TextStyle(
                    fontSize: 6.5,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF047857),
                    height: 1.1,
                  ),
                ),
              ),
            ],
          ),
          const Spacer(),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              _bar(12, const Color(0xFF3B82F6)),
              const SizedBox(width: 4),
              _bar(18, const Color(0xFFE8851A)),
              const SizedBox(width: 4),
              _bar(15, const Color(0xFF0A86A5)),
              const SizedBox(width: 4),
              _bar(22, const Color(0xFF10B981)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _bar(double height, Color color) {
    return Expanded(
      child: Container(
        height: height,
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.85),
          borderRadius: const BorderRadius.vertical(top: Radius.circular(2)),
        ),
      ),
    );
  }
}
