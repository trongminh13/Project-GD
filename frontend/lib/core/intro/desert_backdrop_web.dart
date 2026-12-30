// ignore_for_file: avoid_web_libraries_in_flutter
import 'dart:ui_web';

import 'package:flutter/widgets.dart';
import 'package:web/web.dart' as web;

const String _kDesertBackdropViewType = 'server_wakeup_desert_3d_backdrop';
bool _desertBackdropRegistered = false;

void _ensureDesertBackdropRegistered() {
  if (_desertBackdropRegistered) return;
  _desertBackdropRegistered = true;

  platformViewRegistry.registerViewFactory(_kDesertBackdropViewType, (int _) {
    return web.HTMLIFrameElement()
      ..setAttribute('src', 'intro/loading-sa-mac-3d-bg.html')
      ..setAttribute('title', 'Desert 3D loading backdrop')
      ..setAttribute('aria-hidden', 'true')
      ..setAttribute('tabindex', '-1')
      ..setAttribute(
        'style',
        'border: none; width: 100%; height: 100%; pointer-events: none; display: block;',
      );
  });
}

/// Nền 3D sa mạc (`loading-sa-mac-3d-bg.html`) nhúng bằng iframe trên Web,
/// có `fallback` nằm dưới trong lúc iframe khởi tạo.
class DesertBackdrop extends StatelessWidget {
  const DesertBackdrop({super.key, required this.fallback});

  final Widget fallback;

  @override
  Widget build(BuildContext context) {
    _ensureDesertBackdropRegistered();
    return Stack(
      fit: StackFit.expand,
      children: [
        fallback,
        const IgnorePointer(
          child: ExcludeSemantics(
            child: HtmlElementView(viewType: _kDesertBackdropViewType),
          ),
        ),
      ],
    );
  }
}
