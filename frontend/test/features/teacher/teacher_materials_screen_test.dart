import 'package:ashadeep/core/services/auth_service.dart';
import 'package:ashadeep/features/student/widgets/tabs/student_materials_tab.dart';
import 'package:ashadeep/features/teacher/screens/teacher_materials_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('AuthService.isMockToken detects demo fallback tokens accurately', () {
    expect(AuthService.isMockToken('mock_jwt_token_t001'), isTrue);
    expect(AuthService.isMockToken('mock_jwt_token_student01'), isTrue);
    expect(AuthService.isMockToken('eyJhbGciOiJIUzI1NiJ9.real.sig'), isFalse);
    expect(AuthService.isMockToken(null), isFalse);
  });

  testWidgets(
    'TeacherMaterialsScreen shows storage path with material_id and file_id on each item',
    (WidgetTester tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        const MaterialApp(
          home: TeacherMaterialsScreen(demoModeOverride: true),
        ),
      );
      await tester.pumpAndSettle();

      final info101 = tester.widget<SelectableText>(
        find.byKey(const ValueKey('material_storage_info_101')),
      );
      expect(info101.data, contains('material_id: 101 · file_id: 1101'));
      expect(info101.data, contains('uploads/materials/raw/primary/1101/source.pdf'));
      expect(info101.data, contains('uploads/materials/pages/primary/1101/ (118 trang)'));

      final info102 = tester.widget<SelectableText>(
        find.byKey(const ValueKey('material_storage_info_102')),
      );
      expect(info102.data, contains('file_id: 1102'));
      expect(info102.data, contains('raw/secondary/1102/source.pdf'));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'TeacherMaterialsScreen renders cleanly on 360px & 1280px and deletes item in Demo Mode',
    (WidgetTester tester) async {
      for (final size in const [Size(360, 780), Size(1280, 800)]) {
        await tester.binding.setSurfaceSize(size);
        await tester.pumpWidget(
          const MaterialApp(
            home: TeacherMaterialsScreen(demoModeOverride: true),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byKey(const ValueKey('teacher_materials_storage_chip')), findsNothing);
        expect(find.text('Sách Toán 3 - Tập 1 (Demo)'), findsOneWidget);
        expect(find.text('Tải lên PDF'), findsOneWidget);
        expect(tester.takeException(), isNull);
      }

      // Xóa tài liệu đầu tiên trong Demo Mode
      await tester.tap(find.byKey(const ValueKey('delete_material_101')));
      await tester.pumpAndSettle();
      expect(find.text('Xóa tài liệu'), findsOneWidget);

      await tester.tap(find.text('Xóa'));
      await tester.pumpAndSettle();
      expect(find.text('Sách Toán 3 - Tập 1 (Demo)'), findsNothing);
      expect(find.text('Đề cương Tiếng Việt (Demo)'), findsOneWidget);

      await tester.binding.setSurfaceSize(null);
    },
  );

  testWidgets(
    'TeacherMaterialsScreen does not overflow AppBar in ultra-narrow constraints',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Center(
            child: SizedBox(
              width: 1,
              height: 400,
              child: TeacherMaterialsScreen(demoModeOverride: true),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'TeacherMaterialsScreen filters by education level chips and shows level dropdown in upload dialog',
    (WidgetTester tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        const MaterialApp(
          home: TeacherMaterialsScreen(demoModeOverride: true),
        ),
      );
      await tester.pumpAndSettle();

      // Mặc định "Tất cả" hiện cả Tiểu học (101) và THCS (102)
      expect(find.text('Sách Toán 3 - Tập 1 (Demo)'), findsOneWidget);
      expect(find.text('Đề cương Tiếng Việt (Demo)'), findsOneWidget);

      // Lọc theo THCS
      await tester.tap(find.byKey(const ValueKey('teacher_level_filter_secondary')));
      await tester.pumpAndSettle();
      expect(find.text('Sách Toán 3 - Tập 1 (Demo)'), findsNothing);
      expect(find.text('Đề cương Tiếng Việt (Demo)'), findsOneWidget);

      // Mở dialog upload và kiểm tra dropdown Cấp học đủ 3 cấp (gồm THPT) + đường dẫn đích
      await tester.tap(find.text('Tải lên PDF'));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('upload_education_level_dropdown')), findsOneWidget);
      expect(find.byKey(const ValueKey('upload_target_folder_preview')), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('upload_education_level_dropdown')));
      await tester.pumpAndSettle();
      expect(find.text('Tiểu học (primary)'), findsWidgets);
      expect(find.text('THCS (secondary)'), findsWidgets);
      expect(find.text('THPT (high_school)'), findsWidgets);

      await tester.tap(find.text('THPT (high_school)').last);
      await tester.pumpAndSettle();
      expect(find.textContaining('high_school'), findsWidgets);
      expect(find.byKey(const ValueKey('upload_no_class_warning')), findsOneWidget);
      final submitBtn = tester.widget<ElevatedButton>(
        find.byKey(const ValueKey('upload_submit_btn')),
      );
      expect(submitBtn.onPressed, isNull);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'StudentMaterialsTab matches English subjectName (Mathematics) when filtering by Toán',
    (WidgetTester tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: StudentMaterialsTab(
              profile: const {'grade': '1', 'className': 'Lớp 1A'},
              materials: const [
                {
                  'id': 1,
                  'title': 'SGK Toán 1 - Kết nối tri thức',
                  'subjectName': 'Mathematics',
                  'teacherName': 'Cô Lan',
                  'pageCount': 57,
                },
              ],
              selectedSubjectFilter: 'Toán',
              hasError: false,
              onRefresh: () async {},
              onRetry: () {},
              onSubjectFilterChanged: (_) {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('SGK Toán 1 - Kết nối tri thức'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Upload dialog shows full GDPT 2018 subjects per education level (primary, secondary, high_school)',
    (WidgetTester tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        const MaterialApp(
          home: TeacherMaterialsScreen(demoModeOverride: true),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Tải lên PDF'));
      await tester.pumpAndSettle();

      // Cấp 1 (Tiểu học): có Tiếng Việt, Tự nhiên & Xã hội, Đạo đức, Tin học
      await tester.tap(find.byKey(const ValueKey('upload_subject_dropdown_primary')));
      await tester.pumpAndSettle();
      expect(find.text('Tiếng Việt'), findsWidgets);
      expect(find.text('Tự nhiên & Xã hội'), findsWidgets);
      expect(find.text('Đạo đức'), findsWidgets);
      expect(find.text('Tin học'), findsWidgets);
      await tester.tap(find.text('Tự nhiên & Xã hội').last);
      await tester.pumpAndSettle();

      // Đổi sang Cấp 2 (THCS): tự đồng bộ subject và có Ngữ văn, KHTN, Lịch sử & Địa lý, GDCD
      await tester.tap(find.byKey(const ValueKey('upload_education_level_dropdown')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('THCS (secondary)').last);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('upload_subject_dropdown_secondary')));
      await tester.pumpAndSettle();
      expect(find.text('Ngữ văn'), findsWidgets);
      expect(find.text('KHTN'), findsWidgets);
      expect(find.text('Lịch sử & Địa lý'), findsWidgets);
      expect(find.text('GDCD'), findsWidgets);
      await tester.tap(find.text('KHTN').last);
      await tester.pumpAndSettle();

      // Đổi sang Cấp 3 (THPT): có Vật lý, Hóa học, Sinh học, Lịch sử, Địa lý
      await tester.tap(find.byKey(const ValueKey('upload_education_level_dropdown')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('THPT (high_school)').last);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('upload_subject_dropdown_high_school')));
      await tester.pumpAndSettle();
      expect(find.text('Vật lý'), findsWidgets);
      expect(find.text('Hóa học'), findsWidgets);
      expect(find.text('Sinh học'), findsWidgets);
      expect(find.text('Lịch sử'), findsWidgets);
      expect(find.text('Địa lý'), findsWidgets);
      expect(tester.takeException(), isNull);
    },
  );
}
