import 'package:ashadeep/core/services/auth_service.dart';
import 'package:ashadeep/features/admin/screens/send_notices_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets(
    'SendNoticesScreen renders cleanly on 360px & 1280px and supports EVENT fields',
    (tester) async {
      final authService = AuthService();

      for (final size in [const Size(360, 780), const Size(1280, 800)]) {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;

        await tester.pumpWidget(
          MaterialApp(home: SendNoticesScreen(authService: authService)),
        );
        await tester.pumpAndSettle();

        expect(find.text('Gửi thông báo'), findsOneWidget);
        await tester.tap(find.byKey(const ValueKey('chip_type_event')));
        await tester.pumpAndSettle();

        expect(find.byKey(const ValueKey('input_event_date')), findsOneWidget);
        expect(find.byKey(const ValueKey('input_event_location')), findsOneWidget);
        expect(tester.takeException(), isNull);
      }

      addTearDown(tester.view.resetPhysicalSize);
    },
  );
}
