import 'dart:math' as math;

import 'package:ashadeep/core/intro/book_mascot_painter.dart';
import 'package:ashadeep/core/intro/desert_backdrop.dart';
import 'package:ashadeep/core/intro/server_wakeup_overlay.dart';
import 'package:ashadeep/core/intro/splash_backdrop.dart';
import 'package:ashadeep/data/did_you_know.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lottie/lottie.dart';
import 'package:material_ui/material_ui.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_platform_interface/webview_flutter_platform_interface.dart';

import '../../helpers/fake_webview_platform.dart';

Widget _wrapOverlay({
  required Widget child,
  ThemeData? theme,
  bool disableAnimations = false,
}) {
  return MaterialApp(
    theme: theme ?? ThemeData.light(useMaterial3: true),
    home: MediaQuery(
      data: MediaQueryData(disableAnimations: disableAnimations),
      child: Scaffold(
        body: Stack(
          children: [child],
        ),
      ),
    ),
  );
}

String _currentFactText(WidgetTester tester, Finder cardFinder) {
  final texts = tester
      .widgetList<Text>(
        find.descendant(of: cardFinder, matching: find.byType(Text)),
      )
      .map((t) => t.data ?? '');
  return texts.firstWhere((text) => kDidYouKnow.any((f) => f.text == text));
}

