import 'package:ashadeep/features/auth/widgets/web_portal_landing.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  group('WebPortalLanding Responsive Layout', () {
    for (final size in const [
      Size(360, 800),
      Size(640, 900),
      Size(767, 900),
      Size(768, 1024),
      Size(820, 1180),
      Size(1024, 768),
      Size(1280, 800),
    ]) {
      testWidgets(
        'no overflow and header does not overlap Hero at ${size.width.toInt()}x${size.height.toInt()}',
        (tester) async {
          final errors = <FlutterErrorDetails>[];
          final originalOnError = FlutterError.onError;
          FlutterError.onError = (details) {
            errors.add(details);
          };

          addTearDown(() {
            FlutterError.onError = originalOnError;
            tester.view.resetPhysicalSize();
            tester.view.resetDevicePixelRatio();
          });

          try {
            tester.view.devicePixelRatio = 1.0;
            tester.view.physicalSize = size;

            await tester.pumpWidget(
              MaterialApp(
                home: Scaffold(
                  body: WebPortalLanding(onOpenLogin: ({presetRole}) {}),
                ),
              ),
            );
            await tester.pump(const Duration(milliseconds: 600));
          } finally {
            FlutterError.onError = originalOnError;
          }

          expect(
            errors,
            isEmpty,
            reason:
                'Unexpected layout/overflow errors at $size: ${errors.map((e) => e.exceptionAsString()).join('\n')}',
          );

          final headerRect = tester.getRect(
            find.byKey(const ValueKey('landing-sticky-header')),
          );
          final eyebrowRect = tester.getRect(
            find.byKey(const ValueKey('landing-hero-eyebrow')),
          );
          final titleRect = tester.getRect(
            find.byKey(const ValueKey('landing-hero-title')),
          );

          expect(
            headerRect.bottom,
            lessThanOrEqualTo(eyebrowRect.top),
            reason: 'Header overlaps Hero eyebrow at $size',
          );
          expect(
            headerRect.bottom,
            lessThanOrEqualTo(titleRect.top),
            reason: 'Header overlaps Hero title at $size',
          );

          if (size.width < 1024) {
            expect(
              find.byKey(const ValueKey('landing-mobile-menu-btn')),
              findsOneWidget,
            );
            expect(find.text('Đăng nhập'), findsOneWidget);
          } else {
            expect(
              find.byKey(const ValueKey('landing-mobile-menu-btn')),
              findsNothing,
            );
            expect(find.text('Đăng nhập cổng trường'), findsOneWidget);
          }
        },
      );
    }
  });
}
