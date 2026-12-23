import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_android/webview_flutter_android.dart';
import 'package:webview_flutter_wkwebview/webview_flutter_wkwebview.dart';

/// Widget nhúng game Âm nhạc Gõ nhịp (single-file HTML asset)
/// vào ứng dụng Flutter qua `webview_flutter`.
///
/// - Tự động khóa màn hình ngang (`landscapeLeft`/`landscapeRight`) và ẩn thanh điều hướng hệ thống
///   khi mở màn chơi (tương tự `TechLabGameView`), tự khôi phục khi thoát.
/// - Tự động gửi `pause` / `resume` khi app vào nền hoặc có cuộc gọi đến.
class MusicRhythmGameView extends StatefulWidget {
  const MusicRhythmGameView({
    super.key,
    this.assetPath = 'assets/games/music-rhythm/index.html',
    this.onEvent,
    this.lockLandscape = true,
  });

  final String assetPath;
  final void Function(Map<String, dynamic> event)? onEvent;
  final bool lockLandscape;

  @override
  State<MusicRhythmGameView> createState() => MusicRhythmGameViewState();
}

class MusicRhythmGameViewState extends State<MusicRhythmGameView>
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
      ..setBackgroundColor(const Color(0xFF0B1026))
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

  void sendCommand(Map<String, dynamic> cmd) {
    if (!_isReady) {
      _pendingCommands.add(cmd);
      return;
    }
    _dispatchNow(cmd);
  }

  void _dispatchNow(Map<String, dynamic> cmd) {
    final payload = jsonEncode(jsonEncode(cmd));
    _controller.runJavaScript('window.MusicRhythmGame?.command($payload);');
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
