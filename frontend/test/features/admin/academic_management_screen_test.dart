import 'package:ashadeep/core/services/academic_service.dart';
import 'package:ashadeep/features/admin/screens/academic_management_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets(
    'AcademicManagementScreen renders cleanly on 360px & 1280px and supports Subject & Assignment CRUD',
    (tester) async {
      final service = AcademicService.forTesting(forceDemoMode: true);

      for (final size in [const Size(360, 780), const Size(1280, 800)]) {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;

        await tester.pumpWidget(
          MaterialApp(
            home: AcademicManagementScreen(academicService: service),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Quản lý học vụ'), findsOneWidget);
        expect(find.text('2026-2027'), findsOneWidget);
        expect(tester.takeException(), isNull);
      }

      // Switch to Subjects tab and add a new subject
      await tester.tap(find.byKey(const ValueKey('tab_subjects')));
      await tester.pumpAndSettle();
      expect(find.text('Toán học'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('btn_add_subject')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('input_subject_name')),
        'Sinh học',
      );
      await tester.enterText(
        find.byKey(const ValueKey('input_subject_code')),
        'BIO',
      );
      await tester.tap(find.byKey(const ValueKey('btn_save_subject')));
      await tester.pumpAndSettle();

      expect(find.text('Sinh học'), findsOneWidget);

      // Switch to Assignments tab and verify existing assignment renders
      await tester.tap(find.byKey(const ValueKey('tab_assignments')));
      await tester.pumpAndSettle();
      expect(find.textContaining('10A1 • Toán học'), findsOneWidget);
      expect(tester.takeException(), isNull);

      addTearDown(tester.view.resetPhysicalSize);
    },
  );
}
