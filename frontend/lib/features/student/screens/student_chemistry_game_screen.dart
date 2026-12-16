import 'dart:convert';

import 'package:ashadeep/core/services/game_progress_service.dart';
import 'package:material_ui/material_ui.dart';
import 'package:webview_flutter/webview_flutter.dart';

class StudentChemistryGameScreen extends StatefulWidget {
  final bool showAppBar;

  const StudentChemistryGameScreen({super.key, this.showAppBar = true});

  @override
  State<StudentChemistryGameScreen> createState() =>
      _StudentChemistryGameScreenState();
}

class _StudentChemistryGameScreenState
    extends State<StudentChemistryGameScreen> {
  late final WebViewController _controller;
  bool _isLoading = true;
  String? _loadError;

  @override
  void initState() {
    super.initState();
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..addJavaScriptChannel(
        'GameResult',
        onMessageReceived: (message) {
          try {
            final payload = jsonDecode(message.message);
            if (payload is Map) {
              final score = payload['score'];
              if (score is int && score >= 0) {
                GameProgressService().submitScore(
                  gameCode: (payload['gameCode'] as String?) ?? 'chemistry',
                  subjectName: 'Hóa học',
                  score: score,
                  maxScore: payload['maxScore'] as int?,
                  durationSeconds: payload['durationSeconds'] as int?,
                );
              }
            }
          } catch (_) {}
        },
      )
      ..setBackgroundColor(const Color(0xff07131c))
      ..setNavigationDelegate(
        NavigationDelegate(
          onPageStarted: (_) {
            if (mounted) setState(() => _isLoading = true);
          },
          onPageFinished: (_) {
            if (mounted) setState(() => _isLoading = false);
          },
          onWebResourceError: (error) {
            if (error.isForMainFrame == true && mounted) {
              setState(() {
                _isLoading = false;
                _loadError = 'Không tải được trò chơi 3D.';
              });
            }
          },
        ),
      )
      ..loadFlutterAsset('assets/games/chemistry-mystery.html');
  }

  Future<void> _retry() async {
    setState(() {
      _loadError = null;
      _isLoading = true;
    });
    await _controller.reload();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xff07131c),
    appBar: widget.showAppBar
        ? AppBar(
            title: const Text(
              'Phòng thí nghiệm 3D',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            backgroundColor: const Color(0xff102b3b),
          )
        : null,
    body: Stack(
      fit: StackFit.expand,
      children: [
        WebViewWidget(
          key: const Key('student_chemistry_3d_webview'),
          controller: _controller,
        ),
        if (_isLoading)
          const ColoredBox(
            color: Color(0xff07131c),
            child: Center(
              child: CircularProgressIndicator(color: Color(0xff74e6d4)),
            ),
          ),
        if (_loadError != null)
          ColoredBox(
            color: const Color(0xff07131c),
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.cloud_off_outlined,
                      size: 42,
                      color: Color(0xffffc968),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      _loadError!,
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Colors.white),
                    ),
                    const SizedBox(height: 14),
                    OutlinedButton.icon(
                      onPressed: _retry,
                      icon: const Icon(Icons.refresh),
                      label: const Text('Thử tải lại'),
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
