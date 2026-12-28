import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:ashadeep/core/page_flip/material_pdf_page_image_source.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

/// Ảnh PNG 1x1 pixel hợp lệ để `ui.instantiateImageCodec` giải mã thật trong test.
final Uint8List _validPngBytes = Uint8List.fromList(const <int>[
  0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0x00, 0x00, 0x00, 0x0D,
  0x49, 0x48, 0x44, 0x52, 0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01,
  0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4, 0x89, 0x00, 0x00, 0x00,
  0x0A, 0x49, 0x44, 0x41, 0x54, 0x78, 0x9C, 0x63, 0x00, 0x01, 0x00, 0x00,
  0x05, 0x00, 0x01, 0x0D, 0x0A, 0x2D, 0xB4, 0x00, 0x00, 0x00, 0x00, 0x49,
  0x45, 0x4E, 0x44, 0xAE, 0x42, 0x60, 0x82,
]);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('MaterialPdfPageImageSource Bước 1a', () {
    testWidgets(
      'thumb + full cho cùng 1 trang chỉ tải byte 1 lần và gọi tokenProvider theo request',
      (tester) async {
        await tester.runAsync(() async {
          var tokenSeq = 0;
          var signedUrlBatchCalls = 0;
          var gcsImageCalls = 0;
          final authHeadersSeen = <String?>[];

          final client = MockClient((req) async {
            if (req.url.path.endsWith('/pages/signed-urls')) {
              signedUrlBatchCalls++;
              authHeadersSeen.add(req.headers['Authorization']);
              return http.Response(
                jsonEncode({
                  'version': 2,
                  'urls': {'1': 'https://storage.example.com/p1.png'},
                }),
                200,
              );
            }
            if (req.url.host == 'storage.example.com') {
              gcsImageCalls++;
              // Không gửi Authorization header sang GCS Signed URL.
              expect(req.headers['Authorization'], isNull);
              return http.Response.bytes(_validPngBytes, 200);
            }
            return http.Response('not found', 404);
          });

          final source = MaterialPdfPageImageSource(
            fileId: 7,
            baseUrl: 'https://api.example.com/api',
            bookData: const {'id': 1, 'title': 'Toán 1'},
            demoMode: false,
            tokenProvider: () async => 'jwt-${++tokenSeq}',
            httpClient: client,
            delayFn: (_) async {},
          );

          final thumb = await source.load(0, targetWidth: 360, thumbnail: true);
          final full = await source.load(0, targetWidth: 900, thumbnail: false);

          expect(thumb.width, greaterThan(0));
          expect(full.width, greaterThan(0));
          expect(signedUrlBatchCalls, 1);
          expect(gcsImageCalls, 1, reason: 'thumb + full phải dùng chung 1 lần tải byte');
          expect(authHeadersSeen, ['Bearer jwt-1']);
          expect(source.cachedPageCount, 1);

          thumb.dispose();
          full.dispose();
        });
      },
    );

    test('LRU byte cache giữ tối đa 6 trang và tối đa 8MB', () async {
      final payload2Mb = Uint8List(2 * 1024 * 1024);
      final client = MockClient((req) async {
        if (req.url.path.endsWith('/pages/signed-urls')) {
          final body = jsonDecode(req.body) as Map<String, dynamic>;
          final pages = (body['pages'] as List).cast<int>();
          return http.Response(
            jsonEncode({
              'version': 1,
              'urls': {
                for (final p in pages) '$p': 'https://storage.example.com/p$p.bin',
              },
            }),
            200,
          );
        }
        return http.Response.bytes(payload2Mb, 200);
      });

      final source = MaterialPdfPageImageSource(
        fileId: 9,
        baseUrl: 'https://api.example.com/api',
        bookData: const {'id': 2},
        demoMode: false,
        tokenProvider: () async => 'tok',
        httpClient: client,
        delayFn: (_) async {},
      );

      for (var p = 1; p <= 8; p++) {
        await source.loadPageBytes(p);
      }

      // 8MB / 2MB = tối đa 4 trang trong cache (không vượt 8MB và không vượt 6 trang).
      expect(source.cachedPageCount, lessThanOrEqualTo(6));
      expect(
        source.cachedByteTotal,
        lessThanOrEqualTo(MaterialPdfPageImageSource.maxCachedBytes),
      );
      expect(source.cachedPageCount, 4);
    });

    test('retry + backoff 1s/3s cho 5xx/mạng và fallback stream tối đa 1 lần', () async {
      final recordedDelays = <Duration>[];
      var signedUrlCalls = 0;
      var gcsCalls = 0;
      var streamCalls = 0;

      final client = MockClient((req) async {
        if (req.url.path.endsWith('/pages/signed-urls')) {
          signedUrlCalls++;
          if (signedUrlCalls == 1) {
            return http.Response('server error', 503);
          }
          return http.Response(
            jsonEncode({
              'version': 1,
              'urls': {'1': 'https://storage.example.com/p1.png'},
            }),
            200,
          );
        }
        if (req.url.host == 'storage.example.com') {
          gcsCalls++;
          return http.Response('gateway error', 502);
        }
        if (req.url.path.contains('/pages/1')) {
          streamCalls++;
          return http.Response.bytes(_validPngBytes, 200);
        }
        return http.Response('not found', 404);
      });

      final source = MaterialPdfPageImageSource(
        fileId: 10,
        baseUrl: 'https://api.example.com/api',
        bookData: const {'id': 3},
        demoMode: false,
        tokenProvider: () async => 'tok',
        httpClient: client,
        allowStreamFallback: true,
        delayFn: (d) async => recordedDelays.add(d),
      );

      final bytes = await source.loadPageBytes(1);
      expect(bytes, isNotEmpty);
      expect(signedUrlCalls, 2); // 1 lần đầu + 1 retry (backoff 1s)
      expect(gcsCalls, 3); // 1 lần đầu + 2 retry (backoff 1s, 3s)
      expect(streamCalls, 1); // fallback stream 1 lần duy nhất
      expect(recordedDelays, const <Duration>[
        Duration(seconds: 1),
        Duration(seconds: 1),
        Duration(seconds: 3),
      ]);
    });

    test('401 và 403 từ signed-urls KHÔNG retry và KHÔNG fallback stream', () async {
      for (final status in [401, 403]) {
        var signedUrlCalls = 0;
        var streamCalls = 0;
        final delays = <Duration>[];

        final client = MockClient((req) async {
          if (req.url.path.endsWith('/pages/signed-urls')) {
            signedUrlCalls++;
            return http.Response('denied', status);
          }
          streamCalls++;
          return http.Response.bytes(_validPngBytes, 200);
        });

        final source = MaterialPdfPageImageSource(
          fileId: 11,
          baseUrl: 'https://api.example.com/api',
          bookData: const {'id': 4},
          demoMode: false,
          tokenProvider: () async => 'tok',
          httpClient: client,
          allowStreamFallback: true,
          delayFn: (d) async => delays.add(d),
        );

        await expectLater(
          () => source.loadPageBytes(1),
          throwsA(
            isA<BookPageLoadException>().having((e) => e.statusCode, 'statusCode', status),
          ),
        );
        expect(signedUrlCalls, 1, reason: 'HTTP $status không được retry');
        expect(streamCalls, 0, reason: 'HTTP $status không được fallback stream');
        expect(delays, isEmpty);
      }
    });

    test('404 và allowStreamFallback=false KHÔNG retry và KHÔNG fallback stream', () async {
      var signedUrlCalls = 0;
      var streamCalls = 0;
      final delays = <Duration>[];

      final client = MockClient((req) async {
        if (req.url.path.endsWith('/pages/signed-urls')) {
          signedUrlCalls++;
          return http.Response('not found', 404);
        }
        streamCalls++;
        return http.Response.bytes(_validPngBytes, 200);
      });

      final source = MaterialPdfPageImageSource(
        fileId: 12,
        baseUrl: 'https://api.example.com/api',
        bookData: const {'id': 5},
        demoMode: false,
        tokenProvider: () async => 'tok',
        httpClient: client,
        allowStreamFallback: false,
        delayFn: (d) async => delays.add(d),
      );

      await expectLater(
        () => source.loadPageBytes(1),
        throwsA(
          isA<BookPageLoadException>().having((e) => e.statusCode, 'statusCode', 404),
        ),
      );
      expect(signedUrlCalls, 1);
      expect(streamCalls, 0);
      expect(delays, isEmpty);
    });

    test('stream fallback gặp 503 có Retry-After thì đợi đúng header rồi retry thành công', () async {
      var streamCalls = 0;
      final delays = <Duration>[];

      final client = MockClient((req) async {
        if (req.url.path.endsWith('/pages/signed-urls')) {
          return http.Response(jsonEncode({'version': 1, 'urls': {}}), 200);
        }
        streamCalls++;
        if (streamCalls == 1) {
          return http.Response(
            'busy',
            503,
            headers: {'Retry-After': '2'},
          );
        }
        return http.Response.bytes(_validPngBytes, 200);
      });

      final source = MaterialPdfPageImageSource(
        fileId: 13,
        baseUrl: 'https://api.example.com/api',
        bookData: const {'id': 6},
        demoMode: false,
        tokenProvider: () async => 'tok',
        httpClient: client,
        allowStreamFallback: true,
        delayFn: (d) async => delays.add(d),
      );

      final bytes = await source.loadPageBytes(1);
      expect(bytes, isNotEmpty);
      expect(streamCalls, 2);
      expect(delays, const <Duration>[Duration(seconds: 2)]);
    });

    test('stream fallback gặp 503 liên tiếp thiếu header thì dùng mặc định 3s và clamp tối đa 5s', () async {
      var streamCalls = 0;
      final delays = <Duration>[];

      final client = MockClient((req) async {
        if (req.url.path.endsWith('/pages/signed-urls')) {
          return http.Response(jsonEncode({'version': 1, 'urls': {}}), 200);
        }
        streamCalls++;
        if (streamCalls == 1) {
          return http.Response('busy', 503, headers: {'retry-after': '99'});
        }
        return http.Response('busy', 503);
      });

      final source = MaterialPdfPageImageSource(
        fileId: 14,
        baseUrl: 'https://api.example.com/api',
        bookData: const {'id': 7},
        demoMode: false,
        tokenProvider: () async => 'tok',
        httpClient: client,
        allowStreamFallback: true,
        delayFn: (d) async => delays.add(d),
      );

      await expectLater(
        () => source.loadPageBytes(1),
        throwsA(
          isA<BookPageLoadException>().having((e) => e.statusCode, 'statusCode', 503),
        ),
      );
      expect(streamCalls, 3);
      expect(delays, const <Duration>[
        Duration(seconds: 5),
        Duration(seconds: 3),
      ]);
    });

    test('dispose() khi đang chờ retry 503 thì hủy ngay và không gửi request thứ 2', () async {
      var streamCalls = 0;
      final retryStarted = Completer<void>();
      final delayCompleter = Completer<void>();
      late final MaterialPdfPageImageSource source;

      final client = MockClient((req) async {
        if (req.url.path.endsWith('/pages/signed-urls')) {
          return http.Response(jsonEncode({'version': 1, 'urls': {}}), 200);
        }
        streamCalls++;
        return http.Response('busy', 503, headers: {'Retry-After': '4'});
      });

      source = MaterialPdfPageImageSource(
        fileId: 15,
        baseUrl: 'https://api.example.com/api',
        bookData: const {'id': 8},
        demoMode: false,
        tokenProvider: () async => 'tok',
        httpClient: client,
        allowStreamFallback: true,
        delayFn: (_) {
          retryStarted.complete();
          return delayCompleter.future;
        },
      );

      final future = source.loadPageBytes(1);
      await retryStarted.future;
      expect(streamCalls, 1);

      source.dispose();
      delayCompleter.complete();

      await expectLater(
        () => future,
        throwsA(
          isA<BookPageLoadException>().having((e) => e.logMessage, 'logMessage', contains('cancelled')),
        ),
      );
      expect(streamCalls, 1);
    });
  });
}
