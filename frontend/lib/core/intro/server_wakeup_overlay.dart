import 'dart:async';
import 'dart:math' as math;

import 'package:ashadeep/core/intro/book_mascot_painter.dart';
import 'package:ashadeep/core/intro/splash_backdrop.dart';
import 'package:ashadeep/data/did_you_know.dart';
import 'package:lottie/lottie.dart';
import 'package:material_ui/material_ui.dart';

/// Nội dung hiển thị trên màn chờ máy chủ theo thời gian chờ.
class ServerWakeupCopy {
  const ServerWakeupCopy({required this.title, required this.subtitle});

  final String title;
  final String subtitle;
}

/// Màn chờ đánh thức máy chủ (Render cold-start) với thẻ "Em có biết?" in to,
/// Lottie `Live chatbot` ở giữa và vòng tròn Lottie `loading` phóng to ở góc dưới phải.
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

  final String title;
  final String subtitle;
  final VoidCallback onCancel;
  final Duration? elapsed;
  final IntroPalette? palette;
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

class _ServerWakeupOverlayState extends State<ServerWakeupOverlay> {
  static const Color _kFactAmber = Color(0xFFFFD56B);
  static const Color _kFactInk = Color(0xFFF8FAFC);
  static const Color _kFactCardBg = Color(0x9E121A38);
  static const Color _kFactCardBorder = Color(0x478AB4F8);
  static const Color _kAccentBlue = Color(0xFF8AB4F8);

  late DidYouKnow _fact;
  int _factRevision = 0;
  Timer? _factTimer;

  @override
  void initState() {
    super.initState();
    _fact = didYouKnowPicker.next(subject: widget.factSubject);
    _startFactTimer();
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
    super.dispose();
  }

  IntroPalette _paletteOf(BuildContext context) =>
      widget.palette ?? IntroPalette.royalBlue;

