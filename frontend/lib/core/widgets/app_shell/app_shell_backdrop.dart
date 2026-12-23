import 'dart:math' as math;
import 'dart:ui';

import 'package:material_ui/material_ui.dart';
import 'package:ashadeep/core/theme/theme_manager.dart';
import 'package:ashadeep/utils/constants.dart';
import 'package:cached_network_image/cached_network_image.dart';

class PortalPaperBackdrop extends StatelessWidget {
  const PortalPaperBackdrop({super.key});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final colors = isDark
        ? const <Color>[
            Color(0xFF0B2E33),
            Color(0xFF0B2E33),
            Color(0xFF103D44),
            Color(0xFF103D44),
            Color(0xFF0D353B),
            Color(0xFF0D353B),
          ]
        : const <Color>[
            Color(0xFFCCFFFF),
            Color(0xFFCCFFFF),
            Color(0xFFB3F0F0),
            Color(0xFFB3F0F0),
            Color(0xFFCCFFFF),
            Color(0xFFCCFFFF),
          ];

    return IgnorePointer(
      child: RepaintBoundary(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final height =
                constraints.maxHeight.isFinite && constraints.maxHeight >= 320.0
                ? constraints.maxHeight
                : 320.0;
            return DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: colors,
                  stops: <double>[
                    0.0,
                    275.0 / height,
                    277.0 / height,
                    278.0 / height,
                    281.0 / height,
                    1.0,
                  ],
                ),
              ),
              child: CustomPaint(painter: _PaperGrainPainter(isDark: isDark)),
            );
          },
        ),
      ),
    );
  }
}

/// Widget nền dùng chung cho cả Desktop, Mobile và ô xem trước chọn hình nền:
/// nếu [bgImagePath] là [ThemeManager.paperBackdropKey] thì vẽ [PortalPaperBackdrop],
/// ngược lại hiển thị ảnh trường học từ `images/` kèm làm mờ/phủ dịu tùy chọn.
class AppThemedBackdrop extends StatelessWidget {
  const AppThemedBackdrop({
    super.key,
    required this.bgImagePath,
    this.blur = false,
    this.lightOverlayAlpha = 0.08,
    this.darkOverlayAlpha = 0.72,
  });

  final String bgImagePath;
  final bool blur;
  final double lightOverlayAlpha;
  final double darkOverlayAlpha;

  @override
  Widget build(BuildContext context) {
    if (bgImagePath == ThemeManager.paperBackdropKey) {
      return const PortalPaperBackdrop();
    }
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final resolvedPath = ApiConstants.buildPublicAssetUrl(bgImagePath);
    final isNetworkUrl =
        resolvedPath.startsWith('https://') ||
        resolvedPath.startsWith('http://');
    final ImageProvider provider = isNetworkUrl
        ? CachedNetworkImageProvider(resolvedPath)
        : AssetImage(resolvedPath) as ImageProvider;

    final image = Image(
      image: provider,
      fit: BoxFit.cover,
      errorBuilder: (_, _, _) => const PortalPaperBackdrop(),
    );
    final layer = blur
        ? ClipRect(
            child: ImageFiltered(
              imageFilter: ImageFilter.blur(sigmaX: 2.0, sigmaY: 2.0),
              child: Transform.scale(scale: 1.02, child: image),
            ),
          )
        : image;

    final overlayAlpha = isDark ? darkOverlayAlpha : lightOverlayAlpha;
    if (overlayAlpha <= 0) return layer;

    return Stack(
      fit: StackFit.expand,
      children: [
        layer,
        DecoratedBox(
          decoration: BoxDecoration(
            color: (isDark ? Colors.black : Colors.white).withValues(
              alpha: overlayAlpha,
            ),
          ),
        ),
      ],
    );
  }
}

class _PaperGrainPainter extends CustomPainter {
  const _PaperGrainPainter({required this.isDark});

  final bool isDark;

