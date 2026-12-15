import 'package:ashadeep/core/services/auth_service.dart';
import 'package:ashadeep/features/teacher/screens/teacher_materials_screen.dart';
import 'package:flutter/material.dart';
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

        expect(find.byKey(const ValueKey('teacher_materials_storage_chip')), findsOneWidget);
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
}
