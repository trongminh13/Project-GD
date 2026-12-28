import 'dart:async';
import 'dart:collection';
import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:http/http.dart' as http;
import 'package:ashadeep/utils/constants.dart' show ApiConstants;
import 'page_image_window.dart';

import 'book_mock_content_provider.dart';

typedef TokenProvider = Future<String?> Function();

enum BookPageLoadFailureKind {
  networkCors,
  unauthorized,
  forbidden,
  notFound,
  expiredUrl,
  decode,
  unknown,
}

class BookPageLoadException implements Exception {
  const BookPageLoadException({
    required this.kind,
    required this.userMessage,
    required this.logMessage,
    this.statusCode,
  });

  final BookPageLoadFailureKind kind;
  final String userMessage;
  final String logMessage;
  final int? statusCode;

  @override
  String toString() =>
      'BookPageLoadException($kind, status=$statusCode, $logMessage)';
}

/// Nguồn ảnh Hybrid cho sách điện tử:
/// - Gọi `tokenProvider` cho mỗi request cần xác thực (tránh JWT tĩnh hết hạn giữa phiên).
/// - Cache byte nén LRU trong RAM (`<= 6` trang và `<= 8MB`) theo `fileId:version:page`
///   để thumbnail và full dùng chung 1 lần tải byte, chỉ khác kích thước decode.
/// - Ưu tiên batch V4 Signed URLs (cache RAM 55 phút, timeout 8s + 1 retry),
///   tải byte ảnh (timeout 15s + tối đa 2 retry backoff 1s/3s), fallback stream
///   `/pages/{pageNum}` (timeout 20s, tự retry tối đa 2 lần riêng cho HTTP 503 theo `Retry-After`,
///   bật/tắt qua `--dart-define=ALLOW_STREAM_FALLBACK`).
/// - Sách thật (`demoMode=false`): lỗi tải trang phải ném lỗi để UI hiển thị "Thử lại", KHÔNG fallback mock.
class MaterialPdfPageImageSource implements PageImageSource {
  static const bool defaultAllowStreamFallback = bool.fromEnvironment(
    'ALLOW_STREAM_FALLBACK',
    defaultValue: true,
  );

  static const int maxCachedPages = 6;
  static const int maxCachedBytes = 8 * 1024 * 1024; // 8 MB

  static const Duration signedUrlsTimeout = Duration(seconds: 8);
  static const Duration imageBytesTimeout = Duration(seconds: 15);
  static const Duration streamFallbackTimeout = Duration(seconds: 20);
  static const int maxStreamBusyRetries = 2;
  static const int defaultRetryAfterSeconds = 3;

  static const List<Duration> signedUrlsBackoffs = <Duration>[
    Duration(seconds: 1),
  ];
  static const List<Duration> imageBytesBackoffs = <Duration>[
    Duration(seconds: 1),
    Duration(seconds: 3),
  ];

  final int? fileId;
  final TokenProvider? tokenProvider;
  final String? _staticJwtToken;
  final String baseUrl;
  final Map<String, dynamic> bookData;
  final bool isDarkMode;
  final bool demoMode;
  final bool allowStreamFallback;
  final http.Client? _customHttpClient;
  final DateTime Function() _clock;
  final Future<void> Function(Duration)? _customDelayFn;
  final void Function(int pageNum, int retryInSeconds)? onBusyRetry;
  final void Function(int pageNum)? onBusyCleared;
  bool _isDisposed = false;
  final Map<Timer, Completer<void>> _pendingRetryTimers =
      <Timer, Completer<void>>{};

  // Cache batch Signed URLs trong phiên đọc (TTL 55 phút) để tránh gọi lại khi lật tới lật lui.
  final Map<int, String> _signedUrlCache = {};
  DateTime? _signedUrlCacheExpiry;
  int _cachedVersion = 1;
  final Map<String, Future<void>> _inflightSignedUrlBatches = {};

