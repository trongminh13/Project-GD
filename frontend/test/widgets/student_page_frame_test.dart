import 'package:ashadeep/features/student/widgets/student_page_frame.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('StudentPageFrame', () {
    testWidgets('renders a square frame capped at 1240 and centred', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1600, 1200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: StudentPageFrame(
              frameKey: Key('frame-under-test'),
              child: SizedBox(height: 100, child: Text('noi dung')),
            ),
          ),
        ),
      );

      expect(find.byType(StudentPageFrame), findsOneWidget);
      final frame = find.byKey(const Key('frame-under-test'));
      expect(frame, findsOneWidget);
      expect(tester.getSize(frame).width, lessThanOrEqualTo(1240));

      final decorated = tester.widget<DecoratedBox>(frame);
      final decoration = decorated.decoration as BoxDecoration;
      expect(decoration.borderRadius, isNull);
      expect(decoration.border, isNotNull);
    });

    testWidgets('keeps the child full width inside the frame', (tester) async {
      tester.view.physicalSize = const Size(1600, 1200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      const childKey = Key('frame-child');
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: StudentPageFrame(child: SizedBox(key: childKey, height: 40)),
          ),
        ),
      );

      expect(tester.getSize(find.byKey(childKey)).width, greaterThan(0));
      expect(
        tester.getSize(find.byKey(childKey)).width,
        lessThanOrEqualTo(1240),
      );
    });
  });
}
