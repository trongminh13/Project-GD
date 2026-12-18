import 'dart:convert';

import 'package:ashadeep/core/services/game_progress_service.dart';
import 'package:ashadeep/tech_lab_game_view.dart';
import 'package:material_ui/material_ui.dart';

class StudentTechLabGameScreen extends StatefulWidget {
  final bool showAppBar;

  const StudentTechLabGameScreen({super.key, this.showAppBar = true});

  @override
  State<StudentTechLabGameScreen> createState() =>
      _StudentTechLabGameScreenState();
}

class _StudentTechLabGameScreenState
    extends State<StudentTechLabGameScreen> {
  final GlobalKey<TechLabGameViewState> _gameKey =
      GlobalKey<TechLabGameViewState>();
  bool _reportedProgress = false;

  void _handleEvent(Map<String, dynamic> event) {
    final type = event['type'];
    if (type != 'lessonComplete' || _reportedProgress) return;

    _reportedProgress = true;
    final score = event['score'];
    GameProgressService().submitScore(
      gameCode: 'tech_lab',
      subjectName: 'Công nghệ',
      score: score is int ? score : 100,
      maxScore: 100,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xff0e1116),
      appBar: widget.showAppBar
          ? AppBar(
              title: const Text('Phòng thực hành Công nghệ'),
              backgroundColor: const Color(0xff0e1116),
              foregroundColor: Colors.white,
            )
          : null,
      body: TechLabGameView(
        key: _gameKey,
        assetPath: 'game/game-tech/dist/index.html',
        onEvent: _handleEvent,
      ),
    );
  }
}
