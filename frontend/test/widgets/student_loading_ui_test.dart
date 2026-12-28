import 'dart:io';

import 'package:ashadeep/core/widgets/app_loading_button.dart';
import 'package:ashadeep/core/widgets/app_shimmer.dart';
import 'package:ashadeep/core/widgets/spokes_spinner.dart';
import 'package:ashadeep/features/student/screens/student_chemistry_game_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../helpers/fake_webview_platform.dart';

void main() {
  group('Loading UI primitives (design system)', () {
    testWidgets('SpokesSpinner renders a CustomPaint without CircularProgressIndicator', (
      tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SpokesSpinner(size: 24, strokeWidth: 2),
          ),
        ),
      );
      await tester.pump();

      expect(find.byType(SpokesSpinner), findsOneWidget);
      expect(find.byType(CustomPaint), findsWidgets);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      final spinner = tester.widget<SpokesSpinner>(find.byType(SpokesSpinner));
      expect(spinner.size, 24);
    });

    testWidgets('skeleton uses AppShimmer / AppShimmerBox with no spinner', (
      tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: AppShimmer(
              child: Column(
                children: [
                  AppShimmerBox(width: 160, height: 20),
                  AppShimmerCard(height: 96),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.byType(AppShimmer), findsWidgets);
      expect(find.byType(AppShimmerBox), findsWidgets);
      expect(find.byType(CircularProgressIndicator), findsNothing);
    });

    testWidgets('AppLoadingButton shows loading text and disables tap while loading', (
      tester,
    ) async {
      var tapped = false;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: AppLoadingButton(
              text: 'Nộp bài',
              loadingText: 'Đang nộp…',
              isLoading: true,
              onPressed: () => tapped = true,
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.text('Đang nộp…'), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      await tester.tap(find.byType(AppLoadingButton));
      await tester.pump();
      expect(tapped, isFalse);
    });
  });

  group('Student loading screen scope', () {
    testWidgets('chemistry game screen renders without raw spinner', (tester) async {
      installFakeWebViewPlatform();
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(430, 900);
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        const MaterialApp(home: StudentChemistryGameScreen()),
      );
      await tester.pump();

      expect(find.byType(WebViewWidget), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(tester.takeException(), isNull);
    });

    test('student scope + splash use standard primitives, no raw CPI', () {
      const paths = [
        'lib/main.dart',
        'lib/features/student/screens/student_dashboard_screen.dart',
        'lib/features/student/screens/student_book_detail_screen.dart',
        'lib/features/student/screens/student_homework_result_screen.dart',
        'lib/features/student/screens/student_take_homework_screen.dart',
        'lib/features/student/screens/student_chemistry_game_screen.dart',
      ];
      for (final path in paths) {
        final source = File(path).readAsStringSync();
        expect(
          source.contains('CircularProgressIndicator'),
          isFalse,
          reason: '$path vẫn dùng CircularProgressIndicator thay vì primitive chuẩn',
        );
      }
      expect(
        File('lib/features/student/screens/student_chemistry_game_screen.dart')
            .readAsStringSync()
            .contains('SpokesSpinner'),
        isTrue,
      );
      expect(
        File('lib/main.dart').readAsStringSync().contains('SpokesSpinner'),
        isTrue,
      );
    });
  });
}
