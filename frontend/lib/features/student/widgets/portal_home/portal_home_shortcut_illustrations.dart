import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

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
