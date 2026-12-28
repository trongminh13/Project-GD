import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:ashadeep/core/page_flip/material_pdf_page_image_source.dart';
import 'package:ashadeep/core/services/textbook_service.dart';
import 'package:ashadeep/core/widgets/app_error_presentation.dart';
import 'package:ashadeep/core/widgets/app_status_card.dart';
import 'package:ashadeep/features/student/screens/student_book_reader_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';

/// Ảnh PNG 1x1 hợp lệ dùng để kiểm tra hiển thị ảnh trong chế độ Zoom.
final Uint8List _validPngBytes = Uint8List.fromList(const <int>[
  0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0x00, 0x00, 0x00, 0x0D,
  0x49, 0x48, 0x44, 0x52, 0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01,
  0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4, 0x89, 0x00, 0x00, 0x00,
  0x0A, 0x49, 0x44, 0x41, 0x54, 0x78, 0x9C, 0x63, 0x00, 0x01, 0x00, 0x00,
  0x05, 0x00, 0x01, 0x0D, 0x0A, 0x2D, 0xB4, 0x00, 0x00, 0x00, 0x00, 0x49,
  0x45, 0x4E, 0x44, 0xAE, 0x42, 0x60, 0x82,
]);

class _FakeTextbookService extends TextbookService {
  _FakeTextbookService({
    this.progressResult = true,
    this.addNoteResult,
  }) : super.forTesting(forceDemoMode: false);

  final bool progressResult;
  final Map<String, dynamic>? addNoteResult;
  final List<int> progressCalls = <int>[];

  @override
  Future<List<Map<String, dynamic>>> getBookNotes(int textbookId) async => [];

  @override
  Future<bool> updateReadingProgress(int textbookId, int currentPage) async {
    progressCalls.add(currentPage);
    return progressResult;
  }

  @override
  Future<Map<String, dynamic>?> addBookNote({
    required int textbookId,
    required int pageNumber,
    String noteType = 'BOOKMARK',
    String? content,
  }) async {
    return addNoteResult;
  }

  @override
  Future<bool> deleteBookNote(int noteId) async => true;
}

