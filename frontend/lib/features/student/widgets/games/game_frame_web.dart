// ignore_for_file: avoid_web_libraries_in_flutter
import 'dart:ui_web';

import 'package:flutter/widgets.dart';
import 'package:web/web.dart' as web;

const String kGameFrameViewType = 'student_game_frame';
final Set<String> _registeredGameFrameTypes = <String>{};

String _gameFrameViewType(String gameFile) {
  final slug = gameFile.replaceAll(RegExp(r'[^a-zA-Z0-9_]'), '_');
  return '${kGameFrameViewType}_$slug';
}

void ensureGameFrameRegistered(String gameFile, String gameTitle) {
  final viewType = _gameFrameViewType(gameFile);
  if (!_registeredGameFrameTypes.add(viewType)) return;

  platformViewRegistry.registerViewFactory(viewType, (int viewId) {
    return web.HTMLIFrameElement()
      ..setAttribute('src', 'games/$gameFile')
      ..setAttribute('title', gameTitle)
      ..setAttribute('style', 'border: none; width: 100%; height: 100%;');
  });
}

class GameFrame extends StatelessWidget {
  final String gameTitle;
  final String gameFile;

  const GameFrame({
    super.key,
    this.gameTitle = 'Cứu Bóng Đèn',
    this.gameFile = 'cuu-bong-den.html',
  });

  @override
  Widget build(BuildContext context) {
    final viewType = _gameFrameViewType(gameFile);
    ensureGameFrameRegistered(gameFile, gameTitle);
    return HtmlElementView(viewType: viewType);
  }
}