  // LRU byte cache (fileId:version:page -> compressed image bytes).
  final LinkedHashMap<String, Uint8List> _byteCache =
      LinkedHashMap<String, Uint8List>();
  int _cachedBytesTotal = 0;
  final Map<int, Future<Uint8List>> _inflightPageBytes = {};

  MaterialPdfPageImageSource({
    this.fileId,
    this.tokenProvider,
    String? jwtToken,
    String? baseUrl,
    required this.bookData,
    this.isDarkMode = false,
    bool? demoMode,
    bool? allowStreamFallback,
    http.Client? httpClient,
    DateTime Function()? clock,
    Future<void> Function(Duration)? delayFn,
    this.onBusyRetry,
    this.onBusyCleared,
  })  : _staticJwtToken = jwtToken,
        baseUrl = baseUrl ?? ApiConstants.baseUrl,
        demoMode = demoMode ?? ApiConstants.isDemoMode,
        allowStreamFallback = allowStreamFallback ?? defaultAllowStreamFallback,
        _customHttpClient = httpClient,
        _clock = clock ?? DateTime.now,
        _customDelayFn = delayFn;

  bool get isDisposed => _isDisposed;

  /// Hủy ngay các timer chờ retry HTTP 503 khi rời màn đọc.
  void dispose() {
    if (_isDisposed) return;
    _isDisposed = true;
    final timers = _pendingRetryTimers.entries.toList();
    _pendingRetryTimers.clear();
    for (final entry in timers) {
      entry.key.cancel();
      if (!entry.value.isCompleted) {
        entry.value.complete();
      }
    }
  }

  Future<void> _delay(Duration duration) {
    final custom = _customDelayFn;
    if (custom != null) return custom(duration);
    if (_isDisposed) return Future<void>.value();
    final completer = Completer<void>();
    late final Timer timer;
    timer = Timer(duration, () {
      _pendingRetryTimers.remove(timer);
      if (!completer.isCompleted) {
        completer.complete();
      }
    });
    _pendingRetryTimers[timer] = completer;
    return completer.future;
  }

  BookPageLoadException _cancelledException(int pageNum) => BookPageLoadException(
        kind: BookPageLoadFailureKind.unknown,
        userMessage: 'Đã hủy tải trang.',
        logMessage: 'cancelled page=$pageNum',
      );

  int get cachedPageCount => _byteCache.length;
  int get cachedByteTotal => _cachedBytesTotal;

  Future<String?> _resolveToken() async {
    if (tokenProvider != null) {
      return await tokenProvider!();
    }
    return _staticJwtToken;
  }

  Future<Map<String, String>> _authHeaders({bool json = false}) async {
    final headers = <String, String>{};
    if (json) {
      headers['Content-Type'] = 'application/json';
    }
    final token = await _resolveToken();
    if (token != null && token.isNotEmpty) {
      headers['Authorization'] = 'Bearer $token';
    }
    return headers;
  }

  Future<http.Response> _httpPost(
    Uri uri, {
    Map<String, String>? headers,
    Object? body,
  }) {
    final client = _customHttpClient;
    if (client != null) {
      return client.post(uri, headers: headers, body: body);
    }
    return http.post(uri, headers: headers, body: body);
  }

  Future<http.Response> _httpGet(Uri uri, {Map<String, String>? headers}) {
    final client = _customHttpClient;
    if (client != null) {
      return client.get(uri, headers: headers);
    }
    return http.get(uri, headers: headers);
  }

  void _logPageEvent({
    required int pageNum,
    required String path,
    required Object status,
    required int elapsedMs,
  }) {
    debugPrint(
      '[BookReader] fileId=$fileId page=$pageNum path=$path status=$status elapsedMs=$elapsedMs',
    );
  }

  int _elapsedMsSince(DateTime startedAt) {
    final diff = _clock().difference(startedAt).inMilliseconds;
    return diff < 0 ? 0 : diff;
  }

