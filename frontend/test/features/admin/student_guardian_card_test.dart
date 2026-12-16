import 'package:ashadeep/core/services/academic_service.dart';
import 'package:ashadeep/features/admin/widgets/student_guardian_card.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets(
    'StudentGuardianCard renders cleanly and supports linking & unlinking guardian',
    (tester) async {
      final service = AcademicService.forTesting(forceDemoMode: true);
      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1.0;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: StudentGuardianCard(
                studentId: '1',
                academicService: service,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Phụ huynh liên kết'), findsOneWidget);
      expect(find.text('Nguyễn Văn An'), findsOneWidget);

      // Link a second guardian
      await tester.tap(find.byKey(const ValueKey('btn_link_guardian')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('input_guardian_phone')),
        '0988777666',
      );
      await tester.tap(find.byKey(const ValueKey('btn_confirm_link_guardian')));
      await tester.pumpAndSettle();

      expect(find.text('Phụ huynh (0988777666)'), findsOneWidget);

      // Unlink the initial guardian (guardianId 301)
      await tester.tap(find.byKey(const ValueKey('unlink_guardian_301')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Gỡ liên kết').last);
      await tester.pumpAndSettle();

      expect(find.text('Nguyễn Văn An'), findsNothing);
      expect(tester.takeException(), isNull);

      addTearDown(tester.view.resetPhysicalSize);
    },
  );
}
