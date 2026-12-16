import 'package:ashadeep/features/student/screens/student_game_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('StudentGameScreen hiển thị fallback non-web và back button', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: StudentGameScreen()));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('Cứu Bóng Đèn'), findsOneWidget);
    expect(find.text('Trò chơi hiện có trên web'), findsOneWidget);
    expect(find.byType(BackButton), findsOneWidget);
  });
}
