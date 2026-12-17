import 'package:material_ui/material_ui.dart';

/// Spinner 8 nan hoa tỏa tròn (tương đương SVG Spokes) vẽ trực tiếp bằng
/// [CustomPainter] và xoay trên compositor layer qua [RotationTransition] +
/// [RepaintBoundary] để đạt 60–120fps mà không rebuild cây widget mỗi frame.
class SpokesSpinner extends StatefulWidget {
  final double size;
  final Color? color;
  final Duration duration;
  final double strokeWidth;

  const SpokesSpinner({
    super.key,
    this.size = 24,
    this.color,
    this.duration = const Duration(seconds: 1),
    this.strokeWidth = 2.0,
  });

  @override
  State<SpokesSpinner> createState() => _SpokesSpinnerState();
}

class _SpokesSpinnerState extends State<SpokesSpinner>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: widget.duration,
    )..repeat();
  }

  @override
  void didUpdateWidget(covariant SpokesSpinner oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.duration != widget.duration) {
      _controller
        ..duration = widget.duration
        ..repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final resolvedColor = widget.color ?? Theme.of(context).colorScheme.primary;
    return RepaintBoundary(
      child: RotationTransition(
        turns: _controller,
        child: CustomPaint(
          size: Size.square(widget.size),
          painter: _SpokesPainter(
            color: resolvedColor,
            strokeWidth: widget.strokeWidth,
          ),
        ),
      ),
    );
  }
}

class _SpokesPainter extends CustomPainter {
  final Color color;
  final double strokeWidth;

  const _SpokesPainter({
    required this.color,
    required this.strokeWidth,
  });

  // Tọa độ chuẩn trên viewBox 0..24 khớp với SVG Spokes gốc.
  static const List<List<double>> _segments = [
    [12, 2, 12, 6],
    [16.2, 7.8, 19.1, 4.9],
    [18, 12, 22, 12],
    [16.2, 16.2, 19.1, 19.1],
    [12, 18, 12, 22],
    [4.9, 19.1, 7.8, 16.2],
    [2, 12, 6, 12],
    [4.9, 4.9, 7.8, 7.8],
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final scale = size.shortestSide / 24.0;
    final paint = Paint()
      ..color = color
      ..strokeWidth = strokeWidth * scale
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    for (final s in _segments) {
      canvas.drawLine(
        Offset(s[0] * scale, s[1] * scale),
        Offset(s[2] * scale, s[3] * scale),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _SpokesPainter oldDelegate) {
    return oldDelegate.color != color || oldDelegate.strokeWidth != strokeWidth;
  }
}
