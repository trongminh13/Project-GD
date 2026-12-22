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

  group('WebChristmasSnowOverlay.shouldEnableByDefault policy', () {
    test('chỉ tự bật trên Web trong đợt 20/12/2026 – hết 31/03/2027', () {
      expect(
        WebChristmasSnowOverlay.shouldEnableByDefault(
          isWeb: true,
          now: DateTime(2026, 12, 20),
          envOverride: '',
        ),
        isTrue,
      );
      expect(
        WebChristmasSnowOverlay.shouldEnableByDefault(
          isWeb: true,
          now: DateTime(2026, 12, 24, 15, 30),
          envOverride: '',
        ),
        isTrue,
      );
      expect(
        WebChristmasSnowOverlay.shouldEnableByDefault(
          isWeb: true,
          now: DateTime(2027, 1, 15),
          envOverride: '',
        ),
        isTrue,
      );
      expect(
        WebChristmasSnowOverlay.shouldEnableByDefault(
          isWeb: true,
          now: DateTime(2027, 3, 31, 23, 59, 59),
          envOverride: '',
        ),
        isTrue,
      );

      // Ngoài đợt 20/12/2026 – 31/03/2027 -> tự tắt
      expect(
        WebChristmasSnowOverlay.shouldEnableByDefault(
          isWeb: true,
          now: DateTime(2026, 12, 19, 23, 59),
          envOverride: '',
        ),
        isFalse,
      );
      expect(
        WebChristmasSnowOverlay.shouldEnableByDefault(
          isWeb: true,
          now: DateTime(2027, 4, 1, 0, 0),
          envOverride: '',
        ),
        isFalse,
      );
      expect(
        WebChristmasSnowOverlay.shouldEnableByDefault(
          isWeb: true,
          now: DateTime(2027, 5, 10),
          envOverride: '',
        ),
        isFalse,
      );
      expect(
        WebChristmasSnowOverlay.shouldEnableByDefault(
          isWeb: true,
          now: DateTime(2027, 12, 24),
          envOverride: '',
        ),
        isFalse,
      );
    });

    test('tắt hoàn toàn trên Mobile/Desktop native và tôn trọng ENABLE_SNOW_OVERLAY', () {
      expect(
        WebChristmasSnowOverlay.shouldEnableByDefault(
          isWeb: false,
          now: DateTime(2026, 12, 24),
          envOverride: 'true',
        ),
        isFalse,
      );
      expect(
        WebChristmasSnowOverlay.shouldEnableByDefault(
          isWeb: true,
          now: DateTime(2026, 12, 24),
          envOverride: 'false',
        ),
        isFalse,
      );
      expect(
        WebChristmasSnowOverlay.shouldEnableByDefault(
          isWeb: true,
          now: DateTime(2027, 7, 15),
          envOverride: 'true',
        ),
        isTrue,
      );
    });
  });
}