  @override
  void paint(Canvas canvas, Size size) {
    final cloudStroke = Paint()
      ..color = (isDark ? const Color(0xFF67E8F9) : const Color(0xFF0F766E))
          .withValues(alpha: isDark ? 0.16 : 0.20)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final cloudSketchEcho = Paint()
      ..color = (isDark ? const Color(0xFFA7F3D0) : const Color(0xFF0284C7))
          .withValues(alpha: isDark ? 0.10 : 0.12)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final starStrokeGold = Paint()
      ..color = (isDark ? const Color(0xFFFDE68A) : const Color(0xFFD97706))
          .withValues(alpha: isDark ? 0.28 : 0.28)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final starFillGold = Paint()
      ..color = (isDark ? const Color(0xFFFDE68A) : const Color(0xFFF59E0B))
          .withValues(alpha: isDark ? 0.08 : 0.09)
      ..style = PaintingStyle.fill;

    final starStrokeTeal = Paint()
      ..color = (isDark ? const Color(0xFF6EE7B7) : const Color(0xFF0D9488))
          .withValues(alpha: isDark ? 0.24 : 0.24)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final dotPaint = Paint()
      ..color = (isDark ? const Color(0xFFA7F3D0) : const Color(0xFF0F766E))
          .withValues(alpha: isDark ? 0.20 : 0.18)
      ..style = PaintingStyle.fill;

    // 1. Vẽ nhiều cụm mây nét tay phác thảo trải khắp nền.
    const cloudStepX = 168.0;
    const cloudStepY = 132.0;
    var cloudRow = 0;
    for (double y = 38.0; y < size.height + 40; y += cloudStepY) {
      final offset = (cloudRow % 2) * 84.0;
      for (double x = 28.0 + offset; x < size.width + 40; x += cloudStepX) {
        final variant = ((x * 5 + y * 9).toInt()) % 3;
        final scale = variant == 0 ? 1.12 : (variant == 1 ? 0.92 : 0.78);
        _drawSketchyCloud(
          canvas,
          Offset(x, y + (variant - 1) * 10.0),
          scale,
          cloudStroke,
          cloudSketchEcho,
        );
      }
      cloudRow++;
    }

    // 2. Vẽ nhiều ngôi sao to 5 cánh nét vẽ tay + chấm sao lấp lánh xen kẽ.
    const starStepX = 94.0;
    const starStepY = 78.0;
    var starRow = 0;
    for (double y = 24.0; y < size.height; y += starStepY) {
      final offset = (starRow % 2) * 47.0;
      for (double x = 24.0 + offset; x < size.width; x += starStepX) {
        final seed = ((x * 13 + y * 19).toInt()) % 5;
        final angle = ((seed - 2) * 0.16);
        if (seed == 0 || seed == 2) {
          // Ngôi sao to 5 cánh vẽ tay (radius 13-16px)
          _drawSketchyFivePointStar(
            canvas,
            Offset(x, y),
            seed == 0 ? 15.5 : 12.5,
            angle,
            starStrokeGold,
            starFillGold,
          );
        } else if (seed == 1 || seed == 3) {
          // Ngôi sao 5 cánh cỡ vừa (radius 8-10px)
          _drawSketchyFivePointStar(
            canvas,
            Offset(x + 8.0, y + 6.0),
            seed == 1 ? 9.5 : 7.5,
            -angle,
            starStrokeTeal,
            null,
          );
        } else {
          // Cụm chấm sao nhỏ
          canvas.drawCircle(Offset(x, y), 2.0, dotPaint);
          canvas.drawCircle(
            Offset(x + 12.0, y - 7.0),
            1.4,
            starFillGold..style = PaintingStyle.fill,
          );
        }
      }
      starRow++;
    }
  }

  void _drawSketchyCloud(
    Canvas canvas,
    Offset origin,
    double scale,
    Paint primaryStroke,
    Paint echoStroke,
  ) {
    Path buildCloudPath(double dx, double dy) {
      final ox = origin.dx + dx;
      final oy = origin.dy + dy;
      final s = scale;
      return Path()
        ..moveTo(ox, oy)
        ..quadraticBezierTo(ox - 10 * s, oy - 12 * s, ox + 4 * s, oy - 17 * s)
        ..quadraticBezierTo(ox + 15 * s, oy - 29 * s, ox + 32 * s, oy - 19 * s)
        ..quadraticBezierTo(ox + 48 * s, oy - 27 * s, ox + 58 * s, oy - 13 * s)
        ..quadraticBezierTo(ox + 72 * s, oy - 9 * s, ox + 64 * s, oy + 2 * s)
        ..quadraticBezierTo(ox + 32 * s, oy + 6 * s, ox, oy);
    }

    canvas.drawPath(buildCloudPath(0, 0), primaryStroke);
    canvas.drawPath(buildCloudPath(1.6, 1.4), echoStroke);
    // Nét gạch chân mây mềm mại kiểu phác thảo
    canvas.drawLine(
      Offset(origin.dx + 8 * scale, origin.dy + 7 * scale),
      Offset(origin.dx + 52 * scale, origin.dy + 7 * scale),
      echoStroke,
    );
  }

  void _drawSketchyFivePointStar(
    Canvas canvas,
    Offset center,
    double outerRadius,
    double rotation,
    Paint strokePaint,
    Paint? fillPaint,
  ) {
    Path buildStarPath(double dx, double dy, double rScale) {
      final path = Path();
      final outer = outerRadius * rScale;
      final inner = outer * 0.42;
      for (int i = 0; i < 10; i++) {
        final r = i.isEven ? outer : inner;
        final theta = -math.pi / 2 + rotation + i * (math.pi / 5);
        final px = center.dx + dx + r * math.cos(theta);
        final py = center.dy + dy + r * math.sin(theta);
        if (i == 0) {
          path.moveTo(px, py);
        } else {
          path.lineTo(px, py);
        }
      }
      path.close();
      return path;
    }

    final mainPath = buildStarPath(0, 0, 1.0);
    if (fillPaint != null) {
      canvas.drawPath(mainPath, fillPaint);
    }
    canvas.drawPath(mainPath, strokePaint);
    // Nét vẽ phác thảo lệch nhẹ tạo cảm giác vẽ tay
    canvas.drawPath(buildStarPath(1.2, 0.9, 0.96), strokePaint);
  }

  @override
  bool shouldRepaint(covariant _PaperGrainPainter oldDelegate) =>
      oldDelegate.isDark != isDark;
}

/// Một mục trên thanh điều hướng ngang Desktop 50px.
