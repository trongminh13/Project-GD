import 'dart:async';
import 'dart:math' as math;

import 'package:ashadeep/core/intro/book_mascot_painter.dart';
import 'package:ashadeep/core/intro/desert_backdrop.dart';
import 'package:ashadeep/data/did_you_know.dart';
import 'package:lottie/lottie.dart';
import 'package:material_ui/material_ui.dart';

/// Nội dung hiển thị trên màn chờ máy chủ theo thời gian chờ.
class ServerWakeupCopy {
  const ServerWakeupCopy({required this.title, required this.subtitle});

  final String title;
  final String subtitle;
}

/// Màn chờ đánh thức máy chủ (Render cold-start):
/// - Nền `conic-gradient` + `linear-gradient` tự chuyển Ngày/Đêm theo Theme.
/// - Vòng tròn Lottie `loading` phóng to ở góc dưới phải với tâm cách cạnh ~3 cm (`113.4 px`).
/// - Bong bóng thoại "Em có biết?" in to gắn trực tiếp trên đầu `Live chatbot` (tự đổi mỗi 9s + chạm để đổi).
class ServerWakeupOverlay extends StatefulWidget {
  const ServerWakeupOverlay({
    super.key,
    required this.title,
    required this.subtitle,
    required this.onCancel,
    this.elapsed,
    this.palette,
    this.factSubject,
    this.factInterval = const Duration(seconds: 9),
  });

  static const String kLiveChatbotAsset =
      'assets/intro/animations/live_chatbot.json';
  static const String kCornerLoadingAsset =
      'assets/intro/animations/wakeup_loading.json';

  /// 3 cm quy đổi theo chuẩn logical pixel (3 * 96 / 2.54 ≈ 113.4 px).
  static const double kCornerInsetPx = 113.4;

  final String title;
  final String subtitle;
  final VoidCallback onCancel;
  final Duration? elapsed;
  final IntroPalette? palette; // Retained for constructor backwards compatibility.
  final String? factSubject;
  final Duration factInterval;

  /// Trả về câu chữ thân thiện theo từng mốc thời gian chờ (không dùng "đang vào trang chủ...").
  static ServerWakeupCopy copyForElapsed(Duration elapsed) {
    final seconds = elapsed.inSeconds;
    if (seconds < 15) {
      return const ServerWakeupCopy(
        title: 'Đang đánh thức máy chủ lớp học...',
        subtitle: 'Hệ thống đang khởi động, bạn đợi một chút nhé.',
      );
    }
    if (seconds < 60) {
      return const ServerWakeupCopy(
        title: 'Máy chủ đang khởi động sau giờ nghỉ, bạn đợi một chút nhé...',
        subtitle: 'Hệ thống sẽ tự đăng nhập ngay khi máy chủ phản hồi.',
      );
    }
    return const ServerWakeupCopy(
      title: 'Đang chuẩn bị thư viện và phòng thực hành...',
      subtitle: 'Hệ thống sẽ tự đăng nhập ngay khi sẵn sàng.',
    );
  }

  @override
  State<ServerWakeupOverlay> createState() => _ServerWakeupOverlayState();
}

