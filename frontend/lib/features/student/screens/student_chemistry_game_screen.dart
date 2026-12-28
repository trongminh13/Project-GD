import 'package:ashadeep/core/services/game_progress_service.dart';
import 'package:ashadeep/core/widgets/spokes_spinner.dart';
import 'package:ashadeep/tech_lab_game_view.dart';
import 'package:material_ui/material_ui.dart';

class StudentChemistryGameScreen extends StatefulWidget {
  final bool showAppBar;

  const StudentChemistryGameScreen({super.key, this.showAppBar = true});

  @override
  State<StudentChemistryGameScreen> createState() =>
      _StudentChemistryGameScreenState();
}

class _StudentChemistryGameScreenState
    extends State<StudentChemistryGameScreen> {
  final GlobalKey<TechLabGameViewState> _gameKey =
      GlobalKey<TechLabGameViewState>();
  bool _isLoading = true;
  bool _submittedCurrentRun = false;
  String? _loadError;

  void _handleEvent(Map<String, dynamic> payload) {
    final type = payload['type'];
    if (type == 'reset') {
      _submittedCurrentRun = false;
      return;
    }

    final score = payload['score'];
    if (score is int && score >= 0 && !_submittedCurrentRun) {
      if (type == 'lessonComplete' || type == null) {
        _submittedCurrentRun = true;
        GameProgressService().submitScore(
          gameCode: (payload['gameCode'] as String?) ?? 'chemistry',
          subjectName: 'Hóa học',
          score: score,
          maxScore: payload['maxScore'] as int?,
          durationSeconds: payload['durationSeconds'] as int?,
        );
      }
    }
  }

  void _handleLoadingChanged(bool loading) {
    if (!mounted) return;
    setState(() => _isLoading = loading);
  }

  void _handleLoadError(String message) {
    if (!mounted) return;
    setState(() {
      _isLoading = false;
      _loadError = message;
    });
  }

  Future<void> _retry() async {
    setState(() {
      _loadError = null;
      _isLoading = true;
    });
    await _gameKey.currentState?.reload();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xFFAFC8E8),
    appBar: widget.showAppBar
        ? AppBar(
            title: const Text(
              'Phòng thí nghiệm 3D',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            backgroundColor: const Color(0xFFAFC8E8),
            foregroundColor: const Color(0xFF16223D),
          )
        : null,
    body: Stack(
      fit: StackFit.expand,
      children: [
        TechLabGameView(
          key: _gameKey,
          webViewKey: const Key('student_chemistry_3d_webview'),
          assetPath: 'assets/games/chemistry-lab/index.html',
          extraChannels: const ['GameResult'],
          backgroundColor: const Color(0xFFAFC8E8),
          onEvent: _handleEvent,
          onLoadingChanged: _handleLoadingChanged,
          onLoadError: _handleLoadError,
        ),
        if (_isLoading)
          const ColoredBox(
            color: Color(0xFFAFC8E8),
            child: Center(
              child: SpokesSpinner(
                size: 32,
                color: Color(0xFF2457C5),
              ),
            ),
          ),
        if (_loadError != null)
          ColoredBox(
            color: const Color(0xFFAFC8E8),
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.cloud_off_outlined,
                      size: 42,
                      color: Color(0xFFB42318),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      _loadError!,
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Color(0xFF16223D)),
                    ),
                    const SizedBox(height: 14),
                    OutlinedButton.icon(
                      onPressed: _retry,
                      icon: const Icon(Icons.refresh),
                      label: const Text('Thử tải lại'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFF16223D),
                        side: const BorderSide(color: Color(0xFF2457C5)),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    ),
  );
}
