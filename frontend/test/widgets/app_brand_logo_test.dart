import 'package:ashadeep/core/widgets/app_brand_logo.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets(
    'AppBrandLogo tính đúng kích thước innerWidth/innerHeight khi có padding (không trừ kép)',
    (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Center(
              child: AppBrandLogo(
                size: 80,
                padding: EdgeInsets.all(12),
                circular: true,
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      expect(tester.getSize(find.byType(AppBrandLogo)), const Size(80, 80));
      expect(find.byType(ClipOval), findsOneWidget);

      final imageWidget = tester.widget<Image>(find.byType(Image));
      expect(imageWidget.width, 56.0);
      expect(imageWidget.height, 56.0);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'AppBrandLogo dùng ClipRRect mặc định khi circular=false và hỗ trợ padding bất đối xứng',
    (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Center(
              child: AppBrandLogo(
                size: 60,
                padding: EdgeInsets.symmetric(horizontal: 6, vertical: 10),
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.byType(ClipRRect), findsOneWidget);
      final imageWidget = tester.widget<Image>(find.byType(Image));
      expect(imageWidget.width, 48.0);
      expect(imageWidget.height, 40.0);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'AppBrandLogo áp dụng đúng backgroundColor sáng để giữ tương phản trên nền tối',
    (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            backgroundColor: Color(0xFF04091E),
            body: Center(
              child: AppBrandLogo(
                size: 40,
                backgroundColor: Colors.white,
                padding: EdgeInsets.all(4),
                fit: BoxFit.contain,
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      final logoFinder = find.byType(AppBrandLogo);
      final coloredBoxes = tester
          .widgetList<ColoredBox>(
            find.descendant(of: logoFinder, matching: find.byType(ColoredBox)),
          )
          .toList();
      expect(coloredBoxes.any((box) => box.color == Colors.white), isTrue);
      expect(tester.takeException(), isNull);
    },
  );
}
