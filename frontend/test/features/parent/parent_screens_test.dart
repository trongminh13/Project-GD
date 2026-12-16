import 'dart:convert';

import 'package:ashadeep/core/config/feature_flags.dart';
import 'package:ashadeep/core/network/api_client.dart';
import 'package:ashadeep/core/services/attendance_service.dart';
import 'package:ashadeep/core/services/auth_service.dart';
import 'package:ashadeep/core/services/leave_request_service.dart';
import 'package:ashadeep/core/services/marks_service.dart';
import 'package:ashadeep/core/theme/theme_manager.dart';
import 'package:ashadeep/features/parent/screens/parent_attendance_screen.dart';
import 'package:ashadeep/features/parent/screens/parent_dashboard_screen.dart';
import 'package:ashadeep/features/parent/screens/parent_leave_request_screen.dart';
import 'package:ashadeep/features/parent/screens/parent_marks_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

Widget _wrapWithApp(Widget child) {
  return ChangeNotifierProvider(
    create: (_) => ThemeManager(),
    child: MaterialApp(home: child),
  );
}

class _FakeParentAuthService extends AuthService {
  _FakeParentAuthService({super.client, super.isDemoMode});

  @override
  Future<String?> getToken() async => 'fake-parent-jwt';
}

ApiClient _createMockApiClient(MockClient mockClient) {
  final authService = _FakeParentAuthService(
    client: mockClient,
    isDemoMode: false,
  );
  return ApiClient.forTesting(client: mockClient, authService: authService);
}