  String _byteCacheKey(int pageNum) => '$fileId:$_cachedVersion:$pageNum';

  Uint8List? _getCachedBytes(int pageNum) {
    final key = _byteCacheKey(pageNum);
    final hit = _byteCache.remove(key);
    if (hit != null) {
      _byteCache[key] = hit;
    }
    return hit;
  }

  void _putCachedBytes(int pageNum, Uint8List bytes) {
    if (bytes.isEmpty || bytes.length > maxCachedBytes) return;
    final key = _byteCacheKey(pageNum);
    final existing = _byteCache.remove(key);
    if (existing != null) {
      _cachedBytesTotal -= existing.length;
    }
    _byteCache[key] = bytes;
    _cachedBytesTotal += bytes.length;

    while (_byteCache.length > maxCachedPages ||
        _cachedBytesTotal > maxCachedBytes) {
      final oldestKey = _byteCache.keys.first;
      final removed = _byteCache.remove(oldestKey);
      if (removed != null) {
        _cachedBytesTotal -= removed.length;
      }
    }
  }

  BookPageLoadException _httpStatusException({
    required int statusCode,
    required String source,
    required int pageNum,
  }) {
    final kind = switch (statusCode) {
      401 => BookPageLoadFailureKind.unauthorized,
      403 => BookPageLoadFailureKind.forbidden,
      404 => BookPageLoadFailureKind.notFound,
      _ => BookPageLoadFailureKind.unknown,
    };
    final userMessage = switch (kind) {
      BookPageLoadFailureKind.unauthorized =>
        'Phiên đăng nhập đã hết hạn. Vui lòng đăng nhập lại.',
      BookPageLoadFailureKind.forbidden =>
        'Bạn không có quyền xem trang sách này.',
      BookPageLoadFailureKind.notFound =>
        'Không tìm thấy trang sách này.',
      _ => 'Không thể tải trang sách lúc này. Vui lòng thử lại.',
    };
    return BookPageLoadException(
      kind: kind,
      statusCode: statusCode,
      userMessage: userMessage,
      logMessage: '$source status=$statusCode page=$pageNum',
    );
  }

  BookPageLoadException _networkException({
    required Object error,
    required String source,
    required int pageNum,
  }) {
    return BookPageLoadException(
      kind: BookPageLoadFailureKind.networkCors,
      userMessage:
          'Không thể tải trang sách. Vui lòng kiểm tra kết nối và thử lại.',
      logMessage:
          '$source network/timeout page=$pageNum error=${error.runtimeType}',
    );
  }

  bool _isRetryableError(Object error) {
    if (error is TimeoutException) return true;
    if (error is BookPageLoadException) {
      if (error.kind == BookPageLoadFailureKind.networkCors) return true;
      final code = error.statusCode;
      if (code != null && code >= 500) return true;
      return false;
    }
    return true;
  }

  Future<T> _runWithRetry<T>(
    Future<T> Function() action, {
    required List<Duration> backoffs,
  }) async {
    Object? lastError;
    for (var attempt = 0; attempt <= backoffs.length; attempt++) {
      try {
        return await action();
      } catch (e) {
        lastError = e;
        if (attempt >= backoffs.length || !_isRetryableError(e)) {
          rethrow;
        }
        await _delay(backoffs[attempt]);
      }
    }
    throw lastError!;
  }

  List<int> _batchPagesFor(int pageNum) => <int>[
        if (pageNum > 1) pageNum - 1,
        pageNum,
        pageNum + 1,
        pageNum + 2,
      ];

  String _batchKey(List<int> pages) => pages.join(',');