void main() {
  const progressColors = [
    Color(0xFFE5383B),
    Color(0xFFFFB703),
    Color(0xFF00A896),
    Color(0xFF2457D6),
  ];

  group('ServerWakeupOverlay', () {
    test('copyForElapsed returns expected copy for each time tier boundary', () {
      for (final s in [0, 6, 14]) {
        final copy = ServerWakeupOverlay.copyForElapsed(Duration(seconds: s));
        expect(copy.title, contains('Đang đánh thức máy chủ lớp học'));
        expect(copy.title.toLowerCase(), isNot(contains('đang vào trang chủ')));
        expect(
          copy.subtitle.toLowerCase(),
          isNot(contains('đang vào trang chủ')),
        );
      }

      for (final s in [15, 25, 59]) {
        final copy = ServerWakeupOverlay.copyForElapsed(Duration(seconds: s));
        expect(copy.title, contains('khởi động sau giờ nghỉ'));
      }

      for (final s in [60, 75]) {
        final copy = ServerWakeupOverlay.copyForElapsed(Duration(seconds: s));
        expect(copy.title, contains('thư viện và phòng thực hành'));
      }
    });

    testWidgets(
      'uses sky/night gradient, 3cm-inset corner Lottie orb, speech bubble DidYouKnow (tap + 9s), and onCancel',
      (tester) async {
        bool cancelled = false;
        final copy = ServerWakeupOverlay.copyForElapsed(
          const Duration(seconds: 12),
        );

        await tester.pumpWidget(
          _wrapOverlay(
            child: ServerWakeupOverlay(
              title: copy.title,
              subtitle: copy.subtitle,
              elapsed: const Duration(seconds: 12),
              onCancel: () => cancelled = true,
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 100));

        // Replaced SplashBackdrop with DesertBackdrop (falling back to sunburst gradient in tests).
        expect(find.byType(SplashBackdrop), findsNothing);
        expect(find.byType(DesertBackdrop), findsOneWidget);
        expect(find.byType(Lottie), findsNWidgets(2));

        // Corner loading orb center is ~3cm (113.4px) from right & bottom edges.
        final orbFinder = find.byKey(const ValueKey('corner_loading_orb'));
        expect(orbFinder, findsOneWidget);
        final orbRect = tester.getRect(orbFinder);
        final screenSize = tester.view.physicalSize / tester.view.devicePixelRatio;
        expect(screenSize.width - orbRect.center.dx, closeTo(113.4, 1.0));
        expect(screenSize.height - orbRect.center.dy, closeTo(113.4, 1.0));

        // BookMascotPainter is hidden on ServerWakeupOverlay (kept for other screens).
        final mascotPaint = tester.widgetList<CustomPaint>(
          find.byType(CustomPaint),
        );
        expect(
          mascotPaint.any((p) => p.painter is BookMascotPainter),
          isFalse,
        );

        expect(find.text('Em có biết?'), findsOneWidget);
        expect(
          find.textContaining('Chạm bong bóng để xem câu khác'),
          findsNothing,
        );
        final cardFinder = find.byKey(const ValueKey('did_you_know_card'));
        expect(cardFinder, findsOneWidget);
        expect(
          find.byKey(const ValueKey('wakeup_status_box')),
          findsOneWidget,
        );

        final firstFact = _currentFactText(tester, cardFinder);

        // Tap speech bubble to switch to another fact immediately.
        await tester.tap(cardFinder);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 450));
        await tester.pump();
        final secondFact = _currentFactText(tester, cardFinder);
        expect(secondFact, isNot(equals(firstFact)));

        // Auto-rotates after 9 seconds.
        await tester.pump(const Duration(seconds: 9));
        await tester.pump(const Duration(milliseconds: 450));
        await tester.pump();
        final thirdFact = _currentFactText(tester, cardFinder);
        expect(thirdFact, isNot(equals(secondFact)));

        expect(find.text(copy.title), findsOneWidget);
        expect(find.text(copy.subtitle), findsOneWidget);
        expect(find.text('Đã chờ 12s'), findsOneWidget);
        expect(
          find.text(
            'Nếu mạng yếu hoặc mất kết nối, bấm Hủy để kiểm tra Wi-Fi/4G.',
          ),
          findsOneWidget,
        );

        await tester.tap(find.text('Hủy'));
        await tester.pump();
        expect(cancelled, isTrue);
      },
    );

    testWidgets(
      'renders all 4 progress bar color segments with non-zero width and height',
      (tester) async {
        await tester.pumpWidget(
          _wrapOverlay(
            child: ServerWakeupOverlay(
              title: 'Đang đánh thức máy chủ lớp học...',
              subtitle: 'Hệ thống đang khởi động, bạn đợi một chút nhé.',
              elapsed: const Duration(seconds: 12),
              onCancel: () {},
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 100));

        for (final color in progressColors) {
          final segFinder = find.byWidgetPredicate(
            (w) => w is ColoredBox && w.color == color,
          );
          expect(
            segFinder,
            findsOneWidget,
            reason: 'Expected segment for color $color',
          );
          final size = tester.getSize(segFinder);
          expect(
            size.width,
            greaterThan(0),
            reason: 'Expected non-zero width for segment $color',
          );
          expect(
            size.height,
            greaterThan(0),
            reason: 'Expected non-zero height for segment $color',
          );
        }
      },
    );

    testWidgets(
      'SunburstRaysPainter anchors apex at (70%, 18%) with 3 wedges in Light and Dark modes',
      (tester) async {
        for (final theme in [
          ThemeData(
            brightness: Brightness.light,
            colorScheme: const ColorScheme.light(),
            useMaterial3: true,
          ),
          ThemeData(
            brightness: Brightness.dark,
            colorScheme: const ColorScheme.dark(),
            useMaterial3: true,
          ),
        ]) {
          await tester.pumpWidget(
            _wrapOverlay(
              theme: theme,
              child: ServerWakeupOverlay(
                key: ValueKey('overlay_${theme.brightness.name}'),
                title: 'Đang đánh thức máy chủ lớp học...',
                subtitle: 'Hệ thống đang khởi động.',
                onCancel: () {},
              ),
            ),
          );
          await tester.pump(const Duration(milliseconds: 100));

          final sunburstPaints = tester
              .widgetList<CustomPaint>(find.byType(CustomPaint))
              .map((p) => p.painter)
              .whereType<SunburstRaysPainter>()
              .toList();

          expect(sunburstPaints, hasLength(1));
          final painter = sunburstPaints.single;
          expect(painter.apexFraction, const Offset(0.70, 0.18));
          expect(painter.wedges, hasLength(3));
          expect(painter.wedges[0].startAngle, closeTo(110 * math.pi / 180, 1e-6));
          expect(painter.wedges[0].sweepAngle, closeTo(25 * math.pi / 180, 1e-6));
          expect(painter.wedges[1].startAngle, closeTo(180 * math.pi / 180, 1e-6));
          expect(painter.wedges[1].sweepAngle, closeTo(50 * math.pi / 180, 1e-6));
          expect(painter.wedges[2].startAngle, closeTo(300 * math.pi / 180, 1e-6));
          expect(painter.wedges[2].sweepAngle, closeTo(45 * math.pi / 180, 1e-6));

          final orbOpacity = tester.widget<Opacity>(
            find.descendant(
              of: find.byKey(const ValueKey('corner_loading_orb')),
              matching: find.byType(Opacity),
            ),
          );
          expect(
            orbOpacity.opacity,
            closeTo(theme.brightness == Brightness.dark ? 0.36 : 0.45, 1e-6),
          );

          final overlayMaterial = tester
              .widgetList<Material>(find.byType(Material))
              .firstWhere(
                (m) =>
                    m.color == const Color(0xFF070B2E) ||
                    m.color == const Color(0xFF59C3E8),
              );
          expect(
            overlayMaterial.color,
            theme.brightness == Brightness.dark
                ? const Color(0xFF070B2E)
                : const Color(0xFF59C3E8),
          );
        }
      },
    );

    testWidgets(
      'hides elapsed label when null or under 5s, shows when >= 5s',
      (tester) async {
        await tester.pumpWidget(
          _wrapOverlay(
            child: ServerWakeupOverlay(
              title: 'Đang chờ...',
              subtitle: 'Vui lòng đợi.',
              elapsed: null,
              onCancel: () {},
            ),
          ),
        );
        await tester.pump();
        expect(find.textContaining('Đã chờ'), findsNothing);

        await tester.pumpWidget(
          _wrapOverlay(
            child: ServerWakeupOverlay(
              title: 'Đang chờ...',
              subtitle: 'Vui lòng đợi.',
              elapsed: const Duration(seconds: 4),
              onCancel: () {},
            ),
          ),
        );
        await tester.pump();
        expect(find.textContaining('Đã chờ'), findsNothing);

        await tester.pumpWidget(
          _wrapOverlay(
            child: ServerWakeupOverlay(
              title: 'Đang chờ...',
              subtitle: 'Vui lòng đợi.',
              elapsed: const Duration(seconds: 5),
              onCancel: () {},
            ),
          ),
        );
        await tester.pump();
        expect(find.text('Đã chờ 5s'), findsOneWidget);
      },
    );

    testWidgets(
      'respects disableAnimations while still switching facts and keeping 4 progress segments visible',
      (tester) async {
        await tester.pumpWidget(
          _wrapOverlay(
            disableAnimations: true,
            child: ServerWakeupOverlay(
              title: 'Đang chờ...',
              subtitle: 'Vui lòng đợi.',
              elapsed: const Duration(seconds: 10),
              onCancel: () {},
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 100));

        final lotties = tester.widgetList<Lottie>(find.byType(Lottie)).toList();
        expect(lotties, hasLength(2));
        for (final lottie in lotties) {
          expect(lottie.animate, isFalse);
        }

        for (final color in progressColors) {
          final segFinder = find.byWidgetPredicate(
            (w) => w is ColoredBox && w.color == color,
          );
          expect(tester.getSize(segFinder).height, greaterThan(0));
        }

        final cardFinder = find.byKey(const ValueKey('did_you_know_card'));
        final first = _currentFactText(tester, cardFinder);
        await tester.tap(cardFinder);
        await tester.pump();
        expect(_currentFactText(tester, cardFinder), isNot(equals(first)));
      },
    );

    testWidgets(
      'filters by factSubject, resets timer on tap, and updates timer when factInterval changes',
      (tester) async {
        await tester.pumpWidget(
          _wrapOverlay(
            child: ServerWakeupOverlay(
              title: 'Đang chờ...',
              subtitle: 'Vui lòng đợi.',
              factSubject: 'chemistry',
              factInterval: const Duration(seconds: 9),
              onCancel: () {},
            ),
          ),
        );
        await tester.pump();

        final cardFinder = find.byKey(const ValueKey('did_you_know_card'));
        final chemistryTexts = kDidYouKnow
            .where((e) => e.subject == 'chemistry')
            .map((e) => e.text)
            .toSet();

        final f0 = _currentFactText(tester, cardFinder);
        expect(chemistryTexts, contains(f0));

        // Wait 5s (still before 9s) and tap to switch + reset timer.
        await tester.pump(const Duration(seconds: 5));
        expect(_currentFactText(tester, cardFinder), equals(f0));
        await tester.tap(cardFinder);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 450));
        await tester.pump();
        final f1 = _currentFactText(tester, cardFinder);
        expect(f1, isNot(equals(f0)));
        expect(chemistryTexts, contains(f1));

        // Wait 5s (total 10s since start, past original 9s, but only ~5.5s since tap).
        await tester.pump(const Duration(seconds: 5));
        expect(_currentFactText(tester, cardFinder), equals(f1));

        // Update factInterval to 3s; new timer should rotate after 3s.
        await tester.pumpWidget(
          _wrapOverlay(
            child: ServerWakeupOverlay(
              title: 'Đang chờ...',
              subtitle: 'Vui lòng đợi.',
              factSubject: 'chemistry',
              factInterval: const Duration(seconds: 3),
              onCancel: () {},
            ),
          ),
        );
        await tester.pump(const Duration(seconds: 3));
        await tester.pump(const Duration(milliseconds: 450));
        await tester.pump();
        final f2 = _currentFactText(tester, cardFinder);
        expect(f2, isNot(equals(f1)));
        expect(chemistryTexts, contains(f2));
      },
    );

    testWidgets(
      'renders without overflow across desktop, mobile, and short landscape (with Cancel visible)',
      (tester) async {
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final viewports = [
          const Size(1280, 720),
          const Size(390, 844),
          const Size(844, 390),
        ];

        for (final viewport in viewports) {
          tester.view.physicalSize = viewport;
          tester.view.devicePixelRatio = 1.0;

          for (final brightness in [Brightness.light, Brightness.dark]) {
            final theme = ThemeData(
              brightness: brightness,
              colorScheme: brightness == Brightness.dark
                  ? const ColorScheme.dark()
                  : const ColorScheme.light(),
              useMaterial3: true,
            );
            await tester.pumpWidget(
              _wrapOverlay(
                theme: theme,
                child: ServerWakeupOverlay(
                  key: ValueKey('vp_${viewport.width}_${viewport.height}_${brightness.name}'),
                  title: 'Đang đánh thức máy chủ lớp học...',
                  subtitle: 'Hệ thống đang khởi động, bạn đợi một chút nhé.',
                  elapsed: const Duration(seconds: 12),
                  onCancel: () {},
                ),
              ),
            );
            await tester.pump(const Duration(milliseconds: 100));
            expect(tester.takeException(), isNull);

            final orbRect = tester.getRect(
              find.byKey(const ValueKey('corner_loading_orb')),
            );
            expect(viewport.width - orbRect.center.dx, closeTo(113.4, 1.0));
            expect(viewport.height - orbRect.center.dy, closeTo(113.4, 1.0));

            final statusRect = tester.getRect(
              find.byKey(const ValueKey('wakeup_status_box')),
            );
            final cancelRect = tester.getRect(find.text('Hủy'));
            expect(
              statusRect.left,
              lessThan(viewport.width * 0.2),
              reason: 'Expected compact status box anchored to the left edge',
            );
            expect(
              cancelRect.center.dx,
              lessThan(viewport.width * 0.5),
              reason: 'Expected Hủy button on the left side',
            );
            expect(
              cancelRect.bottom,
              lessThanOrEqualTo(viewport.height),
              reason:
                  'Expected Hủy button to stay visible without scrolling on ${viewport.width}x${viewport.height}',
            );
          }
        }
      },
    );

    testWidgets(
      'DesertBackdrop loads mobile asset via WebViewWidget on Android and falls back on async asset error',
      (tester) async {
        final previousPlatform = WebViewPlatform.instance;
        addTearDown(() {
          if (previousPlatform != null) {
            WebViewPlatform.instance = previousPlatform;
          }
          debugDefaultTargetPlatformOverride = null;
        });

        debugDefaultTargetPlatformOverride = TargetPlatform.android;
        try {
          installFakeWebViewPlatform();

          await tester.pumpWidget(
            const MaterialApp(
              home: Scaffold(
                body: DesertBackdrop(
                  fallback: Text('fallback_sky'),
                ),
              ),
            ),
          );
          await tester.pump();

          expect(
            lastLoadedWebViewAsset,
            'assets/intro/loading-sa-mac-3d-bg.html',
          );
          expect(find.byType(WebViewWidget), findsOneWidget);

          // Async asset load error must be caught safely and switch to fallback.
          WebViewPlatform.instance = _FailingAssetWebViewPlatform();
          await tester.pumpWidget(
            const MaterialApp(
              home: Scaffold(
                body: DesertBackdrop(
                  key: ValueKey('failing_desert_backdrop'),
                  fallback: Text('fallback_sky'),
                ),
              ),
            ),
          );
          await tester.pump();

          expect(tester.takeException(), isNull);
          expect(find.byType(WebViewWidget), findsNothing);
          expect(find.text('fallback_sky'), findsOneWidget);
        } finally {
          debugDefaultTargetPlatformOverride = null;
        }
      },
    );
  });
}

