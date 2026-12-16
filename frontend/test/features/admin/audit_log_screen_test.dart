import 'package:ashadeep/core/services/audit_log_service.dart';
import 'package:ashadeep/features/admin/screens/audit_log_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets(
    'AuditLogScreen renders cleanly on 360px & 1280px and filters by action',
    (tester) async {
      final service = AuditLogService.forTesting(forceDemoMode: true);

      for (final size in [const Size(360, 780), const Size(1280, 800)]) {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;

        await tester.pumpWidget(
          MaterialApp(home: AuditLogScreen(auditLogService: service)),
        );
        await tester.pumpAndSettle();

        expect(find.text('Nhật ký kiểm toán hệ thống'), findsOneWidget);
        expect(find.text('ADMIN_RESET_PASSWORD'), findsOneWidget);
        expect(find.text('UPDATE_TIMETABLE'), findsOneWidget);
        expect(tester.takeException(), isNull);
      }

      await tester.tap(find.byKey(const ValueKey('filter_audit_UPDATE_TIMETABLE')));
      await tester.pumpAndSettle();

      expect(find.text('UPDATE_TIMETABLE'), findsOneWidget);
      expect(find.text('ADMIN_RESET_PASSWORD'), findsNothing);
      expect(tester.takeException(), isNull);

      addTearDown(tester.view.resetPhysicalSize);
    },
  );
}
