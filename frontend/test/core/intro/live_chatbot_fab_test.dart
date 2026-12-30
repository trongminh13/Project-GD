import 'package:ashadeep/core/intro/live_chatbot_fab.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lottie/lottie.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  group('LiveChatbotFab', () {
    testWidgets('uses responsive size (74 desktop, 62 mobile) and Semantics label', (
      tester,
    ) async {
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      tester.view.physicalSize = const Size(1280, 720);
      tester.view.devicePixelRatio = 1.0;

      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Stack(
              children: [LiveChatbotFab()],
            ),
          ),
        ),
      );
      await tester.pump();

      final fabFinder = find.byKey(const ValueKey('live_chatbot_fab'));
      expect(fabFinder, findsOneWidget);
      expect(tester.getSize(fabFinder), const Size(74, 74));
      expect(find.byType(Lottie), findsOneWidget);
      expect(find.bySemanticsLabel('Mở trợ lý ảo'), findsOneWidget);

      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      await tester.pump();

      expect(tester.getSize(fabFinder), const Size(62, 62));
    });

    testWidgets('shows SnackBar on default tap inside Scaffold', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Stack(
              children: [LiveChatbotFab()],
            ),
          ),
        ),
      );
      await tester.pump();

      await tester.tap(find.byKey(const ValueKey('live_chatbot_fab')));
      await tester.pump();

      expect(
        find.text('Trợ lý ảo đang được phát triển và sẽ sớm ra mắt!'),
        findsOneWidget,
      );
    });

    testWidgets(
      'invokes custom onTap callback and falls back to AlertDialog without ScaffoldMessenger',
      (tester) async {
        var tapped = 0;
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Stack(
                children: [LiveChatbotFab(onTap: () => tapped += 1)],
              ),
            ),
          ),
        );
        await tester.pump();

        await tester.tap(find.byKey(const ValueKey('live_chatbot_fab')));
        await tester.pump();
        expect(tapped, 1);

        // Without Scaffold/ScaffoldMessenger, fallback shows AlertDialog.
        await tester.pumpWidget(
          const MaterialApp(
            home: Stack(
              children: [LiveChatbotFab()],
            ),
          ),
        );
        await tester.pump();

        await tester.tap(find.byKey(const ValueKey('live_chatbot_fab')));
        await tester.pumpAndSettle();

        expect(find.text('Trợ lý ảo'), findsOneWidget);
        expect(
          find.text(
            'Chatbot AI hỗ trợ học tập đang được phát triển và sẽ sớm ra mắt!',
          ),
          findsOneWidget,
        );

        await tester.tap(find.text('Đóng'));
        await tester.pumpAndSettle();
        expect(find.text('Trợ lý ảo'), findsNothing);
      },
    );

    testWidgets('respects disableAnimations and still handles onTap', (
      tester,
    ) async {
      var tapped = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: const MediaQueryData(disableAnimations: true),
            child: Scaffold(
              body: Stack(
                children: [LiveChatbotFab(onTap: () => tapped += 1)],
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      await tester.tap(find.byKey(const ValueKey('live_chatbot_fab')));
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(tapped, 1);
    });
  });
}