class _FailingAssetWebViewPlatform extends WebViewPlatform {
  @override
  PlatformWebViewController createPlatformWebViewController(
    PlatformWebViewControllerCreationParams params,
  ) => _FailingAssetWebViewController(params);

  @override
  PlatformWebViewWidget createPlatformWebViewWidget(
    PlatformWebViewWidgetCreationParams params,
  ) => _DummyWebViewWidget(params);

  @override
  PlatformWebViewCookieManager createPlatformCookieManager(
    PlatformWebViewCookieManagerCreationParams params,
  ) => _DummyCookieManager(params);

  @override
  PlatformNavigationDelegate createPlatformNavigationDelegate(
    PlatformNavigationDelegateCreationParams params,
  ) => _DummyNavigationDelegate(params);
}

class _FailingAssetWebViewController extends PlatformWebViewController {
  _FailingAssetWebViewController(super.params) : super.implementation();

  @override
  Future<void> setJavaScriptMode(JavaScriptMode javaScriptMode) async {}

  @override
  Future<void> setBackgroundColor(Color color) async {}

  @override
  Future<void> setPlatformNavigationDelegate(
    PlatformNavigationDelegate handler,
  ) async {}

  @override
  Future<void> loadFlutterAsset(String key) =>
      Future<void>.error(StateError('Missing asset: $key'));
}

class _DummyWebViewWidget extends PlatformWebViewWidget {
  _DummyWebViewWidget(super.params) : super.implementation();

  @override
  Widget build(BuildContext context) => const SizedBox.expand();
}

class _DummyCookieManager extends PlatformWebViewCookieManager {
  _DummyCookieManager(super.params) : super.implementation();
}

class _DummyNavigationDelegate extends PlatformNavigationDelegate {
  _DummyNavigationDelegate(super.params) : super.implementation();

  @override
  Future<void> setOnNavigationRequest(NavigationRequestCallback handler) async {}

  @override
  Future<void> setOnPageStarted(PageEventCallback handler) async {}

  @override
  Future<void> setOnPageFinished(PageEventCallback handler) async {}

  @override
  Future<void> setOnWebResourceError(WebResourceErrorCallback handler) async {}
}
