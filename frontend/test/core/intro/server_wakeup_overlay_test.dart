import 'package:ashadeep/core/intro/book_mascot_painter.dart';
import 'package:ashadeep/core/intro/server_wakeup_overlay.dart';
import 'package:ashadeep/core/intro/splash_backdrop.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  group('ServerWakeupOverlay', () {
    test('copyForElapsed returns expected copy for each time tier', () {
      final c1 = ServerWakeupOverlay.copyForElapsed(const Duration(seconds: 6));
      expect(c1.title, contains('Đang đánh thức máy chủ lớp học'));
      expect(c1.title.toLowerCase(), isNot(contains('đang vào trang chủ')));
      expect(c1.subtitle.toLowerCase(), isNot(contains('đang vào trang chủ')));

      final c2 = ServerWakeupOverlay.copyForElapsed(
        const Duration(seconds: 25),
      );
      expect(c2.title, contains('khởi động sau giờ nghỉ'));

      final c3 = ServerWakeupOverlay.copyForElapsed(
        const Duration(seconds: 75),
      );
      expect(c3.title, contains('thư viện và phòng thực hành'));
    });

    testWidgets(
      'uses SplashBackdrop + BookMascotPainter (royalBlue), shows hint, and invokes onCancel',
      (tester) async {
        bool cancelled = false;
        final copy = ServerWakeupOverlay.copyForElapsed(
          const Duration(seconds: 12),
        );

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Stack(
                children: [
                  ServerWakeupOverlay(
                    title: copy.title,
                    subtitle: copy.subtitle,
                    elapsed: const Duration(seconds: 12),
                    onCancel: () => cancelled = true,
                  ),
                ],
              ),
            ),
          ),
        );

        expect(find.byType(SplashBackdrop), findsOneWidget);
        final mascotPaint = tester.widgetList<CustomPaint>(
          find.byType(CustomPaint),
        );
        expect(
          mascotPaint.any((p) => p.painter is BookMascotPainter),
          isTrue,
        );
        final painter = mascotPaint
            .map((p) => p.painter)
            .whereType<BookMascotPainter>()
            .first;
        expect(painter.palette, equals(IntroPalette.royalBlue));
        expect(painter.palette.line, equals(const Color(0xFF5C72AA)));
        expect(painter.palette.outlineColor, equals(const Color(0xFFF5F6F7)));
        expect(painter.palette.outlineWidth, greaterThan(0));
        expect(find.text(copy.title), findsOneWidget);
        expect(find.text(copy.subtitle), findsOneWidget);
        expect(find.text('Đã chờ 12s'), findsOneWidget);
        expect(
          find.text(
            'Nếu mạng yếu hoặc mất kết nối, bấm Hủy để kiểm tra Wi-Fi/4G.',
          ),
          findsOneWidget,
        );

        await tester.tap(find.text('Hủy'));
        await tester.pump();
        expect(cancelled, isTrue);
      },
    );
  });
}
