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
  });

  /// Đường dẫn file HTML đã build trong `pubspec.yaml`
  final String assetPath;

  /// Callback nhận mọi sự kiện JSON từ game (ready, itemPicked, partsConnected, lessonComplete, ...)
  final void Function(Map<String, dynamic> event)? onEvent;

  /// Tự động khoá màn hình nằm ngang và ẩn thanh điều hướng hệ thống khi mở màn chơi
  final bool lockLandscape;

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
      ..setBackgroundColor(const Color(0xFF0E1116))
      ..addJavaScriptChannel(
        'FlutterBridge',
        onMessageReceived: (JavaScriptMessage message) {
          _handleGameMessage(message.message);
        },
      )
      ..loadFlutterAsset(widget.assetPath);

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

  @override
  Widget build(BuildContext context) {
    return WebViewWidget(controller: _controller);
  }
}
