import 'package:ashadeep/features/student/widgets/games/unified_game_web_view.dart';
import 'package:material_ui/material_ui.dart';

/// Widget wrapper tương thích ngược nhúng game Âm nhạc Gõ nhịp
/// qua [UnifiedGameWebView].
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

class MusicRhythmGameViewState extends State<MusicRhythmGameView> {
  final GlobalKey<UnifiedGameWebViewState> _innerKey =
      GlobalKey<UnifiedGameWebViewState>();

  void sendCommand(Map<String, dynamic> cmd) {
    _innerKey.currentState?.sendCommand(cmd);
  }

  @override
  Widget build(BuildContext context) {
    return UnifiedGameWebView(
      key: _innerKey,
      assetPath: widget.assetPath,
      commandGlobal: 'MusicRhythmGame',
      channelName: 'FlutterBridge',
      backgroundColor: const Color(0xFF0B1026),
      lockLandscape: widget.lockLandscape,
      autoResumeOnForeground: false,
      onEvent: widget.onEvent,
    );
  }
}
