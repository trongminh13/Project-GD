import 'dart:convert';
import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ashadeep/core/config/feature_flags.dart';
import 'package:ashadeep/core/widgets/portal_cutout_bottom_bar.dart';
import 'package:ashadeep/core/network/api_client.dart';
import 'package:ashadeep/core/services/auth_service.dart';
import 'package:ashadeep/core/services/homework_service.dart';
import 'package:ashadeep/core/services/marks_service.dart';
import 'package:ashadeep/core/services/teacher_portal_service.dart';
import 'package:ashadeep/core/theme/theme_manager.dart';
import 'package:ashadeep/features/teacher/screens/enter_marks_screen.dart';
import 'package:ashadeep/features/teacher/screens/teacher_create_homework_screen.dart';
import 'package:ashadeep/features/teacher/screens/teacher_dashboard_screen.dart';
import 'package:ashadeep/features/teacher/screens/teacher_grade_submission_screen.dart';
import 'package:ashadeep/features/teacher/widgets/teacher_dashboard_tabs.dart';
import 'package:ashadeep/core/models/assessment.dart';
import 'package:ashadeep/core/models/school_class.dart';
import 'package:ashadeep/core/models/student.dart';
import 'package:ashadeep/features/profile/screens/profile_screen.dart';
import 'package:ashadeep/features/student/screens/student_book_reader_screen.dart';
import 'package:ashadeep/features/teacher/screens/upload_marks_screen.dart';
import 'package:ashadeep/features/teacher/screens/teacher_homework_list_screen.dart';
import 'package:ashadeep/features/teacher/screens/teacher_leave_approval_screen.dart';
import 'package:ashadeep/features/teacher/screens/timetable_screen.dart';

