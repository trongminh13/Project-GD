import 'package:ashadeep/features/student/widgets/games/game_frame.dart';
import 'package:material_ui/material_ui.dart';

class StudentGameScreen extends StatelessWidget {
  final String title;
  final String gameFile;

  const StudentGameScreen({
    super.key,
    this.title = 'Cứu Bóng Đèn',
    this.gameFile = 'cuu-bong-den.html',
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(title), leading: const BackButton()),
      body: SizedBox.expand(
        child: GameFrame(gameTitle: title, gameFile: gameFile),
      ),
    );
  }
}
