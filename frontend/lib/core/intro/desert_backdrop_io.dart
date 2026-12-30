import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:webview_flutter/webview_flutter.dart';

/// Nền 3D sa mạc (`assets/intro/loading-sa-mac-3d-bg.html`) trên Android/iOS
/// qua `webview_flutter`; tự rơi về [fallback] khi chạy trên test/desktop
/// hoặc khi WebView gặp lỗi tải.
class DesertBackdrop extends StatefulWidget {
  const DesertBackdrop({super.key, required this.fallback});

  static const String kAssetPath = 'assets/intro/loading-sa-mac-3d-bg.html';

  final Widget fallback;

  @override
  State<DesertBackdrop> createState() => _DesertBackdropState();
}

class _DesertBackdropState extends State<DesertBackdrop> {
  WebViewController? _controller;
  bool _hasError = false;

  bool get _isMobileWebViewSupported {
    final isMobile = defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS;
    return isMobile && WebViewPlatform.instance != null;
  }

  @override
  void initState() {
    super.initState();
    if (!_isMobileWebViewSupported) return;

    try {
      final controller = WebViewController()
        ..setJavaScriptMode(JavaScriptMode.unrestricted)
        ..setBackgroundColor(const Color(0x00000000))
        ..setNavigationDelegate(
          NavigationDelegate(
            onWebResourceError: (error) {
              if (!mounted || error.isForMainFrame == false) return;
              debugPrint('DesertBackdrop WebView error: ${error.description}');
              setState(() => _hasError = true);
            },
          ),
        );
      _controller = controller;
      controller.loadFlutterAsset(DesertBackdrop.kAssetPath).catchError((
        Object error,
        StackTrace _,
      ) {
        debugPrint('DesertBackdrop asset load failed: $error');
        if (mounted) {
          setState(() => _hasError = true);
        } else {
          _hasError = true;
        }
      });
    } catch (error) {
      debugPrint('DesertBackdrop init failed: $error');
      _hasError = true;
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    if (_hasError || controller == null) {
      return widget.fallback;
    }

    return Stack(
      fit: StackFit.expand,
      children: [
        widget.fallback,
        IgnorePointer(
          child: ExcludeSemantics(
            child: WebViewWidget(controller: controller),
          ),
        ),
      ],
    );
  }
}
