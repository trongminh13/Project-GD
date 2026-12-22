import 'package:material_ui/material_ui.dart';
import 'package:ashadeep/core/intro/post_login_splash.dart';
import 'package:ashadeep/core/intro/post_login_splash_policy.dart';

/// Gate riêng cho splash sau đăng nhập mới.
///
/// - Chỉ được dùng ở luồng đăng nhập thành công (không dùng cho khôi phục phiên).
/// - Lần đầu trên thiết bị: Mượt (1x). Các lần sau: Nhanh (5/3x).
/// - Không thay đổi IntroGate/intro cũ.
class PostLoginSplashGate extends StatefulWidget {
  const PostLoginSplashGate({
    super.key,
    required this.next,
    this.policy,
    this.lite = false,
    this.holdLimit = const Duration(seconds: 2),
  });

  final Widget next;
  final PostLoginSplashPolicy? policy;
  final bool lite;
  final Duration holdLimit;

  @override
  State<PostLoginSplashGate> createState() => _PostLoginSplashGateState();
}

class _PostLoginSplashGateState extends State<PostLoginSplashGate> {
  late final PostLoginSplashPolicy _policy;
  double? _speed;

  @override
  void initState() {
    super.initState();
    _policy = widget.policy ?? PostLoginSplashPolicy();
    _resolve();
  }

  Future<void> _resolve() async {
    final speed = await _policy.resolveSpeed();
    if (!mounted) return;
    setState(() => _speed = speed);
  }

  @override
  Widget build(BuildContext context) {
    final speed = _speed;
    if (speed == null) {
      // Giữ nền đồng bộ với splash để tránh nháy nền trống khi resolve policy.
      return const DecoratedBox(
        decoration: BoxDecoration(
          gradient: RadialGradient(
            center: Alignment(0, -0.12),
            radius: 1.0,
            colors: [Color(0xFF26376B), Color(0xFF121A38), Color(0xFF0A0F22)],
            stops: [0.0, 0.55, 1.0],
          ),
        ),
        child: SizedBox.expand(),
      );
    }
    return PostLoginSplash(
      next: widget.next,
      speed: speed,
      lite: widget.lite,
      holdLimit: widget.holdLimit,
    );
  }
}
