import 'package:ashadeep/core/services/auth_service.dart';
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
      expect(tester.takeException(), isNull);
    },
  );
}
