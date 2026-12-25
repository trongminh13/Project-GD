import 'package:ashadeep/features/student/widgets/games/unified_game_web_view.dart';
import 'package:material_ui/material_ui.dart';

/// Widget wrapper tương thích ngược nhúng game 3D Bàn thực hành Công nghệ
/// (và Hóa học 3D) qua [UnifiedGameWebView].
class TechLabGameView extends StatefulWidget {
  const TechLabGameView({
    super.key,
    this.assetPath = 'assets/games/tech-lab/index.html',
    this.onEvent,
    this.lockLandscape = true,
    this.webViewKey,
    this.channelName = 'FlutterBridge',
    this.extraChannels = const <String>[],
    this.backgroundColor = const Color(0xFF0E1116),
    this.onLoadingChanged,
    this.onLoadError,
  });

  /// Đường dẫn file HTML đã build trong `pubspec.yaml`
  final String assetPath;

  /// Callback nhận mọi sự kiện JSON từ game (ready, itemPicked, partsConnected, lessonComplete, ...)
  final void Function(Map<String, dynamic> event)? onEvent;

  /// Tự động khoá màn hình nằm ngang và ẩn thanh điều hướng hệ thống khi mở màn chơi
  final bool lockLandscape;

  /// Key tùy chọn gắn trực tiếp lên `WebViewWidget` (để giữ tương thích test/selector)
  final Key? webViewKey;

  /// Tên JavaScriptChannel chính từ game về Flutter
  final String channelName;

  /// Các kênh phụ tùy chọn (ví dụ `GameResult` cho game hóa học)
  final List<String> extraChannels;

  /// Màu nền WebView
  final Color backgroundColor;

  /// Callback báo trạng thái đang tải trang
  final void Function(bool isLoading)? onLoadingChanged;

  /// Callback báo lỗi tải frame chính
  final void Function(String message)? onLoadError;

  @override
  State<TechLabGameView> createState() => TechLabGameViewState();
}

class TechLabGameViewState extends State<TechLabGameView> {
  final GlobalKey<UnifiedGameWebViewState> _innerKey =
      GlobalKey<UnifiedGameWebViewState>();

  /// Gửi lệnh điều khiển từ Flutter vào game.
  /// Ví dụ: `sendCommand({'type': 'setKit', 'kit': 'mechanic'})`
  void sendCommand(Map<String, dynamic> cmd) {
    _innerKey.currentState?.sendCommand(cmd);
  }

  /// Tải lại asset game hiện tại.
  Future<void> reload() =>
      _innerKey.currentState?.reload() ?? Future<void>.value();

  @override
  Widget build(BuildContext context) {
    return UnifiedGameWebView(
      key: _innerKey,
      assetPath: widget.assetPath,
      commandGlobal: 'RophimGame',
      channelName: widget.channelName,
      extraChannels: widget.extraChannels,
      backgroundColor: widget.backgroundColor,
      lockLandscape: widget.lockLandscape,
      autoResumeOnForeground: true,
      webViewKey: widget.webViewKey,
      onEvent: widget.onEvent,
      onLoadingChanged: widget.onLoadingChanged,
      onLoadError: widget.onLoadError,
    );
  }
}
