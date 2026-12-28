import 'package:ashadeep/features/student/screens/student_chemistry_game_screen.dart';
import 'package:ashadeep/features/student/screens/student_game_screen.dart';
import 'package:ashadeep/features/student/screens/student_music_rhythm_game_screen.dart';
import 'package:ashadeep/features/student/screens/student_tech_lab_game_screen.dart';
import 'package:ashadeep/features/student/widgets/games/game_frame.dart';
import 'package:ashadeep/features/student/widgets/games/game_registry.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('kPortalGames contains the 4 games in expected order with unique IDs', () {
    final ids = kPortalGames.map((g) => g.id).toList();
    expect(ids, ['music_rhythm', 'tech_lab', 'physics', 'chemistry']);
    expect(ids.toSet().length, ids.length);
  });

  test('buildScreen and buildDialogContent route correctly for Web and Mobile', () {
    final music = kPortalGames.firstWhere((g) => g.id == 'music_rhythm');
    final tech = kPortalGames.firstWhere((g) => g.id == 'tech_lab');
    final physics = kPortalGames.firstWhere((g) => g.id == 'physics');

    expect(music.buildScreen(isWeb: true), isA<StudentGameScreen>());
    expect(music.buildDialogContent(isWeb: true), isA<GameFrame>());
    final musicNative = music.buildScreen(isWeb: false) as StudentMusicRhythmGameScreen;
    expect(musicNative.showAppBar, isTrue);
    final musicDialog = music.buildDialogContent(isWeb: false) as StudentMusicRhythmGameScreen;
    expect(musicDialog.showAppBar, isFalse);

    expect(tech.buildScreen(isWeb: true), isA<StudentGameScreen>());
    expect(tech.buildDialogContent(isWeb: true), isA<GameFrame>());
    final techNative = tech.buildScreen(isWeb: false) as StudentTechLabGameScreen;
    expect(techNative.showAppBar, isTrue);
    final techDialog = tech.buildDialogContent(isWeb: false) as StudentTechLabGameScreen;
    expect(techDialog.showAppBar, isFalse);

    expect(physics.buildScreen(isWeb: false), isA<StudentGameScreen>());
    expect(physics.buildDialogContent(isWeb: false), isA<GameFrame>());
  });

  test('chemistry routes to native WebView on Android/iOS and fallback on Web/Linux', () {
    final chemistry = kPortalGames.firstWhere((g) => g.id == 'chemistry');

    expect(chemistry.buildScreen(isWeb: true), isA<StudentGameScreen>());
    expect(chemistry.buildDialogContent(isWeb: true), isA<GameFrame>());

    final prev = debugDefaultTargetPlatformOverride;
    try {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      final chemScreen = chemistry.buildScreen(isWeb: false) as StudentChemistryGameScreen;
      expect(chemScreen.showAppBar, isTrue);
      final chemDialog = chemistry.buildDialogContent(isWeb: false) as StudentChemistryGameScreen;
      expect(chemDialog.showAppBar, isFalse);

      debugDefaultTargetPlatformOverride = TargetPlatform.linux;
      expect(chemistry.buildScreen(isWeb: false), isA<StudentGameScreen>());
      expect(chemistry.buildDialogContent(isWeb: false), isA<GameFrame>());
    } finally {
      debugDefaultTargetPlatformOverride = prev;
    }
  });
}
