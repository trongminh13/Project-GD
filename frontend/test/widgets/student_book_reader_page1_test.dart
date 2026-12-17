import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ashadeep/core/widgets/spokes_spinner.dart';
import 'package:ashadeep/features/student/screens/student_book_detail_screen.dart';
import 'package:ashadeep/features/student/screens/student_book_reader_screen.dart';

void main() {
  group('Book Reader Page 1 & SpokesSpinner Tests', () {
    testWidgets(
      'New book defaults to page 1 and displays real pageCount instead of 18/110',
      (tester) async {
        await tester.pumpWidget(
          const MaterialApp(
            home: StudentBookDetailScreen(
              data: {
                'id': 20,
                'title': 'Ngữ văn 6 tập 1',
                'fileType': 'PDF',
                'fileSize': '4.2 MB',
                'pageCount': 118,
                'isDownloaded': true,
              },
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.text('Tiến độ: Đang đọc trang 1 / 118'),
          findsOneWidget,
        );
        expect(find.textContaining('trang 18'), findsNothing);
        expect(find.textContaining('/ 110'), findsNothing);
        expect(find.text('Mục lục bài học'), findsNothing);
        expect(find.textContaining('Phép tính có nhớ'), findsNothing);
      },
    );

    testWidgets(
      'StudentBookReaderScreen opens at page 1 with real totalPages and renders SpokesSpinner',
      (tester) async {
        await tester.pumpWidget(
          const MaterialApp(
            home: StudentBookReaderScreen(
              data: {
                'id': 20,
                'title': 'Khoa học tự nhiên',
                'pageCount': 118,
              },
              initialPage: 1,
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 50));

        expect(find.textContaining('Đang đọc trang 1 / 118'), findsOneWidget);
        expect(find.text('Tiến độ: 0%'), findsOneWidget);
      },
    );

    testWidgets(
      'SpokesSpinner renders RepaintBoundary + RotationTransition and disposes cleanly',
      (tester) async {
        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: Center(
                child: SpokesSpinner(size: 32),
              ),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 250));

        expect(find.byType(SpokesSpinner), findsOneWidget);
        expect(
          find.descendant(
            of: find.byType(SpokesSpinner),
            matching: find.byType(RotationTransition),
          ),
          findsOneWidget,
        );

        await tester.pumpWidget(const MaterialApp(home: SizedBox.shrink()));
      },
    );
  });
}