class _ServerWakeupOverlayState extends State<ServerWakeupOverlay>
    with SingleTickerProviderStateMixin {
  late DidYouKnow _fact;
  int _factRevision = 0;
  Timer? _factTimer;
  late final AnimationController _barController;

  @override
  void initState() {
    super.initState();
    _fact = didYouKnowPicker.next(subject: widget.factSubject);
    _startFactTimer();
    _barController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1700),
    )..repeat();
  }

  @override
  void didUpdateWidget(covariant ServerWakeupOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.factInterval != widget.factInterval) {
      _startFactTimer();
    }
  }

  void _startFactTimer() {
    _factTimer?.cancel();
    _factTimer = Timer.periodic(widget.factInterval, (_) => _advanceFact());
  }

  void _advanceFact({bool resetTimer = false}) {
    if (!mounted) return;
    setState(() {
      _fact = didYouKnowPicker.next(subject: widget.factSubject);
      _factRevision += 1;
    });
    if (resetTimer) {
      _startFactTimer();
    }
  }

  @override
  void dispose() {
    _factTimer?.cancel();
    _barController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final disableAnimations =
        MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    final size = MediaQuery.sizeOf(context);
    final shortSide = math.min(size.width, size.height);
    final isShortLandscape = size.height < 480;
    final isCompact = size.width < 600 || size.height < 640;
    final cornerSize = (shortSide * 1.05).clamp(320.0, 680.0);
    final elapsedSeconds = widget.elapsed?.inSeconds;

    final bubbleBg =
        isDark ? const Color(0xFF2A2466) : const Color(0xFFFFF6DC);
    final bubbleInk =
        isDark ? const Color(0xFFFFF3C9) : const Color(0xFF17110F);
    final bubbleBorder =
        isDark ? const Color(0xFF8AB4F8) : const Color(0xFF17110F);
    final bubbleShadow =
        isDark ? const Color(0xFF0A0F22) : const Color(0xFF17110F);
    final statusInk =
        isDark ? const Color(0xFFF8FAFC) : const Color(0xFF17110F);
    final statusMuted =
        isDark ? const Color(0xFFE2E8F0) : const Color(0xFF2D221D);
    final textShadows = isDark
        ? const [
            Shadow(color: Color(0xCC070B2E), blurRadius: 8),
            Shadow(color: Color(0x88070B2E), blurRadius: 3),
          ]
        : const [
            Shadow(color: Color(0xCCFFFFFF), blurRadius: 8),
            Shadow(color: Color(0x99FFFFFF), blurRadius: 3),
          ];

    return Positioned.fill(
      child: Material(
        color: isDark ? const Color(0xFF070B2E) : const Color(0xFF59C3E8),
        child: Stack(
          fit: StackFit.expand,
          children: [
            Positioned.fill(
              child: DesertBackdrop(
                fallback: _SkySunburstBackdrop(isDark: isDark),
              ),
            ),
            Positioned(
              key: const ValueKey('corner_loading_orb'),
              right: ServerWakeupOverlay.kCornerInsetPx - cornerSize * 0.5,
              bottom: ServerWakeupOverlay.kCornerInsetPx - cornerSize * 0.5,
              width: cornerSize,
              height: cornerSize,
              child: IgnorePointer(
                child: ExcludeSemantics(
                  child: ClipOval(
                    child: Opacity(
                      opacity: isDark ? 0.36 : 0.45,
                      child: Lottie.asset(
                        ServerWakeupOverlay.kCornerLoadingAsset,
                        fit: BoxFit.contain,
                        repeat: true,
                        animate: !disableAnimations,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            SafeArea(
              child: Align(
                alignment: isShortLandscape
                    ? const Alignment(0, -0.78)
                    : (isCompact
                        ? const Alignment(0, -0.45)
                        : const Alignment(0, -0.28)),
                child: SingleChildScrollView(
                  padding: EdgeInsets.symmetric(
                    horizontal: isCompact ? 18 : 28,
                    vertical: isShortLandscape ? 8 : 16,
                  ),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: isShortLandscape ? 580 : 620,
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _FactSpeechBubble(
                          fact: _fact,
                          revision: _factRevision,
                          isCompact: isCompact,
                          isShortLandscape: isShortLandscape,
                          disableAnimations: disableAnimations,
                          bubbleBg: bubbleBg,
                          bubbleInk: bubbleInk,
                          bubbleBorder: bubbleBorder,
                          bubbleShadow: bubbleShadow,
                          isDark: isDark,
                          onTapNext: () => _advanceFact(resetTimer: true),
                        ),
                        SizedBox(height: isShortLandscape ? 0 : 2),
                        ExcludeSemantics(
                          child: SizedBox(
                            width: isShortLandscape
                                ? 92
                                : (isCompact ? 136 : 168),
                            height: isShortLandscape
                                ? 76
                                : (isCompact ? 112 : 138),
                            child: Lottie.asset(
                              ServerWakeupOverlay.kLiveChatbotAsset,
                              fit: BoxFit.contain,
                              repeat: true,
                              animate: !disableAnimations,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              left: 0,
              bottom: 0,
              child: SafeArea(
                minimum: EdgeInsets.only(
                  left: isCompact ? 12 : 18,
                  bottom: isShortLandscape ? 10 : 16,
                  right: 16,
                ),
                child: ConstrainedBox(
                  key: const ValueKey('wakeup_status_box'),
                  constraints: BoxConstraints(
                    maxWidth: math.min(
                      isShortLandscape ? 270.0 : (isCompact ? 260.0 : 282.0),
                      math.max(180.0, size.width - 28.0),
                    ),
                  ),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: isDark
                          ? const Color(0xC7121A38)
                          : const Color(0xC7FFF6DC),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: isDark
                            ? const Color(0x668AB4F8)
                            : const Color(0x4717110F),
                        width: 1.4,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFF0A0F22).withValues(alpha: 0.16),
                          blurRadius: 12,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: isShortLandscape ? 12 : 14,
                        vertical: isShortLandscape ? 8 : 10,
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            widget.title,
                            textAlign: TextAlign.left,
                            style: TextStyle(
                              fontSize: isShortLandscape ? 12.5 : 13,
                              fontWeight: FontWeight.w800,
                              color: statusInk,
                              height: 1.24,
                              shadows: textShadows,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            widget.subtitle,
                            textAlign: TextAlign.left,
                            style: TextStyle(
                              fontSize: isShortLandscape ? 11 : 11.5,
                              fontWeight: FontWeight.w600,
                              color: statusMuted,
                              height: 1.25,
                              shadows: textShadows,
                            ),
                          ),
                          const SizedBox(height: 7),
                          _FourColorProgressBar(
                            controller: _barController,
                            disableAnimations: disableAnimations,
                          ),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 10,
                            runSpacing: 4,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              OutlinedButton.icon(
                                onPressed: widget.onCancel,
                                icon: const Icon(
                                  Icons.close_rounded,
                                  size: 15,
                                ),
                                label: const Text(
                                  'Hủy',
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                style: OutlinedButton.styleFrom(
                                  minimumSize: const Size(88, 34),
                                  tapTargetSize:
                                      MaterialTapTargetSize.shrinkWrap,
                                  foregroundColor: bubbleInk,
                                  backgroundColor: bubbleBg,
                                  side: BorderSide(
                                    color: bubbleBorder,
                                    width: 1.8,
                                  ),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 6,
                                  ),
                                  shape: const StadiumBorder(),
                                  elevation: 0,
                                ),
                              ),
                              if (elapsedSeconds != null && elapsedSeconds >= 5)
                                Text(
                                  'Đã chờ ${elapsedSeconds}s',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: statusMuted,
                                    shadows: textShadows,
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 5),
                          Text(
                            'Nếu mạng yếu hoặc mất kết nối, bấm Hủy để kiểm tra Wi-Fi/4G.',
                            textAlign: TextAlign.left,
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w600,
                              color: statusMuted.withValues(alpha: 0.92),
                              height: 1.24,
                            ),
                          ),
                        ],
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

/// Nền `conic-gradient` + `linear-gradient` chuyển thể từ HTML mẫu.
class _SkySunburstBackdrop extends StatelessWidget {
  const _SkySunburstBackdrop({required this.isDark});

  final bool isDark;

  static const double _deg = math.pi / 180;

  @override
  Widget build(BuildContext context) {
    final baseGradient = isDark
        ? const LinearGradient(
            begin: Alignment(-0.26, -0.97), // CSS 165deg
            end: Alignment(0.26, 0.97),
            colors: [
              Color(0xFF070B2E),
              Color(0xFF232A7A),
              Color(0xFF6B3A8C),
              Color(0xFFA8486A),
            ],
            stops: [0.0, 0.45, 0.70, 1.0],
          )
        : const LinearGradient(
            begin: Alignment(-0.26, -0.97), // CSS 165deg
            end: Alignment(0.26, 0.97),
            colors: [
              Color(0xFF2F9FE0),
              Color(0xFF7FD6E6),
              Color(0xFFFFD9A0),
              Color(0xFFFFB070),
            ],
            stops: [0.0, 0.42, 0.66, 1.0],
          );

    // CSS `conic-gradient(from 200deg at 70% 18%, ...)`
    // Drawn directly with CustomPainter so the apex stays fixed at (70%, 18%)
    // without SweepGradient's TileMode.clamp or GradientRotation center shift.
    final wedges = isDark
        ? const [
            SunburstRayWedge(110 * _deg, 25 * _deg, Color(0x338B5CF6)),
            SunburstRayWedge(180 * _deg, 50 * _deg, Color(0x40000000)),
            SunburstRayWedge(300 * _deg, 45 * _deg, Color(0x33E5487B)),
          ]
        : const [
            SunburstRayWedge(110 * _deg, 25 * _deg, Color(0x26FFFFFF)),
            SunburstRayWedge(180 * _deg, 50 * _deg, Color(0x2E1B6FD1)),
            SunburstRayWedge(300 * _deg, 45 * _deg, Color(0x33FF8A5B)),
          ];

    return DecoratedBox(
      decoration: BoxDecoration(gradient: baseGradient),
      child: CustomPaint(
        painter: SunburstRaysPainter(
          apexFraction: const Offset(0.70, 0.18),
          wedges: wedges,
        ),
        child: const SizedBox.expand(),
      ),
    );
  }
}

@visibleForTesting
class SunburstRayWedge {
  const SunburstRayWedge(this.startAngle, this.sweepAngle, this.color);

  final double startAngle;
  final double sweepAngle;
  final Color color;
}

/// Painter vẽ 3 quạt tia sáng từ đúng tâm `apexFraction`, tương đương CSS `conic-gradient`.
@visibleForTesting
class SunburstRaysPainter extends CustomPainter {
  const SunburstRaysPainter({
    required this.apexFraction,
    required this.wedges,
  });

  final Offset apexFraction;
  final List<SunburstRayWedge> wedges;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(
      size.width * apexFraction.dx,
      size.height * apexFraction.dy,
    );
    final radius = size.longestSide * 1.6;
    final rect = Rect.fromCircle(center: center, radius: radius);

    canvas.save();
    canvas.clipRect(Offset.zero & size);
    final paint = Paint()..style = PaintingStyle.fill;
    for (final wedge in wedges) {
      paint.color = wedge.color;
      canvas.drawArc(rect, wedge.startAngle, wedge.sweepAngle, true, paint);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant SunburstRaysPainter oldDelegate) {
    return oldDelegate.apexFraction != apexFraction ||
        oldDelegate.wedges != wedges;
  }
}

/// Bong bóng thoại dạng comic/mềm mại phát ra từ `Live chatbot`.
class _FactSpeechBubble extends StatelessWidget {
  const _FactSpeechBubble({
    required this.fact,
    required this.revision,
    required this.isCompact,
    required this.isShortLandscape,
    required this.disableAnimations,
    required this.bubbleBg,
    required this.bubbleInk,
    required this.bubbleBorder,
    required this.bubbleShadow,
    required this.isDark,
    required this.onTapNext,
  });

  final DidYouKnow fact;
  final int revision;
  final bool isCompact;
  final bool isShortLandscape;
  final bool disableAnimations;
  final Color bubbleBg;
  final Color bubbleInk;
  final Color bubbleBorder;
  final Color bubbleShadow;
  final bool isDark;
  final VoidCallback onTapNext;

  @override
  Widget build(BuildContext context) {
    final tailHeight = isShortLandscape ? 14.0 : 20.0;
    final eyebrowColor =
        isDark ? const Color(0xFFFFD56B) : const Color(0xFFC2410C);

    return Semantics(
      button: true,
      label: 'Em có biết? ${fact.text}. Chạm để xem câu khác.',
      child: GestureDetector(
        key: const ValueKey('did_you_know_card'),
        behavior: HitTestBehavior.opaque,
        onTap: onTapNext,
        child: CustomPaint(
          painter: _SpeechBubblePainter(
            fillColor: bubbleBg,
            borderColor: bubbleBorder,
            shadowColor: bubbleShadow,
            tailHeight: tailHeight,
            strokeWidth: isShortLandscape ? 2.4 : 2.8,
            shadowOffset: isShortLandscape
                ? const Offset(4, 4)
                : const Offset(6, 6),
          ),
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              isShortLandscape ? 20 : (isCompact ? 24 : 34),
              isShortLandscape ? 10 : (isCompact ? 20 : 26),
              isShortLandscape ? 20 : (isCompact ? 24 : 34),
              (isShortLandscape ? 8 : (isCompact ? 18 : 24)) + tailHeight,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.lightbulb_rounded,
                      size: isShortLandscape ? 16 : (isCompact ? 18 : 20),
                      color: eyebrowColor,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      'Em có biết?',
                      style: TextStyle(
                        fontSize: isShortLandscape ? 13 : (isCompact ? 14 : 15),
                        fontWeight: FontWeight.w900,
                        color: eyebrowColor,
                      ),
                    ),
                  ],
                ),
                SizedBox(height: isShortLandscape ? 4 : (isCompact ? 10 : 12)),
                AnimatedSwitcher(
                  duration: disableAnimations
                      ? Duration.zero
                      : const Duration(milliseconds: 360),
                  transitionBuilder: (child, anim) {
                    if (disableAnimations) return child;
                    return FadeTransition(
                      opacity: anim,
                      child: SlideTransition(
                        position: Tween<Offset>(
                          begin: const Offset(0, 0.06),
                          end: Offset.zero,
                        ).animate(anim),
                        child: child,
                      ),
                    );
                  },
                  child: Text(
                    fact.text,
                    key: ValueKey('fact_${revision}_${fact.text}'),
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: isShortLandscape ? 17 : (isCompact ? 20 : 25),
                      fontWeight: FontWeight.w800,
                      color: bubbleInk,
                      height: isShortLandscape ? 1.24 : 1.36,
                    ),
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

class _SpeechBubblePainter extends CustomPainter {
  const _SpeechBubblePainter({
    required this.fillColor,
    required this.borderColor,
    required this.shadowColor,
    required this.tailHeight,
    required this.strokeWidth,
    required this.shadowOffset,
  });

  final Color fillColor;
  final Color borderColor;
  final Color shadowColor;
  final double tailHeight;
  final double strokeWidth;
  final Offset shadowOffset;

  Path _buildBubblePath(Size size) {
    final bodyH = math.max(40.0, size.height - tailHeight);
    final w = size.width;
    const r = 34.0;
    final cr = math.min(r, math.min(w * 0.25, bodyH * 0.42));
    final tailBaseX = w * 0.5;
    final tailHalfW = math.min(20.0, w * 0.08);
    final tailTipX = tailBaseX - 8;

    return Path()
      ..moveTo(cr, 0)
      ..lineTo(w - cr, 0)
      ..quadraticBezierTo(w, 0, w, cr)
      ..lineTo(w, bodyH - cr)
      ..quadraticBezierTo(w, bodyH, w - cr, bodyH)
      ..lineTo(tailBaseX + tailHalfW, bodyH)
      ..quadraticBezierTo(
        tailBaseX + tailHalfW * 0.45,
        bodyH + tailHeight * 0.65,
        tailTipX,
        size.height,
      )
      ..quadraticBezierTo(
        tailBaseX - tailHalfW * 0.2,
        bodyH + tailHeight * 0.55,
        tailBaseX - tailHalfW,
        bodyH,
      )
      ..lineTo(cr, bodyH)
      ..quadraticBezierTo(0, bodyH, 0, bodyH - cr)
      ..lineTo(0, cr)
      ..quadraticBezierTo(0, 0, cr, 0)
      ..close();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final path = _buildBubblePath(size);
    final shadowPaint = Paint()..color = shadowColor;
    canvas.save();
    canvas.translate(shadowOffset.dx, shadowOffset.dy);
    canvas.drawPath(path, shadowPaint);
    canvas.restore();

    final fillPaint = Paint()..color = fillColor;
    canvas.drawPath(path, fillPaint);

    final strokePaint = Paint()
      ..color = borderColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(path, strokePaint);
  }

  @override
  bool shouldRepaint(covariant _SpeechBubblePainter oldDelegate) {
    return oldDelegate.fillColor != fillColor ||
        oldDelegate.borderColor != borderColor ||
        oldDelegate.shadowColor != shadowColor ||
        oldDelegate.tailHeight != tailHeight ||
        oldDelegate.strokeWidth != strokeWidth ||
        oldDelegate.shadowOffset != shadowOffset;
  }
}

/// Thanh tiến trình 4 màu nghiêng nhẹ đồng bộ `#bar` / `#fill` của HTML mẫu.
class _FourColorProgressBar extends StatelessWidget {
  const _FourColorProgressBar({
    required this.controller,
    required this.disableAnimations,
  });

  final AnimationController controller;
  final bool disableAnimations;

  @override
  Widget build(BuildContext context) {
    return Transform(
      transform: Matrix4.skewX(-0.21), // ~ -12deg
      alignment: Alignment.center,
      child: Container(
        width: 176,
        height: 12,
        decoration: BoxDecoration(
          color: Colors.white,
          border: Border.all(color: const Color(0xFF17110F), width: 2.0),
        ),
        clipBehavior: Clip.hardEdge,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final trackW = constraints.maxWidth;
            final segW = trackW * 0.45;
            final bar = SizedBox(
              width: segW,
              height: double.infinity,
              child: const Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: ColoredBox(color: Color(0xFFE5383B))),
                  Expanded(child: ColoredBox(color: Color(0xFFFFB703))),
                  Expanded(child: ColoredBox(color: Color(0xFF00A896))),
                  Expanded(child: ColoredBox(color: Color(0xFF2457D6))),
                ],
              ),
            );
            if (disableAnimations) {
              return Align(alignment: Alignment.center, child: bar);
            }
            return AnimatedBuilder(
              animation: controller,
              builder: (_, child) {
                final t = Curves.easeInOut.transform(controller.value);
                final dx = -segW + (trackW + segW) * t;
                return Transform.translate(offset: Offset(dx, 0), child: child);
              },
              child: Align(alignment: Alignment.centerLeft, child: bar),
            );
          },
        ),
      ),
    );
  }
}
