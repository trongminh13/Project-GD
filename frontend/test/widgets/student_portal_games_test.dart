import 'package:ashadeep/core/enums/education_level.dart';
import 'package:ashadeep/features/student/screens/student_chemistry_game_screen.dart';
import 'package:ashadeep/features/student/screens/student_music_rhythm_game_screen.dart';
import 'package:ashadeep/features/student/screens/student_tech_lab_game_screen.dart';
import 'package:ashadeep/features/student/widgets/tabs/student_desktop_portal_home.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/fake_webview_platform.dart';

Widget _portalHome({required bool dark}) {
  return MaterialApp(
    theme: dark ? ThemeData(brightness: Brightness.dark) : ThemeData(),
    home: Scaffold(
      body: StudentDesktopPortalHome(
        studentName: 'Nguyễn An',
        studentCode: 'HS001',
        className: 'Lớp 10A1',
        levelShortTitle: 'Cấp 3',
        schoolName: 'THPT Minh Hoạ',
        classTeacher: 'Cô Lan',
        greeting: 'Chào buổi sáng',
        dobDisplay: '01/01/2010',
        educationLevel: EducationLevel.highSchool,
        todoHomework: const [],
        materials: const [],
        todayLessons: const [],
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
      ),
    ),
  );
}

const _gameTitles = <String>[
  'Thử thách Vật lý',
  'Thử thách Hóa học',
  'Phòng thực hành Công nghệ',
  'Âm nhạc — Gõ nhịp',
];

void main() {
  Future<void> pumpAt(
    WidgetTester tester, {
    required double width,
    bool dark = false,
  }) async {
    installFakeWebViewPlatform();
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = Size(width, 900);
    // Trả override về null trong body (Flutter verify invariants trước tearDown).
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    await tester.pumpWidget(_portalHome(dark: dark));
    await tester.pumpAndSettle();
  }

  testWidgets('dưới TỦ SÁCH có thẻ Vật lý bìa gradient và bấm mở dialog game', (
    tester,
  ) async {
    await pumpAt(tester, width: 1440);

    expect(tester.takeException(), isNull);
    expect(find.byKey(const Key('student_portal_games_wrap')), findsOneWidget);
    expect(find.text('Trò chơi học tập'), findsOneWidget);
    expect(find.text('Trò chơi minh hoạ'), findsOneWidget);

    for (final title in _gameTitles) {
      expect(find.text(title), findsOneWidget, reason: title);
      // Thẻ Vật lý playable nên có InkWell để bấm.
      expect(
        find.ancestor(of: find.text(title), matching: find.byType(InkWell)),
        findsOneWidget,
        reason: title,
      );
    }
    expect(find.text('Chơi ngay'), findsNWidgets(4));
    final gamesWrap = find.byKey(const Key('student_portal_games_wrap'));
    // Bìa gradient + chip môn + chip TRÒ CHƠI giống ngôn ngữ bìa sách ở trên.
    expect(
      find.descendant(
        of: gamesWrap,
        matching: find.byKey(const Key('student_portal_game_physics_cover')),
      ),
      findsOneWidget,
    );
    // Mỗi thẻ game (Vật lý + Hóa học + Công nghệ + Âm nhạc) có một chip "TRÒ CHƠI".
    expect(
      find.descendant(of: gamesWrap, matching: find.text('TRÒ CHƠI')),
      findsNWidgets(4),
    );
    expect(
      find.descendant(of: gamesWrap, matching: find.text('VẬT LÝ')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: gamesWrap, matching: find.text('Vật lý')),
      findsOneWidget,
    );

    await tester.ensureVisible(
      find.byKey(const Key('student_portal_game_physics_cover')),
    );
    await tester.tap(
      find.byKey(const Key('student_portal_game_physics_cover')),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('student_game_dialog')), findsOneWidget);
    expect(find.text('Cứu Bóng Đèn'), findsOneWidget);
    expect(find.text('Trò chơi hiện có trên web'), findsOneWidget);

    await tester.tap(find.byKey(const Key('student_game_dialog_close')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('student_game_dialog')), findsNothing);
    expect(find.text('Trò chơi học tập'), findsOneWidget);
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('thẻ Hóa học mở đúng dialog game Hóa học', (tester) async {
    await pumpAt(tester, width: 1440);

    await tester.ensureVisible(
      find.byKey(const Key('student_portal_game_chemistry_cover')),
    );
    await tester.tap(
      find.byKey(const Key('student_portal_game_chemistry_cover')),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.byKey(const Key('student_game_dialog')), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const Key('student_game_dialog')),
        matching: find.text('Thử thách Hóa học'),
      ),
      findsOneWidget,
    );
    expect(find.text('Cứu Bóng Đèn'), findsNothing);
    expect(find.byType(StudentChemistryGameScreen), findsOneWidget);
    expect(
      find.byKey(const Key('student_chemistry_3d_webview')),
      findsOneWidget,
    );
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('thẻ Công nghệ mở đúng màn phòng thực hành', (tester) async {
    await pumpAt(tester, width: 1440);

    await tester.ensureVisible(
      find.byKey(const Key('student_portal_game_tech_lab_cover')),
    );
    await tester.tap(
      find.byKey(const Key('student_portal_game_tech_lab_cover')),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.byKey(const Key('student_game_dialog')), findsOneWidget);
    expect(find.byType(StudentTechLabGameScreen), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const Key('student_game_dialog')),
        matching: find.text('Phòng thực hành Công nghệ'),
      ),
      findsOneWidget,
    );
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('thẻ Âm nhạc mở đúng dialog game Gõ nhịp', (tester) async {
    await pumpAt(tester, width: 1440);

    await tester.ensureVisible(
      find.byKey(const Key('student_portal_game_music_rhythm_cover')),
    );
    await tester.tap(
      find.byKey(const Key('student_portal_game_music_rhythm_cover')),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.byKey(const Key('student_game_dialog')), findsOneWidget);
    expect(find.byType(StudentMusicRhythmGameScreen), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const Key('student_game_dialog')),
        matching: find.text('Âm nhạc — Gõ nhịp'),
      ),
      findsOneWidget,
    );
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('desktop hẹp 960x800 hiển thị khối trò chơi không overflow', (
    tester,
  ) async {
    await pumpAt(tester, width: 960);

    expect(tester.takeException(), isNull);
    expect(find.text('Trò chơi học tập'), findsOneWidget);
    expect(find.text('Chơi ngay'), findsNWidgets(4));
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('dark mode giữ khối trò chơi không overflow', (tester) async {
    await pumpAt(tester, width: 1440, dark: true);

    expect(tester.takeException(), isNull);
    expect(find.text('Trò chơi học tập'), findsOneWidget);
    expect(find.text('Chơi ngay'), findsNWidgets(4));
    debugDefaultTargetPlatformOverride = null;
  });
}
