import 'package:ashadeep/core/services/academic_service.dart';
import 'package:ashadeep/core/services/timetable_service.dart';
import 'package:ashadeep/features/admin/screens/edit_timetable_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets(
    'EditTimetableScreen renders cleanly on 360px & 1280px and saves day timetable',
    (tester) async {
      final timetableService = TimetableService.forTesting(forceDemoMode: true);
      final academicService = AcademicService.forTesting(forceDemoMode: true);

      for (final size in [const Size(360, 780), const Size(1280, 800)]) {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;

        await tester.pumpWidget(
          MaterialApp(
            home: EditTimetableScreen(
              timetableService: timetableService,
              academicService: academicService,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Quản lý thời khóa biểu'), findsOneWidget);
        expect(find.text('Tiết 1'), findsOneWidget);
        expect(tester.takeException(), isNull);
      }

      await tester.tap(find.byKey(const ValueKey('btn_save_timetable')));
      await tester.pumpAndSettle();
      expect(find.text('Đã lưu thời khóa biểu!'), findsOneWidget);
      expect(tester.takeException(), isNull);

      addTearDown(tester.view.resetPhysicalSize);
    },
  );
}