  Future<void> _fetchSignedUrlBatch(List<int> pages, int pageNum) async {
    if (fileId == null || baseUrl.isEmpty) return;
    final now = _clock();
    if (_signedUrlCacheExpiry != null && now.isAfter(_signedUrlCacheExpiry!)) {
      _signedUrlCache.clear();
      _signedUrlCacheExpiry = null;
    }

    await _runWithRetry<void>(
      () async {
        final startedAt = _clock();
        final headers = await _authHeaders(json: true);
        try {
          final res = await _httpPost(
            Uri.parse('$baseUrl/materials/files/$fileId/pages/signed-urls'),
            headers: headers,
            body: jsonEncode({'pages': pages}),
          ).timeout(signedUrlsTimeout);

          _logPageEvent(
            pageNum: pageNum,
            path: 'signed-urls',
            status: res.statusCode,
            elapsedMs: _elapsedMsSince(startedAt),
          );

          if (res.statusCode != 200) {
            throw _httpStatusException(
              statusCode: res.statusCode,
              source: 'signed-urls',
              pageNum: pageNum,
            );
          }
          if (res.body.isEmpty) {
            throw BookPageLoadException(
              kind: BookPageLoadFailureKind.unknown,
              userMessage: 'Không thể tải trang sách lúc này. Vui lòng thử lại.',
              logMessage: 'signed-urls empty body page=$pageNum',
            );
          }
          final parsed = jsonDecode(res.body);
          if (parsed is! Map<String, dynamic>) {
            throw BookPageLoadException(
              kind: BookPageLoadFailureKind.unknown,
              userMessage: 'Không thể tải trang sách lúc này. Vui lòng thử lại.',
              logMessage: 'signed-urls invalid payload page=$pageNum',
            );
          }
          final ver = parsed['version'];
          if (ver is int) _cachedVersion = ver;
          final urls = parsed['urls'];
          if (urls is! Map) {
            throw BookPageLoadException(
              kind: BookPageLoadFailureKind.unknown,
              userMessage: 'Không thể tải trang sách lúc này. Vui lòng thử lại.',
              logMessage: 'signed-urls missing urls page=$pageNum',
            );
          }
          urls.forEach((k, v) {
            final p = int.tryParse(k.toString());
            if (p != null && v != null && v.toString().isNotEmpty) {
              _signedUrlCache[p] = v.toString();
            }
          });
          _signedUrlCacheExpiry = _clock().add(const Duration(minutes: 55));
        } catch (e) {
          if (e is BookPageLoadException) rethrow;
          _logPageEvent(
            pageNum: pageNum,
            path: 'signed-urls',
            status: e.runtimeType,
            elapsedMs: _elapsedMsSince(startedAt),
          );
          throw _networkException(
            error: e,
            source: 'signed-urls',
            pageNum: pageNum,
          );
        }
      },
      backoffs: signedUrlsBackoffs,
    );
  }

  Future<String?> _resolveSignedUrl(
    int pageNum, {
    bool forceRefresh = false,
  }) async {
    if (fileId == null || baseUrl.isEmpty) return null;

    final now = _clock();
    if (forceRefresh ||
        (_signedUrlCacheExpiry != null && now.isAfter(_signedUrlCacheExpiry!))) {
      _signedUrlCache.clear();
      _signedUrlCacheExpiry = null;
    } else if (_signedUrlCacheExpiry != null &&
        _signedUrlCacheExpiry!.difference(now) < const Duration(minutes: 2)) {
      _signedUrlCacheExpiry = null;
    }

    final cached = _signedUrlCache[pageNum];
    if (cached != null && cached.isNotEmpty) return cached;

    final pages = _batchPagesFor(pageNum);
    final key = _batchKey(pages);
    final inflight = _inflightSignedUrlBatches[key];
    if (inflight != null) {
      await inflight;
      return _signedUrlCache[pageNum];
    }

    final future = _fetchSignedUrlBatch(pages, pageNum);
    _inflightSignedUrlBatches[key] = future;
    try {
      await future;
    } finally {
      if (identical(_inflightSignedUrlBatches[key], future)) {
        _inflightSignedUrlBatches.remove(key);
      }
    }
    return _signedUrlCache[pageNum];
  }

