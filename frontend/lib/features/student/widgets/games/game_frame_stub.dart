import 'package:ashadeep/core/widgets/app_empty_card.dart';
import 'package:material_ui/material_ui.dart';

/// Trình dựng khung iframe cho game HTML. Chỉ có thực tế trên web;
/// trên non-web hiển thị empty card.
class GameFrame extends StatelessWidget {
  final String gameTitle;

  const GameFrame({
    super.key,
    this.gameTitle = 'Cứu Bóng Đèn',
    String gameFile = 'cuu-bong-den.html',
  });

  @override
  Widget build(BuildContext context) {
    return AppEmptyCard(
      title: 'Trò chơi hiện có trên web',
      message: 'Trò chơi $gameTitle hiện chỉ khả dụng trên phiên bản web.',
      icon: Icons.web,
    );
  }
}
