import 'package:ashadeep/core/intro/book_mascot_painter.dart';
import 'package:ashadeep/core/intro/splash_backdrop.dart';
import 'package:material_ui/material_ui.dart';

/// Nội dung hiển thị trên màn chờ linh vật sách theo thời gian chờ máy chủ.
class ServerWakeupCopy {
  const ServerWakeupCopy({required this.title, required this.subtitle});

  final String title;
  final String subtitle;
}

/// Màn chờ đánh thức máy chủ (Render cold-start) đồng bộ với hệ linh vật
/// `BookMascotPainter` + `PortalPaperBackdrop` của `IntroGate` và `AppStatusCard`.
class ServerWakeupOverlay extends StatefulWidget {
  const ServerWakeupOverlay({
    super.key,
    required this.title,
    required this.subtitle,
    required this.onCancel,
    this.elapsed,
    this.palette,
  });

  final String title;
  final String subtitle;
  final VoidCallback onCancel;
  final Duration? elapsed;
  final IntroPalette? palette;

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
  late final AnimationController _waveController;
  late final Animation<double> _waveProgress;

  @override
  void initState() {
    super.initState();
    _waveController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
    )..repeat(reverse: true);
    // Dao động nhẹ trong pha đứng yên vẫy tay (tEnter=0.4 -> tWave=0.7) của BookMascotPainter.
    _waveProgress = Tween<double>(
      begin: BookMascotPainter.tEnter + 0.02,
      end: BookMascotPainter.tWave - 0.02,
    ).animate(CurvedAnimation(parent: _waveController, curve: Curves.easeInOut));
  }

  @override
  void dispose() {
    _waveController.dispose();
    super.dispose();
  }

  IntroPalette _paletteOf(BuildContext context) =>
      widget.palette ?? IntroPalette.royalBlue;

  @override
  Widget build(BuildContext context) {
    final palette = _paletteOf(context);
    final disableAnimations =
        MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    final elapsedSeconds = widget.elapsed?.inSeconds;

    return Positioned.fill(
      child: Material(
        color: palette.background,
        child: Stack(
          fit: StackFit.expand,
          children: [
            const Positioned.fill(child: SplashBackdrop()),
            SafeArea(
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 28),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 420),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        // Dùng khung 200x180 để scaleFor() không cắt đầu sách (đồng bộ AppStatusCard).
                        ExcludeSemantics(
                          child: SizedBox(
                            width: 180,
                            height: 162,
                            child: FittedBox(
                              fit: BoxFit.contain,
                              child: SizedBox(
                                width: 200,
                                height: 180,
                                child: CustomPaint(
                                  painter: BookMascotPainter(
                                    progress: disableAnimations
                                        ? const AlwaysStoppedAnimation<double>(
                                            0.55,
                                          )
                                        : _waveProgress,
                                    palette: palette,
                                    showWaveLines: true,
                                    showGround: false,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 18),
                        Text(
                          widget.title,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.w700,
                            color: palette.ink,
                            height: 1.35,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          widget.subtitle,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 14,
                            color: palette.muted,
                            height: 1.45,
                          ),
                        ),
                        const SizedBox(height: 22),
                        SizedBox(
                          width: 168,
                          child: ClipRRect(
                            borderRadius: const BorderRadius.all(
                              Radius.circular(99),
                            ),
                            child: LinearProgressIndicator(
                              minHeight: 5,
                              backgroundColor: palette.line,
                              valueColor: AlwaysStoppedAnimation<Color>(
                                palette.primary,
                              ),
                            ),
                          ),
                        ),
                        if (elapsedSeconds != null && elapsedSeconds >= 5) ...[
                          const SizedBox(height: 10),
                          Text(
                            'Đã chờ ${elapsedSeconds}s',
                            style: TextStyle(
                              fontSize: 12,
                              color: palette.muted,
                            ),
                          ),
                        ],
                        const SizedBox(height: 26),
                        OutlinedButton.icon(
                          onPressed: widget.onCancel,
                          icon: const Icon(Icons.close_rounded, size: 18),
                          label: const Text('Hủy'),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: palette == IntroPalette.royalBlue
                                ? const Color(0xFF8AB4F8)
                                : palette.primary,
                            side: BorderSide(
                              color: palette == IntroPalette.royalBlue
                                  ? const Color(0xFF8AB4F8)
                                  : palette.primary,
                            ),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 24,
                              vertical: 12,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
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