void main() {
  group('StudentBookReaderScreen UX polish & lifecycle', () {
    test('mapHttpErrorPresentation(503) trả về serverBusyPresentation với nút Thử lại', () {
      final p = mapHttpErrorPresentation(503);
      expect(p, isNotNull);
      expect(p, serverBusyPresentation);
      expect(p!.tone, StatusTone.warning);
      expect(p.actionLabel, 'Thử lại');
      expect(p.display, ErrorDisplay.inline);

      const ex = BookPageLoadException(
        kind: BookPageLoadFailureKind.unknown,
        statusCode: 503,
        userMessage: 'busy',
        logMessage: 'busy',
      );
      expect(mapErrorPresentation(ex), serverBusyPresentation);
    });

    testWidgets('ReaderPageLoadingSkeleton đổi thông báo sau 3s và ưu tiên thông báo retry 503', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: ReaderPageLoadingSkeleton(
              pageNum: 7,
              isDarkMode: false,
            ),
          ),
        ),
      );
      expect(find.text('Đang mở trang 7...'), findsOneWidget);

      await tester.pump(const Duration(seconds: 3));
      expect(find.text('Trang này đang được xử lý, vui lòng đợi chút...'), findsOneWidget);

      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: ReaderPageLoadingSkeleton(
              pageNum: 7,
              isDarkMode: true,
              busyRetrySeconds: 2,
            ),
          ),
        ),
      );
      expect(find.text('Hệ thống đang bận, tự thử lại sau 2 giây...'), findsOneWidget);
    });

    testWidgets('Slider chỉ cập nhật preview khi onChanged và chỉ nhảy trang khi onChangeEnd', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: StudentBookReaderScreen(
            data: {'id': 101, 'title': 'Toán 1', 'subjectName': 'Toán', 'pageCount': 50},
            initialPage: 1,
            demoMode: true,
          ),
        ),
      );
      await tester.pump();

      final slider = tester.widget<Slider>(find.byType(Slider));
      slider.onChanged!(25);
      await tester.pump();
      expect(find.textContaining('Đang đọc trang 25 / 50'), findsOneWidget);
      expect(find.text('Đã tự động lưu trang 1'), findsOneWidget);

      slider.onChangeEnd!(25);
      await tester.pump();
      expect(find.text('Đã tự động lưu trang 25'), findsOneWidget);
    });

    testWidgets('Chạm chỉ báo trang mở _JumpToPageDialog, validate biên và đóng không lỗi dispose', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: StudentBookReaderScreen(
            data: {'id': 101, 'title': 'Toán 1', 'subjectName': 'Toán', 'pageCount': 50},
            initialPage: 1,
            demoMode: true,
          ),
        ),
      );
      await tester.pump();

      // Mở rồi bấm Hủy — kiểm tra không crash TextEditingController sau khi đóng dialog
      await tester.tap(find.textContaining('Đang đọc trang 1 / 50'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Hủy'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      // Mở lại, test biên 99 -> lỗi, sau đó nhập 32 -> nhảy trang 32 không lỗi
      await tester.tap(find.textContaining('Đang đọc trang 1 / 50'));
      await tester.pumpAndSettle();
      expect(find.text('Chuyển nhanh tới trang'), findsOneWidget);

      await tester.enterText(find.byType(TextField), '99');
      await tester.tap(find.text('Đi tới'));
      await tester.pump();
      expect(find.text('Nhập số trang từ 1 đến 50'), findsOneWidget);

      await tester.enterText(find.byType(TextField), '32');
      await tester.tap(find.text('Đi tới'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.textContaining('Đang đọc trang 32 / 50'), findsOneWidget);
    });

    testWidgets('Modal Mục lục dùng nền tối khi bật Dark Mode', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: StudentBookReaderScreen(
            data: {'id': 101, 'title': 'Toán 1', 'subjectName': 'Toán', 'pageCount': 118},
            initialPage: 1,
            demoMode: true,
          ),
        ),
      );
      await tester.pump();

      await tester.tap(find.byIcon(Icons.dark_mode_outlined));
      await tester.pump();
      await tester.tap(find.byIcon(Icons.menu_book_outlined));
      await tester.pumpAndSettle();

      final tocMaterial = tester.widget<Material>(
        find.ancestor(
          of: find.text('Mục lục sách điện tử'),
          matching: find.byType(Material),
        ).first,
      );
      expect(tocMaterial.color, const Color(0xFF1E1E1E));
    });

    testWidgets('Zoom mode dùng chung pageSource, hiển thị lỗi 503 và thử lại tải thành công', (tester) async {
      final tokenCompleter = Completer<String?>();
      var streamCalls = 0;
      final client = MockClient((req) async {
        if (req.url.path.endsWith('/pages/signed-urls')) {
          return http.Response(jsonEncode({'version': 1, 'urls': {}}), 200);
        }
        streamCalls++;
        if (streamCalls <= 3) {
          return http.Response('busy', 503);
        }
        return http.Response.bytes(_validPngBytes, 200);
      });

      final source = MaterialPdfPageImageSource(
        fileId: 55,
        baseUrl: 'https://api.example.com/api',
        bookData: const {'id': 88, 'title': 'Vật lý 10'},
        demoMode: false,
        tokenProvider: () async => 'tok',
        httpClient: client,
        delayFn: (_) async {},
      );

      await tester.pumpWidget(
        MaterialApp(
          home: StudentBookReaderScreen(
            data: const {'id': 88, 'fileId': 55, 'title': 'Vật lý 10', 'pageCount': 20},
            initialPage: 1,
            demoMode: false,
            textbookService: _FakeTextbookService(),
            pageSource: source,
            tokenProvider: () => tokenCompleter.future,
          ),
        ),
      );
      await tester.pump();

      // Chuyển sang Zoom trước khi token xong để tránh PageFlipView gọi trùng trang 1 trước Zoom
      await tester.tap(find.byIcon(Icons.zoom_in));
      await tester.pump();
      tokenCompleter.complete('tok');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(find.text('Trang sách đang được xử lý'), findsOneWidget);
      expect(streamCalls, 3);

      // Bấm "Thử lại" tại chỗ -> tải thành công và hiển thị đúng byte PNG từ Image.memory
      await tester.tap(find.text('Thử lại'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(streamCalls, 4);
      final imgWidget = tester.widget<Image>(find.byType(Image));
      expect(imgWidget.image, isA<MemoryImage>());
      expect((imgWidget.image as MemoryImage).bytes, equals(_validPngBytes));
    });

    testWidgets('Bookmark ở chế độ sách thật hoàn tác icon và báo lỗi khi API thất bại', (tester) async {
      final service = _FakeTextbookService(addNoteResult: null);

      await tester.pumpWidget(
        MaterialApp(
          home: StudentBookReaderScreen(
            data: const {'id': 88, 'title': 'Toán 10', 'pageCount': 20},
            initialPage: 1,
            demoMode: false,
            textbookService: service,
            tokenProvider: () async => 'tok',
          ),
        ),
      );
      await tester.pump();

      expect(find.byIcon(Icons.bookmark_border), findsOneWidget);
      await tester.tap(find.byIcon(Icons.bookmark_border));
      await tester.pumpAndSettle();

      // Hoàn tác về icon chưa đánh dấu và hiện thông báo lỗi
      expect(find.byIcon(Icons.bookmark_border), findsOneWidget);
      expect(find.byIcon(Icons.bookmark), findsNothing);
      expect(find.text('Không thể đánh dấu trang. Vui lòng thử lại.'), findsOneWidget);
    });

    testWidgets('Auto-save tiến độ debounce 1.5s và chỉ flush 1 lần duy nhất khi bấm back AppBar', (tester) async {
      final service = _FakeTextbookService(progressResult: true);

      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => ElevatedButton(
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => StudentBookReaderScreen(
                      data: const {'id': 88, 'title': 'Toán 10', 'pageCount': 50},
                      initialPage: 1,
                      demoMode: false,
                      textbookService: service,
                      tokenProvider: () async => 'tok',
                    ),
                  ),
                );
              },
              child: const Text('Mở sách'),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Mở sách'));
      await tester.pumpAndSettle();

      // Nhảy sang trang 12: trước 1.5s chưa gọi API
      final slider = tester.widget<Slider>(find.byType(Slider));
      slider.onChangeEnd!(12);
      await tester.pump(const Duration(milliseconds: 800));
      expect(service.progressCalls, isEmpty);

      // Sau 1.5s gọi đúng 1 lần và hiển thị "Đã lưu trang 12"
      await tester.pump(const Duration(milliseconds: 800));
      expect(service.progressCalls, [12]);
      expect(find.text('Đã lưu trang 12'), findsOneWidget);

      // Nhảy sang trang 20 rồi bấm back ngay trước khi hết debounce -> PopScope flush đúng 1 lần
      final slider2 = tester.widget<Slider>(find.byType(Slider));
      slider2.onChangeEnd!(20);
      await tester.pump();
      await tester.tap(find.byTooltip('Thoát trình đọc'));
      await tester.pumpAndSettle();

      expect(service.progressCalls, [12, 20]);
    });

    testWidgets('Khi debounce đang bay mà bấm back AppBar thì không gửi trùng PUT /progress', (tester) async {
      final completer = Completer<bool>();
      final calls = <int>[];
      final service = _InFlightTextbookService(calls: calls, pending: completer);

      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => ElevatedButton(
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => StudentBookReaderScreen(
                      data: const {'id': 88, 'title': 'Toán 10', 'pageCount': 50},
                      initialPage: 1,
                      demoMode: false,
                      textbookService: service,
                      tokenProvider: () async => 'tok',
                    ),
                  ),
                );
              },
              child: const Text('Mở sách'),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Mở sách'));
      await tester.pumpAndSettle();

      final slider = tester.widget<Slider>(find.byType(Slider));
      slider.onChangeEnd!(12);
      // Kích hoạt debounce nhưng CHƯA hoàn tất response PUT trang 12
      await tester.pump(const Duration(milliseconds: 1600));
      expect(calls, [12]);

      // Bấm back đúng lúc request PUT trang 12 đang bay -> PopScope không được bắn trùng
      await tester.tap(find.byTooltip('Thoát trình đọc'));
      await tester.pumpAndSettle();
      expect(calls, [12]);

      completer.complete(true);
      await tester.pump();
      expect(calls, [12]);
    });
  });
}

class _InFlightTextbookService extends TextbookService {
  _InFlightTextbookService({required this.calls, required this.pending})
      : super.forTesting(forceDemoMode: false);

  final List<int> calls;
  final Completer<bool> pending;

  @override
  Future<List<Map<String, dynamic>>> getBookNotes(int textbookId) async => [];

  @override
  Future<bool> updateReadingProgress(int textbookId, int currentPage) {
    calls.add(currentPage);
    return pending.future;
  }
}