void main() {
  late bool previousDemoFallback;

  setUp(() {
    previousDemoFallback = FeatureFlags.useDemoFallback;
    SharedPreferences.setMockInitialValues({
      'auth_token': 'fake-parent-jwt',
      'user_role': 'PARENT',
    });
  });

  tearDown(() {
    FeatureFlags.useDemoFallback = previousDemoFallback;
  });

  group('ParentDashboardScreen widget tests', () {
    testWidgets('hien thi danh sach nhieu con tu /students/my-wards', (
      tester,
    ) async {
      FeatureFlags.useDemoFallback = false;
      final mockClient = MockClient((request) async {
        if (request.url.path.endsWith('/students/my-wards')) {
          return http.Response(
            jsonEncode([
              {
                'id': 11,
                'name': 'Nguyen An',
                'admissionNumber': 'HS011',
                'schoolClass': {'grade': '5A1'},
              },
              {
                'id': 12,
                'name': 'Nguyen Binh',
                'admissionNumber': 'HS012',
                'schoolClass': {'grade': '2B3'},
              },
            ]),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }
        return http.Response('[]', 200);
      });

      await tester.pumpWidget(
        _wrapWithApp(
          ParentDashboardScreen(apiClient: _createMockApiClient(mockClient)),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Nguyen An'), findsOneWidget);
      expect(find.text('Nguyen Binh'), findsOneWidget);
      expect(find.text('Adm No: HS011 | Class 5A1'), findsOneWidget);
      expect(find.text('Adm No: HS012 | Class 2B3'), findsOneWidget);
    });
  });

  group('ParentLeaveRequestScreen widget tests', () {
    testWidgets('chan submit khi ly do rong va hien thong bao loi', (
      tester,
    ) async {
      FeatureFlags.useDemoFallback = false;
      var postCalled = false;
      final mockClient = MockClient((request) async {
        if (request.method == 'GET' &&
            request.url.path.endsWith('/leave-requests/my-requests')) {
          return http.Response('[]', 200);
        }
        if (request.method == 'POST') {
          postCalled = true;
        }
        return http.Response('{}', 200);
      });

      final service = LeaveRequestService.forTesting(
        apiClient: _createMockApiClient(mockClient),
      );

      await tester.pumpWidget(
        _wrapWithApp(
          ParentLeaveRequestScreen(
            studentId: 101,
            studentName: 'Tran Gia Bao',
            leaveRequestService: service,
          ),
        ),
      );
      await tester.pumpAndSettle();

      final submitBtn = find.text('Gửi đơn tới giáo viên');
      await tester.ensureVisible(submitBtn);
      await tester.tap(submitBtn);
      await tester.pump();

      expect(postCalled, isFalse);
      expect(find.text('Vui lòng nhập lý do xin nghỉ phép.'), findsOneWidget);
    });

    testWidgets('gui don hop le POST /leave-requests va tai lai lich su', (
      tester,
    ) async {
      FeatureFlags.useDemoFallback = false;
      var submitted = false;
      Map<String, dynamic>? capturedBody;

      final mockClient = MockClient((request) async {
        if (request.method == 'GET' &&
            request.url.path.endsWith('/leave-requests/my-requests')) {
          if (!submitted) {
            return http.Response('[]', 200);
          }
          return http.Response(
            jsonEncode([
              {
                'id': 501,
                'student': {'id': 101},
                'startDate': '2026-12-05',
                'endDate': '2026-12-05',
                'reason': 'Bé bị sốt cao',
                'status': 'PENDING',
              },
            ]),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }
        if (request.method == 'POST' &&
            request.url.path.endsWith('/leave-requests')) {
          submitted = true;
          capturedBody = jsonDecode(request.body) as Map<String, dynamic>;
          return http.Response(
            jsonEncode({'id': 501, 'status': 'PENDING'}),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }
        return http.Response('{}', 404);
      });

      final service = LeaveRequestService.forTesting(
        apiClient: _createMockApiClient(mockClient),
      );

      await tester.pumpWidget(
        _wrapWithApp(
          ParentLeaveRequestScreen(
            studentId: 101,
            studentName: 'Tran Gia Bao',
            leaveRequestService: service,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Chưa có đơn xin nghỉ phép nào.'), findsOneWidget);

      await tester.enterText(find.byType(TextField), 'Bé bị sốt cao');
      final submitBtn = find.text('Gửi đơn tới giáo viên');
      await tester.ensureVisible(submitBtn);
      await tester.tap(submitBtn);
      await tester.pumpAndSettle();

      expect(submitted, isTrue);
      expect(capturedBody?['studentId'], 101);
      expect(capturedBody?['reason'], 'Bé bị sốt cao');
      expect(
        find.text('Đã gửi đơn xin nghỉ phép thành công! Chờ giáo viên duyệt.'),
        findsOneWidget,
      );
      expect(find.text('Lý do: Bé bị sốt cao'), findsOneWidget);
      expect(find.text('Chờ duyệt'), findsOneWidget);
    });
  });

  group('ParentAttendanceScreen widget tests', () {
    testWidgets('hien thi thong ke dong PRESENT/ABSENT/LATE tu AttendanceService (khong hardcode Late)', (
      tester,
    ) async {
      FeatureFlags.useDemoFallback = false;
      final now = DateTime.now();
      final ym =
          '${now.year}-${now.month.toString().padLeft(2, '0')}';

      final mockClient = MockClient((request) async {
        if (request.url.path.endsWith('/attendance/student/42')) {
          return http.Response(
            jsonEncode([
              {'date': '$ym-01', 'status': 'PRESENT'},
              {'date': '$ym-02', 'status': 'PRESENT'},
              {'date': '$ym-03', 'status': 'PRESENT'},
              {'date': '$ym-04', 'status': 'ABSENT'},
            ]),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }
        return http.Response('[]', 200);
      });

      final service = AttendanceService.forTesting(
        apiClient: _createMockApiClient(mockClient),
      );

      await tester.pumpWidget(
        _wrapWithApp(
          ParentAttendanceScreen(studentId: '42', attendanceService: service),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('75%'), findsOneWidget);
      expect(find.text('Present'), findsAtLeastNWidgets(1));
      expect(find.text('Absent'), findsAtLeastNWidgets(1));
      expect(find.text('Late'), findsOneWidget);
      expect(find.text('3'), findsAtLeastNWidgets(1));
      expect(find.text('1'), findsAtLeastNWidgets(1));
      expect(find.text('0'), findsOneWidget);
    });

    testWidgets('dem dung so ngay LATE khi backend tra LATE va doc duoc RouteSettings arguments', (
      tester,
    ) async {
      FeatureFlags.useDemoFallback = false;
      final now = DateTime.now();
      final ym =
          '${now.year}-${now.month.toString().padLeft(2, '0')}';

      final mockClient = MockClient((request) async {
        if (request.url.path.endsWith('/attendance/student/77')) {
          return http.Response(
            jsonEncode([
              {'date': '$ym-01', 'status': 'PRESENT'},
              {'date': '$ym-02', 'status': 'LATE'},
              {'date': '$ym-03', 'status': 'LATE'},
            ]),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }
        return http.Response('[]', 200);
      });

      final service = AttendanceService.forTesting(
        apiClient: _createMockApiClient(mockClient),
      );

      await tester.pumpWidget(
        ChangeNotifierProvider(
          create: (_) => ThemeManager(),
          child: MaterialApp(
            onGenerateRoute: (_) => MaterialPageRoute(
              builder: (_) => ParentAttendanceScreen(attendanceService: service),
              settings: const RouteSettings(arguments: 77),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // 1 Present / (1 Present + 0 Absent + 2 Late) = 33%
      expect(find.text('33%'), findsOneWidget);
      expect(find.text('2'), findsAtLeastNWidgets(1));
      expect(find.text('0'), findsOneWidget);
      expect(find.text('Late'), findsAtLeastNWidgets(2));
    });
  });

  group('ParentMarksScreen widget tests', () {
    testWidgets('hien loi khi studentId bi null', (tester) async {
      await tester.pumpWidget(_wrapWithApp(const ParentMarksScreen()));
      await tester.pumpAndSettle();

      expect(find.text('Không xác định được học sinh.'), findsOneWidget);
    });

    testWidgets('hien thi hoc ba va chuyen tab hoc ky', (tester) async {
      FeatureFlags.useDemoFallback = false;
      final mockClient = MockClient((request) async {
        if (request.url.path.endsWith('/marks/student/42/markbook')) {
          return http.Response(
            jsonEncode({
              'studentId': 42,
              'studentName': 'Le Hoang Nam',
              'studentAdmissionNumber': 'HS042',
              'academicYear': '2026-2027',
              'educationLevel': 'SECONDARY',
              'educationLevelDisplayName': 'THCS',
              'className': '7A2',
              'schoolName': 'THCS Dai Viet',
              'overallAvg': 8.6,
              'overallClassification': 'Giỏi',
              'conduct': 'Tốt',
              'honorTitle': 'Học sinh Giỏi',
              'subjects': [
                {
                  'subjectId': 1,
                  'subjectName': 'Toán',
                  'semester1': {
                    'semester': 1,
                    'txScores': [8.0, 9.0],
                    'gkScore': 8.5,
                    'ckScore': 9.0,
                    'avg': 8.7,
                  },
                  'semester2': {
                    'semester': 2,
                    'txScores': [8.5, 9.0],
                    'gkScore': 8.5,
                    'ckScore': 8.5,
                    'avg': 8.6,
                  },
                  'yearAvg': 8.6,
                  'academicClassification': 'Giỏi',
                },
              ],
            }),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }
        return http.Response('{}', 404);
      });

      final service = MarksService.forTesting(
        apiClient: _createMockApiClient(mockClient),
      );

      await tester.pumpWidget(
        _wrapWithApp(
          ParentMarksScreen(studentId: '42', marksService: service),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Học bạ – 2026-2027'), findsOneWidget);
      expect(find.text('Toán'), findsOneWidget);
      expect(find.text('Học kỳ I'), findsOneWidget);
      expect(find.text('Học kỳ II'), findsOneWidget);
      expect(find.text('Cả năm'), findsOneWidget);

      // Mặc định ở Cả năm -> hiển thị đủ cột HK1, HK2 và DTB Năm
      expect(find.text('TX\nHK1'), findsOneWidget);
      expect(find.text('TX\nHK2'), findsOneWidget);
      expect(find.text('DTB\nNăm'), findsOneWidget);

      // Chuyển sang Học kỳ I -> chỉ còn cột HK1
      await tester.tap(find.text('Học kỳ I'));
      await tester.pumpAndSettle();
      expect(find.text('TX\nHK1'), findsOneWidget);
      expect(find.text('TX\nHK2'), findsNothing);
      expect(find.text('DTB\nNăm'), findsNothing);

      // Chuyển sang Học kỳ II -> chỉ còn cột HK2
      await tester.tap(find.text('Học kỳ II'));
      await tester.pumpAndSettle();
      expect(find.text('TX\nHK2'), findsOneWidget);
      expect(find.text('TX\nHK1'), findsNothing);
      expect(find.text('DTB\nNăm'), findsNothing);

      // Quay lại Cả năm -> hiển thị đủ cả 2 học kỳ
      await tester.tap(find.text('Cả năm'));
      await tester.pumpAndSettle();
      expect(find.text('TX\nHK1'), findsOneWidget);
      expect(find.text('TX\nHK2'), findsOneWidget);
      expect(find.text('DTB\nNăm'), findsOneWidget);

      expect(find.text('Xem & In Phiếu Báo Điểm Khổ A4'), findsOneWidget);
    });
  });
}