  Future<Uint8List?> _fetchBytesFromSignedUrl(
    String signedUrl,
    int pageNum,
  ) async {
    return _runWithRetry<Uint8List?>(
      () async {
        final startedAt = _clock();
        try {
          if (kIsWeb || _customHttpClient != null) {
            // Trên Web: không gửi Authorization header để tránh CORS preflight với GCS.
            final res = await _httpGet(
              Uri.parse(signedUrl),
            ).timeout(imageBytesTimeout);

            _logPageEvent(
              pageNum: pageNum,
              path: 'signed-url',
              status: res.statusCode,
              elapsedMs: _elapsedMsSince(startedAt),
            );

            if (res.statusCode == 200 && res.bodyBytes.isNotEmpty) {
              return res.bodyBytes;
            }
            if (res.statusCode == 403 || res.statusCode == 404) {
              _signedUrlCache.remove(pageNum);
              throw BookPageLoadException(
                kind: BookPageLoadFailureKind.expiredUrl,
                statusCode: res.statusCode,
                userMessage: 'Liên kết trang đã hết hạn. Vui lòng thử lại.',
                logMessage:
                    'signed-url status=${res.statusCode} page=$pageNum (có thể URL hết hạn)',
              );
            }
            if (res.statusCode == 401) {
              throw _httpStatusException(
                statusCode: 401,
                source: 'signed-url',
                pageNum: pageNum,
              );
            }
            throw BookPageLoadException(
              kind: BookPageLoadFailureKind.unknown,
              statusCode: res.statusCode,
              userMessage: 'Không thể tải trang sách lúc này. Vui lòng thử lại.',
              logMessage: 'signed-url status=${res.statusCode} page=$pageNum',
            );
          } else {
            final cacheKey = 'astra_mat_${fileId}_v${_cachedVersion}_p$pageNum';
            final file = await DefaultCacheManager()
                .getSingleFile(signedUrl, key: cacheKey)
                .timeout(imageBytesTimeout);
            final bytes = await file.readAsBytes();
            _logPageEvent(
              pageNum: pageNum,
              path: 'signed-url-cache',
              status: bytes.isNotEmpty ? 200 : 'empty',
              elapsedMs: _elapsedMsSince(startedAt),
            );
            if (bytes.isNotEmpty) return bytes;
            _signedUrlCache.remove(pageNum);
            return null;
          }
        } catch (e) {
          if (e is BookPageLoadException) rethrow;
          _logPageEvent(
            pageNum: pageNum,
            path: 'signed-url',
            status: e.runtimeType,
            elapsedMs: _elapsedMsSince(startedAt),
          );
          _signedUrlCache.remove(pageNum);
          throw _networkException(
            error: e,
            source: 'signed-url',
            pageNum: pageNum,
          );
        }
      },
      backoffs: imageBytesBackoffs,
    );
  }

  int _parseRetryAfterSeconds(Map<String, String> headers) {
    final raw = headers.entries
        .firstWhere(
          (e) => e.key.toLowerCase() == 'retry-after',
          orElse: () => const MapEntry('', ''),
        )
        .value
        .trim();
    final parsed = int.tryParse(raw);
    if (parsed == null) return defaultRetryAfterSeconds;
    return parsed.clamp(1, 5);
  }

