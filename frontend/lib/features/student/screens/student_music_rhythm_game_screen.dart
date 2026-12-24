import 'package:ashadeep/core/services/game_progress_service.dart';
import 'package:ashadeep/features/student/widgets/games/music_rhythm_game_view.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

class StudentMusicRhythmGameScreen extends StatefulWidget {
  final bool showAppBar;
  final GameProgressService? progressService;

  const StudentMusicRhythmGameScreen({
    super.key,
    this.showAppBar = true,
    this.progressService,
  });

  @override
  State<StudentMusicRhythmGameScreen> createState() =>
      _StudentMusicRhythmGameScreenState();
}

class _StudentMusicRhythmGameScreenState
    extends State<StudentMusicRhythmGameScreen> {
  final GlobalKey<MusicRhythmGameViewState> _gameKey =
      GlobalKey<MusicRhythmGameViewState>();

  late final GameProgressService _progressService =
      widget.progressService ?? GameProgressService();

  /// Cho phép test gọi trực tiếp bộ xử lý sự kiện từ cầu `FlutterBridge`.
  @visibleForTesting
  void handleGameEvent(Map<String, dynamic> event) {
    final type = event['type'];
    if (type == 'haptic') {
      final level = event['level'];
      switch (level) {
        case 'success':
          HapticFeedback.heavyImpact();
          break;
        case 'medium':
          HapticFeedback.mediumImpact();
          break;
        default:
          HapticFeedback.lightImpact();
          break;
      }
      return;
    }

    if (type == 'attemptComplete') {
      final payload = event['payload'];
      if (payload is Map) {
        final attempt = Map<String, dynamic>.from(payload);
        _progressService.submitRhythmAttempt(attempt);
      }
      return;
    }

    if (type == 'exit') {
      if (mounted) {
        Navigator.of(context).maybePop();
      }
      return;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF4F2FF),
      appBar: widget.showAppBar
          ? AppBar(
              title: const Text('Âm nhạc — Gõ nhịp'),
              backgroundColor: const Color(0xFF4B39B5),
              foregroundColor: Colors.white,
            )
          : null,
      body: MusicRhythmGameView(
        key: _gameKey,
        assetPath: 'assets/games/music-rhythm/index.html',
        onEvent: handleGameEvent,
      ),
    );
  }
}
