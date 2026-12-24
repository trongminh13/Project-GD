import 'dart:convert';

import 'package:ashadeep/core/network/api_client.dart';
import 'package:ashadeep/core/services/auth_service.dart';
import 'package:ashadeep/core/services/game_progress_service.dart';
import 'package:ashadeep/features/student/screens/student_music_rhythm_game_screen.dart';
import 'package:ashadeep/features/student/widgets/games/music_rhythm_game_view.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/fake_webview_platform.dart';

class _FakeAuthService extends AuthService {
  _FakeAuthService({super.client, super.isDemoMode});

  @override
  Future<String?> getToken() async => 'fake-student-jwt';
}

void main() {
  group('GameProgressService.submitRhythmAttempt', () {
    test('gửi điểm game music_rhythm qua endpoint hiện có khi không ở demo mode', () async {
      Map<String, dynamic>? sentBody;
      String? sentPath;

      final mockClient = MockClient((request) async {
        sentPath = request.url.path;
        sentBody = jsonDecode(request.body) as Map<String, dynamic>;
        return http.Response(
          jsonEncode({'id': 1, 'gameCode': 'music_rhythm', 'score': 900}),
          201,
          headers: {'content-type': 'application/json'},
        );
      });

      final apiClient = ApiClient.forTesting(
        client: mockClient,
        authService: _FakeAuthService(client: mockClient, isDemoMode: false),
        baseUrl: 'http://localhost:8080/api',
      );
      final service = GameProgressService.forTesting(
        apiClient: apiClient,
        forceDemoMode: false,
      );

      final res = await service.submitRhythmAttempt({
        'levelId': 'level_1_quarter_60',
        'score': 900,
        'maxScore': 1000,
        'accuracy': 92.5,
        'maxCombo': 10,
        'avgOffsetMs': -12.5,
        'durationSeconds': 24,
      });

      expect(sentPath, '/api/student/games/scores');
      expect(sentBody?['gameCode'], 'music_rhythm');
      expect(sentBody?['subjectName'], 'Âm nhạc');
      expect(sentBody?['score'], 900);
      expect(sentBody?['maxScore'], 1000);
      expect(sentBody?['durationSeconds'], 24);
      expect(res?['gameCode'], 'music_rhythm');
    });

    test('trả stub /api/games/rhythm/attempts khi ở demo mode', () async {
      final service = GameProgressService.forTesting(forceDemoMode: true);
      final res = await service.submitRhythmAttempt({
        'levelId': 'level_2_white_and_rest',
        'score': 700,
        'maxScore': 1100,
        'durationSeconds': 30,
      });

      expect(res?['stub'], true);
      expect(res?['endpoint'], '/api/games/rhythm/attempts');
    });
  });

  group('StudentMusicRhythmGameScreen', () {
    testWidgets(
      'nạp asset music-rhythm, xử lý haptic & gửi attemptComplete qua cầu nối',
      (tester) async {
        installFakeWebViewPlatform();
        debugDefaultTargetPlatformOverride = TargetPlatform.android;
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        String? sentPath;
        Map<String, dynamic>? sentBody;
        final mockClient = MockClient((request) async {
          sentPath = request.url.path;
          sentBody = jsonDecode(request.body) as Map<String, dynamic>;
          return http.Response(
            jsonEncode({'id': 10, 'gameCode': 'music_rhythm', 'score': 1140}),
            201,
            headers: {'content-type': 'application/json'},
          );
        });

        final apiClient = ApiClient.forTesting(
          client: mockClient,
          authService: _FakeAuthService(client: mockClient, isDemoMode: false),
          baseUrl: 'http://localhost:8080/api',
        );
        final service = GameProgressService.forTesting(
          apiClient: apiClient,
          forceDemoMode: false,
        );

        await tester.pumpWidget(
          MaterialApp(
            home: StudentMusicRhythmGameScreen(progressService: service),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          lastLoadedWebViewAsset,
          'assets/games/music-rhythm/index.html',
        );
        expect(find.text('Âm nhạc — Gõ nhịp'), findsOneWidget);

        final gameView = tester.widget<MusicRhythmGameView>(
          find.byType(MusicRhythmGameView),
        );

        // Giả lập các sự kiện haptic từ WebView (light/medium/success)
        gameView.onEvent?.call({'type': 'haptic', 'level': 'light'});
        gameView.onEvent?.call({'type': 'haptic', 'level': 'medium'});
        gameView.onEvent?.call({'type': 'haptic', 'level': 'success'});
        await tester.pump();
        expect(tester.takeException(), isNull);

        // Giả lập hoàn thành bài nhạc gửi attemptComplete
        gameView.onEvent?.call({
          'type': 'attemptComplete',
          'payload': {
            'levelId': 'level_1_quarter_60',
            'score': 1140,
            'maxScore': 1600,
            'accuracy': 90.0,
            'maxCombo': 12,
            'avgOffsetMs': -8.0,
            'durationSeconds': 22,
          },
        });
        await tester.pumpAndSettle();

        expect(sentPath, '/api/student/games/scores');
        expect(sentBody?['gameCode'], 'music_rhythm');
        expect(sentBody?['subjectName'], 'Âm nhạc');
        expect(sentBody?['score'], 1140);
        expect(sentBody?['maxScore'], 1600);
        debugDefaultTargetPlatformOverride = null;
      },
    );

    testWidgets(
      'xử lý message exit từ cầu nối để đóng màn hình game',
      (tester) async {
        installFakeWebViewPlatform();
        debugDefaultTargetPlatformOverride = TargetPlatform.android;
        tester.view.physicalSize = const Size(844, 390);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
          debugDefaultTargetPlatformOverride = null;
        });

        await tester.pumpWidget(
          MaterialApp(
            home: Builder(
              builder: (context) => Scaffold(
                body: ElevatedButton(
                  onPressed: () {
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const StudentMusicRhythmGameScreen(),
                      ),
                    );
                  },
                  child: const Text('Mở game'),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Mở game'));
        await tester.pumpAndSettle();
        expect(find.byType(StudentMusicRhythmGameScreen), findsOneWidget);

        final gameView = tester.widget<MusicRhythmGameView>(
          find.byType(MusicRhythmGameView),
        );
        gameView.onEvent?.call({'type': 'exit'});
        await tester.pumpAndSettle();

        expect(find.byType(StudentMusicRhythmGameScreen), findsNothing);
        expect(find.text('Mở game'), findsOneWidget);
        debugDefaultTargetPlatformOverride = null;
      },
    );
  });
}
