import 'dart:async';
import 'dart:convert';

import 'package:ashadeep/core/services/auth_service.dart';
import 'package:ashadeep/features/auth/screens/login_screen.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  setUp(() {
    FlutterSecureStorage.setMockInitialValues({});
  });

  testWidgets(
    'Enter on username focuses password, Enter on password submits once even when loading',
    (tester) async {
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;

      var loginRequests = 0;
      final responseGate = Completer<http.Response>();
      final mockClient = MockClient((request) async {
        if (request.url.path.endsWith('/auth/signin')) {
          loginRequests += 1;
          return responseGate.future;
        }
        return http.Response('', 200);
      });
      final authService = AuthService(client: mockClient, isDemoMode: false);

      await tester.pumpWidget(
        MaterialApp(
          home: LoginScreen(authService: authService),
        ),
      );
      await tester.pump();

      final idField = find.byWidgetPredicate(
        (w) => w is TextField && w.textInputAction == TextInputAction.next,
      );
      final pwField = find.byWidgetPredicate(
        (w) => w is TextField && w.textInputAction == TextInputAction.done,
      );
      expect(idField, findsOneWidget);
      expect(pwField, findsOneWidget);

      await tester.enterText(idField, 'student01');
      await tester.testTextInput.receiveAction(TextInputAction.next);
      await tester.pump();

      final pwFocusNode = tester.widget<TextField>(pwField).focusNode;
      expect(pwFocusNode, isNotNull);
      expect(pwFocusNode!.hasFocus, isTrue);

      await tester.enterText(pwField, 'wrong-password');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();

      expect(loginRequests, 1);

      // Submit again while request is still in-flight: must be ignored by _isLoading guard.
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();
      expect(loginRequests, 1);

      // Verify Login button wraps a standard ElevatedButton (supports keyboard Enter/Space).
      expect(find.byType(ElevatedButton), findsOneWidget);

      // Release pending request cleanly so no timer remains active.
      responseGate.complete(
        http.Response.bytes(
          utf8.encode(
            jsonEncode({'message': 'Tên đăng nhập hoặc mật khẩu không chính xác.'}),
          ),
          401,
          headers: {'content-type': 'application/json; charset=utf-8'},
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
    },
  );
}
