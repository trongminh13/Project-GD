import 'dart:convert';

import 'package:ashadeep/core/network/api_client.dart';
import 'package:ashadeep/core/services/auth_service.dart';
import 'package:ashadeep/core/services/game_progress_service.dart';
import 'package:ashadeep/core/services/support_lead_service.dart';
import 'package:ashadeep/core/services/textbook_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeAuthService extends AuthService {
  _FakeAuthService({super.client, super.isDemoMode});

  @override
  Future<String?> getToken() async => 'fake-jwt-token';
}

void main() {
  group('New Domain Services (Textbook, SupportLead, GameProgress)', () {
    test('Demo mode safely falls back without network calls', () async {
      final textbookService = TextbookService.forTesting(forceDemoMode: true);
      final supportService = SupportLeadService.forTesting(forceDemoMode: true);
      final gameService = GameProgressService.forTesting(forceDemoMode: true);

      expect(await textbookService.getStudentTextbooks(), isEmpty);
      expect(
        await supportService.submitConsultation(
          fullName: 'Nguyen Van A',
          phone: '0912345678',
        ),
        isTrue,
      );
      expect(
        await supportService.subscribeNewsletter(email: 'phuhuynh@test.vn'),
        isTrue,
      );
      expect(await gameService.getSummary(), isNull);
    });

    test('Live API mode calls expected endpoints and parses responses', () async {
      SharedPreferences.setMockInitialValues({});
      final recordedRequests = <String>[];
      final mockClient = MockClient((request) async {
        recordedRequests.add('${request.method} ${request.url.path}');
        if (request.method == 'GET' && request.url.path == '/api/student/textbooks') {
          return http.Response(
            jsonEncode([
              {'id': 1, 'title': 'SGK Toán 1', 'gradeLevel': 1, 'currentPage': 5}
            ]),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }
        if (request.method == 'POST' && request.url.path == '/api/public/consultations') {
          return http.Response(jsonEncode({'id': 10, 'status': 'NEW'}), 201);
        }
        if (request.method == 'POST' && request.url.path == '/api/student/games/scores') {
          return http.Response(
            jsonEncode({
              'id': 3,
              'gameCode': 'MATH_SPRINT',
              'score': 100,
              'newlyAwardedBadges': [
                {'badgeCode': 'FIRST_GAME', 'title': 'Khởi động trí tuệ'}
              ],
            }),
            201,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }
        return http.Response('{}', 200);
      });

      final apiClient = ApiClient.forTesting(
        client: mockClient,
        authService: _FakeAuthService(client: mockClient, isDemoMode: false),
      );

      final textbookService = TextbookService.forTesting(
        apiClient: apiClient,
        forceDemoMode: false,
      );
      final supportService = SupportLeadService.forTesting(
        apiClient: apiClient,
        forceDemoMode: false,
      );
      final gameService = GameProgressService.forTesting(
        apiClient: apiClient,
        forceDemoMode: false,
      );

      final books = await textbookService.getStudentTextbooks(gradeLevel: 1);
      expect(books, hasLength(1));
      expect(books.first['currentPage'], 5);

      await textbookService.updateReadingProgress(1, 12);
      final consultOk = await supportService.submitConsultation(
        fullName: 'Phu Huynh',
        phone: '0912345678',
      );
      expect(consultOk, isTrue);

      final gameResult = await gameService.submitScore(
        gameCode: 'MATH_SPRINT',
        score: 100,
        maxScore: 100,
      );
      expect(gameResult?['score'], 100);
      expect((gameResult?['newlyAwardedBadges'] as List), hasLength(1));

      expect(
        recordedRequests,
        containsAll([
          'GET /api/student/textbooks',
          'PUT /api/student/textbooks/1/progress',
          'POST /api/public/consultations',
          'POST /api/student/games/scores',
        ]),
      );
    });
  });
}
