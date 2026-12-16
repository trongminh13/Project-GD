import 'package:ashadeep/core/widgets/web_christmas_snow_overlay.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets(
    'WebChristmasSnowOverlay hiển thị tuyết rơi khi enabled=true và không chặn bấm nút bên dưới',
    (tester) async {
      int taps = 0;

      await tester.pumpWidget(
        MaterialApp(
          home: WebChristmasSnowOverlay(
            enabled: true,
            child: Scaffold(
              body: Center(
                child: ElevatedButton(
                  onPressed: () => taps++,
                  child: const Text('Bấm thử'),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.pump(const Duration(milliseconds: 300));
      expect(
        find.byKey(const ValueKey('web_christmas_snow_paint')),
        findsOneWidget,
      );

      await tester.tap(find.text('Bấm thử'));
      await tester.pump(const Duration(milliseconds: 200));
      expect(taps, 1);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'WebChristmasSnowOverlay không render lớp tuyết khi enabled=false',
    (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: WebChristmasSnowOverlay(
            enabled: false,
            child: Scaffold(body: Text('Nội dung chính')),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('web_christmas_snow_paint')),
        findsNothing,
      );
      expect(find.text('Nội dung chính'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
