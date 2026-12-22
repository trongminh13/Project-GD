import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

/// Lớp hiệu ứng tuyết rơi Giáng sinh nhẹ nhàng dành cho bản Web.
///
/// - Dùng [IgnorePointer] để không cản thao tác click/cuộn chuột.
/// - Dùng [RepaintBoundary] để không gây rebuild cây widget bên dưới.
/// - Tôn trọng cài đặt Reduce Motion ([MediaQuery.disableAnimationsOf]).
class WebChristmasSnowOverlay extends StatefulWidget {
  static const String _envEnableSnow = String.fromEnvironment(
    'ENABLE_SNOW_OVERLAY',
    defaultValue: '',
  );

  /// Quyết định bật/tắt hiệu ứng tuyết rơi mặc định trên Web:
  /// - Chỉ bật trên nền tảng Web ([isWeb] == true).
  /// - Nếu truyền `--dart-define=ENABLE_SNOW_OVERLAY=true|false` thì ưu tiên tuyệt đối cờ này.
  /// - Nếu không truyền cờ: tự bật 1 đợt từ 20/12/2026 đến hết 31/03/2027.
  static bool shouldEnableByDefault({
    DateTime? now,
    bool isWeb = kIsWeb,
    String? envOverride,
  }) {
    if (!isWeb) return false;
    final rawFlag = (envOverride ?? _envEnableSnow).trim().toLowerCase();
    if (rawFlag == 'true' || rawFlag == '1') return true;
    if (rawFlag == 'false' || rawFlag == '0') return false;
    final current = now ?? DateTime.now();
    final start = DateTime(2026, 12, 20);
    final endExclusive = DateTime(2027, 4, 1);
    return !current.isBefore(start) && current.isBefore(endExclusive);
  }

  final Widget child;
  final bool? enabled;
  final int flakeCount;

  const WebChristmasSnowOverlay({
    super.key,
    required this.child,
    this.enabled,
    this.flakeCount = 52,
  });

  @override
  State<WebChristmasSnowOverlay> createState() =>
      _WebChristmasSnowOverlayState();
}

