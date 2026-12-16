import 'package:ashadeep/core/services/timetable_service.dart';
import 'package:ashadeep/features/parent/screens/parent_timetable_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets(
    'ParentTimetableScreen renders cleanly on 360px & 1280px and loads student timetable',
    (tester) async {
      final service = TimetableService.forTesting(forceDemoMode: true);

      for (final size in [const Size(360, 780), const Size(1280, 800)]) {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;

        await tester.pumpWidget(
          MaterialApp(
            home: ParentTimetableScreen(
              studentId: '101',
              timetableService: service,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Class Timetable'), findsOneWidget);
        expect(find.text('Toán học'), findsOneWidget);
        expect(tester.takeException(), isNull);
      }

      addTearDown(tester.view.resetPhysicalSize);
    },
  );
}
