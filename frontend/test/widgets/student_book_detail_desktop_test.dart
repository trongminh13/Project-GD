import 'package:ashadeep/features/student/screens/student_book_detail_screen.dart';
import 'package:ashadeep/features/student/screens/student_book_reader_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const Map<String, dynamic> _sampleBook = {
  'id': 101,
  'title': 'SGK Toán 1 - Tập 1',
  'subjectName': 'Toán',
  'teacherName': 'Cô Lê Thu Hà',
  'fileType': 'PDF',
  'fileSize': '12.4 MB',
  'pageCount': 118,
  'lastReadPage': 14,
  'createdAt': '2026-10-12T08:00:00',
};

void main() {
  testWidgets(
    'StudentBookDetailScreen trên Desktop (1440x900) hiển thị bố cục 2 cột, không sticky bottom bar và không hiện đường dẫn Android',
    (tester) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        const MaterialApp(home: StudentBookDetailScreen(data: _sampleBook)),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('book_detail_desktop_frame')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('book_detail_themed_backdrop')),
        findsOneWidget,
      );
      final scaffold = tester.widget<Scaffold>(find.byType(Scaffold));
      expect(scaffold.backgroundColor, Colors.transparent);
      expect(scaffold.bottomNavigationBar, isNull);

      expect(find.text('Đọc tiếp trang 14'), findsOneWidget);
      expect(find.text('Mục lục bài học (5 phần)'), findsOneWidget);
      expect(
        find.text('Đọc trực tuyến trên trình duyệt · Tự động lưu trang đọc'),
        findsOneWidget,
      );
      expect(find.textContaining('storage/emulated/0'), findsNothing);
      expect(find.textContaining('4G'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'StudentBookDetailScreen trên Mobile (390x844) giữ bố cục dọc và sticky bottomNavigationBar',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        const MaterialApp(home: StudentBookDetailScreen(data: _sampleBook)),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('book_detail_desktop_frame')),
        findsNothing,
      );
      expect(
        find.byKey(const ValueKey('book_detail_themed_backdrop')),
        findsOneWidget,
      );
      final scaffold = tester.widget<Scaffold>(find.byType(Scaffold));
      expect(scaffold.backgroundColor, Colors.transparent);
      expect(scaffold.bottomNavigationBar, isNotNull);
      expect(find.text('Đọc sách ngay'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'StudentBookReaderScreen trên Desktop mở Mục lục dạng Dialog thay vì BottomSheet',
    (tester) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        const MaterialApp(
          home: StudentBookReaderScreen(
            data: _sampleBook,
            initialPage: 1,
            demoMode: true,
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 200));

      await tester.tap(find.byTooltip('Mục lục'));
      await tester.pumpAndSettle();

      expect(find.byType(Dialog), findsOneWidget);
      expect(find.text('Mục lục sách điện tử'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
