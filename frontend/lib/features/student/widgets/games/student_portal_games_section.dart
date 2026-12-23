import 'dart:math' as math;

import 'package:ashadeep/core/services/game_progress_service.dart';
import 'package:flutter/foundation.dart';
import 'package:ashadeep/core/widgets/responsive_web_frame.dart';
import 'package:ashadeep/features/student/screens/student_chemistry_game_screen.dart';
import 'package:ashadeep/features/student/screens/student_game_screen.dart';
import 'package:ashadeep/features/student/screens/student_music_rhythm_game_screen.dart';
import 'package:ashadeep/features/student/screens/student_tech_lab_game_screen.dart';
import 'package:ashadeep/features/student/widgets/games/game_frame.dart';
import 'package:ashadeep/utils/constants.dart';
import 'package:material_ui/material_ui.dart';

/// Gradient bìa theo môn dùng chung cho bìa sách và bìa trò chơi, để hai khối
/// cạnh nhau giữ cùng ngôn ngữ màu.
(Color, Color) subjectGradient(String subject) {
  final normalized = subject.toLowerCase();
  if (normalized.contains('toán')) {
    return (const Color(0xFF1D4ED8), const Color(0xFF4F46E5));
  }
  if (normalized.contains('văn') || normalized.contains('tiếng việt')) {
    return (const Color(0xFFD97706), const Color(0xFFEA580C));
  }
  if (normalized.contains('anh') || normalized.contains('english')) {
    return (const Color(0xFF0891B2), const Color(0xFF0D9488));
  }
  if (normalized.contains('khoa') ||
      normalized.contains('lý') ||
      normalized.contains('hóa') ||
      normalized.contains('sinh') ||
      normalized.contains('tự nhiên')) {
    return (const Color(0xFF15803D), const Color(0xFF16A34A));
  }
  if (normalized.contains('tin')) {
    return (const Color(0xFF4338CA), const Color(0xFF6366F1));
  }
  return (const Color(0xFF7C3AED), const Color(0xFF9333EA));
}

/// Khối "Trò chơi học tập" dùng chung cho portal desktop và trang chủ mobile.
class StudentPortalGamesSection extends StatelessWidget {
  final Color primary;
  final double itemWidth;
  final double spacing;

  const StudentPortalGamesSection({
    super.key,
    required this.primary,
    required this.itemWidth,
    this.spacing = 12,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.only(bottom: 10),
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: theme.dividerColor)),
          ),
          child: _buildHeader(context, theme),
        ),
        const SizedBox(height: 16),
        Wrap(
          key: const Key('student_portal_games_wrap'),
          spacing: spacing,
          runSpacing: spacing,
          children: _portalGames.map((game) {
            return SizedBox(
              width: itemWidth,
              child: _PortalUpcomingGameCard(
                game: game,
                onTap: game.playable ? () => _openGame(context, game) : null,
              ),
            );
          }).toList(),
        ),
      ],
    );
  }

  Widget _buildHeader(BuildContext context, ThemeData theme) {
    final title = Text(
      'Trò chơi học tập',
      style: TextStyle(
        fontSize: 18,
        fontWeight: FontWeight.w800,
        color: primary,
      ),
    );
    return FutureBuilder<Map<String, dynamic>?>(
      future: GameProgressService().getSummary(),
      builder: (context, snapshot) {
        final summary = snapshot.data;
        final badgeCount = (summary?['badges'] as List?)?.length ?? 0;
        final totalPlays = summary?['totalPlays'] as int? ?? 0;
        final captionText = summary != null
            ? 'Huy hiệu: $badgeCount · Đã chơi $totalPlays lượt'
            : 'Trò chơi minh hoạ';
        final caption = Text(
          captionText,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w500,
            color: theme.colorScheme.onSurfaceVariant,
          ),
        );
        // Màn hẹp: xếp dọc để tiêu đề không đè lên caption.
        if (MediaQuery.sizeOf(context).width < 420) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [title, const SizedBox(height: 2), caption],
          );
        }
        return Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [title, caption],
        );
      },
    );
  }

  /// Desktop mở dialog để giữ shell phía sau; mobile mở màn hình game đầy đủ.
  void _openGame(BuildContext context, _PortalGame game) {
    final startedAt = DateTime.now();
    Future<void> onClosed() async {
      final elapsed = DateTime.now().difference(startedAt).inSeconds;
      if (elapsed >= 3) {
        await GameProgressService().submitScore(
          gameCode: game.id,
          subjectName: game.subject,
          score: 0,
          durationSeconds: elapsed,
        );
      }
    }

    if (MediaQuery.sizeOf(context).width <
        ResponsiveWebFrame.desktopBreakpoint) {
      Navigator.of(context)
          .push(MaterialPageRoute(builder: (_) => _gameScreen(game)))
          .then((_) => onClosed());
      return;
    }
    showDialog<void>(
      context: context,
      builder: (_) => _PortalGameDialog(game: game),
    ).then((_) => onClosed());
  }
}