  Future<Uint8List?> _fetchBytesFromBackend(int pageNum, int dpi) async {
    final url = '$baseUrl/materials/files/$fileId/pages/$pageNum?dpi=$dpi';
    for (var attempt = 0; attempt <= maxStreamBusyRetries; attempt++) {
      if (_isDisposed) {
        throw _cancelledException(pageNum);
      }
      final startedAt = _clock();
      final headers = await _authHeaders();
      if (_isDisposed) {
        throw _cancelledException(pageNum);
      }
      try {
        final res = await _httpGet(
          Uri.parse(url),
          headers: headers,
        ).timeout(streamFallbackTimeout);

        if (_isDisposed) {
          throw _cancelledException(pageNum);
        }

        _logPageEvent(
          pageNum: pageNum,
          path: 'stream-fallback',
          status: res.statusCode,
          elapsedMs: _elapsedMsSince(startedAt),
        );

        if (res.statusCode == 200 && res.bodyBytes.isNotEmpty) {
          onBusyCleared?.call(pageNum);
          return res.bodyBytes;
        }
        if (res.statusCode == 503 && attempt < maxStreamBusyRetries) {
          final waitSec = _parseRetryAfterSeconds(res.headers);
          onBusyRetry?.call(pageNum, waitSec);
          await _delay(Duration(seconds: waitSec));
          if (_isDisposed) {
            throw _cancelledException(pageNum);
          }
          continue;
        }
        onBusyCleared?.call(pageNum);
        throw _httpStatusException(
          statusCode: res.statusCode,
          source: 'backend-page',
          pageNum: pageNum,
        );
      } catch (e) {
        if (e is BookPageLoadException) rethrow;
        if (_isDisposed) {
          throw _cancelledException(pageNum);
        }
        onBusyCleared?.call(pageNum);
        _logPageEvent(
          pageNum: pageNum,
          path: 'stream-fallback',
          status: e.runtimeType,
          elapsedMs: _elapsedMsSince(startedAt),
        );
        throw _networkException(
          error: e,
          source: 'backend-page',
          pageNum: pageNum,
        );
      }
    }
    return null;
  }

  /// Lấy byte ảnh nén của 1 trang (dùng chung cho PageFlipView ở 1a và Zoom Mode ở 1b).
  /// - Ưu tiên cache byte LRU trong RAM (`fileId:version:page`).
  /// - Gộp các lượt gọi trùng trang đang inflight (thumb + full chỉ 1 lần tải byte).
  Future<Uint8List> loadPageBytes(int pageNum, {int fallbackDpi = 115}) async {
    if (fileId == null) {
      throw BookPageLoadException(
        kind: BookPageLoadFailureKind.unknown,
        userMessage: 'Sách chưa có tệp để hiển thị. Vui lòng thử lại sau.',
        logMessage: 'missing fileId page=$pageNum bookId=${bookData['id']}',
      );
    }

    final cached = _getCachedBytes(pageNum);
    if (cached != null) return cached;

    final inflight = _inflightPageBytes[pageNum];
    if (inflight != null) return inflight;

    final future = _fetchPageBytesNetwork(pageNum, fallbackDpi: fallbackDpi);
    _inflightPageBytes[pageNum] = future;
    try {
      final bytes = await future;
      _putCachedBytes(pageNum, bytes);
      return bytes;
    } finally {
      if (identical(_inflightPageBytes[pageNum], future)) {
        _inflightPageBytes.remove(pageNum);
      }
    }
  }

  Future<Uint8List> _fetchPageBytesNetwork(
    int pageNum, {
    required int fallbackDpi,
  }) async {
    BookPageLoadException? lastError;

    try {
      final signedUrl = await _resolveSignedUrl(pageNum);
      if (signedUrl != null) {
        final bytes = await _fetchBytesFromSignedUrl(signedUrl, pageNum);
        if (bytes != null && bytes.isNotEmpty) {
          return bytes;
        }
      }
    } catch (e) {
      if (e is BookPageLoadException) {
        lastError = e;
        // Với 401/403 từ backend signed-urls, không fallback stream để tránh che lỗi quyền.
        if (e.kind == BookPageLoadFailureKind.unauthorized ||
            e.kind == BookPageLoadFailureKind.forbidden) {
          rethrow;
        }
      } else {
        lastError = _networkException(
          error: e,
          source: 'signed-url',
          pageNum: pageNum,
        );
      }
    }

    if (allowStreamFallback && baseUrl.isNotEmpty) {
      final bytes = await _fetchBytesFromBackend(pageNum, fallbackDpi);
      if (bytes != null && bytes.isNotEmpty) {
        return bytes;
      }
    }

    throw lastError ??
        BookPageLoadException(
          kind: BookPageLoadFailureKind.unknown,
          userMessage: 'Không thể tải trang sách lúc này. Vui lòng thử lại.',
          logMessage: 'no-bytes page=$pageNum',
        );
  }

