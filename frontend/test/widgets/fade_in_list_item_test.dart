import 'package:ashadeep/core/widgets/fade_in_list_item.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('FadeInListItem', () {
    testWidgets('renders child and animates cleanly', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: FadeInListItem(
              index: 2,
              duration: Duration(milliseconds: 400),
              offset: 24.0,
              child: Text('Animated Card'),
            ),
          ),
        ),
      );

      expect(find.text('Animated Card'), findsOneWidget);
      await tester.pumpAndSettle();
      expect(find.text('Animated Card'), findsOneWidget);
    });

    testWidgets('cancels delay timer safely when disposed early', (
      tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: FadeInListItem(index: 5, child: Text('Early Dispose')),
          ),
        ),
      );

      // Unmount immediately before the 500ms staggered timer fires.
      await tester.pumpWidget(
        const MaterialApp(home: Scaffold(body: SizedBox.shrink())),
      );
      await tester.pump(const Duration(milliseconds: 50));
    });

    testWidgets(
      'renders child directly without FadeTransition when animate is false',
      (tester) async {
        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: FadeInListItem(
                index: 2,
                animate: false,
                child: Text('Instant Card'),
              ),
            ),
          ),
        );

        expect(find.text('Instant Card'), findsOneWidget);
        expect(
          find.descendant(
            of: find.byType(FadeInListItem),
            matching: find.byType(FadeTransition),
          ),
          findsNothing,
        );
      },
    );

    testWidgets('renders child directly without FadeTransition when animate is false', (
      tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: FadeInListItem(
              index: 2,
              animate: false,
              child: Text('Instant Card'),
            ),
          ),
        ),
      );

      expect(find.text('Instant Card'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(FadeInListItem),
          matching: find.byType(FadeTransition),
        ),
        findsNothing,
      );
    });
  });
}