Widget _gameScreen(_PortalGame game) {
  if (kIsWeb && game.id == 'tech_lab') {
    return StudentGameScreen(title: game.gameTitle, gameFile: 'tech-lab.html');
  }
  if (game.id == 'tech_lab') {
    return const StudentTechLabGameScreen();
  }
  if (kIsWeb && game.id == 'music_rhythm') {
    return StudentGameScreen(title: game.gameTitle, gameFile: 'music-rhythm.html');
  }
  if (game.id == 'music_rhythm') {
    return const StudentMusicRhythmGameScreen();
  }
  if (_supportsChemistryWebView && game.id == 'chemistry') {
    return const StudentChemistryGameScreen();
  }
  return StudentGameScreen(title: game.gameTitle, gameFile: game.gameFile);
}

bool get _supportsChemistryWebView =>
    !kIsWeb &&
    (defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS ||
        defaultTargetPlatform == TargetPlatform.macOS);

class _PortalGame {
  final String id;
  final String title;
  final String subject;
  final String gameTitle;
  final String gameFile;
  final IconData icon;
  final bool playable;

  const _PortalGame({
    required this.id,
    required this.title,
    required this.subject,
    required this.gameTitle,
    required this.gameFile,
    required this.icon,
    this.playable = false,
  });
}

/// Danh sách game đã nối tới từng file HTML riêng trong `web/games`.
const List<_PortalGame> _portalGames = <_PortalGame>[
  // Tạm ẩn 3 trò chơi cũ để trình bày Vật lý; bỏ comment để bật lại.
  // _PortalGame(
  //   title: 'Đố vui Toán học',
  //   subject: 'Toán',
  //   icon: Icons.calculate_outlined,
  // ),
  // _PortalGame(
  //   title: 'Ghép từ tiếng Anh',
  //   subject: 'Tiếng Anh',
  //   icon: Icons.translate_outlined,
  // ),
  // _PortalGame(
  //   title: 'Ô chữ Ngữ văn',
  //   subject: 'Ngữ văn',
  //   icon: Icons.extension_outlined,
  // ),
  _PortalGame(
    id: 'physics',
    title: 'Thử thách Vật lý',
    subject: 'Vật lý',
    gameTitle: 'Cứu Bóng Đèn',
    gameFile: 'cuu-bong-den.html',
    icon: Icons.lightbulb_outlined,
    playable: true,
  ),
  _PortalGame(
    id: 'chemistry',
    title: 'Thử thách Hóa học',
    subject: 'Hóa học',
    gameTitle: 'Thử thách Hóa học',
    gameFile: 'chemistry-mystery.html',
    icon: Icons.science_outlined,
    // Game Chemistry có HTML riêng trong frontend/web/games.
    playable: true,
  ),
  _PortalGame(
    id: 'tech_lab',
    title: 'Phòng thực hành Công nghệ',
    subject: 'Công nghệ',
    gameTitle: 'Phòng thực hành Công nghệ',
    gameFile: 'tech-lab.html',
    icon: Icons.precision_manufacturing_outlined,
    playable: true,
  ),
  _PortalGame(
    id: 'music_rhythm',
    title: 'Âm nhạc — Gõ nhịp',
    subject: 'Âm nhạc',
    gameTitle: 'Âm nhạc — Gõ nhịp',
    gameFile: 'music-rhythm.html',
    icon: Icons.music_note_outlined,
    playable: true,
  ),
];

/// Dialog mở trò chơi HTML trong khung lớn, giữ nguyên shell của portal phía sau.
class _PortalGameDialog extends StatelessWidget {
  final _PortalGame game;

