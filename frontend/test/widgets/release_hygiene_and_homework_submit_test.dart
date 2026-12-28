import 'dart:convert';

import 'package:ashadeep/core/config/feature_flags.dart';
import 'package:ashadeep/core/network/api_client.dart';
import 'package:ashadeep/core/services/auth_service.dart';
import 'package:ashadeep/core/services/homework_service.dart';
import 'package:ashadeep/core/theme/theme_manager.dart';
import 'package:ashadeep/features/auth/screens/login_screen.dart';
import 'package:ashadeep/features/student/screens/student_homework_result_screen.dart';
import 'package:ashadeep/features/student/screens/student_take_homework_screen.dart';
import 'package:ashadeep/features/student/widgets/sheets/student_more_sheet.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeStudentAuthService extends AuthService {
  _FakeStudentAuthService({super.client, super.isDemoMode});

  @override
  Future<String?> getToken() async => 'fake-student-jwt';
}

HomeworkService _createTestHomeworkService(
  MockClient mockClient, {
  bool bindSingletonForNavigation = false,
}) {
  final authService = _FakeStudentAuthService(
    client: mockClient,
    isDemoMode: false,
  );
  final apiClient = ApiClient.forTesting(
    client: mockClient,
    authService: authService,
    baseUrl: 'http://localhost:8080/api',
  );
  if (bindSingletonForNavigation) {
    HomeworkService(apiClient: apiClient);
    addTearDown(() => HomeworkService(apiClient: ApiClient.instance));
  }
  return HomeworkService.forTesting(apiClient);
}

/// Dữ liệu bài làm THẬT từ backend (submissionId = 250 >= 100, KHÔNG có isMockData).
Map<String, dynamic> _buildRealBackendAssignmentPayload({
  int assignmentId = 55,
  int submissionId = 250,
}) {
  return {
    'assignmentId': assignmentId,
    'submissionId': submissionId,
    'homeworkTitle': 'Kiểm tra 15 phút: Đại số và Giải tích',
    'subjectName': 'Toán học',
    'totalPoints': 10.0,
    'submissionStatus': 'IN_PROGRESS',
    'questions': [
      {
        'id': 501,
        'content': 'Kết quả của phép tính 7 x 8 là bao nhiêu?',
        'questionType': 'SINGLE_CHOICE',
        'points': 4.0,
        'options': [
          {'id': 5011, 'content': '54'},
          {'id': 5012, 'content': '56'},
        ],
      },
      {
        'id': 502,
        'content': 'Trình bày lời giải chi tiết bài toán tự luận:',
        'questionType': 'ESSAY',
        'points': 6.0,
        'options': <Map<String, dynamic>>[],
      },
    ],
    'savedAnswers': <Map<String, dynamic>>[],
  };
}