class _WebChristmasSnowOverlayState extends State<WebChristmasSnowOverlay>
    with SingleTickerProviderStateMixin {
  AnimationController? _controller;
  late List<_Snowflake> _flakes;
  late bool _effectiveEnabled;

  @override
  void initState() {
    super.initState();
    _flakes = _generateFlakes(widget.flakeCount);
    _effectiveEnabled =
        widget.enabled ?? WebChristmasSnowOverlay.shouldEnableByDefault();
    _syncController();
  }

  @override
  void didUpdateWidget(covariant WebChristmasSnowOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.flakeCount != widget.flakeCount) {
      _flakes = _generateFlakes(widget.flakeCount);
    }
    final nextEnabled =
        widget.enabled ?? WebChristmasSnowOverlay.shouldEnableByDefault();
    if (_effectiveEnabled != nextEnabled) {
      _effectiveEnabled = nextEnabled;
      _syncController();
    }
  }

  void _syncController() {
    if (_effectiveEnabled) {
      _controller ??= AnimationController(
        vsync: this,
        duration: const Duration(seconds: 26),
      )..repeat();
    } else {
      _controller?.dispose();
      _controller = null;
    }
  }

  List<_Snowflake> _generateFlakes(int count) {
    final rng = math.Random(20261225);
    return List<_Snowflake>.generate(count, (index) {
      final isCrystal = index % 8 == 0;
      final speedLoops = isCrystal ? 1 : (1 + rng.nextInt(3)); // 1..3 vòng/chu kỳ -> nối vòng không giật
      final swayLoops = 1 + rng.nextInt(2); // 1..2 chu kỳ sin -> nối vòng mượt
      return _Snowflake(
        xFraction: rng.nextDouble(),
        yStartFraction: rng.nextDouble(),
        radius: isCrystal
            ? (4.6 + rng.nextDouble() * 2.2)
            : (1.5 + rng.nextDouble() * 2.7),
        speedLoops: speedLoops,
        swayLoops: swayLoops,
        swayAmplitude: 10.0 + rng.nextDouble() * 22.0,
        phase: rng.nextDouble() * math.pi * 2,
        opacity: isCrystal
            ? (0.55 + rng.nextDouble() * 0.30)
            : (0.40 + rng.nextDouble() * 0.45),
        isCrystal: isCrystal,
        spinDirection: rng.nextBool() ? 1.0 : -1.0,
      );
    });
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_effectiveEnabled || _controller == null) {
      return widget.child;
    }

    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    if (disableAnimations) {
      return widget.child;
    }

    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Stack(
      fit: StackFit.expand,
      children: [
        widget.child,
        Positioned.fill(
          child: IgnorePointer(
            child: RepaintBoundary(
              child: AnimatedBuilder(
                animation: _controller!,
                builder: (context, _) {
                  return CustomPaint(
                    key: const ValueKey('web_christmas_snow_paint'),
                    painter: _SnowfallPainter(
                      progress: _controller!.value,
                      flakes: _flakes,
                      isDark: isDark,
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _Snowflake {
  final double xFraction;
  final double yStartFraction;
  final double radius;
  final int speedLoops;
  final int swayLoops;
  final double swayAmplitude;
  final double phase;
  final double opacity;
  final bool isCrystal;
  final double spinDirection;

  const _Snowflake({
    required this.xFraction,
    required this.yStartFraction,
    required this.radius,
    required this.speedLoops,
    required this.swayLoops,
    required this.swayAmplitude,
    required this.phase,
    required this.opacity,
    required this.isCrystal,
    required this.spinDirection,
  });
}

class _SnowfallPainter extends CustomPainter {
  final double progress;
  final List<_Snowflake> flakes;
  final bool isDark;

  const _SnowfallPainter({
    required this.progress,
    required this.flakes,
    required this.isDark,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;

    final haloPaint = Paint()..style = PaintingStyle.fill;
    final corePaint = Paint()..style = PaintingStyle.fill;
    final crystalPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    final haloBaseColor = isDark
        ? const Color(0xFFBAE6FD)
        : const Color(0xFF60A5FA);

    for (final f in flakes) {
      final yProgress = (f.yStartFraction + progress * f.speedLoops) % 1.0;
      final y = (yProgress * (size.height + 24.0)) - 12.0;
      final swayAngle =
          (progress * f.swayLoops * math.pi * 2.0) + f.phase;
      final x =
          (f.xFraction * size.width) + math.sin(swayAngle) * f.swayAmplitude;

      final center = Offset(x, y);

      if (f.isCrystal) {
        final rotation = progress * math.pi * 2.0 * f.spinDirection + f.phase;
        crystalPaint
          ..color = haloBaseColor.withValues(alpha: f.opacity * (isDark ? 0.35 : 0.42))
          ..strokeWidth = 2.0;
        _drawCrystal(canvas, center, f.radius, rotation, crystalPaint);

        crystalPaint
          ..color = Colors.white.withValues(alpha: f.opacity)
          ..strokeWidth = 1.15;
        _drawCrystal(canvas, center, f.radius, rotation, crystalPaint);
      } else {
        haloPaint.color = haloBaseColor.withValues(
          alpha: f.opacity * (isDark ? 0.25 : 0.35),
        );
        canvas.drawCircle(center, f.radius + 1.1, haloPaint);

        corePaint.color = Colors.white.withValues(alpha: f.opacity);
        canvas.drawCircle(center, f.radius, corePaint);
      }
    }
  }

  void _drawCrystal(
    Canvas canvas,
    Offset center,
    double radius,
    double rotation,
    Paint paint,
  ) {
    for (int i = 0; i < 3; i++) {
      final angle = rotation + (i * math.pi / 3.0);
      final dx = math.cos(angle) * radius;
      final dy = math.sin(angle) * radius;
      canvas.drawLine(
        Offset(center.dx - dx, center.dy - dy),
        Offset(center.dx + dx, center.dy + dy),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _SnowfallPainter oldDelegate) {
    return oldDelegate.progress != progress || oldDelegate.isDark != isDark;
  }
}