  const _PortalGameDialog({required this.game});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final size = MediaQuery.sizeOf(context);
    final width = math.min(960.0, size.width * 0.9);
    final height = math.min(700.0, size.height * 0.9);
    return Dialog(
      key: const Key('student_game_dialog'),
      clipBehavior: Clip.antiAlias,
      insetPadding: const EdgeInsets.all(16),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      child: SizedBox(
        width: width,
        height: height,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 8, 10),
              child: Row(
                children: [
                  Icon(
                    Icons.sports_esports,
                    size: 20,
                    color: theme.colorScheme.primary,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      game.gameTitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: theme.colorScheme.onSurface,
                      ),
                    ),
                  ),
                  IconButton(
                    key: const Key('student_game_dialog_close'),
                    tooltip: 'Đóng',
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close, size: 20),
                  ),
                ],
              ),
            ),
            Divider(height: 1, color: theme.dividerColor),
            Expanded(
              child: kIsWeb && game.id == 'tech_lab'
                  ? const GameFrame(
                      gameTitle: 'Phòng thực hành Công nghệ',
                      gameFile: 'tech-lab.html',
                    )
                  : game.id == 'tech_lab'
                  ? const StudentTechLabGameScreen(showAppBar: false)
                  : kIsWeb && game.id == 'music_rhythm'
                  ? const GameFrame(
                      gameTitle: 'Âm nhạc — Gõ nhịp',
                      gameFile: 'music-rhythm.html',
                    )
                  : game.id == 'music_rhythm'
                  ? const StudentMusicRhythmGameScreen(showAppBar: false)
                  : _supportsChemistryWebView && game.id == 'chemistry'
                      ? const StudentChemistryGameScreen(showAppBar: false)
                      : GameFrame(
                          gameTitle: game.gameTitle,
                          gameFile: game.gameFile,
                        ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PortalUpcomingGameCard extends StatefulWidget {
  final _PortalGame game;
  final VoidCallback? onTap;

  const _PortalUpcomingGameCard({required this.game, this.onTap});

  @override
  State<_PortalUpcomingGameCard> createState() =>
      _PortalUpcomingGameCardState();
}

class _PortalUpcomingGameCardState extends State<_PortalUpcomingGameCard> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final game = widget.game;
    final interactive = widget.onTap != null;
    final (startColor, endColor) = subjectGradient(game.subject);

    final card = Container(
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: _hovered ? startColor : theme.dividerColor,
          width: _hovered ? 1.5 : 1.0,
        ),
        boxShadow: [
          BoxShadow(
            color: _hovered
                ? startColor.withValues(alpha: 0.18)
                : Colors.black.withValues(alpha: isDark ? 0.2 : 0.05),
            blurRadius: _hovered ? 18 : 8,
            offset: Offset(0, _hovered ? 6 : 3),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(9),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              key: Key('student_portal_game_${game.id}_cover'),
              height: 118,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [startColor, endColor],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                    ),
                  ),
                  // Gáy bìa dọc bên trái, cùng nhịp với bìa sách.
                  Positioned(
                    top: 0,
                    bottom: 0,
                    left: 0,
                    width: 11,
                    child: ColoredBox(
                      color: Colors.black.withValues(alpha: 0.22),
                    ),
                  ),
                  Positioned(
                    right: -8,
                    bottom: -10,
                    child: Icon(
                      game.icon,
                      size: 74,
                      color: Colors.white.withValues(alpha: 0.20),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 12, 12, 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.22),
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                child: Text(
                                  game.subject.toUpperCase(),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w800,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.25),
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: const Text(
                                'TRÒ CHƠI',
                                style: TextStyle(
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ],
                        ),
                        Text(
                          game.subject,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            height: 1.2,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(13),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    game.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimaryOf(context),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.play_circle, size: 12, color: startColor),
                        const SizedBox(width: 4),
                        Flexible(
                          child: Text(
                            'Chơi ngay',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w600,
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );

    return MouseRegion(
      cursor: interactive ? SystemMouseCursors.click : MouseCursor.defer,
      onEnter: interactive ? (_) => setState(() => _hovered = true) : null,
      onExit: interactive ? (_) => setState(() => _hovered = false) : null,
      child: interactive
          ? Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: widget.onTap,
                borderRadius: BorderRadius.circular(10),
                child: card,
              ),
            )
          : card,
    );
  }
}
