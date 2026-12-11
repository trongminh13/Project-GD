// ignore_for_file: avoid_web_libraries_in_flutter
import 'dart:ui_web';

import 'package:flutter/widgets.dart';
import 'package:web/web.dart' as web;

const String kGameFrameViewType = 'student_game_frame';

void ensureGameFrameRegistered() {
  platformViewRegistry.registerViewFactory(kGameFrameViewType, (int viewId) {
    final iframe = web.HTMLIFrameElement()
      ..setAttribute('src', 'games/cuu-bong-den.html')
      ..setAttribute('style', 'border: none;');
    return iframe;
  });
}

class GameFrame extends StatelessWidget {
  const GameFrame({super.key});

  @override
  Widget build(BuildContext context) {
    ensureGameFrameRegistered();
    return HtmlElementView(viewType: kGameFrameViewType);
  }
}
