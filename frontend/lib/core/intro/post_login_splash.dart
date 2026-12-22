import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:google_fonts/google_fonts.dart';

/// Splash sau đăng nhập mới (spec "splash-sach-demo-v2").
///
/// - 1 AnimationController duy nhất cho toàn bộ timeline (5.9s / speed).
/// - Không Future.delayed để canh nhịp.
/// - Chỉ chuyển sang [next] khi animation tới điểm chuyển cảnh.
/// - Bỏ qua bất cứ lúc nào; reduced-motion => fade tĩnh ngắn.
class PostLoginSplash extends StatefulWidget {
  const PostLoginSplash({
    super.key,
    required this.next,
    this.speed = 1.0,
    this.holdLimit = const Duration(seconds: 2),
    this.lite = false,
    this.reducedMotionDuration = const Duration(milliseconds: 1200),
    this.onFinished,
  });

  /// Màn đích đã được quyết định bởi luồng đăng nhập.
  final Widget next;

  /// 1.0 = Mượt (~5s), 5/3 = Nhanh (~3s).
  final double speed;

  /// Chờ tối đa khi dừng ở mốc 4.3s mà chưa sẵn sàng (B).
  final Duration holdLimit;

  /// Chế độ nhẹ: tắt blur/bụi, giảm tia sáng 9->4.
  final bool lite;

  final Duration reducedMotionDuration;

  /// Gọi khi hoàn tất (dùng cho test/hook). Không bắt buộc.
  final VoidCallback? onFinished;

  static const double totalSeconds = 5.9;
  static const double holdAtSeconds = 4.3; // dừng trước pha rơi
  static const double handoffSeconds = 5.0; // bắt đầu chuyển màn

