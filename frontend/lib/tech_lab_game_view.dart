import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_android/webview_flutter_android.dart';
import 'package:webview_flutter_wkwebview/webview_flutter_wkwebview.dart';

/// Widget nhúng game 3D Bàn thực hành Công nghệ (single-file HTML asset)
/// vào ứng dụng Flutter qua `webview_flutter`.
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

class TechLabGameViewState extends State<TechLabGameView>
    with WidgetsBindingObserver {
  late final WebViewController _controller;
  bool _isReady = false;
  final List<Map<String, dynamic>> _pendingCommands = [];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);

    if (widget.lockLandscape) {
      SystemChrome.setPreferredOrientations([
        DeviceOrientation.landscapeLeft,
        DeviceOrientation.landscapeRight,
      ]);
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    }

    late final PlatformWebViewControllerCreationParams params;
    if (WebViewPlatform.instance is WebKitWebViewPlatform) {
      params = WebKitWebViewControllerCreationParams(
        allowsInlineMediaPlayback: true,
        mediaTypesRequiringUserAction: const <PlaybackMediaTypes>{},
      );
    } else {
      params = const PlatformWebViewControllerCreationParams();
    }

    final controller = WebViewController.fromPlatformCreationParams(params);
    controller
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(widget.backgroundColor)
      ..addJavaScriptChannel(
        widget.channelName,
        onMessageReceived: (JavaScriptMessage message) {
          _handleGameMessage(message.message);
        },
      );
    for (final extra in widget.extraChannels) {
      if (extra != widget.channelName) {
        controller.addJavaScriptChannel(
          extra,
          onMessageReceived: (JavaScriptMessage message) {
            _handleGameMessage(message.message);
          },
        );
      }
    }
    if (widget.onLoadingChanged != null || widget.onLoadError != null) {
      controller.setNavigationDelegate(
        NavigationDelegate(
          onPageStarted: (_) => widget.onLoadingChanged?.call(true),
          onPageFinished: (_) => widget.onLoadingChanged?.call(false),
          onWebResourceError: (error) {
            if (error.isForMainFrame == true) {
              widget.onLoadError?.call('Không tải được trò chơi 3D.');
            }
          },
        ),
      );
    }
    controller.loadFlutterAsset(widget.assetPath);

    if (controller.platform is AndroidWebViewController) {
      AndroidWebViewController.enableDebugging(false);
      (controller.platform as AndroidWebViewController)
          .setMediaPlaybackRequiresUserGesture(false);
    }

    _controller = controller;
  }

  void _handleGameMessage(String raw) {
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        if (decoded['type'] == 'ready') {
          _isReady = true;
          for (final cmd in _pendingCommands) {
            _dispatchNow(cmd);
          }
          _pendingCommands.clear();
        }
        widget.onEvent?.call(decoded);
      }
    } catch (_) {
      // Bỏ qua message không đúng JSON
    }
  }

  /// Gửi lệnh điều khiển từ Flutter vào game.
  /// Ví dụ: `sendCommand({'type': 'setKit', 'kit': 'mechanic'})`
  void sendCommand(Map<String, dynamic> cmd) {
    if (!_isReady) {
      _pendingCommands.add(cmd);
      return;
    }
    _dispatchNow(cmd);
  }

  void _dispatchNow(Map<String, dynamic> cmd) {
    final payload = jsonEncode(jsonEncode(cmd));
    _controller.runJavaScript('window.RophimGame?.command($payload);');
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive) {
      sendCommand({'type': 'pause'});
    } else if (state == AppLifecycleState.resumed) {
      sendCommand({'type': 'resume'});
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    if (widget.lockLandscape) {
      SystemChrome.setPreferredOrientations(DeviceOrientation.values);
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    }
    super.dispose();
  }

  /// Tải lại asset game hiện tại.
  Future<void> reload() => _controller.reload();

  @override
  Widget build(BuildContext context) {
    return WebViewWidget(key: widget.webViewKey, controller: _controller);
  }
}
