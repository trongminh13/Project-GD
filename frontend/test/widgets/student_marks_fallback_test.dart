import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:ashadeep/core/config/feature_flags.dart';
import 'package:ashadeep/core/network/api_client.dart';
import 'package:ashadeep/core/services/auth_service.dart';
import 'package:ashadeep/core/services/student_portal_service.dart';
import 'package:ashadeep/features/student/screens/student_dashboard_screen.dart';

const _jsonHeaders = {'content-type': 'application/json; charset=utf-8'};

/// Giả lập backend: mọi endpoint trả rỗng, riêng markbook trả theo tham số.
void _useMockBackend({required String markbookBody, int markbookStatus = 200}) {
  final client = MockClient((request) async {
    final path = request.url.path;
    if (path.endsWith('/student-portal/markbook')) {
      return http.Response(markbookBody, markbookStatus, headers: _jsonHeaders);
    }
    if (path.endsWith('/student-portal/profile')) {
      return http.Response('{}', 200, headers: _jsonHeaders);
    }
    return http.Response('[]', 200, headers: _jsonHeaders);
  });
  StudentPortalService(apiClient: ApiClient.forTesting(client: client));
}

Future<void> _openMarksTab(WidgetTester tester) async {
  tester.view.physicalSize = const Size(600, 1400);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  await tester.pumpWidget(const MaterialApp(home: StudentDashboardScreen()));
  await tester.pumpAndSettle();
  await tester.tap(find.byIcon(Icons.analytics_outlined));
  await tester.pumpAndSettle();
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    AuthService.currentSessionUser = {'token': 'fake_jwt_token'};
    FeatureFlags.useDemoFallback = false;
  });

  tearDown(() {
    FeatureFlags.useDemoFallback = true;
    AuthService.currentSessionUser = null;
  });

  testWidgets(
    'không có học bạ thật thì giữ lưới sổ điểm với dữ liệu rỗng, không mock',
    (tester) async {
      _useMockBackend(markbookBody: 'null');

      await _openMarksTab(tester);

      expect(find.textContaining('Chưa có dữ liệu học bạ'), findsOneWidget);
      expect(find.text('Không thể tải học bạ'), findsNothing);
      expect(find.textContaining('Điểm trung bình'), findsWidgets);
      expect(find.text('Toán học'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('request học bạ lỗi thì hiển thị error state riêng', (
    tester,
  ) async {
    _useMockBackend(markbookBody: '{"message":"boom"}', markbookStatus: 500);

    await _openMarksTab(tester);

    expect(find.text('Không thể tải học bạ'), findsOneWidget);
    expect(find.text('Thử lại'), findsOneWidget);
    expect(find.text('Chưa có dữ liệu học bạ'), findsNothing);
    expect(find.textContaining('Điểm trung bình'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('chế độ demo vẫn nạp học bạ mô phỏng', (tester) async {
    FeatureFlags.useDemoFallback = true;
    _useMockBackend(markbookBody: 'null');

    await _openMarksTab(tester);

    expect(find.textContaining('Điểm trung bình'), findsOneWidget);
    expect(find.text('Chưa có dữ liệu học bạ'), findsNothing);
    expect(find.text('Không thể tải học bạ'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('drawer không hiển thị tên GVCN giả', (tester) async {
    _useMockBackend(markbookBody: 'null');

    tester.view.physicalSize = const Size(600, 1400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const MaterialApp(home: StudentDashboardScreen()));
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.menu).first);
    await tester.pumpAndSettle();

    expect(find.textContaining('Cô Lê Thu Hà'), findsNothing);
    expect(find.textContaining('GVCN'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
