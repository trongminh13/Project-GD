import 'package:ashadeep/core/intro/server_wakeup_overlay.dart';
import 'package:lottie/lottie.dart';
import 'package:material_ui/material_ui.dart';

/// Nút nổi `Live chatbot` đặt ở góc dưới bên trái màn trang chủ,
/// sẵn sàng để nối vào trợ lý AI chatbot ảo về sau.
class LiveChatbotFab extends StatefulWidget {
  const LiveChatbotFab({
    super.key,
    this.onTap,
    this.bottomOffset = 20,
    this.leftOffset = 20,
  });

  final VoidCallback? onTap;
  final double bottomOffset;
  final double leftOffset;

  @override
  State<LiveChatbotFab> createState() => _LiveChatbotFabState();
}

class _LiveChatbotFabState extends State<LiveChatbotFab>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2870),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _replayGreeting() {
    if (MediaQuery.maybeOf(context)?.disableAnimations ?? false) return;
    _controller.forward(from: 0);
  }

  void _handleDefaultTap(BuildContext context) {
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (Scaffold.maybeOf(context) != null && messenger != null) {
      messenger.hideCurrentSnackBar();
      messenger.showSnackBar(
        const SnackBar(
          content: Text('Trợ lý ảo đang được phát triển và sẽ sớm ra mắt!'),
          behavior: SnackBarBehavior.floating,
          duration: Duration(seconds: 3),
        ),
      );
      return;
    }
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Trợ lý ảo'),
        content: const Text(
          'Chatbot AI hỗ trợ học tập đang được phát triển và sẽ sớm ra mắt!',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Đóng'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final disableAnimations =
        MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    final width = MediaQuery.sizeOf(context).width;
    final fabSize = width >= 900 ? 74.0 : 62.0;

    return Positioned(
      left: widget.leftOffset,
      bottom: widget.bottomOffset,
      child: SafeArea(
        child: Semantics(
          button: true,
          label: 'Mở trợ lý ảo',
          child: Tooltip(
            message: 'Trợ lý ảo (sắp ra mắt)',
            child: MouseRegion(
              onEnter: (_) => _replayGreeting(),
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  key: const ValueKey('live_chatbot_fab'),
                  onTap: () {
                    _replayGreeting();
                    (widget.onTap ?? () => _handleDefaultTap(context))();
                  },
                  customBorder: const CircleBorder(),
                  child: Ink(
                    width: fabSize,
                    height: fabSize,
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: const Color(0xFF121A38).withValues(alpha: 0.92),
                      border: Border.all(
                        color: const Color(0xFF8AB4F8).withValues(alpha: 0.55),
                        width: 1.5,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFF0A0F22)
                              .withValues(alpha: 0.35),
                          blurRadius: 16,
                          offset: const Offset(0, 6),
                        ),
                      ],
                    ),
                    child: Lottie.asset(
                      ServerWakeupOverlay.kLiveChatbotAsset,
                      controller: _controller,
                      fit: BoxFit.contain,
                      onLoaded: (composition) {
                        _controller.duration = composition.duration;
                        if (!disableAnimations) {
                          _controller.forward(from: 0);
                        }
                      },
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