class _FakeAuthService extends AuthService {
  @override
  Future<String?> getToken() async => 'fake_jwt_token';
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FeatureFlags.useDemoFallback = true;
    AuthService.currentSessionUser = null;
    MarksService.resetDemoCache();
    HomeworkService.resetDemoData();
  });

  tearDown(() {
    FeatureFlags.reset();
    AuthService.currentSessionUser = null;
    TeacherPortalService(apiClient: ApiClient.instance);
    MarksService(apiClient: ApiClient.instance);
    HomeworkService(apiClient: ApiClient.instance);
    MarksService.resetDemoCache();
    HomeworkService.resetDemoData();
  });

  Widget buildApp({ThemeMode themeMode = ThemeMode.light}) {
    return MaterialApp(
      themeMode: themeMode,
      theme: ThemeData.light(),
      darkTheme: ThemeData.dark(),
      home: const TeacherDashboardScreen(),
    );
  }

  group('Teacher Dashboard Navigation & Layout Tests', () {
    testWidgets(
      'TC-TEACHER-NAV-01: BottomNavigationBar has exactly 5 Vietnamese tabs',
      (tester) async {
        await tester.pumpWidget(buildApp());
        await tester.pumpAndSettle();

        final navBarFinder = find.byType(PortalCutoutBottomBar);
        expect(navBarFinder, findsOneWidget);

        final navBar = tester.widget<PortalCutoutBottomBar>(navBarFinder);
        expect(navBar.items.length, equals(5));
        expect(
          find.byKey(const ValueKey('teacher_bottom_active_cutout_0')),
          findsOneWidget,
        );
        expect(navBar.items[0].label, equals('Trang chủ'));
        expect(navBar.items[1].label, equals('Lớp của tôi'));
        expect(navBar.items[2].label, equals('Điểm danh'));
        expect(navBar.items[3].label, equals('Bài tập'));
        expect(navBar.items[4].label, equals('Thêm'));
      },
    );

    testWidgets(
      'TC-TEACHER-NAV-02: Tapping Lớp của tôi switches to class overview',
      (tester) async {
        await tester.pumpWidget(buildApp());
        await tester.pumpAndSettle();

        expect(find.text('Thao tác nhanh'), findsOneWidget);

        await tester.tap(find.text('Lớp của tôi'));
        await tester.pumpAndSettle();

        expect(find.text('Lớp chủ nhiệm'), findsOneWidget);
        expect(find.text('Môn đang giảng dạy'), findsOneWidget);
        expect(find.text('Thao tác nhanh'), findsNothing);
      },
    );

    testWidgets(
      'TC-TEACHER-NAV-03: Tapping Điểm danh and Bài tập opens their tab bodies',
      (tester) async {
        await tester.pumpWidget(buildApp());
        await tester.pumpAndSettle();

        await tester.tap(
          find.descendant(
            of: find.byType(PortalCutoutBottomBar),
            matching: find.text('Điểm danh'),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Điểm danh lớp học'), findsOneWidget);
        expect(find.text('Mở trang điểm danh'), findsOneWidget);

        await tester.tap(
          find.descendant(
            of: find.byType(PortalCutoutBottomBar),
            matching: find.text('Bài tập'),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Kho bài tập giáo viên'), findsOneWidget);
        expect(find.text('Mở kho bài tập'), findsOneWidget);
      },
    );

    testWidgets(
      'TC-TEACHER-NAV-04: Demo fallback uses Vietnamese teacher identity',
      (tester) async {
        await tester.pumpWidget(buildApp());
        await tester.pumpAndSettle();

        expect(find.text('Lê Thu Hà'), findsWidgets);
        expect(find.textContaining('GVCN lớp 3-A'), findsWidgets);
        expect(find.text('Teacher Dashboard'), findsNothing);
        expect(find.text('Lê Quốc Huy'), findsNothing);
      },
    );

    testWidgets('TC-TEACHER-NAV-05: Thêm tab keeps legacy screens reachable', (
      tester,
    ) async {
      await tester.pumpWidget(buildApp());
      await tester.pumpAndSettle();

      await tester.tap(find.text('Thêm'));
      await tester.pumpAndSettle();

      expect(find.text('Tiện ích giáo viên'), findsOneWidget);
      expect(find.text('Duyệt đơn nghỉ'), findsWidgets);
      expect(find.text('Hồ sơ cá nhân'), findsWidgets);
    });

    testWidgets(
      'TC-TEACHER-NAV-06: Renders cleanly with ThemeManager & Drawer in Dark Mode',
      (tester) async {
        final tm = ThemeManager();
        await tester.pumpWidget(
          ChangeNotifierProvider<ThemeManager>.value(
            value: tm,
            child: buildApp(themeMode: ThemeMode.dark),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Lê Thu Hà'), findsWidgets);
        expect(find.text('Lịch dạy hôm nay'), findsOneWidget);

        final ScaffoldState scaffoldState = tester.firstState(
          find.byType(Scaffold),
        );
        scaffoldState.openDrawer();
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('teacher_mobile_drawer_sidebar')), findsOneWidget);
        expect(find.text('Giao diện & Màu sắc'), findsOneWidget);
        expect(find.text('Đăng xuất tài khoản'), findsOneWidget);

        // Tap Giao diện & Màu sắc -> closes drawer and opens inline appearance
        await tester.tap(find.text('Giao diện & Màu sắc'));
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('teacher_web_appearance_inline')), findsOneWidget);
        expect(find.byKey(const ValueKey('teacher_bottom_active_cutout_0')), findsNothing);
        expect(find.byKey(const Key('teacher_mobile_appearance_back_btn')), findsOneWidget);

        await tester.tap(find.byKey(const Key('teacher_mobile_appearance_back_btn')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('teacher_web_appearance_inline')), findsNothing);
      },
    );

    testWidgets(
      'TC-TEACHER-PROFILE-01: ProfileScreen shows correct role label in demo mode',
      (tester) async {
        AuthService.currentSessionUser = {
          'id': '1',
          'username': 'Quản trị viên Đại Việt',
          'roles': ['ROLE_ADMIN'],
        };

        await tester.pumpWidget(const MaterialApp(home: ProfileScreen()));
        await tester.pumpAndSettle();

        expect(find.text('QUẢN TRỊ VIÊN'), findsOneWidget);
        expect(find.text('GIÁO VIÊN'), findsNothing);
      },
    );
  });

  group('Teacher Model & Portal Service Tests', () {
    test(
      'TC-TEACHER-MODEL-01: Student.fromJson preserves grade and section',
      () {
        final student = Student.fromJson({
          'id': 15,
          'name': 'Nguyễn Minh Anh',
          'admissionNumber': 'HS10A01',
          'schoolClass': {'id': 7, 'grade': '10', 'section': 'A'},
        });

        expect(student.id, equals('15'));
        expect(student.name, equals('Nguyễn Minh Anh'));
        expect(student.className, equals('10-A'));
      },
    );

    test(
      'TC-TEACHER-MODEL-02: SchoolClass.fromJson prioritizes homeroomTeacher over classTeacher',
      () {
        final sc = SchoolClass.fromJson({
          'id': 12,
          'grade': '5',
          'section': 'B',
          'homeroomTeacher': {'id': 2, 'name': 'Cô Thu Hà'},
          'classTeacher': {'id': 99, 'name': 'Giáo viên cũ'},
        });

        expect(sc.id, equals('12'));
        expect(sc.classTeacherId, equals('2'));
        expect(sc.classTeacherName, equals('Cô Thu Hà'));
      },
    );

    test(
      'TC-TEACHER-SVC-01: TeacherPortalService returns Vietnamese context in demo mode',
      () async {
        final ctx = await TeacherPortalService().fetchTeacherContext(
          teacherId: 'GV-DEMO',
          teacherName: 'Lê Thu Hà',
        );

        expect(ctx.isDemo, isTrue);
        expect(ctx.assignedClass?.id, equals('301'));
        expect(ctx.assignedClass?.name, equals('3-A'));
        expect(ctx.teachingClasses.length, greaterThanOrEqualTo(2));
        expect(ctx.todayLessons, isNotEmpty);
        expect(ctx.pendingLeaveCount, greaterThan(0));
      },
    );

    test(
      'TC-TEACHER-SVC-02: TeacherPortalService resolves real teacher.id from /teachers/me when user.id != teacher.id',
      () async {
        FeatureFlags.useDemoFallback = false;

        final mockClient = MockClient((request) async {
          final path = request.url.path;
          dynamic body;
          if (path.endsWith('/teachers/me')) {
            body = {
              'id': 2,
              'name': 'Cô Lê Thu Hà',
              'email': 'ha.le@truong.edu.vn',
              'phone': '0909123456',
            };
          } else if (path.endsWith('/teaching-assignments/me')) {
            body = [
              {
                'schoolClass': {
                  'id': 10,
                  'grade': '3',
                  'section': 'A',
                  'homeroomTeacher': {'id': 2, 'name': 'Cô Lê Thu Hà'},
                },
                'subject': {'id': 5, 'name': 'Toán'},
              },
            ];
          } else if (path.endsWith('/profile')) {
            body = {'name': 'Cô Lê Thu Hà', 'role': 'TEACHER'};
          } else if (path.endsWith('/leave-requests/pending')) {
            body = [
              {'id': 1},
            ];
          } else {
            body = [];
          }
          return http.Response.bytes(
            utf8.encode(jsonEncode(body)),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        });

        final fakeClient = ApiClient.forTesting(
          client: mockClient,
          authService: _FakeAuthService(),
          baseUrl: 'http://test.local/api',
        );

        final ctx = await TeacherPortalService(
          apiClient: fakeClient,
        ).fetchTeacherContext(teacherId: '99', teacherName: 'ha.le');

        expect(ctx.isDemo, isFalse);
        expect(ctx.teacherId, equals('2'));
        expect(ctx.teacherName, equals('Cô Lê Thu Hà'));
        expect(ctx.email, equals('ha.le@truong.edu.vn'));
        expect(ctx.assignedClass?.name, equals('3-A'));
        expect(ctx.teachingClasses.first.name, equals('3-A'));
        expect(ctx.assignedSubjects, contains('Toán (3-A)'));
        expect(ctx.pendingLeaveCount, equals(1));
      },
    );

    testWidgets(
      'TC-TEACHER-NAV-07: TeacherDashboardScreen displays resolved teacherId in Drawer',
      (tester) async {
        await tester.pumpWidget(
          const MaterialApp(
            home: TeacherDashboardScreen(
              teacherId: 'GV-DEMO-01',
              teacherName: 'Lê Thu Hà',
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Mở Drawer từ ScaffoldState
        final scaffoldFinder = find.byType(Scaffold);
        expect(scaffoldFinder, findsOneWidget);
        final state = tester.state<ScaffoldState>(scaffoldFinder);
        state.openDrawer();
        await tester.pumpAndSettle();

        final drawerFinder = find.byType(Drawer);
        expect(drawerFinder, findsOneWidget);
        expect(
          find.descendant(
            of: drawerFinder,
            matching: find.textContaining('Mã GV: GV-DEMO-01'),
          ),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'TC-TEACHER-PROFILE-02: ProfileScreen disables Address field for TEACHER role',
      (tester) async {
        AuthService.currentSessionUser = {
          'id': '10',
          'username': 'gv_test',
          'role': 'TEACHER',
          'name': 'Cô Lê Thu Hà',
        };

        await tester.pumpWidget(const MaterialApp(home: ProfileScreen()));
        await tester.pumpAndSettle();

        expect(find.text('GIÁO VIÊN'), findsOneWidget);
        expect(
          find.text('Địa chỉ công tác do nhà trường quản lý'),
          findsOneWidget,
        );

        // Bấm nút chỉnh sửa hồ sơ
        final editButton = find.byTooltip('Chỉnh sửa hồ sơ');
        expect(editButton, findsOneWidget);
        await tester.tap(editButton);
        await tester.pumpAndSettle();

        // Trường địa chỉ vẫn disabled khi ở chế độ edit
        final addressFieldFinder = find.widgetWithText(
          TextFormField,
          'Địa chỉ công tác do nhà trường quản lý',
        );
        expect(addressFieldFinder, findsOneWidget);
        final addressField = tester.widget<TextFormField>(addressFieldFinder);
        expect(addressField.enabled, isFalse);
      },
    );
  });

  group('Phase 2 Modernized Screens & QA Fixes Tests', () {
    testWidgets(
      'TC-TEACHER-MARKS-01: UploadMarksScreen shows TX1-TX4, switches class safely without crash, and classifies per TT27',
      (tester) async {
        await tester.pumpWidget(
          const MaterialApp(
            home: UploadMarksScreen(
              teacherId: 'GV-DEMO-01',
              teacherName: 'Lê Thu Hà',
              initialClass: '3-A',
              initialSubject:
                  'Chào cờ & SHDC', // Môn không có trong lớp 3-A -> không được crash
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Sổ điểm & Đánh giá TT22/27'), findsOneWidget);
        expect(find.text('Tất cả cột (Sổ điểm)'), findsOneWidget);
        expect(find.text('TX4'), findsOneWidget);
        expect(find.text('Nguyễn Minh Anh'), findsOneWidget);
        // Tiểu học TT27: HT tốt / Hoàn thành
        expect(find.text('HT tốt (≥9.0)'), findsOneWidget);

        // Đổi lớp từ 3-A sang 3-B (3-B chỉ có môn Toán) -> cập nhật danh sách HS & không crash Dropdown
        await tester.tap(find.text('Lớp 3-A'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Lớp 3-B').last);
        await tester.pumpAndSettle();

        expect(find.text('Phạm Hoàng Bách'), findsOneWidget);
      },
    );

    testWidgets(
      'TC-TEACHER-MARKS-02: Editing score validates 0-10 range, accepts comma decimal, and saves gradebook',
      (tester) async {
        await tester.pumpWidget(
          const MaterialApp(
            home: UploadMarksScreen(
              teacherId: 'GV-DEMO-01',
              teacherName: 'Lê Thu Hà',
              initialClass: '3-A',
              initialSubject: 'Toán',
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Chạm vào ô TX1 của HS id=101
        await tester.tap(find.byKey(const ValueKey('cell_101_tx1')));
        await tester.pumpAndSettle();

        // Nhập điểm vượt ngưỡng 11.0 -> báo lỗi validation trên dialog
        await tester.enterText(find.byType(TextField).last, '11.0');
        await tester.tap(find.text('Lưu điểm'));
        await tester.pumpAndSettle();
        expect(
          find.text('Điểm không hợp lệ! Nhập từ 0.0 đến 10.0'),
          findsOneWidget,
        );

        // Nhập điểm hợp lệ có dấu phẩy: 9,5 -> lưu thành công
        await tester.enterText(find.byType(TextField).last, '9,5');
        await tester.tap(find.text('Lưu điểm'));
        await tester.pumpAndSettle();

        expect(find.text('9.5'), findsWidgets);

        // Bấm nút Lưu sổ điểm trên AppBar
        await tester.tap(find.byTooltip('Lưu bảng điểm'));
        await tester.pumpAndSettle();
        expect(
          find.textContaining('Đã lưu sổ điểm Lớp 3-A môn Toán'),
          findsOneWidget,
        );
      },
    );

    test(
      'TC-TEACHER-MARKS-03: MarksService.saveGradebook & uploadClassMarks match BulkMarksRequest contract with decimals',
      () async {
        FeatureFlags.useDemoFallback = false;
        final List<Map<String, dynamic>> postedPayloads = [];

        final mockHttp = MockClient((request) async {
          if (request.url.path.endsWith('/api/marks/bulk') &&
              request.method == 'POST') {
            postedPayloads.add(
              jsonDecode(request.body) as Map<String, dynamic>,
            );
            return http.Response('[]', 200);
          }
          return http.Response('[]', 200);
        });

        final apiClient = ApiClient.forTesting(
          client: mockHttp,
          authService: _FakeAuthService(),
        );
        final marksService = MarksService(apiClient: apiClient);

        final saved = await marksService.saveGradebook(
          className: '6-A',
          subject: 'Toán',
          semester: 1,
          dirtyColumns: {'tx1', 'gk'},
          rows: [
            {
              'studentId': '101',
              'txScores': [8.5, null, null, null],
              'gkScore': 9.25,
              'ckScore': null,
              'note': 'Tiến bộ',
            },
          ],
        );

        expect(saved, isTrue);
        expect(postedPayloads.length, equals(2));
        expect(postedPayloads[0]['examType'], equals('THUONG_XUYEN'));
        expect(postedPayloads[0]['txIndex'], equals(1));
        expect(postedPayloads[0]['records'][0]['studentId'], equals(101));
        expect(postedPayloads[0]['records'][0]['marksObtained'], equals(8.5));
        expect(postedPayloads[0]['records'][0]['remarks'], equals('Tiến bộ'));
        expect(postedPayloads[1]['examType'], equals('GIUA_KY'));
        expect(postedPayloads[1]['records'][0]['marksObtained'], equals(9.25));

        // Kiểm tra uploadClassMarks giữ nguyên 8.5 không làm tròn thành 9
        postedPayloads.clear();
        final uploaded = await marksService.uploadClassMarks(
          '6-A',
          '10',
          {'101': 8.5},
          subject: 'Toán',
          maxMarks: 10,
        );
        expect(uploaded, isTrue);
        expect(
          postedPayloads.single['records'][0]['marksObtained'],
          equals(8.5),
        );
      },
    );

    testWidgets(
      'TC-TEACHER-MARKS-04: EnterMarksScreen preserves decimal scores in Demo Mode',
      (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Builder(
                builder: (ctx) => Center(
                  child: ElevatedButton(
                    onPressed: () {
                      Navigator.push(
                        ctx,
                        MaterialPageRoute(
                          builder: (_) => EnterMarksScreen(
                            assessment: Assessment(
                              id: '501',
                              title: 'Kiểm tra 15 phút',
                              className: '3-A',
                              subject: 'Toán',
                              maxMarks: 10,
                              date: DateTime(2026, 12, 1),
                            ),
                          ),
                        ),
                      );
                    },
                    child: const Text('Mở nhập điểm'),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.text('Mở nhập điểm'));
        await tester.pumpAndSettle();

        await tester.enterText(find.byType(TextField).first, '8,5');
        await tester.tap(find.text('Lưu điểm'));
        await tester.pumpAndSettle();

        expect(
          find.text('Đã lưu điểm cho học sinh thành công!'),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'TC-TEACHER-HW-01: TeacherHomeworkListScreen flows seamlessly into submission grading in Demo Mode',
      (tester) async {
        await tester.pumpWidget(
          const MaterialApp(home: TeacherHomeworkListScreen()),
        );
        await tester.pumpAndSettle();

        expect(find.text('Quản lý Bài tập & LMS'), findsOneWidget);
        expect(find.text('Kho Bài Tập'), findsOneWidget);
        expect(find.text('Giao bài'), findsWidgets);

        // Chuyển sang tab Lớp Đã Giao
        await tester.tap(find.text('Lớp Đã Giao'));
        await tester.pumpAndSettle();
        expect(find.textContaining('Lớp 3A'), findsWidgets);
        expect(find.text('Xem bài nộp'), findsWidgets);

        // Bấm Xem bài nộp -> mở BottomSheet và bấm Chấm bài cho Lê Hoàng Long
        await tester.tap(find.text('Xem bài nộp').first);
        await tester.pumpAndSettle();
        expect(find.text('Lê Hoàng Long'), findsOneWidget);
        await tester.tap(find.text('Chấm bài').first);
        await tester.pumpAndSettle();

        // Sang màn hình TeacherGradeSubmissionScreen hiển thị bài làm đầy đủ (không lỗi)
        expect(find.byType(TeacherGradeSubmissionScreen), findsOneWidget);
        expect(find.text('Không thể tải bài làm.'), findsNothing);
        expect(find.text('Hoàn tất chấm điểm'), findsOneWidget);

        // Chấm điểm câu tự luận và lưu
        await tester.enterText(find.byType(TextFormField).first, '4.5');
        await tester.tap(find.text('Hoàn tất chấm điểm'));
        await tester.pumpAndSettle();
        expect(find.text('Đã lưu kết quả chấm điểm!'), findsOneWidget);
      },
    );

    testWidgets(
      'TC-TEACHER-HW-02: TeacherCreateHomeworkScreen creates homework in Demo Mode with Option Cards',
      (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Builder(
                builder: (ctx) => Center(
                  child: ElevatedButton(
                    onPressed: () {
                      Navigator.push(
                        ctx,
                        MaterialPageRoute(
                          builder: (_) => const TeacherCreateHomeworkScreen(),
                        ),
                      );
                    },
                    child: const Text('Mở soạn bài'),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.text('Mở soạn bài'));
        await tester.pumpAndSettle();

        expect(find.text('Soạn bài tập mới'), findsOneWidget);

        // Nhập tiêu đề trước khi cuộn xuống dưới
        final titleField = find.widgetWithText(
          TextFormField,
          'Tiêu đề bài tập *',
        );
        await tester.enterText(titleField, 'Bài tập Đợt 2 mới');
        await tester.pumpAndSettle();

        // Cuộn tới nút chọn đáp án A và bấm chọn
        final optFinder = find.byKey(const ValueKey('opt_select_0_0'));
        await tester.scrollUntilVisible(
          optFinder,
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        await tester.tap(optFinder);
        await tester.pumpAndSettle();

        // Cuộn tới nút Lưu và bấm
        final saveBtn = find.text('Lưu & Hoàn tất soạn bài');
        await tester.scrollUntilVisible(
          saveBtn,
          250,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        await tester.tap(saveBtn);
        await tester.pumpAndSettle();

        expect(find.text('Tạo bài tập thành công!'), findsOneWidget);
      },
    );

    testWidgets(
      'TC-TEACHER-TIMETABLE-01: TimetableScreen renders contrasting AppBar in Light Mode, toggles grid & hides fake schedule when non-demo empty',
      (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeData.light(),
            home: const TimetableScreen(
              key: ValueKey('timetable_demo'),
              teacherId: 'GV-DEMO-01',
              teacherName: 'Lê Thu Hà',
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Lịch giảng dạy'), findsOneWidget);
        final subTitle = tester.widget<Text>(find.text('Giáo viên: Lê Thu Hà'));
        expect(
          subTitle.style?.color,
          isNot(equals(Colors.white.withValues(alpha: 0.85))),
        );

        // Chuyển sang Lưới cả tuần và bấm vào một tiết học Toán để mở modal
        await tester.tap(find.text('Lưới cả tuần'));
        await tester.pumpAndSettle();
        expect(find.text('Tiết / Giờ'), findsOneWidget);

        await tester.tap(find.text('Toán').first);
        await tester.pumpAndSettle();
        expect(find.text('Điểm danh'), findsOneWidget);
        expect(find.text('Sổ điểm'), findsOneWidget);

        // Tắt Demo Mode với server không trả lịch -> phải hiển thị empty state, KHÔNG bịa lịch 3A
        Navigator.pop(tester.element(find.text('Điểm danh')));
        await tester.pumpAndSettle();
        FeatureFlags.useDemoFallback = false;
        final mockEmptyHttp = MockClient((_) async => http.Response('[]', 200));
        TeacherPortalService(
          apiClient: ApiClient.forTesting(
            client: mockEmptyHttp,
            authService: _FakeAuthService(),
          ),
        );

        await tester.pumpWidget(
          const MaterialApp(
            home: TimetableScreen(
              key: ValueKey('timetable_non_demo'),
              teacherId: '99',
              teacherName: 'Thầy Minh',
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Chưa có thời khóa biểu'), findsOneWidget);
      },
    );

    testWidgets(
      'TC-TEACHER-TIMETABLE-02: TimetableScreen retains full 22-slot demo schedule in Demo Mode even when simplified teachingClasses is passed',
      (tester) async {
        FeatureFlags.useDemoFallback = true;
        final simplifiedClass = SchoolClass(
          id: '301',
          grade: '3',
          section: 'A',
          classTeacherId: 'GV-DEMO-01',
          classTeacherName: 'Lê Thu Hà',
          subjects: const ['Toán'],
          timetable: const {
            'Thứ 2': ['Toán'],
          },
        );

        await tester.pumpWidget(
          MaterialApp(
            home: TimetableScreen(
              key: const ValueKey('timetable_demo_with_classes'),
              teacherId: 'GV-DEMO-01',
              teacherName: 'Lê Thu Hà',
              teachingClasses: [simplifiedClass],
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Lưới cả tuần phải hiển thị đầy đủ các môn từ lịch mẫu 22 tiết (vd Chào cờ & SHDC, Đạo đức) thay vì chỉ 1 tiết Toán của simplifiedClass
        await tester.tap(find.text('Lưới cả tuần'));
        await tester.pumpAndSettle();
        expect(find.text('Chào cờ & SHDC'), findsWidgets);
        expect(find.text('Đạo đức'), findsWidgets);
      },
    );

    testWidgets(
      'TC-TEACHER-HW-03: TeacherCreateHomeworkScreen blocks saving when 0 questions remain',
      (tester) async {
        await tester.pumpWidget(
          const MaterialApp(home: TeacherCreateHomeworkScreen()),
        );
        await tester.pumpAndSettle();

        final titleField = find.widgetWithText(
          TextFormField,
          'Tiêu đề bài tập *',
        );
        await tester.enterText(titleField, 'Bài kiểm tra validation');
        await tester.pumpAndSettle();

        // Xóa cả 2 câu hỏi mặc định -> 0 câu hỏi
        for (var i = 0; i < 2; i++) {
          final deleteBtn = find.byIcon(Icons.delete_outline).first;
          await tester.scrollUntilVisible(
            deleteBtn,
            150,
            scrollable: find.byType(Scrollable).first,
          );
          await tester.pumpAndSettle();
          await tester.tap(deleteBtn);
          await tester.pumpAndSettle();
        }

        final saveBtn = find.text('Lưu & Hoàn tất soạn bài');
        await tester.scrollUntilVisible(
          saveBtn,
          250,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        await tester.tap(saveBtn);
        await tester.pumpAndSettle();
        expect(
          find.text('Vui lòng thêm ít nhất 1 câu hỏi trước khi lưu'),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'TC-TEACHER-NAV-07: Desktop tabs Lớp của tôi, Điểm danh, Bài tập align to top instead of floating',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: TeacherDashboardTabs(
                teacherId: 'T001',
                teacherName: 'Cô Lê Thu Hà',
                schoolName: 'Trường THPT Đại Việt',
                assignedClass: null,
                teachingClasses: [],
                assignedSubjects: ['Toán học'],
                todayLessons: [],
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('teacher_desktop_top_nav')), findsOneWidget);
        expect(find.byType(NavigationRail), findsNothing);

        // Tab 1: Lớp của tôi
        await tester.tap(find.text('Lớp của tôi'));
        await tester.pumpAndSettle();
        final classTitleY = tester.getTopLeft(find.text('Lớp của tôi').last).dy;
        expect(classTitleY, lessThan(120.0));

        // Tab 2: Điểm danh
        await tester.tap(find.text('Điểm danh'));
        await tester.pumpAndSettle();
        final attendanceTitleY = tester
            .getTopLeft(find.text('Điểm danh lớp học'))
            .dy;
        expect(attendanceTitleY, lessThan(120.0));

        // Tab 3: Bài tập
        await tester.tap(find.text('Bài tập'));
        await tester.pumpAndSettle();
        final hwTitleY = tester
            .getTopLeft(find.text('Kho bài tập giáo viên'))
            .dy;
        expect(hwTitleY, lessThan(120.0));
      },
    );

    testWidgets(
      'TC-TEACHER-WEB-08: Desktop Web uses dropdown notification popover, centered appearance dialog, and inline 2-col profile without losing sidebar',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(
          ChangeNotifierProvider<ThemeManager>(
            create: (_) => ThemeManager(),
            child: const MaterialApp(
              home: TeacherDashboardScreen(
                teacherId: 'GV-DEMO-01',
                teacherName: 'Cô Lê Thu Hà',
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('teacher_pinned_sidebar')), findsOneWidget);
        expect(find.byKey(const Key('teacher_web_stats_strip')), findsOneWidget);
        expect(find.text('GIÁO VIÊN CHỦ NHIỆM LỚP 3-A'), findsOneWidget);

        // 1. Notification Bell opens dropdown popover instead of full-page push
        await tester.tap(find.byKey(const Key('teacher_web_notification_bell')));
        await tester.pumpAndSettle();
        expect(find.text('Thông báo & Nhắc việc'), findsOneWidget);
        expect(find.text('Xem tất cả đơn nghỉ phép →'), findsOneWidget);
        expect(find.byKey(const Key('teacher_pinned_sidebar')), findsOneWidget);

        // Dismiss popover by tapping outside
        await tester.tapAt(const Offset(600, 400));
        await tester.pumpAndSettle();

        // 2. Open Appearance inline inside main content (NOT Dialog/BottomSheet) with sidebar cutout active
        await tester.tap(
          find.descendant(
            of: find.byKey(const Key('teacher_pinned_sidebar')),
            matching: find.text('Giao diện & Màu sắc'),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('teacher_web_appearance_inline')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('teacher_sidebar_active_cutout_Giao diện & Màu sắc')),
          findsOneWidget,
        );
        expect(find.byType(Dialog), findsNothing);
        expect(find.byType(BottomSheet), findsNothing);

        // 3. Profile opens inline 2-column Web layout with sidebar still pinned
        await tester.tap(
          find.descendant(
            of: find.byKey(const Key('teacher_pinned_sidebar')),
            matching: find.text('Hồ sơ cá nhân'),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('teacher_pinned_sidebar')), findsOneWidget);
        expect(find.text('Thông tin cá nhân'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'TC-TEACHER-MOBILE-09: Mobile AppBar (<960px) displays notification bell with badge and opens mobile notification BottomSheet',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(
          ChangeNotifierProvider<ThemeManager>(
            create: (_) => ThemeManager(),
            child: const MaterialApp(
              home: TeacherDashboardScreen(
                teacherId: 'GV-DEMO-01',
                teacherName: 'Cô Lê Thu Hà',
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(
          find.byKey(const Key('teacher_mobile_notification_bell')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('teacher_web_notification_bell')),
          findsNothing,
        );

        await tester.tap(
          find.byKey(const Key('teacher_mobile_notification_bell')),
        );
        await tester.pumpAndSettle();

        expect(find.byType(BottomSheet), findsOneWidget);
        final sheetFinder = find.byKey(
          const Key('teacher_mobile_notification_sheet'),
        );
        expect(sheetFinder, findsOneWidget);
        expect(
          find.descendant(
            of: sheetFinder,
            matching: find.text('Thông báo & Nhắc việc'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: sheetFinder,
            matching: find.text('Đơn xin nghỉ phép'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: sheetFinder,
            matching: find.text('Bài tập & Chấm điểm'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: sheetFinder,
            matching: find.text('Lịch dạy hôm nay'),
          ),
          findsOneWidget,
        );

        await tester.tap(
          find.descendant(
            of: sheetFinder,
            matching: find.text('Đơn xin nghỉ phép'),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byType(TeacherLeaveApprovalScreen), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'TC-TEACHER-WEB-10: Desktop sidebar starts open (220px), ignores hover collapse, toggles via << button (68px <-> 220px), and moves connected active cutout',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(
          ChangeNotifierProvider<ThemeManager>(
            create: (_) => ThemeManager(),
            child: const MaterialApp(
              home: TeacherDashboardScreen(
                teacherId: 'GV-DEMO-01',
                teacherName: 'Cô Lê Thu Hà',
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final sidebarFinder = find.byKey(const Key('teacher_pinned_sidebar'));
        expect(sidebarFinder, findsOneWidget);
        expect(tester.getSize(sidebarFinder).width, equals(220.0));
        expect(
          find.byKey(const Key('teacher_sidebar_active_cutout_Trang chủ')),
          findsOneWidget,
        );

        // Hover vào rồi rời chuột -> sidebar vẫn giữ mở 220px
        final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
        await gesture.addPointer(location: Offset.zero);
        addTearDown(gesture.removePointer);
        await gesture.moveTo(tester.getCenter(sidebarFinder));
        await tester.pumpAndSettle();
        await gesture.moveTo(const Offset(800, 400));
        await tester.pumpAndSettle();
        expect(tester.getSize(sidebarFinder).width, equals(220.0));

        // Bấm nút ô vuông << -> thu gọn về 68px
        await tester.tap(find.byKey(const Key('teacher_sidebar_toggle_btn')));
        await tester.pumpAndSettle();
        expect(tester.getSize(sidebarFinder).width, equals(68.0));
        expect(tester.takeException(), isNull);

        // Bấm nút ô vuông >> -> mở rộng lại 220px và đổi tab nối màu sang Lớp của tôi
        await tester.tap(find.byKey(const Key('teacher_sidebar_toggle_btn')));
        await tester.pumpAndSettle();
        expect(tester.getSize(sidebarFinder).width, equals(220.0));

        await tester.tap(
          find.descendant(
            of: sidebarFinder,
            matching: find.text('Lớp của tôi'),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('teacher_sidebar_active_cutout_Lớp của tôi')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('teacher_sidebar_active_cutout_Trang chủ')),
          findsNothing,
        );
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'TC-TEACHER-WEB-11: Tài liệu & Sách PDF opens inline preserving sidebar/header and opens PDF reader on item tap',
      (tester) async {
        const storageChannel = MethodChannel(
          'plugins.it_nomads.com/flutter_secure_storage',
        );
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(storageChannel, (call) async {
          if (call.method == 'read') {
            return 'mock_jwt_token_teacher';
          }
          return null;
        });
        addTearDown(() {
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
              .setMockMethodCallHandler(storageChannel, null);
        });
        SharedPreferences.setMockInitialValues({
          'jwt_token': 'mock_jwt_token_teacher',
        });
        tester.view.physicalSize = const Size(1280, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(
          ChangeNotifierProvider<ThemeManager>(
            create: (_) => ThemeManager(),
            child: const MaterialApp(
              home: TeacherDashboardScreen(
                teacherId: 'GV-DEMO-01',
                teacherName: 'Cô Lê Thu Hà',
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final sidebarFinder = find.byKey(const Key('teacher_pinned_sidebar'));

        await tester.tap(
          find.descendant(
            of: sidebarFinder,
            matching: find.text('Tài liệu & Sách PDF'),
          ),
        );
        await tester.pumpAndSettle();

        expect(sidebarFinder, findsOneWidget);
        expect(find.byKey(const Key('teacher_desktop_top_nav')), findsOneWidget);
        expect(
          find.byKey(
            const Key('teacher_sidebar_active_cutout_Tài liệu & Sách PDF'),
          ),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('teacher_upload_pdf_btn')),
          findsOneWidget,
        );
        expect(find.text('Sách Toán 3 - Tập 1 (Demo)'), findsOneWidget);

        await tester.tap(find.byKey(const ValueKey('open_material_101')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));

        expect(find.byType(StudentBookReaderScreen), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  });
}
