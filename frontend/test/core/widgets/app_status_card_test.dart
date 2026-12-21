import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ashadeep/core/intro/book_mascot_painter.dart';
import 'package:ashadeep/core/theme/app_colors.dart';
import 'package:ashadeep/core/theme/app_typography.dart';
import 'package:ashadeep/core/widgets/app_status_card.dart';

Widget _card({
  required StatusTone tone,
  double width = 600,
  VoidCallback? onRetry,
  bool mascotOnRight = false,
  Brightness brightness = Brightness.light,
  IntroPalette? palette,
}) {
  return MaterialApp(
    theme: ThemeData(
      brightness: brightness,
      colorScheme: ColorScheme.fromSeed(
        seedColor: AppColors.primary,
        brightness: brightness,
      ),
    ),
    home: Scaffold(
      body: SizedBox(
        width: width,
        height: 600,
        child: AppStatusCard(
          title: 'Không thể tải dữ liệu',
          message: 'Kiểm tra kết nối rồi thử lại.',
          tone: tone,
          onRetry: onRetry,
          mascotOnRight: mascotOnRight,
          palette: palette,
        ),
      ),
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    AppTypography.initialize();
  });

  testWidgets('ba tone hiển thị đúng tiêu đề/nội dung và màu khác nhau', (
    tester,
  ) async {
    final colors = <Color>[];

    for (final tone in StatusTone.values) {
      await tester.pumpWidget(_card(tone: tone));
      await tester.pumpAndSettle();

      expect(find.text('Không thể tải dữ liệu'), findsOneWidget);
      expect(find.text('Kiểm tra kết nối rồi thử lại.'), findsOneWidget);
      colors.add(
        tester.widget<Text>(find.text('Không thể tải dữ liệu')).style!.color!,
      );
    }

    expect(colors.toSet().length, 3);
    expect(tester.takeException(), isNull);
  });

  testWidgets('onRetry được gọi đúng một lần khi bấm Thử lại', (tester) async {
    var calls = 0;
    await tester.pumpWidget(_card(tone: StatusTone.error, onRetry: () => calls++));
    await tester.pumpAndSettle();

    expect(find.text('Thử lại'), findsOneWidget);
    await tester.tap(find.text('Thử lại'));
    await tester.pump();

    expect(calls, 1);
  });

  testWidgets('không có onRetry thì không hiển thị nút', (tester) async {
    await tester.pumpWidget(_card(tone: StatusTone.info));
    await tester.pumpAndSettle();

    expect(find.text('Thử lại'), findsNothing);
  });

  testWidgets('mascot nằm ngoài semantics', (tester) async {
    await tester.pumpWidget(_card(tone: StatusTone.warning));
    await tester.pumpAndSettle();

    // Icon trong FilledButton cũng có ExcludeSemantics, nên chỉ kiểm tra
    // ancestor trực tiếp của mascot.
    final mascotSemantics = find.ancestor(
      of: find.byType(FittedBox),
      matching: find.byType(ExcludeSemantics),
    );
    expect(mascotSemantics, findsOneWidget);
    expect(
      tester.widget<ExcludeSemantics>(mascotSemantics).excluding,
      isTrue,
    );
  });

  testWidgets('màu tối và palette override vẽ được không lỗi', (tester) async {
    await tester.pumpWidget(
      _card(tone: StatusTone.error, brightness: Brightness.dark),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(
      _card(tone: StatusTone.error, palette: IntroPalette.dark),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('width < 320 xếp dọc, mascot ở trên tiêu đề', (tester) async {
    await tester.pumpWidget(_card(tone: StatusTone.error, width: 280));
    await tester.pumpAndSettle();

    final mascotCenter = tester.getCenter(find.byType(FittedBox));
    final titleCenter = tester.getCenter(find.text('Không thể tải dữ liệu'));
    expect(mascotCenter.dy, lessThan(titleCenter.dy));
    expect(tester.takeException(), isNull);
  });

  testWidgets('mascotOnRight đảo vị trí mascot sang phải', (tester) async {
    await tester.pumpWidget(
      _card(tone: StatusTone.error, mascotOnRight: false),
    );
    await tester.pumpAndSettle();
    final left = tester.getCenter(find.byType(FittedBox)).dx;
    final leftTitle = tester.getCenter(find.text('Không thể tải dữ liệu')).dx;
    expect(left, lessThan(leftTitle));

    await tester.pumpWidget(_card(tone: StatusTone.error, mascotOnRight: true));
    await tester.pumpAndSettle();
    final right = tester.getCenter(find.byType(FittedBox)).dx;
    final rightTitle = tester.getCenter(find.text('Không thể tải dữ liệu')).dx;
    expect(right, greaterThan(rightTitle));
  });
}
