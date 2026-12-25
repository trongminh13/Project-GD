import 'package:ashadeep/features/student/screens/student_chemistry_game_screen.dart';
import 'package:ashadeep/features/student/screens/student_game_screen.dart';
import 'package:ashadeep/features/student/screens/student_music_rhythm_game_screen.dart';
import 'package:ashadeep/features/student/screens/student_tech_lab_game_screen.dart';
import 'package:ashadeep/features/student/widgets/games/game_frame.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

bool get supportsNativeChemistryWebView =>
    !kIsWeb &&
    (defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS ||
        defaultTargetPlatform == TargetPlatform.macOS);

/// Cấu hình chuẩn hóa cho mỗi trò chơi trong portal học sinh.
/// Thêm game mới chỉ cần thêm 1 mục vào [kPortalGames].
class PortalGameEntry {
  final String id;
  final String title;
  final String subject;
  final String gameTitle;
  final String gameFile;
  final IconData icon;
  final bool playable;
  final Widget Function({required bool showAppBar})? nativeScreenBuilder;
  final bool Function()? isNativeSupported;

  const PortalGameEntry({
    required this.id,
    required this.title,
    required this.subject,
    required this.gameTitle,
    required this.gameFile,
    required this.icon,
    this.playable = false,
    this.nativeScreenBuilder,
    this.isNativeSupported,
  });

  bool _canUseNative(bool isWeb) =>
      !isWeb &&
      nativeScreenBuilder != null &&
      (isNativeSupported == null || isNativeSupported!());

  /// Dựng màn hình chơi toàn màn hình (mobile/narrow viewport).
  Widget buildScreen({bool isWeb = kIsWeb}) {
    if (_canUseNative(isWeb)) {
      return nativeScreenBuilder!(showAppBar: true);
    }
    return StudentGameScreen(title: gameTitle, gameFile: gameFile);
  }

  /// Dựng nội dung bên trong dialog desktop (không kèm AppBar).
  Widget buildDialogContent({bool isWeb = kIsWeb}) {
    if (_canUseNative(isWeb)) {
      return nativeScreenBuilder!(showAppBar: false);
    }
    return GameFrame(gameTitle: gameTitle, gameFile: gameFile);
  }
}

Widget _buildTechLabScreen({required bool showAppBar}) =>
    StudentTechLabGameScreen(showAppBar: showAppBar);

Widget _buildMusicRhythmScreen({required bool showAppBar}) =>
    StudentMusicRhythmGameScreen(showAppBar: showAppBar);

Widget _buildChemistryScreen({required bool showAppBar}) =>
    StudentChemistryGameScreen(showAppBar: showAppBar);

bool _isChemistryNativeSupported() => supportsNativeChemistryWebView;

/// Danh sách trò chơi hiển thị trên portal học sinh.
const List<PortalGameEntry> kPortalGames = <PortalGameEntry>[
  PortalGameEntry(
    id: 'music_rhythm',
    title: 'Âm nhạc — Gõ nhịp',
    subject: 'Âm nhạc',
    gameTitle: 'Âm nhạc — Gõ nhịp',
    gameFile: 'music-rhythm.html',
    icon: Icons.music_note_outlined,
    playable: true,
    nativeScreenBuilder: _buildMusicRhythmScreen,
  ),
  PortalGameEntry(
    id: 'tech_lab',
    title: 'Phòng thực hành Công nghệ',
    subject: 'Công nghệ',
    gameTitle: 'Phòng thực hành Công nghệ',
    gameFile: 'tech-lab.html',
    icon: Icons.precision_manufacturing_outlined,
    playable: true,
    nativeScreenBuilder: _buildTechLabScreen,
  ),
  PortalGameEntry(
    id: 'physics',
    title: 'Thử thách Vật lý',
    subject: 'Vật lý',
    gameTitle: 'Cứu Bóng Đèn',
    gameFile: 'cuu-bong-den.html',
    icon: Icons.lightbulb_outlined,
    playable: true,
  ),
  PortalGameEntry(
    id: 'chemistry',
    title: 'Thử thách Hóa học',
    subject: 'Hóa học',
    gameTitle: 'Thử thách Hóa học',
    gameFile: 'chemistry-lab.html',
    icon: Icons.science_outlined,
    playable: true,
    nativeScreenBuilder: _buildChemistryScreen,
    isNativeSupported: _isChemistryNativeSupported,
  ),
];