  @override
  State<PostLoginSplash> createState() => _PostLoginSplashState();
}
class _PostLoginSplashState extends State<PostLoginSplash>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c;
  bool _started = false;
  bool _reduced = false;
  bool _finishing = false;
  bool _navigated = false;

  // Bảng màu từ spec.
  static const Color _bg0 = Color(0xFF26376B);
  static const Color _bg1 = Color(0xFF121A38);
  static const Color _bg2 = Color(0xFF0A0F22);
  static const Color _glow = Color(0xFF4C8DFF);
  static const Color _goldLight = Color(0xFFFFE9A3);
  static const Color _goldMid = Color(0xFFFFC83D);
  static const Color _goldDark = Color(0xFFC9992A);

  static const _assetBook = 'assets/intro/splash/book.svg';
  static const _assetPencil = 'assets/intro/splash/pencil.svg';
  static const _assetEraser = 'assets/intro/splash/eraser.svg';
  static const _assetRuler = 'assets/intro/splash/ruler.svg';
  static const _assetCompass = 'assets/intro/splash/compass.svg';
  static const _assetLogo = 'assets/intro/splash/logo.svg';

  @override
  void initState() {
    super.initState();
    final ms = (PostLoginSplash.totalSeconds * 1000 / widget.speed).round();
    _c = AnimationController(vsync: this, duration: Duration(milliseconds: ms));
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    _reduced = MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    _boot();
  }

  Future<void> _boot() async {
    await _preload();
    if (!mounted || _finishing) return;
    if (_reduced) {
      // Giảm chuyển động: logo + chữ mờ vào 0.3s, giữ 0.6s, mờ chéo 0.3s.
      await Future<void>.delayed(widget.reducedMotionDuration);
      if (!mounted) return;
      _goNext(fadeMs: 300);
      return;
    }
    // Đích dashboard đã sẵn sàng sau đăng nhập: chạy liền mạch đến hết timeline.
    try {
      await _c.animateTo(1.0, curve: Curves.linear);
    } on TickerCanceled {
      return;
    }
    if (!mounted || _finishing) return;
    _goNext(fadeMs: 900);
  }

  Future<void> _preload() async {
    // Nạp SVG text vào asset bundle; chờ font tối đa 800ms.
    final svgLoads = <Future<void>>[
      rootBundle.loadString(_assetBook),
      rootBundle.loadString(_assetPencil),
      rootBundle.loadString(_assetEraser),
      rootBundle.loadString(_assetRuler),
      rootBundle.loadString(_assetCompass),
      rootBundle.loadString(_assetLogo),
    ];
    final fontLoad = GoogleFonts.pendingFonts([
      GoogleFonts.playfairDisplay(fontWeight: FontWeight.w600),
    ]);
    try {
      await Future.wait([
        Future.wait(svgLoads),
        fontLoad.timeout(const Duration(milliseconds: 800)),
      ]);
    } catch (_) {
      // Font/SVG preload lỗi: vẫn chạy tiếp với fallback.
    }
  }

  void _skip() {
    if (_finishing) return;
    _c.stop();
    _goNext(fadeMs: 250);
  }

  void _goNext({required int fadeMs}) {
    if (_navigated || !mounted) return;
    _navigated = true;
    _finishing = true;
    widget.onFinished?.call();
    Navigator.of(context).pushReplacement(
      PageRouteBuilder<void>(
        transitionDuration: Duration(milliseconds: fadeMs),
        pageBuilder: (context, animation, secondaryAnimation) => widget.next,
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          return FadeTransition(opacity: animation, child: child);
        },
      ),
    );
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  // ---- timeline helpers ----
  double get _t => _c.value * PostLoginSplash.totalSeconds;

  double _interval(double start, double dur, {Curve curve = Curves.linear}) {
    final p = ((_t - start) / dur).clamp(0.0, 1.0);
    return curve.transform(p);
  }

  double _shakeAt(double start) {
    // wob 0.55s: 0 scale 1, 0.14 dip 1.06/.9, 0.32 rot -9, 0.52 +8, 0.72 -4, 1.0 0
    final p = ((_t - start) / 0.55).clamp(0.0, 1.0);
    if (p <= 0 || p >= 1) return 0;
    // piecewise rotation in degrees
    const pts = <double>[0, 0.14, 0.32, 0.52, 0.72, 1.0];
    const rot = <double>[0, 0, -9, 8, -4, 0];
    return _piecewise(p, pts, rot);
  }

  double _shakeScaleYAt(double start) {
    final p = ((_t - start) / 0.55).clamp(0.0, 1.0);
    if (p <= 0 || p >= 1) return 1;
    const pts = <double>[0, 0.14, 0.32, 0.52, 0.72, 1.0];
    const sy = <double>[1, 0.9, 1.05, 0.99, 1.0, 1.0];
    return _piecewise(p, pts, sy);
  }

  double _shakeScaleXAt(double start) {
    final p = ((_t - start) / 0.55).clamp(0.0, 1.0);
    if (p <= 0 || p >= 1) return 1;
    const pts = <double>[0, 0.14, 0.32, 0.52, 0.72, 1.0];
    const sx = <double>[1, 1.06, 0.97, 1.02, 1.0, 1.0];
    return _piecewise(p, pts, sx);
  }

  double _piecewise(double p, List<double> xs, List<double> ys) {
    for (int i = 0; i < xs.length - 1; i++) {
      if (p <= xs[i + 1]) {
        final local = (p - xs[i]) / (xs[i + 1] - xs[i]);
        final e = Curves.easeInOut.transform(local.clamp(0.0, 1.0));
        return ys[i] + (ys[i + 1] - ys[i]) * e;
      }
    }
    return ys.last;
  }

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    final size = mq.size;
    final bottomInset = mq.padding.bottom;
    final topInset = mq.padding.top;
    final s = (math.min(size.width / 360, size.height / 640)).clamp(0.8, 1.3);
    final center = Offset(size.width / 2, size.height * 0.44);

    return Scaffold(
      backgroundColor: _bg2,
      body: Semantics(
        container: true,
        label: 'Màn chào. Chạm nút Bỏ qua để vào ứng dụng.',
        child: AnimatedBuilder(
          animation: _c,
          builder: (context, _) {
            return Stack(
              children: [
                Positioned.fill(child: _buildBackground(size, center, s)),
                if (!_reduced) ...[
                  Positioned.fill(
                    child: RepaintBoundary(
                      child: CustomPaint(
                        painter: _DustPainter(
                          t: _t,
                          lite: widget.lite,
                          color: const Color(0xFFBCD3FF),
                        ),
                      ),
                    ),
                  ),
                  // glow
                  Positioned(
                    left: center.dx - 210 * s,
                    top: center.dy - 210 * s,
                    width: 420 * s,
                    height: 420 * s,
                    child: IgnorePointer(child: _buildGlow(s)),
                  ),
                  // shadow
                  Positioned(
                    left: center.dx - 60 * s,
                    top: center.dy + 84 * s,
                    width: 120 * s,
                    height: 20 * s,
                    child: IgnorePointer(child: _buildShadow()),
                  ),
                  // items + book
                  ..._buildScene(center, s),
                  // brand
                  Positioned(
                    left: 0,
                    right: 0,
                    top: center.dy + 186 * s,
                    child: IgnorePointer(child: _buildBrand(s)),
                  ),
                ] else ...[
                  // Reduced motion: chỉ logo + chữ, fade in/out đơn giản.
                  Positioned.fill(child: _buildReduced(center, s)),
                ],
                // Skip button
                Positioned(
                  top: topInset + 8,
                  right: 12,
                  child: _buildSkipButton(),
                ),
                // bottom safe area spacer not needed
                SizedBox(height: bottomInset),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildBackground(Size size, Offset center, double s) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: RadialGradient(
          center: Alignment(0, -0.12), // roughly 44% height
          radius: 1.0,
          colors: [_bg0, _bg1, _bg2],
          stops: [0.0, 0.55, 1.0],
        ),
      ),
      child: const SizedBox.expand(),
    );
  }

  Widget _buildGlow(double s) {
    final t = _t;
    // glow keyframes (spec): 0 .35 scale .8, 22% .8 scale 1, 35% .5, 38% .9, 50% .5, 53% .95 scale 1.08,
    // 65% .55, 68% 1 scale 1.15, 80% .7 scale 1.25, 100% .35 scale 1
    final p = (t / 5.4).clamp(0.0, 1.0);
    final opacity = _piecewise(p, [0, .22, .35, .38, .50, .53, .65, .68, .80, 1.0],
        [0.35, .8, .5, .9, .5, .95, .55, 1.0, .7, .35]);
    final scale = _piecewise(p, [0, .22, .53, .68, .80, 1.0], [0.8, 1.0, 1.08, 1.15, 1.25, 1.0]);
    return Opacity(
      opacity: opacity.clamp(0.0, 1.0),
      child: Transform.scale(
        scale: scale,
        child: DecoratedBox(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: RadialGradient(
              colors: [
                _glow.withValues(alpha: 0.47),
                _glow.withValues(alpha: 0.13),
                _glow.withValues(alpha: 0.0),
              ],
              stops: const [0.0, 0.4, 0.7],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildShadow() {
    // shadow: 0.1s start, 0.8s. 0% opacity0 scale .3, 55% .9 scale 1.2, 100% .7 scale 1
    final p = _interval(0.1, 0.8, curve: Curves.easeOut);
    if (_t < 0.1) return const SizedBox.shrink();
    final opacity = p < 0.55 ? (p / 0.55) * 0.9 : 0.9 + ((p - 0.55) / 0.45) * (-0.2);
    final scale = p < 0.55 ? 0.3 + (p / 0.55) * 0.9 : 1.2 + ((p - 0.55) / 0.45) * (-0.2);
    // when falling, fade out with book
    final fallP = _interval(4.3, 0.2, curve: Curves.easeIn);
    final fade = (1 - fallP).clamp(0.0, 1.0);
    return Opacity(
      opacity: (opacity * fade).clamp(0.0, 1.0),
      child: Transform.scale(
        scale: scale,
        child: const DecoratedBox(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: RadialGradient(
              colors: [Color(0xCC000000), Color(0x00000000)],
              stops: [0.0, 0.7],
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _buildScene(Offset center, double s) {
    final widgets = <Widget>[];

    // group shake (all) at 3.5s 0.8s
    final shakeP = _interval(3.5, 0.8, curve: Curves.easeInOut);
    double groupRot = 0;
    double groupScale = 1;
    if (shakeP > 0 && shakeP < 1) {
      const pts = <double>[0, .10, .20, .32, .46, .60, .75, .88, 1.0];
      const rots = <double>[0, -4, 5, -7, 8, -9, 7, -4, 0];
      const scs = <double>[1, 1.02, 1.02, 1.05, 1.05, 1.07, 1.07, 1.03, 1.0];
      groupRot = _piecewise(shakeP, pts, rots);
      groupScale = _piecewise(shakeP, pts, scs);
    }

    Widget applyGroup(Widget child) {
      return Positioned.fill(
        child: IgnorePointer(
          child: Transform(
            alignment: Alignment.center,
            transform: Matrix4.identity()
              ..translateByDouble(center.dx, center.dy, 0.0, 1.0)
              ..rotateZ(groupRot * math.pi / 180)
              ..scaleByDouble(groupScale, groupScale, 1.0, 1.0)
              ..translateByDouble(-center.dx, -center.dy, 0.0, 1.0),
            child: Stack(children: [child]),
          ),
        ),
      );
    }

    // Items (behind book)
    widgets.add(applyGroup(_buildItem(
      center: center, s: s, asset: _assetPencil,
      size: 116, dx: -96, dy: -118, rot: -38,
      popStart: 1.2, bobDelay: 1.9, fallRot: -70, fallDelay: 0.06,
    )));
    widgets.add(applyGroup(_buildItem(
      center: center, s: s, asset: _assetEraser,
      size: 116, dx: 96, dy: -104, rot: 24,
      popStart: 1.8, bobDelay: 2.5, fallRot: 60, fallDelay: 0.14,
    )));
    widgets.add(applyGroup(_buildItem(
      center: center, s: s, asset: _assetRuler,
      size: 140, dx: -92, dy: 126, rot: -26,
      popStart: 2.4, bobDelay: 3.1, fallRot: -40, fallDelay: 0.09,
    )));
    widgets.add(applyGroup(_buildItem(
      center: center, s: s, asset: _assetCompass,
      size: 116, dx: 96, dy: 122, rot: 16,
      popStart: 3.0, bobDelay: 3.7, fallRot: 46, fallDelay: 0.2,
    )));

    // Book (front)
    widgets.add(applyGroup(_buildBook(center, s)));

    // Bursts (above items, as spec z-index 7; book is 5 but bursts are pointer-events none)
    if (!widget.lite) {
      widgets.add(_buildBurst(center, s, dx: -96, dy: -118, start: 1.2));
      widgets.add(_buildBurst(center, s, dx: 96, dy: -104, start: 1.8));
      widgets.add(_buildBurst(center, s, dx: -92, dy: 126, start: 2.4));
      widgets.add(_buildBurst(center, s, dx: 96, dy: 122, start: 3.0));
    } else {
      // lite: 4 sparks instead of 9, still show ring
      widgets.add(_buildBurst(center, s, dx: -96, dy: -118, start: 1.2, sparkCount: 4));
      widgets.add(_buildBurst(center, s, dx: 96, dy: -104, start: 1.8, sparkCount: 4));
      widgets.add(_buildBurst(center, s, dx: -92, dy: 126, start: 2.4, sparkCount: 4));
      widgets.add(_buildBurst(center, s, dx: 96, dy: 122, start: 3.0, sparkCount: 4));
    }

    return widgets;
  }

  Widget _buildItem({
    required Offset center,
    required double s,
    required String asset,
    required double size,
    required double dx,
    required double dy,
    required double rot,
    required double popStart,
    required double bobDelay,
    required double fallRot,
    required double fallDelay,
  }) {
    final t = _t;
    final popP = ((t - popStart) / 0.65).clamp(0.0, 1.0);
    if (t < popStart) return const SizedBox.shrink();

    // Pop
    double tx, ty, scale, angle, opacity;
    if (popP < 0.62) {
      final e = const Cubic(0.3, 0.7, 0.3, 1.0).transform((popP / 0.62).clamp(0.0, 1.0));
      tx = dx * 1.16 * e;
      ty = dy * 1.16 * e;
      scale = 0.25 + (1.16 - 0.25) * e;
      angle = (rot - 200) + ((rot + 10) - (rot - 200)) * e;
      opacity = (popP / 0.15).clamp(0.0, 1.0);
    } else {
      final e = Curves.easeOut.transform(((popP - 0.62) / 0.38).clamp(0.0, 1.0));
      tx = dx * 1.16 + (dx - dx * 1.16) * e;
      ty = dy * 1.16 + (dy - dy * 1.16) * e;
      scale = 1.16 + (1.0 - 1.16) * e;
      angle = (rot + 10) + (rot - (rot + 10)) * e;
      opacity = 1.0;
    }

    // Bob (after pop)
    double bobY = 0;
    double bobRot = 0;
    if (popP >= 1.0) {
      final bt = ((t - bobDelay) % 2.2) / 2.2;
      // 0,100% -> 0 ; 50% -> -5px, 2deg
      final wave = math.sin(bt * math.pi); // 0..1..0
      bobY = -5 * wave;
      bobRot = 2 * wave;
    }

    // Fall
    final fallStart = 4.3 + fallDelay;
    final fallP = ((t - fallStart) / 1.0).clamp(0.0, 1.0);
    double fallY = 0;
    double fallAngle = 0;
    double fallOpacity = 1.0;
    if (t >= fallStart) {
      if (fallP < 0.14) {
        final e = Curves.easeOut.transform(fallP / 0.14);
        fallY = -26 * e;
        fallAngle = fallRot * -0.15 * e;
      } else {
        final e = const Cubic(0.55, 0, 1, 0.6).transform(((fallP - 0.14) / 0.86).clamp(0.0, 1.0));
        final upY = -26;
        fallY = upY + (640 - upY) * e;
        final upAngle = fallRot * -0.15;
        fallAngle = upAngle + (fallRot - upAngle) * e;
        fallOpacity = (1.0 - e).clamp(0.0, 1.0);
      }
    }

    final totalX = center.dx + (tx + 0) * s;
    final totalY = center.dy + (ty + bobY + fallY) * s;
    final totalAngle = (angle + bobRot + fallAngle) * math.pi / 180;
    final sz = size * s;

    return Positioned(
      left: totalX - sz / 2,
      top: totalY - sz / 2,
      width: sz,
      height: sz,
      child: IgnorePointer(
        child: Opacity(
          opacity: (opacity * fallOpacity).clamp(0.0, 1.0),
          child: Transform.rotate(
            angle: totalAngle,
            child: Transform.scale(
              scale: scale,
              child: SvgPicture.asset(asset, width: sz, height: sz),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBook(Offset center, double s) {
    final t = _t;
    if (t < 0.1) return const SizedBox.shrink();

    // Drop
    final p = ((t - 0.1) / 0.8).clamp(0.0, 1.0);
    double dy;
    double rot;
    double sx;
    double sy;
    double opacity;
    if (p <= 0) {
      dy = -420; rot = -12; sx = .9; sy = 1.1; opacity = 0;
    } else if (p < 0.08) {
      final lp = p / 0.08;
      dy = -420 + (0 - (-420)) * Curves.easeOut.transform((p / 0.55).clamp(0.0, 1.0));
      rot = -12 * (1 - lp);
      sx = .9 + (1 - .9) * lp;
      sy = 1.1 + (1 - 1.1) * lp;
      opacity = lp;
    } else if (p < 0.55) {
      dy = -420 + (0 - (-420)) * Curves.easeOut.transform((p / 0.55).clamp(0.0, 1.0));
      rot = -12 * (1 - (p / 0.55)).clamp(0.0, 1.0);
      // scale toward 1.14,.82 at 0.55
      sx = 0.9 + (1.14 - 0.9) * Curves.easeOut.transform(p / 0.55);
      sy = 1.1 + (0.82 - 1.1) * Curves.easeOut.transform(p / 0.55);
      opacity = 1;
    } else if (p < 0.72) {
      final lp = (p - 0.55) / 0.17;
      dy = 0 + (-26 - 0) * Curves.easeOut.transform(lp);
      rot = 0;
      sx = 1.14 + (0.95 - 1.14) * lp;
      sy = 0.82 + (1.06 - 0.82) * lp;
      opacity = 1;
    } else if (p < 0.88) {
      final lp = (p - 0.72) / 0.16;
      dy = -26 + (0 - (-26)) * Curves.easeIn.transform(lp);
      rot = 0;
      sx = 0.95 + (1.04 - 0.95) * lp;
      sy = 1.06 + (0.96 - 1.06) * lp;
      opacity = 1;
    } else {
      final lp = (p - 0.88) / 0.12;
      dy = 0;
      rot = 0;
      sx = 1.04 + (1.0 - 1.04) * lp;
      sy = 0.96 + (1.0 - 0.96) * lp;
      opacity = 1;
    }

    // Wobble rotations/scales (after landing)
    double wobRot = 0;
    double wobSx = 1;
    double wobSy = 1;
    for (final start in [0.9, 1.5, 2.1, 2.7]) {
      wobRot += _shakeAt(start);
      final sxw = _shakeScaleXAt(start);
      final syw = _shakeScaleYAt(start);
      if ((t >= start) && (t <= start + 0.55)) {
        wobSx = sxw;
        wobSy = syw;
      }
    }

    // Fall
    final fallP = ((t - 4.3) / 1.0).clamp(0.0, 1.0);
    double fallY = 0;
    double fallAngle = 0;
    double fallOpacity = 1.0;
    if (t >= 4.3) {
      if (fallP < 0.14) {
        final e = Curves.easeOut.transform(fallP / 0.14);
        fallY = -26 * e;
        fallAngle = -12 * -0.15 * e;
      } else {
        final e = const Cubic(0.55, 0, 1, 0.6).transform(((fallP - 0.14) / 0.86).clamp(0.0, 1.0));
        final upY = -26.0;
        fallY = upY + (640 - upY) * e;
        final upAngle = -12 * -0.15;
        fallAngle = upAngle + (-12 - upAngle) * e;
        fallOpacity = (1.0 - e).clamp(0.0, 1.0);
      }
    }

    final szW = 140 * s;
    final szH = 170 * s;
    final totalX = center.dx;
    final totalY = center.dy + (dy + fallY) * s;
    final angle = (rot + wobRot + fallAngle) * math.pi / 180;

    // Sweep overlay (spec): seg(1.0,1.1) and seg(3.45,1.1), skewX 20deg, white gradient, clipped to cover.
    final sweep1 = _interval(1.0, 1.1, curve: Curves.easeInOut);
    final sweep2 = _interval(3.45, 1.1, curve: Curves.easeInOut);

    Widget book = SvgPicture.asset(_assetBook, width: szW, height: szH);
    Widget withSweep = Stack(
      children: [
        book,
        if (sweep1 > 0 && sweep1 < 1)
          Positioned.fill(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(10 * s),
              child: Transform(
                alignment: Alignment.center,
                transform: Matrix4.skewX(-20 * math.pi / 180),
                child: Transform.translate(
                  offset: Offset((-90 + 310 * sweep1) * s, 0),
                  child: Opacity(
                    opacity: 0.28,
                    child: Container(
                      width: 30 * s,
                      decoration: const BoxDecoration(
                        gradient: LinearGradient(
                          colors: [Color(0x00FFFFFF), Color(0xFFFFFFFF), Color(0x00FFFFFF)],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        if (sweep2 > 0 && sweep2 < 1)
          Positioned.fill(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(10 * s),
              child: Transform(
                alignment: Alignment.center,
                transform: Matrix4.skewX(-20 * math.pi / 180),
                child: Transform.translate(
                  offset: Offset((-90 + 310 * sweep2) * s, 0),
                  child: Opacity(
                    opacity: 0.24,
                    child: Container(
                      width: 22 * s,
                      decoration: const BoxDecoration(
                        gradient: LinearGradient(
                          colors: [Color(0x00FFFFFF), Color(0xFFFFFFFF), Color(0x00FFFFFF)],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );

    // Apply drop shadow as simple soft shadow (v1 simple, no blur heavy). 
    // Spec allows bỏ hoặc vẽ đơn giản ở v1.
    withSweep = DecoratedBox(
      decoration: BoxDecoration(
        boxShadow: [
          BoxShadow(
            color: const Color(0x77000000),
            blurRadius: 10 * s,
            offset: Offset(0, 8 * s),
          ),
        ],
      ),
      child: withSweep,
    );

    return Positioned(
      left: totalX - szW / 2,
      top: totalY - szH / 2,
      width: szW,
      height: szH,
      child: IgnorePointer(
        child: Opacity(
          opacity: (opacity * fallOpacity).clamp(0.0, 1.0),
          child: Transform(
            alignment: Alignment.bottomCenter,
            transform: Matrix4.identity()
              ..rotateZ(angle)
              ..scaleByDouble(sx * wobSx, sy * wobSy, 1.0, 1.0),
            child: withSweep,
          ),
        ),
      ),
    );
  }

  Widget _buildBurst(Offset center, double s,
      {required double dx, required double dy, required double start, int sparkCount = 9}) {
    final t = _t;
    final delay = start + 0.38;
    final ringP = ((t - delay) / 0.6).clamp(0.0, 1.0);
    final sparkP = ((t - delay) / 0.75).clamp(0.0, 1.0);
    if (t < delay) return const SizedBox.shrink();
    final cx = center.dx + dx * s;
    final cy = center.dy + dy * s;

    return Positioned.fill(
      child: IgnorePointer(
        child: CustomPaint(
          painter: _BurstPainter(
            center: Offset(cx, cy),
            s: s,
            ringP: ringP,
            sparkP: sparkP,
            sparkCount: sparkCount,
          ),
        ),
      ),
    );
  }

  Widget _buildBrand(double s) {
    final t = _t;
    // in: 1.0s dur 0.9s; out: 2.85s dur 0.45s
    final inP = _interval(1.0, 0.9, curve: const Cubic(0.2, 0.7, 0.2, 1.0));
    final outP = _interval(2.85, 0.45, curve: Curves.easeIn);
    if (t < 1.0) return const SizedBox.shrink();
    final opacity = (inP * (1 - outP)).clamp(0.0, 1.0);
    final dy = (1 - inP) * 10 + outP * 8;
    final scale = 1.0 - outP * 0.04;
    final lineIn = _interval(1.25, 0.9, curve: Curves.easeOut);
    final lineOut = _interval(2.85, 0.3, curve: Curves.easeIn);
    final lineScale = (lineIn * (1 - lineOut)).clamp(0.0, 1.0);

    final textStyle = GoogleFonts.playfairDisplay(
      fontSize: 15 * s,
      fontWeight: FontWeight.w600,
      letterSpacing: 0.34 * 15 * s,
      color: Colors.white, // will be masked
      height: 1.2,
    );

    Widget text = ShaderMask(
      blendMode: BlendMode.srcIn,
      shaderCallback: (rect) {
        // shine sweep: 1.2s 1.8s both
        final shine = _interval(1.2, 1.8, curve: Curves.easeInOut);
        final start = 1.0 - shine * 1.0;
        return LinearGradient(
          begin: Alignment(start - 1, 0),
          end: Alignment(start + 1, 0),
          colors: const [_goldDark, _goldLight, Color(0xFFFFF7D6), _goldMid, _goldDark],
          stops: const [0.0, 0.3, 0.5, 0.7, 1.0],
        ).createShader(rect);
      },
      child: Text('GIÁO DỤC ĐẠI VIỆT', textAlign: TextAlign.center, style: textStyle),
    );

    // v1: bỏ blur chữ (lite/đơn giản), giữ fade/slide/shine đúng timeline.

    return Opacity(
      opacity: opacity,
      child: Transform.translate(
        offset: Offset(0, dy * s),
        child: Transform.scale(
          scale: scale,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              text,
              SizedBox(height: 9 * s),
              Opacity(
                opacity: lineScale,
                child: Transform.scale(
                  scaleX: lineScale,
                  child: Container(
                    width: 120 * s,
                    height: 1,
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(
                        colors: [Color(0x00FFD86B), Color(0xFFFFD86B), Color(0x00FFD86B)],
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
  }

  Widget _buildReduced(Offset center, double s) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.0, end: 1.0),
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOut,
      builder: (context, opacity, child) => Opacity(opacity: opacity, child: child),
      child: Stack(
        children: [
          Positioned(
            left: center.dx - 70 * s,
            top: center.dy - 85 * s,
            width: 140 * s,
            height: 170 * s,
            child: SvgPicture.asset(_assetBook, width: 140 * s, height: 170 * s),
          ),
          Positioned(
            left: 0,
            right: 0,
            top: center.dy + 186 * s,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ShaderMask(
                  blendMode: BlendMode.srcIn,
                  shaderCallback: (rect) => const LinearGradient(
                    colors: [_goldDark, _goldLight, Color(0xFFFFF7D6), _goldMid, _goldDark],
                    stops: [0.0, 0.3, 0.5, 0.7, 1.0],
                  ).createShader(rect),
                  child: Text(
                    'GIÁO DỤC ĐẠI VIỆT',
                    textAlign: TextAlign.center,
                    style: GoogleFonts.playfairDisplay(
                      fontSize: 15 * s,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0.34 * 15 * s,
                      color: Colors.white,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSkipButton() {
    return Semantics(
      button: true,
      label: 'Bỏ qua phần giới thiệu',
      child: TextButton(
        onPressed: _skip,
        style: TextButton.styleFrom(
          minimumSize: const Size(44, 44),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          backgroundColor: const Color(0x33FFFFFF),
          foregroundColor: const Color(0xFFE8EDF8),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ),
        child: const Text('Bỏ qua', style: TextStyle(fontSize: 12)),
      ),
    );
  }
}

class _DustPainter extends CustomPainter {
  _DustPainter({required this.t, required this.lite, required this.color});

  final double t;
  final bool lite;
  final Color color;

  // fixed 26 dust particles with deterministic seed
  static final List<_Dust> _dusts = List<_Dust>.generate(26, (i) {
    final r = math.Random(i * 97 + 13);
    return _Dust(
      x: r.nextDouble(),
      y: 0.30 + r.nextDouble() * 0.70,
      size: 2 + r.nextDouble() * 3,
      opacity: 0.2 + r.nextDouble() * 0.5,
      period: 3 + r.nextDouble() * 4,
      delay: r.nextDouble() * 4,
    );
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (lite) return;
    for (final d in _dusts) {
      final tt = (t - d.delay) % d.period;
      if (tt < 0) continue;
      final p = tt / d.period;
      double a;
      if (p < 0.2) {
        a = (p / 0.2) * d.opacity;
      } else {
        a = (1 - (p - 0.2) / 0.8) * d.opacity;
      }
      if (a <= 0) continue;
      final paint = Paint()..color = color.withValues(alpha: a.clamp(0.0, 1.0));
      final dx = d.x * size.width;
      final dy = d.y * size.height - p * 120;
      canvas.drawCircle(Offset(dx, dy), d.size / 2, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _DustPainter old) => old.t != t || old.lite != lite;
}

class _Dust {
  const _Dust({required this.x, required this.y, required this.size, required this.opacity, required this.period, required this.delay});
  final double x, y, size, opacity, period, delay;
}

class _BurstPainter extends CustomPainter {
  _BurstPainter({required this.center, required this.s, required this.ringP, required this.sparkP, required this.sparkCount});

  final Offset center;
  final double s;
  final double ringP;
  final double sparkP;
  final int sparkCount;

  static const _colors = [Color(0xFFFFE9A3), Color(0xFF9CC4FF), Color(0xFFFFFFFF), Color(0xFFFFC83D), Color(0xFF7FB2FF)];

  @override
  void paint(Canvas canvas, Size size) {
    // ring
    if (ringP > 0 && ringP < 1) {
      final ringOpacity = (0.9 * (1 - ringP)).clamp(0.0, 1.0);
      final ringScale = 0.2 + (2.6 - 0.2) * Curves.easeOut.transform(ringP);
      final paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3 * s
        ..color = const Color(0xFF9CC4FF).withValues(alpha: ringOpacity);
      canvas.drawCircle(center, 30 * s * ringScale, paint);
    }

    // sparks
    if (sparkP > 0 && sparkP < 1) {
      for (int i = 0; i < sparkCount; i++) {
        final baseAngle = (i * (360 / sparkCount)) * math.pi / 180;
        final angle = baseAngle;
        // 0-20% opacity to 1, 100% opacity 0
        double a;
        if (sparkP < 0.2) {
          a = sparkP / 0.2;
        } else {
          a = (1 - (sparkP - 0.2) / 0.8);
        }
        a = a.clamp(0.0, 1.0);
        final e = const Cubic(0.15, 0.7, 0.3, 1).transform(sparkP);
        final dist = (46 + (i % 3) * 11) * s; // deterministic instead of random
        final r = 10 * s + dist * e;
        final rot = e * math.pi; // 180deg
        final scale = 0.2 + (1.1 - 0.2) * e;
        final color = _colors[i % _colors.length];
        final p = Paint()..color = color.withValues(alpha: a);
        final cx = center.dx + math.cos(angle) * r;
        final cy = center.dy + math.sin(angle) * r;
        canvas.save();
        canvas.translate(cx, cy);
        canvas.rotate(angle + rot);
        canvas.scale(scale * s, scale * s);
        final path = Path()
          ..moveTo(0, -7)
          ..lineTo(1.7, -1.7)
          ..lineTo(7, 0)
          ..lineTo(1.7, 1.7)
          ..lineTo(0, 7)
          ..lineTo(-1.7, 1.7)
          ..lineTo(-7, 0)
          ..lineTo(-1.7, -1.7)
          ..close();
        canvas.drawPath(path, p);
        canvas.restore();
      }
    }
  }

  @override
  bool shouldRepaint(covariant _BurstPainter old) =>
      old.ringP != ringP || old.sparkP != sparkP || old.center != center;
}