  @override
  Widget build(BuildContext context) {
    final palette = _paletteOf(context);
    final disableAnimations =
        MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    final size = MediaQuery.sizeOf(context);
    final shortSide = math.min(size.width, size.height);
    final isCompact = size.width < 600 || size.height < 640;
    final cornerSize = (shortSide * 0.84).clamp(260.0, 560.0);
    final elapsedSeconds = widget.elapsed?.inSeconds;
    final accentColor =
        palette == IntroPalette.royalBlue ? _kAccentBlue : palette.primary;

    return Positioned.fill(
      child: Material(
        color: palette.background,
        child: Stack(
          fit: StackFit.expand,
          children: [
            const Positioned.fill(child: SplashBackdrop()),
            Positioned(
              right: -cornerSize * 0.5,
              bottom: -cornerSize * 0.5,
              width: cornerSize,
              height: cornerSize,
              child: IgnorePointer(
                child: ExcludeSemantics(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RadialGradient(
                        colors: [
                          accentColor.withValues(alpha: 0.22),
                          accentColor.withValues(alpha: 0.06),
                          Colors.transparent,
                        ],
                        stops: const [0.0, 0.58, 1.0],
                      ),
                    ),
                    child: ClipOval(
                      child: Opacity(
                        opacity: 0.52,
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
            ),
            SafeArea(
              child: Center(
                child: SingleChildScrollView(
                  padding: EdgeInsets.symmetric(
                    horizontal: isCompact ? 20 : 32,
                    vertical: isCompact ? 16 : 24,
                  ),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 640),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        ExcludeSemantics(
                          child: SizedBox(
                            width: isCompact ? 132 : 168,
                            height: isCompact ? 108 : 138,
                            child: Lottie.asset(
                              ServerWakeupOverlay.kLiveChatbotAsset,
                              fit: BoxFit.contain,
                              repeat: true,
                              animate: !disableAnimations,
                            ),
                          ),
                        ),
                        SizedBox(height: isCompact ? 12 : 16),
                        _FactSpotlightCard(
                          fact: _fact,
                          revision: _factRevision,
                          isCompact: isCompact,
                          disableAnimations: disableAnimations,
                          accentColor: accentColor,
                          cardBg: _kFactCardBg,
                          cardBorder: _kFactCardBorder,
                          amberColor: _kFactAmber,
                          inkColor: _kFactInk,
                          mutedColor: palette.muted,
                          onTapNext: () => _advanceFact(resetTimer: true),
                        ),
                        SizedBox(height: isCompact ? 18 : 24),
                        Text(
                          widget.title,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: isCompact ? 15 : 16,
                            fontWeight: FontWeight.w600,
                            color: palette.ink,
                            height: 1.35,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          widget.subtitle,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 13,
                            color: palette.muted,
                            height: 1.4,
                          ),
                        ),
                        const SizedBox(height: 14),
                        SizedBox(
                          width: 184,
                          child: ClipRRect(
                            borderRadius: const BorderRadius.all(
                              Radius.circular(99),
                            ),
                            child: LinearProgressIndicator(
                              minHeight: 4,
                              backgroundColor: palette.line.withValues(
                                alpha: 0.75,
                              ),
                              valueColor: AlwaysStoppedAnimation<Color>(
                                accentColor,
                              ),
                            ),
                          ),
                        ),
                        if (elapsedSeconds != null && elapsedSeconds >= 5) ...[
                          const SizedBox(height: 8),
                          Text(
                            'Đã chờ ${elapsedSeconds}s',
                            style: TextStyle(
                              fontSize: 12,
                              color: palette.muted,
                            ),
                          ),
                        ],
                        SizedBox(height: isCompact ? 20 : 28),
                        OutlinedButton.icon(
                          onPressed: widget.onCancel,
                          icon: const Icon(Icons.close_rounded, size: 18),
                          label: const Text('Hủy'),
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size(140, 46),
                            foregroundColor: accentColor,
                            backgroundColor: _kFactCardBg,
                            side: BorderSide(color: accentColor),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 26,
                              vertical: 12,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          'Nếu mạng yếu hoặc mất kết nối, bấm Hủy để kiểm tra Wi-Fi/4G.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 12,
                            color: palette.muted.withValues(alpha: 0.85),
                            height: 1.35,
                          ),
                        ),
                      ],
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

class _FactSpotlightCard extends StatelessWidget {
  const _FactSpotlightCard({
    required this.fact,
    required this.revision,
    required this.isCompact,
    required this.disableAnimations,
    required this.accentColor,
    required this.cardBg,
    required this.cardBorder,
    required this.amberColor,
    required this.inkColor,
    required this.mutedColor,
    required this.onTapNext,
  });

  final DidYouKnow fact;
  final int revision;
  final bool isCompact;
  final bool disableAnimations;
  final Color accentColor;
  final Color cardBg;
  final Color cardBorder;
  final Color amberColor;
  final Color inkColor;
  final Color mutedColor;
  final VoidCallback onTapNext;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        key: const ValueKey('did_you_know_card'),
        onTap: onTapNext,
        borderRadius: BorderRadius.circular(20),
        splashColor: accentColor.withValues(alpha: 0.16),
        highlightColor: accentColor.withValues(alpha: 0.08),
        child: Ink(
          padding: EdgeInsets.symmetric(
            horizontal: isCompact ? 20 : 30,
            vertical: isCompact ? 18 : 24,
          ),
          decoration: BoxDecoration(
            color: cardBg,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: cardBorder),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.24),
                blurRadius: 24,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: amberColor.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                    color: amberColor.withValues(alpha: 0.45),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.lightbulb_outline_rounded,
                      size: 16,
                      color: amberColor,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      'EM CÓ BIẾT?',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.9,
                        color: amberColor,
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(height: isCompact ? 12 : 16),
              AnimatedSwitcher(
                duration: disableAnimations
                    ? Duration.zero
                    : const Duration(milliseconds: 380),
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
                    fontSize: isCompact ? 20 : 25,
                    fontWeight: FontWeight.w700,
                    color: inkColor,
                    height: 1.38,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                'Chạm để xem câu khác · Tự đổi mỗi 9s',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 12,
                  color: mutedColor.withValues(alpha: 0.9),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
