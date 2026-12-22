import 'dart:ui' as ui;

import 'package:ashadeep/core/page_flip/material_pdf_page_image_source.dart';
import 'package:ashadeep/core/page_flip/page_flip_view.dart';
import 'package:ashadeep/core/page_flip/page_image_window.dart';
import 'package:ashadeep/features/student/screens/student_book_reader_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeSource implements PageImageSource {
  _FakeSource({required this.failTimes});
  int failTimes;
  int loadCalls = 0;

  @override
  Future<ui.Image> load(int index, {required int targetWidth, bool thumbnail = false}) async {
    loadCalls++;
    if (failTimes > 0) {
      failTimes--;
      throw const BookPageLoadException(
        kind: BookPageLoadFailureKind.networkCors,
        userMessage: 'Không thể tải trang sách. Vui lòng kiểm tra kết nối và thử lại.',
        logMessage: 'test network/CORS (không xác định)',
      );
    }
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    canvas.drawRect(Rect.fromLTWH(0, 0, targetWidth.toDouble(), 100), Paint()..color = const Color(0xFFFFFFFF));
    final picture = recorder.endRecording();
    return picture.toImage(targetWidth, 100);
  }
}

Future<void> _waitUntil(bool Function() condition, {Duration timeout = const Duration(seconds: 2)}) async {
  final deadline = DateTime.now().add(timeout);
  while (!condition()) {
    if (DateTime.now().isAfter(deadline)) {
      throw TestFailure('Timeout waiting for condition');
    }
    await Future<void>.delayed(const Duration(milliseconds: 10));
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('real book: thiếu fileId thì báo lỗi, không fallback mock', () async {
    final source = MaterialPdfPageImageSource(
      fileId: null,
      bookData: const {'id': 99, 'title': 'Sách thật'},
      demoMode: false,
    );

    expect(
      () => source.load(0, targetWidth: 800),
      throwsA(isA<BookPageLoadException>()),
    );
  });

  testWidgets('demo mode: vẫn render mock khi không có fileId thật', (tester) async {
    final source = MaterialPdfPageImageSource(
      fileId: null,
      bookData: const {'id': 99, 'title': 'Sách demo', 'subjectName': 'Toán'},
      demoMode: true,
    );

    await tester.runAsync(() async {
      final image = await source.load(0, targetWidth: 400);
      expect(image.width, greaterThan(0));
      image.dispose();
    });
  });

  testWidgets('real book lỗi tải trang: không mock, retry gọi lại và thành công', (tester) async {
    await tester.runAsync(() async {
      final src = _FakeSource(failTimes: 1);
      final w = PageImageWindow(source: src, pageCount: 3, targetWidth: 400);
      w.setCenter(0);
      await _waitUntil(() => w.isFailed(0));

      expect(w.imageOf(0), isNull); // không có ảnh mock/fallback
      expect(w.isFailed(0), isTrue);

      w.retry(0);
      await _waitUntil(() => w.imageOf(0) != null);

      expect(w.isFailed(0), isFalse);
      expect(w.imageOf(0), isNotNull);
      expect(src.loadCalls, greaterThanOrEqualTo(2));
      w.dispose();
    });
  });

  testWidgets('real book thiếu metadata chương hiển thị "Chưa có dữ liệu"', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: StudentBookReaderScreen(
          data: {'id': 99, 'title': 'Sách thật', 'subjectName': 'Toán'},
          initialPage: 1,
          demoMode: false,
        ),
      ),
    );
    await tester.pump();

    expect(find.text('Chưa có dữ liệu'), findsOneWidget);
    expect(find.textContaining('Mục lục đang cập nhật'), findsNothing);
    // Trước khi _loadToken() hoàn tất: chưa dựng PageFlipView để tránh gọi API không kèm token.
    expect(find.byType(PageFlipView), findsNothing);
    expect(find.text('Đang chuẩn bị phiên đọc...'), findsOneWidget);
  });

  testWidgets('demo mode vẫn hiển thị chapter mock', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: StudentBookReaderScreen(
          data: {'id': 1, 'title': 'Sách demo', 'subjectName': 'Toán'},
          initialPage: 1,
          demoMode: true,
        ),
      ),
    );
    await tester.pump();

    expect(find.text('Chưa có dữ liệu'), findsNothing);
    expect(find.textContaining('CHƯƠNG'), findsWidgets);
  });
}
