import 'dart:convert';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ashadeep/core/config/feature_flags.dart';
import 'package:ashadeep/core/services/auth_service.dart';
import 'package:ashadeep/core/theme/theme_manager.dart';
import 'package:ashadeep/features/parent/screens/parent_dashboard_screen.dart';
import 'package:ashadeep/features/auth/screens/login_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    AuthService.currentSessionUser = null;
    FlutterSecureStorage.setMockInitialValues({});
    SharedPreferences.setMockInitialValues({});
  });

  group('Flutter CRITICAL Security Fixes', () {
    test('AuthService.login strips token from SharedPreferences user_data', () async {
      final mockClient = MockClient((request) async {
        return http.Response(
          jsonEncode({
            'id': 10,
            'username': 'student_real',
            'name': 'Nguyen Van A',
            'roles': ['ROLE_STUDENT'],
            'token': 'real_jwt_secret_123',
            'mustChangePassword': false,
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      });

      final authService = AuthService(client: mockClient, isDemoMode: false);
      final res = await authService.login('student_real', 'Pass@1234');

      expect(res['success'], isTrue);
      expect(await authService.getToken(), equals('real_jwt_secret_123'));

      final prefs = await SharedPreferences.getInstance();
      final rawUser = prefs.getString('user_data');
      expect(rawUser, isNotNull);
      final userMap = jsonDecode(rawUser!) as Map<String, dynamic>;
      expect(userMap.containsKey('token'), isFalse);
      expect(rawUser, isNot(contains('real_jwt_secret_123')));
    });

    test('AuthService demo login strips token from SharedPreferences user_data', () async {
      final authService = AuthService(isDemoMode: true);
      final res = await authService.login('student01', 'student123');

      expect(res['success'], isTrue);
      final prefs = await SharedPreferences.getInstance();
      final rawUser = prefs.getString('user_data');
      expect(rawUser, isNotNull);
      final userMap = jsonDecode(rawUser!) as Map<String, dynamic>;
      expect(userMap.containsKey('token'), isFalse);
    });

    test('AuthService.getToken NEVER falls back to SharedPreferences plaintext token', () async {
      SharedPreferences.setMockInitialValues({
        'user_data': jsonEncode({
          'id': 99,
          'username': 'legacy',
          'roles': ['ROLE_PARENT'],
          'token': 'leaked_plaintext_token',
        }),
      });

      final token = await AuthService().getToken();
      expect(token, isNull);
    });

    testWidgets('ParentDashboardScreen logout clears AuthService session and navigates to LoginScreen', (
      tester,
    ) async {
      FeatureFlags.useDemoFallback = true;
      FlutterSecureStorage.setMockInitialValues({'jwt_token': 'mock_jwt_parent'});
      SharedPreferences.setMockInitialValues({
        'user_data': jsonEncode({
          'id': 5,
          'username': 'Phụ huynh Demo',
          'roles': ['ROLE_PARENT'],
        }),
      });
      AuthService.currentSessionUser = {
        'id': 5,
        'username': 'Phụ huynh Demo',
        'roles': ['ROLE_PARENT'],
        'token': 'mock_jwt_parent',
      };

      await tester.pumpWidget(
        ChangeNotifierProvider(
          create: (_) => ThemeManager(),
          child: const MaterialApp(home: ParentDashboardScreen()),
        ),
      );
      await tester.pumpAndSettle();

      // Tắt demo banner/panel ở LoginScreen đích để tránh lỗi overflow sẵn có trên màn hình hẹp của WidgetTester
      FeatureFlags.useDemoFallback = false;
      await tester.tap(find.byIcon(Icons.logout));
      await tester.pumpAndSettle();

      expect(find.byType(LoginScreen), findsOneWidget);
      expect(AuthService.currentSessionUser, isNull);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('user_data'), isNull);
    });
  });
}