  @override
  Future<ui.Image> load(
    int index, {
    required int targetWidth,
    bool thumbnail = false,
  }) async {
    final pageNum = index + 1;
    final isRealBook = !demoMode;

    if (isRealBook) {
      final dpi = thumbnail
          ? 115
          : ((targetWidth * 72 / 595).clamp(96.0, 150.0)).round();
      final bytes = await loadPageBytes(pageNum, fallbackDpi: dpi);
      return _decodeImage(bytes, targetWidth, pageNum);
    }

    // Demo mode/offline path: cho phép render procedural mock.
    return _renderProceduralPage(index, targetWidth, thumbnail);
  }

  Future<ui.Image> _decodeImage(Uint8List bytes, int targetWidth, int pageNum) async {
    try {
      final codec = await ui.instantiateImageCodec(bytes, targetWidth: targetWidth);
      try {
        final frame = await codec.getNextFrame();
        return frame.image;
      } finally {
        codec.dispose();
      }
    } catch (e) {
      throw BookPageLoadException(
        kind: BookPageLoadFailureKind.decode,
        userMessage: 'Không thể hiển thị trang sách này. Vui lòng thử lại.',
        logMessage: 'decode page=$pageNum error=${e.runtimeType}',
      );
    }
  }

  Future<ui.Image> _renderProceduralPage(int index, int targetWidth, bool thumbnail) async {
    final pageNum = index + 1;
    final w = targetWidth.toDouble();
    final h = w * 1.4142; // Tỷ lệ chuẩn A4
    final u = w / 360.0; // Tỷ lệ phóng to đơn vị

    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);

    final bg = isDarkMode ? const Color(0xFF1E1E1E) : const Color(0xFFFCFBF7);
    final border = isDarkMode ? const Color(0xFF333333) : const Color(0xFFE8E5DD);
    final textColor = isDarkMode ? const Color(0xFFE0E0E0) : const Color(0xFF2C2C2C);
    final textSub = isDarkMode ? const Color(0xFF9E9E9E) : const Color(0xFF757575);
    final primary = const Color(0xFF2457C5);

    // Vẽ nền giấy sách
    canvas.drawRect(Rect.fromLTWH(0, 0, w, h), Paint()..color = bg);
    canvas.drawRect(
      Rect.fromLTWH(1, 1, w - 2, h - 2),
      Paint()
        ..color = border
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0,
    );

