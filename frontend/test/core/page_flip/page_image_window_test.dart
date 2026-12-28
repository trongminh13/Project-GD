import 'package:flutter_test/flutter_test.dart';
import 'package:ashadeep/core/page_flip/page_image_window.dart';

import 'test_helpers.dart';

void main() {
  testWidgets('tải ảnh nhỏ của cả cửa sổ trước, rồi mới tải ảnh đầy đủ', (tester) async {
    await tester.runAsync(() async {
      final src = FakeSource();
      final w = PageImageWindow(source: src, pageCount: 10, targetWidth: 1080);
      w.setCenter(0);
      await waitUntil(() => w.hasFull(0) && w.hasFull(1));

      expect(src.calls, <String>['0:t', '1:t', '0:f', '1:f']);
      expect(w.heldCount, 2);
      w.dispose();
    });
  });

  testWidgets('chuyển trung tâm thì giải phóng trang ngoài cửa sổ, RAM không tăng theo số trang', (tester) async {
    await tester.runAsync(() async {
      final src = FakeSource();
      final w = PageImageWindow(source: src, pageCount: 50, targetWidth: 1080);
      w.setCenter(0);
      await waitUntil(() => w.hasFull(0) && w.hasFull(1));

      for (var center = 5; center < 50; center += 5) {
        w.setCenter(center);
        await waitUntil(() => w.hasFull(center));
        expect(w.imageOf(0), isNull);
        expect(w.heldCount, lessThanOrEqualTo(3), reason: 'trung tâm $center');
      }
      w.dispose();
    });
  });

  testWidgets('một trang lỗi giữ nguyên trong cooldown 10s; retry() xóa ngay và quá 10s setCenter tự thử lại', (tester) async {
    await tester.runAsync(() async {
      var now = DateTime(2026, 12, 22, 15, 0, 0);
      final src = FakeSource()..failing.add(1);
      final errors = <int>[];
      final w = PageImageWindow(
        source: src,
        pageCount: 10,
        targetWidth: 1080,
        retryCooldown: const Duration(seconds: 10),
        clock: () => now,
        onError: (i, e) => errors.add(i),
      );
      w.setCenter(0);
      await waitUntil(() => w.hasFull(0) && w.isFailed(1));

      expect(w.imageOf(1), isNull);
      expect(errors, contains(1));

      // Trong cooldown (mới qua 5s): setCenter KHÔNG tự tải lại trang lỗi 1.
      src.failing.clear();
      now = now.add(const Duration(seconds: 5));
      w.setCenter(0);
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(w.isFailed(1), isTrue);
      expect(w.imageOf(1), isNull);

      // Bấm Thử lại (retry): bỏ ngay cooldown + failed và tải thành công.
      w.retry(1);
      await waitUntil(() => w.hasFull(1));
      expect(w.isFailed(1), isFalse);
      expect(w.imageOf(1), isNotNull);

      // Kiểm chứng quá cooldown 10s: setCenter cho phép tự thử lại trang lỗi khác (trang 2).
      src.failing.add(2);
      w.setCenter(1);
      await waitUntil(() => w.isFailed(2));
      src.failing.clear();
      now = now.add(const Duration(seconds: 10));
      w.setCenter(1);
      await waitUntil(() => w.hasFull(2));
      expect(w.isFailed(2), isFalse);
      expect(w.imageOf(2), isNotNull);

      w.dispose();
    });
  });

  testWidgets('trang cuối chỉ có trang trước trong cửa sổ', (tester) async {
    await tester.runAsync(() async {
      final src = FakeSource();
      final w = PageImageWindow(source: src, pageCount: 3, targetWidth: 1080);
      w.setCenter(2);
      await waitUntil(() => w.hasFull(2) && w.hasFull(1));
      expect(w.imageOf(0), isNull);
      expect(w.heldCount, 2);
      w.dispose();
    });
  });
}
