import 'dart:async';

import 'package:ashadeep/core/intro/post_login_splash.dart';
import 'package:ashadeep/core/intro/post_login_splash_gate.dart';
import 'package:ashadeep/core/intro/post_login_splash_policy.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// AssetBundle mô phỏng mạng treo vô hạn để kiểm chứng trần timeout 800ms của _preload().
class _HangingAssetBundle extends CachingAssetBundle {
  @override
  Future<ByteData> load(String key) => Completer<ByteData>().future;

  @override
  Future<String> loadString(String key, {bool cache = true}) =>
      Completer<String>().future;
}

void main() {
  const splashAssets = <String>[
    'assets/intro/splash/book.svg',
    'assets/intro/splash/pencil.svg',
    'assets/intro/splash/eraser.svg',
    'assets/intro/splash/ruler.svg',
    'assets/intro/splash/compass.svg',
  ];

  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  Widget buildSplashApp({
    required Widget splash,
    Size size = const Size(1280, 800),
    bool disableAnimations = false,
  }) {
    return MaterialApp(
      home: MediaQuery(
        data: MediaQueryData(
          size: size,
          padding: EdgeInsets.zero,
          disableAnimations: disableAnimations,
        ),
        child: splash,
      ),
    );
  }

  Future<void> prewarmRealSvgAssets(WidgetTester tester) async {
    await tester.runAsync(() async {
      rootBundle.clear();
      for (final asset in splashAssets) {
        await rootBundle.loadString(asset);
      }
    });
  }

  Future<void> pumpFor(WidgetTester tester, Duration total) async {
    const step = Duration(milliseconds: 100);
    var elapsed = Duration.zero;
    while (elapsed < total) {
      await tester.pump(step);
      elapsed += step;
    }
  }

  group('PostLoginSplash widget & layout tests', () {
    testWidgets(
      'Web/Desktop (bottomInset = 0) giữ Stack full viewport và hiện nút Bỏ qua',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        await prewarmRealSvgAssets(tester);

        await tester.pumpWidget(
          buildSplashApp(
            splash: const PostLoginSplash(next: Scaffold(body: Text('NEXT'))),
          ),
        );
        await tester.pump(const Duration(milliseconds: 50));
        await tester.pump(const Duration(milliseconds: 100));

        final outerStack = find
            .descendant(
              of: find.byType(PostLoginSplash),
              matching: find.byType(Stack),
            )
            .first;
        final stackSize = tester.getSize(outerStack);
        expect(
          stackSize,
          const Size(1280, 800),
          reason:
              'Stack ngoài cùng phải phủ kín viewport, không được co về 0x0 khi bottomInset = 0',
        );

        final skipButton = find.widgetWithText(TextButton, 'Bỏ qua');
        expect(skipButton, findsOneWidget);
        final skipRect = tester.getRect(skipButton);
        expect(skipRect.width, greaterThanOrEqualTo(44));
        expect(skipRect.height, greaterThanOrEqualTo(44));
        expect(skipRect.right, lessThanOrEqualTo(1280));
        expect(skipRect.top, greaterThanOrEqualTo(0));

        await tester.pump(const Duration(seconds: 7));
        await tester.pumpAndSettle();
      },
    );

    testWidgets(
      'Hiển thị lần lượt sách, chữ thương hiệu và 4 dụng cụ theo timeline',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        await prewarmRealSvgAssets(tester);

        await tester.pumpWidget(
          buildSplashApp(
            splash: const PostLoginSplash(
              next: Scaffold(body: Text('NEXT')),
              speed: 1.0,
            ),
          ),
        );

        // Chờ trần preload (800ms) và khởi động controller.
        await pumpFor(tester, const Duration(milliseconds: 1000));

        for (var i = 0;
            i < 10 && find.byType(SvgPicture).evaluate().isEmpty;
            i++) {
          await tester.pump(const Duration(milliseconds: 100));
        }
        expect(find.byType(SvgPicture), findsOneWidget);
        final bookSize = tester.getSize(find.byType(SvgPicture).first);
        expect(bookSize.width, greaterThan(0));
        expect(bookSize.height, greaterThan(0));

        // Tiến tới giữa timeline (~1.5s): chữ GIÁO DỤC ĐẠI VIỆT + sách + bút chì (2 SVG).
        await pumpFor(tester, const Duration(milliseconds: 1300));
        expect(find.text('GIÁO DỤC ĐẠI VIỆT'), findsOneWidget);
        expect(find.byType(SvgPicture), findsNWidgets(2));

        // Tiến tới ~3.2s: sách + 4 dụng cụ (5 SVG).
        await pumpFor(tester, const Duration(milliseconds: 1700));
        expect(find.byType(SvgPicture), findsNWidgets(5));

        // Chạy hết timeline + FadeTransition 900ms sang NEXT.
        await pumpFor(tester, const Duration(milliseconds: 4000));
        expect(find.text('NEXT'), findsOneWidget);
      },
    );

    testWidgets(
      'Bấm nút Bỏ qua sớm ở 100ms vẫn sạch timer và chuyển màn đích ngay',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        await prewarmRealSvgAssets(tester);

        var finished = false;
        await tester.pumpWidget(
          buildSplashApp(
            splash: PostLoginSplash(
              next: const Scaffold(body: Text('NEXT')),
              onFinished: () => finished = true,
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));

        await tester.tap(find.widgetWithText(TextButton, 'Bỏ qua'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        expect(finished, isTrue);
        expect(find.text('NEXT'), findsOneWidget);
      },
    );

    testWidgets('Chế độ giảm chuyển động hiện sách + thương hiệu rồi vào NEXT', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await prewarmRealSvgAssets(tester);

      await tester.pumpWidget(
        buildSplashApp(
          disableAnimations: true,
          splash: const PostLoginSplash(
            next: Scaffold(body: Text('NEXT')),
            reducedMotionDuration: Duration(milliseconds: 400),
          ),
        ),
      );
      await pumpFor(tester, const Duration(milliseconds: 1000));

      expect(find.byType(SvgPicture), findsOneWidget);
      expect(find.text('GIÁO DỤC ĐẠI VIỆT'), findsOneWidget);

      await pumpFor(tester, const Duration(milliseconds: 1000));
      expect(find.text('NEXT'), findsOneWidget);
    });

    testWidgets('PostLoginSplashGate resolve policy và render PostLoginSplash', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await prewarmRealSvgAssets(tester);

      SharedPreferences.setMockInitialValues({});
      final policy = PostLoginSplashPolicy();

      await tester.pumpWidget(
        buildSplashApp(
          splash: PostLoginSplashGate(
            policy: policy,
            next: const Scaffold(body: Text('DASHBOARD')),
          ),
        ),
      );
      await tester.pumpAndSettle(const Duration(milliseconds: 50));

      expect(find.byType(PostLoginSplash), findsOneWidget);
      expect(find.widgetWithText(TextButton, 'Bỏ qua'), findsOneWidget);

      await tester.tap(find.widgetWithText(TextButton, 'Bỏ qua'));
      await tester.pumpAndSettle();
      expect(find.text('DASHBOARD'), findsOneWidget);
    });

    testWidgets(
      'Khi AssetBundle bị treo vô hạn, splash vẫn vượt trần preload 800ms và vào NEXT',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        var finished = false;
        await tester.pumpWidget(
          buildSplashApp(
            splash: DefaultAssetBundle(
              bundle: _HangingAssetBundle(),
              child: PostLoginSplash(
                next: const Scaffold(body: Text('NEXT')),
                speed: 5 / 3,
                onFinished: () => finished = true,
              ),
            ),
          ),
        );

        // Chờ qua trần preload 800ms + timeline nhanh (~3.54s) + fade 900ms.
        await pumpFor(tester, const Duration(milliseconds: 6000));

        expect(finished, isTrue);
        expect(find.text('NEXT'), findsOneWidget);
      },
    );
  });
}
