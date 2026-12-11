import 'package:ashadeep/features/student/widgets/games/game_frame.dart';
import 'package:flutter/material.dart';

class StudentGameScreen extends StatelessWidget {
  const StudentGameScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Cứu Bóng Đèn'),
        leading: const BackButton(),
      ),
      body: SizedBox.expand(child: const GameFrame()),
    );
  }
}
