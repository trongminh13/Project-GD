import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_android/webview_flutter_android.dart';
import 'package:webview_flutter_wkwebview/webview_flutter_wkwebview.dart';

/// Widget nền tảng dùng chung để nhúng game HTML single-file vào Flutter
/// qua `webview_flutter` (khóa xoay ngang, hàng đợi lệnh trước `ready`,
/// `pause`/`resume` theo vòng đời app, kênh `FlutterBridge` + kênh phụ).
class UnifiedGameWebView extends StatefulWidget {
  const UnifiedGameWebView({
    super.key,
    required this.assetPath,
    this.commandGlobal = 'RophimGame',
    this.channelName = 'FlutterBridge',
    this.extraChannels = const <String>[],
    this.backgroundColor = const Color(0xFF0E1116),
    this.lockLandscape = true,
    this.autoResumeOnForeground = true,
    this.webViewKey,
    this.onEvent,
    this.onLoadingChanged,
    this.onLoadError,
    this.onExit,
  });

  /// Đường dẫn asset HTML trong `pubspec.yaml`
  final String assetPath;

  /// Tên biến global trên `window` nhận lệnh từ Flutter (vd: `RophimGame`, `MusicRhythmGame`)
  final String commandGlobal;

  /// Tên JavaScriptChannel chính từ game về Flutter
  final String channelName;

  /// Các kênh phụ tùy chọn (vd: `GameResult` cho game hóa học)
  final List<String> extraChannels;

  /// Màu nền WebView
  final Color backgroundColor;

  /// Tự động khóa màn hình ngang và ẩn thanh điều hướng hệ thống
  final bool lockLandscape;

  /// Có gửi lệnh `resume` tự động khi app quay lại foreground hay không
  final bool autoResumeOnForeground;

  /// Key tùy chọn gắn trực tiếp lên `WebViewWidget`
  final Key? webViewKey;

  /// Callback nhận mọi sự kiện JSON hợp lệ từ game
  final void Function(Map<String, dynamic> event)? onEvent;

  /// Callback báo trạng thái đang tải trang
  final void Function(bool isLoading)? onLoadingChanged;

  /// Callback báo lỗi tải frame chính
  final void Function(String message)? onLoadError;

  /// Callback khi game yêu cầu thoát; mặc định đóng màn hình hiện tại
  final VoidCallback? onExit;

  @override
  State<UnifiedGameWebView> createState() => UnifiedGameWebViewState();
}

class UnifiedGameWebViewState extends State<UnifiedGameWebView>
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
        if (decoded['type'] == 'exit') {
          if (widget.onExit != null) {
            widget.onExit?.call();
          } else if (mounted) {
            Navigator.of(context).maybePop();
          }
        }
      }
    } catch (_) {
      // Bỏ qua message không đúng JSON
    }
  }

  /// Gửi lệnh điều khiển từ Flutter vào game (đưa vào hàng đợi nếu chưa `ready`).
  void sendCommand(Map<String, dynamic> cmd) {
    if (!_isReady) {
      _pendingCommands.add(cmd);
      return;
    }
    _dispatchNow(cmd);
  }

  void _dispatchNow(Map<String, dynamic> cmd) {
    final payload = jsonEncode(jsonEncode(cmd));
    _controller.runJavaScript('window.${widget.commandGlobal}?.command($payload);');
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive) {
      sendCommand({'type': 'pause'});
    } else if (state == AppLifecycleState.resumed &&
        widget.autoResumeOnForeground) {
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
