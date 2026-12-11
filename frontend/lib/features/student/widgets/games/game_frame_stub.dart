import 'package:ashadeep/core/widgets/app_empty_card.dart';
import 'package:flutter/material.dart';

/// Trình dựng khung iframe cho game HTML. Chỉ có thực tế trên web;
/// trên non-web hiển thị empty card.
class GameFrame extends StatelessWidget {
  const GameFrame({super.key});

  @override
  Widget build(BuildContext context) {
    return const AppEmptyCard(
      title: 'Trò chơi hiện có trên web',
      message: 'Trò chơi Cứu Bóng Đèn chỉ khả dụng khi mở trang web.',
      icon: Icons.web,
    );
  }
}
