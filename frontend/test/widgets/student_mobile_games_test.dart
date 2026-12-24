import 'package:ashadeep/features/student/screens/student_game_screen.dart';
import 'package:ashadeep/features/student/screens/student_chemistry_game_screen.dart';
import 'package:ashadeep/features/student/screens/student_music_rhythm_game_screen.dart';
import 'package:ashadeep/features/student/screens/student_tech_lab_game_screen.dart';
import 'package:ashadeep/features/student/widgets/games/student_portal_games_section.dart';
import 'package:ashadeep/features/student/widgets/tabs/student_home_tab.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/fake_webview_platform.dart';

Widget _mobileHome() {
  return MaterialApp(
    home: Scaffold(
      body: StudentHomeTab(
        profile: const <String, dynamic>{
          'name': 'Nguyễn An',
          'studentCode': 'HS001',
          'grade': '10',
          'section': 'A1',
          'schoolName': 'THPT Minh Hoạ',
          'homeroomTeacherName': 'Cô Lan',
        },
        greeting: 'Chào buổi sáng',
        dobDisplay: '01/01/2010',
        todoHomework: const [],
        materials: const [],
        hasHomeworkError: false,
        hasMaterialsError: false,
        onRefresh: () async {},
        onRetryHomework: () {},
        onRetryMaterials: () {},
        onSwitchTab: (_) {},
        onOpenMoreSheet: () {},
        onLogout: () {},
        onOpenTakeHomework: (_) {},
        onOpenLessonDetail:
            ({
              required lessonIndex,
              required subject,
              required time,
              required teacher,
              required room,
            }) {},
        lessonsForDay: (_, _) => const <Map<String, String>>[],
        animateSections: false,
      ),
    ),
  );
}

Future<void> scrollToAndTapGame(
  WidgetTester tester,
  Key key,
) async {
  final cover = find.byKey(key);
  await tester.pumpAndSettle();
  await tester.scrollUntilVisible(
    cover,
    300,
    scrollable: find.byWidgetPredicate(
      (widget) => widget is Scrollable && widget.axisDirection == AxisDirection.down,
    ).first,
  );
  await tester.ensureVisible(cover);
  await tester.pumpAndSettle();
  await tester.tap(cover);
}

void main() {
  Future<void> pumpAt(
    WidgetTester tester,
    Size size, {
    TargetPlatform platform = TargetPlatform.android,
  }) async {
    installFakeWebViewPlatform();
    debugDefaultTargetPlatformOverride = platform;
    addTearDown(() {
      debugDefaultTargetPlatformOverride = null;
    });
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = size;
    // Override phải được trả về null TRƯỚC khi test body kết thúc: Flutter
    // kiểm tra foundation vars ngay sau body, trước addTearDown.
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    await tester.pumpWidget(_mobileHome());
    await tester.pumpAndSettle();
  }

  testWidgets('mobile dưới Lịch học có khối trò chơi và mở màn hình game', (
    tester,
  ) async {
    await pumpAt(tester, const Size(390, 844));

    await tester.scrollUntilVisible(
      find.byKey(const Key('student_portal_games_wrap')),
      300,
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('Trò chơi học tập'), findsOneWidget);
    expect(find.text('Thử thách Vật lý'), findsOneWidget);
    expect(find.text('Thử thách Hóa học'), findsOneWidget);
    expect(find.text('Phòng thực hành Công nghệ'), findsOneWidget);
    expect(find.text('Âm nhạc — Gõ nhịp'), findsOneWidget);
    expect(find.text('Chơi ngay'), findsNWidgets(4));

    await scrollToAndTapGame(
      tester,
      const Key('student_portal_game_physics_cover'),
    );
    await tester.pumpAndSettle();

    expect(find.byType(StudentGameScreen), findsOneWidget);
    expect(find.text('Cứu Bóng Đèn'), findsOneWidget);
    expect(find.text('Trò chơi hiện có trên web'), findsOneWidget);

    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();

    expect(find.byType(StudentGameScreen), findsNothing);
    expect(find.text('Trò chơi học tập'), findsOneWidget);
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('mobile mở màn hình Phòng thực hành Công nghệ', (tester) async {
    await pumpAt(tester, const Size(390, 844));

    await scrollToAndTapGame(
      tester,
      const Key('student_portal_game_tech_lab_cover'),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump(const Duration(milliseconds: 600));

    expect(tester.takeException(), isNull);
    expect(find.byType(StudentTechLabGameScreen), findsOneWidget);
    expect(lastLoadedWebViewAsset, 'assets/games/tech-lab/index.html');
    expect(find.text('Phòng thực hành Công nghệ'), findsOneWidget);
    expect(find.byType(BackButton), findsOneWidget);
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('mobile mở màn hình Âm nhạc — Gõ nhịp', (tester) async {
    await pumpAt(tester, const Size(390, 844));

    await scrollToAndTapGame(
      tester,
      const Key('student_portal_game_music_rhythm_cover'),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump(const Duration(milliseconds: 600));

    expect(tester.takeException(), isNull);
    expect(find.byType(StudentMusicRhythmGameScreen), findsOneWidget);
    expect(lastLoadedWebViewAsset, 'assets/games/music-rhythm/index.html');
    expect(find.text('Âm nhạc — Gõ nhịp'), findsOneWidget);
    expect(find.byType(BackButton), findsOneWidget);
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('mobile mở màn hình đúng tên game Hóa học', (tester) async {
    await pumpAt(tester, const Size(390, 844));

    await scrollToAndTapGame(
      tester,
      const Key('student_portal_game_chemistry_cover'),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.byType(StudentChemistryGameScreen), findsOneWidget);
    expect(find.text('Phòng thí nghiệm 3D'), findsOneWidget);
    expect(find.text('Cứu Bóng Đèn'), findsNothing);
    expect(
      find.byKey(const Key('student_chemistry_3d_webview')),
      findsOneWidget,
    );
    debugDefaultTargetPlatformOverride = null;
  });

  for (final platform in <TargetPlatform>[
    TargetPlatform.linux,
    TargetPlatform.windows,
  ]) {
    testWidgets('$platform dùng fallback thay vì WebView không hỗ trợ', (
      tester,
    ) async {
      await pumpAt(tester, const Size(390, 844), platform: platform);

      await scrollToAndTapGame(
        tester,
        const Key('student_portal_game_chemistry_cover'),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.byType(StudentGameScreen), findsOneWidget);
      expect(find.byType(StudentChemistryGameScreen), findsNothing);
      expect(find.text('Trò chơi hiện có trên web'), findsOneWidget);
      debugDefaultTargetPlatformOverride = null;
    });
  }

  testWidgets('khối trò chơi rộng 320 không overflow', (tester) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(320, 700);
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: const StudentPortalGamesSection(
              primary: Colors.blue,
              itemWidth: 138,
              spacing: 12,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('Trò chơi học tập'), findsOneWidget);
    expect(find.text('Thử thách Vật lý'), findsOneWidget);
    expect(find.text('Phòng thực hành Công nghệ'), findsOneWidget);
    expect(find.text('Âm nhạc — Gõ nhịp'), findsOneWidget);
    expect(find.text('Chơi ngay'), findsNWidgets(4));
  });
}
