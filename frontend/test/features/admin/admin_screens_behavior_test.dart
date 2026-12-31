import 'dart:convert';
import 'dart:typed_data';

import 'package:ashadeep/core/models/school_class.dart';
import 'package:ashadeep/core/network/api_client.dart';
import 'package:ashadeep/core/services/auth_service.dart';
import 'package:ashadeep/features/admin/screens/add_student_screen.dart';
import 'package:ashadeep/features/admin/screens/add_teacher_screen.dart';
import 'package:ashadeep/features/admin/screens/bulk_import_screen.dart';
import 'package:ashadeep/features/admin/screens/send_notices_screen.dart';
import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

class _FakeAuthService extends AuthService {
  _FakeAuthService({required super.isDemoMode});

  @override
  Future<String?> getToken() async => 'fake_admin_jwt';
}

void main() {
  group('Admin Screens Behavior Tests', () {
    testWidgets(
      'BulkImportScreen: hiển thị chi tiết từng dòng lỗi khi HTTP 400 trả về errors[]',
      (tester) async {
        final mockHttp = MockClient((request) async {
          expect(request.url.path, endsWith('/upload/students'));
          return http.Response(
            jsonEncode({
              'message': 'Tệp Excel chứa 2 lỗi dữ liệu.',
              'errors': [
                {
                  'rowNumber': 2,
                  'field': 'name',
                  'message': 'Họ và tên học sinh không được để trống',
                },
                {
                  'rowNumber': 4,
                  'field': 'admissionNumber',
                  'message': 'Mã học sinh đã tồn tại trong hệ thống',
                },
              ],
            }),
            400,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        });

        await tester.pumpWidget(
          MaterialApp(
            home: BulkImportScreen(
              authService: _FakeAuthService(isDemoMode: false),
              httpClient: mockHttp,
              onPickFile: () async => PlatformFile(
                name: 'students_bad.xlsx',
                size: 4,
                bytes: Uint8List.fromList([1, 2, 3, 4]),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Chọn file Excel (.xlsx)'));
        await tester.pumpAndSettle();

        expect(
          find.textContaining('Tệp Excel chứa 2 lỗi dữ liệu'),
          findsOneWidget,
        );
        expect(
          find.textContaining('| [Sheet1 - Dòng 2] (name)'),
          findsOneWidget,
        );
        expect(
          find.textContaining('| [Sheet1 - Dòng 4] (admissionNumber)'),
          findsOneWidget,
        );
        expect(
          find.textContaining('Mã học sinh đã tồn tại trong hệ thống'),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'BulkImportScreen: Demo Mode báo thành công và hiển thị tên file',
      (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            home: BulkImportScreen(
              authService: _FakeAuthService(isDemoMode: true),
              onPickFile: () async => PlatformFile(
                name: 'demo_students.xlsx',
                size: 4,
                bytes: Uint8List.fromList([1, 2, 3, 4]),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Chọn file Excel (.xlsx)'));
        await tester.pump(const Duration(milliseconds: 600));
        await tester.pumpAndSettle();

        expect(
          find.textContaining(
            'Chế độ Demo: Đã kiểm tra và nhập thành công tệp demo_students.xlsx',
          ),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'SendNoticesScreen: validate rỗng và gửi đúng AudienceType ALL / GRADE',
      (tester) async {
        final List<Map<String, dynamic>> sentPayloads = [];
        final mockClient = MockClient((request) async {
          sentPayloads.add(jsonDecode(request.body) as Map<String, dynamic>);
          return http.Response(jsonEncode({'id': 1}), 200);
        });
        final api = ApiClient.forTesting(
          client: mockClient,
          authService: _FakeAuthService(isDemoMode: false),
        );

        await tester.pumpWidget(
          MaterialApp(
            home: Builder(
              builder: (ctx) => Scaffold(
                body: Center(
                  child: ElevatedButton(
                    onPressed: () {
                      Navigator.push(
                        ctx,
                        MaterialPageRoute(
                          builder: (_) => SendNoticesScreen(
                            apiClient: api,
                            authService: _FakeAuthService(isDemoMode: false),
                          ),
                        ),
                      );
                    },
                    child: const Text('OPEN_SEND'),
                  ),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('OPEN_SEND'));
        await tester.pumpAndSettle();

        // 1. Validation rỗng -> hiện SnackBar và KHÔNG gọi API
        await tester.tap(find.text('Phát thông báo'));
        await tester.pump();
        expect(
          find.text('Vui lòng nhập đầy đủ tiêu đề và nội dung'),
          findsOneWidget,
        );
        expect(sentPayloads, isEmpty);
        ScaffoldMessenger.of(tester.element(find.byType(SendNoticesScreen)))
            .clearSnackBars();
        await tester.pumpAndSettle();

        // 2. Chọn mặc định 'Toàn trường' -> gửi audienceType='ALL', không có targetId
        await tester.enterText(find.byType(TextField).at(0), 'Thông báo chung');
        await tester.enterText(
          find.byType(TextField).at(1),
          'Nội dung toàn trường.',
        );
        await tester.ensureVisible(find.text('Phát thông báo'));
        await tester.tap(find.text('Phát thông báo'));
        await tester.pumpAndSettle();

        expect(sentPayloads, hasLength(1));
        expect(sentPayloads.last['audienceType'], 'ALL');
        expect(sentPayloads.last.containsKey('targetId'), isFalse);
        expect(find.text('OPEN_SEND'), findsOneWidget);

        // 3. Mở lại và chọn Khối 1 từ Dropdown -> gửi audienceType='GRADE', targetId='1'
        await tester.tap(find.text('OPEN_SEND'));
        await tester.pumpAndSettle();
        // SnackBar thành công của lần gửi trước có thể che nút "Phát thông báo".
        ScaffoldMessenger.of(tester.element(find.byType(SendNoticesScreen)))
            .clearSnackBars();
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byType(TextField).at(0),
          'Thông báo nghỉ lễ',
        );
        await tester.enterText(
          find.byType(TextField).at(1),
          'Học sinh nghỉ lễ theo lịch.',
        );
        await tester.ensureVisible(
          find.byKey(const ValueKey('send_notice_audience_dropdown')),
        );
        await tester.tap(
          find.byKey(const ValueKey('send_notice_audience_dropdown')),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('Khối 1').last);
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.text('Phát thông báo'));
        await tester.tap(find.text('Phát thông báo'));
        await tester.pumpAndSettle();

        expect(sentPayloads, hasLength(2));
        expect(sentPayloads.last['audienceType'], 'GRADE');
        expect(sentPayloads.last['targetId'], '1');
        // Đã pop quay về màn hình trước
        expect(find.text('OPEN_SEND'), findsOneWidget);
      },
    );

    testWidgets(
      'AddStudentScreen: giữ nguyên form khi addStudent trả về false và pop khi trả true',
      (tester) async {
        bool shouldSucceed = false;
        dynamic popResult;

        await tester.pumpWidget(
          MaterialApp(
            home: Builder(
              builder: (ctx) => Scaffold(
                body: Center(
                  child: ElevatedButton(
                    onPressed: () async {
                      popResult = await Navigator.push(
                        ctx,
                        MaterialPageRoute(
                          builder: (_) => AddStudentScreen(
                            fetchClassesFn: () async => [
                              SchoolClass(id: '1', grade: '10', section: 'A'),
                            ],
                            addStudentFn: (_) async => shouldSucceed,
                          ),
                        ),
                      );
                    },
                    child: const Text('OPEN_ADD_STU'),
                  ),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('OPEN_ADD_STU'));
        await tester.pumpAndSettle();

        final fields = find.byType(TextFormField);
        await tester.enterText(fields.at(0), 'Nguyễn Minh An');
        await tester.enterText(fields.at(1), 'ADM9001');
        await tester.enterText(fields.at(2), 'Nguyễn Văn Bình');
        await tester.enterText(fields.at(3), 'Trần Thị Hoa');
        await tester.enterText(fields.at(4), '0912345678');

        final saveBtn = find.text('SAVE STUDENT');
        await tester.ensureVisible(saveBtn);
        await tester.tap(saveBtn);
        await tester.pumpAndSettle();

        // Khi API trả false -> KHÔNG tự pop
        expect(find.byType(AddStudentScreen), findsOneWidget);
        expect(
          find.text(
            'Không thể thêm học sinh. Vui lòng kiểm tra kết nối hoặc dữ liệu.',
          ),
          findsOneWidget,
        );

        // Khi API trả true -> đóng form & trả result=true
        shouldSucceed = true;
        await tester.ensureVisible(saveBtn);
        await tester.tap(saveBtn);
        await tester.pumpAndSettle();

        expect(find.text('OPEN_ADD_STU'), findsOneWidget);
        expect(popResult, isTrue);
      },
    );

    testWidgets(
      'AddTeacherScreen: giữ nguyên form khi addTeacher trả về false và pop khi trả true',
      (tester) async {
        bool shouldSucceed = false;
        dynamic popResult;

        await tester.pumpWidget(
          MaterialApp(
            home: Builder(
              builder: (ctx) => Scaffold(
                body: Center(
                  child: ElevatedButton(
                    onPressed: () async {
                      popResult = await Navigator.push(
                        ctx,
                        MaterialPageRoute(
                          builder: (_) => AddTeacherScreen(
                            addTeacherFn: (_) async => shouldSucceed,
                          ),
                        ),
                      );
                    },
                    child: const Text('OPEN_ADD_TCH'),
                  ),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('OPEN_ADD_TCH'));
        await tester.pumpAndSettle();

        final fields = find.byType(TextFormField);
        await tester.enterText(fields.at(0), 'Cô Lê Thu Hà');
        await tester.enterText(fields.at(1), 'Thạc sĩ');
        await tester.enterText(fields.at(2), '8 năm');
        await tester.enterText(fields.at(3), 'ha.le@ashadeep.edu');
        await tester.enterText(fields.at(4), '0987654321');

        final saveBtn = find.text('SAVE TEACHER');
        await tester.ensureVisible(saveBtn);
        await tester.tap(saveBtn);
        await tester.pumpAndSettle();

        expect(find.byType(AddTeacherScreen), findsOneWidget);
        expect(
          find.text(
            'Không thể thêm giáo viên. Vui lòng kiểm tra kết nối hoặc dữ liệu.',
          ),
          findsOneWidget,
        );

        shouldSucceed = true;
        await tester.ensureVisible(saveBtn);
        await tester.tap(saveBtn);
        await tester.pumpAndSettle();

        expect(find.text('OPEN_ADD_TCH'), findsOneWidget);
        expect(popResult, isTrue);
      },
    );
  });
}