    if (thumbnail) {
      // Bản vẽ thu nhỏ cực nhanh cho thumbnail
      final tp = TextPainter(
        text: TextSpan(
          text: 'Trang $pageNum',
          style: TextStyle(fontSize: 14 * u, fontWeight: FontWeight.bold, color: textSub),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset((w - tp.width) / 2, (h - tp.height) / 2));
      return recorder.endRecording().toImage(targetWidth, h.round());
    }

    // Phân giải nội dung bài học số hóa chuẩn theo môn học và cấp học
    final lesson = BookMockContentProvider.resolve(bookData, pageNum);

    var y = 20 * u;

    // Header: Tiêu đề chương & Số trang
    void drawText(String text, double size, FontWeight weight, Color color, {double maxWidth = 0}) {
      final tp = TextPainter(
        text: TextSpan(
          text: text,
          style: TextStyle(
            fontSize: size * u,
            fontWeight: weight,
            color: color,
            height: 1.4,
            fontFamily: 'Roboto',
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: maxWidth > 0 ? maxWidth : w - 40 * u);
      tp.paint(canvas, Offset(20 * u, y));
      y += tp.height;
    }

    // Top Bar
    drawText(lesson.chapterTitle, 10, FontWeight.bold, primary, maxWidth: w - 90 * u);
    final pageNumPainter = TextPainter(
      text: TextSpan(
        text: 'TRANG $pageNum',
        style: TextStyle(
          fontSize: 11 * u,
          fontWeight: FontWeight.bold,
          color: primary,
          fontFamily: 'Roboto',
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    pageNumPainter.paint(canvas, Offset(w - 20 * u - pageNumPainter.width, 20 * u));
    y += 10 * u;

    // Đường kẻ phân cách trên
    canvas.drawLine(
      Offset(20 * u, y),
      Offset(w - 20 * u, y),
      Paint()..color = border..strokeWidth = 1 * u,
    );
    y += 16 * u;

    // Tiêu đề bài học
    drawText(lesson.lessonTitle, 15, FontWeight.bold, textColor);
    y += 12 * u;

    // Box Kiến thức trọng tâm
    final boxTop = y;
    final boxPadding = 12 * u;
    final tipPainter = TextPainter(
      text: TextSpan(
        children: [
          TextSpan(
            text: '📖 ${lesson.tipTitle}:\n',
            style: TextStyle(
              fontSize: 12 * u,
              fontWeight: FontWeight.bold,
              color: primary,
              height: 1.4,
              fontFamily: 'Roboto',
            ),
          ),
          TextSpan(
            text: lesson.tipText,
            style: TextStyle(
              fontSize: 11 * u,
              color: textColor,
              height: 1.45,
              fontFamily: 'Roboto',
            ),
          ),
        ],
      ),
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: w - 40 * u - 2 * boxPadding);

    final boxHeight = tipPainter.height + 2 * boxPadding;
    final boxRect = Rect.fromLTWH(20 * u, boxTop, w - 40 * u, boxHeight);
    canvas.drawRect(
      boxRect,
      Paint()..color = primary.withValues(alpha: isDarkMode ? 0.15 : 0.06),
    );
    canvas.drawRect(
      boxRect,
      Paint()
        ..color = primary.withValues(alpha: 0.3)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1 * u,
    );
    tipPainter.paint(canvas, Offset(20 * u + boxPadding, boxTop + boxPadding));
    y += boxHeight + 16 * u;

    // Phần Bài tập 1
    drawText(lesson.exTitle, 13, FontWeight.bold, textColor);
    y += 4 * u;
    drawText(lesson.exContent, 11.5, FontWeight.normal, textColor);
    y += 12 * u;

    // Phần Bài tập 2 (nếu có)
    if (lesson.exTitle2.isNotEmpty) {
      drawText(lesson.exTitle2, 13, FontWeight.bold, textColor);
      y += 4 * u;
      drawText(lesson.exContent2, 11.5, FontWeight.normal, textColor);
      y += 16 * u;
    }

    // Footer: Logo nhà xuất bản & Số trang ở chân
    final footerY = h - 35 * u;
    canvas.drawLine(
      Offset(20 * u, footerY - 10 * u),
      Offset(w - 20 * u, footerY - 10 * u),
      Paint()..color = border..strokeWidth = 1 * u,
    );

    final footerLeft = TextPainter(
      text: TextSpan(
        text: '${lesson.footerBookName} · Đại Việt EdTech',
        style: TextStyle(
          fontSize: 9 * u,
          color: textSub,
          fontFamily: 'Roboto',
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: w - 90 * u);
    footerLeft.paint(canvas, Offset(20 * u, footerY));

    final footerRight = TextPainter(
      text: TextSpan(
        text: '- $pageNum -',
        style: TextStyle(
          fontSize: 10 * u,
          fontWeight: FontWeight.bold,
          color: textColor,
          fontFamily: 'Roboto',
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    footerRight.paint(canvas, Offset(w - 20 * u - footerRight.width, footerY));

    return recorder.endRecording().toImage(targetWidth, h.round());
  }
}