Widget _wrapWithProviders(Widget home) {
  return ChangeNotifierProvider(
    create: (_) => ThemeManager(),
    child: MaterialApp(home: home),
  );
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FeatureFlags.reset();
  });

  tearDown(() {
    FeatureFlags.reset();
  });

  group('Release Hygiene — Khóa UI Demo trên bản Production Release', () {
    testWidgets(
      'LoginScreen ẩn hoàn toàn thanh chip Demo trên Mobile & Desktop Modal khi canShowDemoControls=false',
      (tester) async {
        FeatureFlags.setDemoControlsOverrideForTesting(false);

        // 1. Mobile viewport (360x780)
        tester.view.physicalSize = const Size(360, 780);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        await tester.pumpWidget(_wrapWithProviders(const LoginScreen()));
        await tester.pumpAndSettle();

        expect(
          find.text('Chạm để điền nhanh tài khoản Demo:'),
          findsNothing,
        );
        expect(find.text('(student01)'), findsNothing);
        expect(find.text('(T001)'), findsNothing);
        expect(find.text('(admin)'), findsNothing);

        // 2. Desktop viewport (1440x900) -> mở Modal Đăng nhập
        tester.view.physicalSize = const Size(1440, 900);
        await tester.pumpWidget(_wrapWithProviders(const LoginScreen()));
        await tester.pumpAndSettle();

        await tester.tap(find.text('ĐĂNG NHẬP'));
        await tester.pumpAndSettle();

        expect(find.text('Đăng nhập'), findsNWidgets(2));
        expect(
          find.text('Chạm để điền nhanh tài khoản Demo:'),
          findsNothing,
        );
        expect(find.text('(student01)'), findsNothing);
        expect(find.text('(admin)'), findsNothing);
      },
    );

    testWidgets(
      'showStudentMoreBottomSheet ẩn công tắc Demo Mode khi canShowDemoControls=false và hiện lại khi =true',
      (tester) async {
        FeatureFlags.setDemoControlsOverrideForTesting(false);

        await tester.pumpWidget(
          _wrapWithProviders(
            Builder(
              builder: (ctx) => Scaffold(
                body: Center(
                  child: ElevatedButton(
                    onPressed: () {
                      showStudentMoreBottomSheet(
                        context: ctx,
                        profile: const {'name': 'Nguyễn Minh Anh'},
                        onSwitchTab: (_) {},
                        onOpenThemeSheet: () {},
                        onOpenAttendanceSheet: () {},
                        onReloadData: () {},
                        onLogout: () {},
                      );
                    },
                    child: const Text('Mở tiện ích'),
                  ),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Mở tiện ích'));
        await tester.pumpAndSettle();

        expect(find.text('Tiện ích học sinh'), findsOneWidget);
        expect(find.text('Bảng điểm & Kết quả học tập'), findsOneWidget);
        expect(
          find.text('Chế độ Dữ liệu Demo (Demo Mode)'),
          findsNothing,
        );

        // Đóng sheet và kiểm tra chế độ Debug / Demo
        await tester.tap(find.byTooltip('Đóng'));
        await tester.pumpAndSettle();

        FeatureFlags.setDemoControlsOverrideForTesting(true);
        await tester.tap(find.text('Mở tiện ích'));
        await tester.pumpAndSettle();

        expect(
          find.text('Chế độ Dữ liệu Demo (Demo Mode)'),
          findsOneWidget,
        );
      },
    );
  });

  group('StudentTakeHomeworkScreen — Chống mất dữ liệu nộp bài thật', () {
    testWidgets(
      'Bài làm thật có submissionId=250 (>=100) gặp lỗi mạng khi nộp: KHÔNG báo thành công giả, giữ nguyên 100% đáp án & sao lưu cục bộ',
      (tester) async {
        tester.view.physicalSize = const Size(900, 1400);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        // Kể cả khi useDemoFallback đang true (ví dụ chạy debug), bản ghi thật từ DB
        // tuyệt đối không được giả lập nộp thành công khi rớt mạng!
        FeatureFlags.useDemoFallback = true;

        final mockClient = MockClient((request) async {
          throw http.ClientException('Connection refused', request.url);
        });
        final hwService = _createTestHomeworkService(mockClient);

        const essayAnswer =
            'Lời giải chi tiết của em: Áp dụng hằng đẳng thức ta có kết quả x = 7.';

        await tester.pumpWidget(
          _wrapWithProviders(
            StudentTakeHomeworkScreen(
              assignmentId: 55,
              initialData: _buildRealBackendAssignmentPayload(
                assignmentId: 55,
                submissionId: 250,
              ),
              homeworkService: hwService,
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Chọn đáp án trắc nghiệm '56' và gõ bài tự luận
        await tester.tap(find.text('56'));
        await tester.pump();
        await tester.enterText(find.byType(TextFormField), essayAnswer);
        await tester.pump();

        expect(find.text('Tiến độ: 2/2 câu'), findsOneWidget);

        // Bấm Nộp bài -> Xác nhận Nộp bài ngay
        await tester.tap(find.text('Nộp bài'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Nộp bài ngay'));
        await tester.pumpAndSettle();

        // 1. KHÔNG chuyển sang màn kết quả, vẫn ở nguyên màn làm bài
        expect(find.byType(StudentHomeworkResultScreen), findsNothing);
        expect(find.byType(StudentTakeHomeworkScreen), findsOneWidget);

        // 2. Hiển thị thông báo lỗi kết nối thật và cờ 'Chưa đồng bộ máy chủ'
        expect(
          find.textContaining('Không thể kết nối đến máy chủ'),
          findsOneWidget,
        );
        expect(find.text('Chưa đồng bộ máy chủ'), findsOneWidget);

        // 3. Toàn bộ câu trả lời trên màn hình còn nguyên vẹn
        expect(find.text('Tiến độ: 2/2 câu'), findsOneWidget);
        expect(find.text(essayAnswer), findsOneWidget);

        // 4. Đã sao lưu dự phòng xuống SharedPreferences theo submissionId=250
        final prefs = await SharedPreferences.getInstance();
        final backupRaw = prefs.getString('hw_draft_backup_sub_250');
        expect(backupRaw, isNotNull);
        expect(backupRaw, contains(essayAnswer));
        expect(backupRaw, contains('5012'));
      },
    );

    testWidgets(
      'Lỗi nghiệp vụ HTTP 400 (quá hạn nộp) hiển thị đúng message máy chủ; thử nộp lại khi server trả 200 OK thì thành công và xóa backup',
      (tester) async {
        tester.view.physicalSize = const Size(900, 1400);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        bool allowSuccess = false;
        final mockClient = MockClient((request) async {
          if (request.url.path.endsWith('/submissions/250/submit')) {
            if (!allowSuccess) {
              return http.Response.bytes(
                utf8.encode(
                  jsonEncode({
                    'message':
                        'Đã quá thời hạn nộp bài tập và không cho phép nộp muộn.',
                  }),
                ),
                400,
                headers: {'content-type': 'application/json; charset=utf-8'},
              );
            }
            return http.Response.bytes(
              utf8.encode(
                jsonEncode({
                  'id': 250,
                  'status': 'SUBMITTED',
                  'autoScore': 4.0,
                }),
              ),
              200,
              headers: {'content-type': 'application/json; charset=utf-8'},
            );
          }

          if (request.url.path.endsWith('/homework/55/take')) {
            return http.Response.bytes(
              utf8.encode(
                jsonEncode({
                  ..._buildRealBackendAssignmentPayload(
                    assignmentId: 55,
                    submissionId: 250,
                  ),
                  'submissionStatus': 'SUBMITTED',
                  'autoScore': 4.0,
                }),
              ),
              200,
              headers: {'content-type': 'application/json; charset=utf-8'},
            );
          }

          return http.Response('{}', 404);
        });

        // StudentHomeworkResultScreen chưa có DI constructor nên gắn tạm singleton riêng cho test này
        // (tự khôi phục ApiClient.instance qua addTearDown).
        final hwService = _createTestHomeworkService(
          mockClient,
          bindSingletonForNavigation: true,
        );

        await tester.pumpWidget(
          _wrapWithProviders(
            StudentTakeHomeworkScreen(
              assignmentId: 55,
              initialData: _buildRealBackendAssignmentPayload(
                assignmentId: 55,
                submissionId: 250,
              ),
              homeworkService: hwService,
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('56'));
        await tester.enterText(
          find.byType(TextFormField),
          'Bài giải lần 1 trước khi gia hạn.',
        );
        await tester.pump();

        // Lần 1: Server từ chối HTTP 400
        await tester.tap(find.text('Nộp bài'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Nộp bài ngay'));
        await tester.pumpAndSettle();

        expect(find.byType(StudentHomeworkResultScreen), findsNothing);
        expect(
          find.text('Đã quá thời hạn nộp bài tập và không cho phép nộp muộn.'),
          findsOneWidget,
        );
        expect(
          find.text('Bài giải lần 1 trước khi gia hạn.'),
          findsOneWidget,
        );

        // Ẩn snackbar cũ rồi nộp lại lần 2 khi giáo viên đã mở lại hạn (HTTP 200)
        ScaffoldMessenger.of(
          tester.element(find.byType(StudentTakeHomeworkScreen)),
        ).clearSnackBars();
        await tester.pumpAndSettle();

        allowSuccess = true;
        await tester.tap(find.text('Nộp bài'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Nộp bài ngay'));
        await tester.pumpAndSettle();

        expect(find.byType(StudentHomeworkResultScreen), findsOneWidget);
        final prefs = await SharedPreferences.getInstance();
        expect(prefs.getString('hw_draft_backup_sub_250'), isNull);
      },
    );

    testWidgets(
      'HTTP 401 hết phiên khi nộp bài: hiện Dialog hết phiên + tự khôi phục toàn bộ đáp án từ SharedPreferences khi mở lại bài',
      (tester) async {
        tester.view.physicalSize = const Size(900, 1400);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final mockClient = MockClient((request) async {
          return http.Response.bytes(
            utf8.encode(jsonEncode({'message': 'JWT expired'})),
            401,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        });
        final hwService = _createTestHomeworkService(mockClient);

        const essayBefore401 =
            'Đoạn văn nghị luận 200 chữ học sinh viết suốt 25 phút trước khi hết hạn JWT.';

        await tester.pumpWidget(
          _wrapWithProviders(
            StudentTakeHomeworkScreen(
              assignmentId: 55,
              initialData: _buildRealBackendAssignmentPayload(
                assignmentId: 55,
                submissionId: 250,
              ),
              homeworkService: hwService,
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('56'));
        await tester.enterText(find.byType(TextFormField), essayBefore401);
        await tester.pump();

        await tester.tap(find.text('Nộp bài'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Nộp bài ngay'));
        await tester.pumpAndSettle();

        // Hiện đúng hộp thoại hết phiên và không nhảy sang màn Kết quả giả
        expect(find.byKey(const Key('session_expired_dialog')), findsOneWidget);
        expect(find.byType(StudentHomeworkResultScreen), findsNothing);

        // Mô phỏng học sinh đăng nhập lại và mở lại bài tập (server chưa từng nhận được savedAnswers)
        await tester.pumpWidget(
          _wrapWithProviders(
            StudentTakeHomeworkScreen(
              key: const ValueKey('reopened_homework_after_relogin'),
              assignmentId: 55,
              initialData: _buildRealBackendAssignmentPayload(
                assignmentId: 55,
                submissionId: 250,
              ),
              homeworkService: hwService,
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Cả câu trắc nghiệm lẫn đoạn văn tự luận đều được khôi phục nguyên vẹn!
        expect(find.text('Tiến độ: 2/2 câu'), findsOneWidget);
        expect(find.text(essayBefore401), findsOneWidget);
        expect(find.text('Chưa đồng bộ máy chủ'), findsOneWidget);
      },
    );

    testWidgets(
      'Lưu nháp thất bại (HTTP 500): không báo giả "Đã lưu HH:mm" xanh lá, hiển thị cảnh báo lưu tạm trên thiết bị',
      (tester) async {
        tester.view.physicalSize = const Size(900, 1400);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final mockClient = MockClient((request) async {
          return http.Response('Internal Server Error', 500);
        });
        final hwService = _createTestHomeworkService(mockClient);

        await tester.pumpWidget(
          _wrapWithProviders(
            StudentTakeHomeworkScreen(
              assignmentId: 55,
              initialData: _buildRealBackendAssignmentPayload(
                assignmentId: 55,
                submissionId: 250,
              ),
              homeworkService: hwService,
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.enterText(
          find.byType(TextFormField),
          'Nháp đang viết khi server bảo trì.',
        );
        await tester.pump();

        // Bấm nút Lưu nháp ở thanh dưới
        await tester.tap(find.widgetWithText(OutlinedButton, 'Lưu nháp'));
        await tester.pumpAndSettle();

        expect(find.text('Đã lưu nháp câu trả lời.'), findsNothing);
        expect(
          find.text(
            'Chưa kết nối được máy chủ. Đã lưu tạm bản làm trên thiết bị.',
          ),
          findsOneWidget,
        );
        expect(find.text('Chưa đồng bộ máy chủ'), findsOneWidget);
        expect(find.byIcon(Icons.check_circle_outline), findsNothing);
        expect(
          find.textContaining(RegExp(r'^Đã lưu \d{2}:\d{2}$')),
          findsNothing,
        );
      },
    );
  });
}
