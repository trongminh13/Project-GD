import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  runApp(const ChemistryMysteryApp());
}

class ChemistryMysteryApp extends StatelessWidget {
  const ChemistryMysteryApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    title: 'Phòng thí nghiệm mất nhãn',
    theme: ThemeData(
      useMaterial3: true,
      fontFamily: 'Roboto',
      colorSchemeSeed: const Color(0xff36c6b2),
      brightness: Brightness.dark,
    ),
    home: const GameScreen(),
  );
}

class Chemical {
  final String name, formula, category, clue, explanation;
  final int ph;
  final Color color;
  const Chemical(
    this.name,
    this.formula,
    this.category,
    this.clue,
    this.explanation,
    this.ph,
    this.color,
  );
}

const chemicals = <Chemical>[
  Chemical(
    'Nước chanh mô phỏng',
    'C₆H₈O₇',
    'Axit',
    'Giấy quỳ chuyển đỏ; pH khoảng 2.',
    'Môi trường axit làm quỳ tím chuyển đỏ. Đây là mẫu mô phỏng an toàn trong trò chơi.',
    2,
    Color(0xffffc857),
  ),
  Chemical(
    'Dung dịch xà phòng',
    'NaOH (mô phỏng)',
    'Bazơ',
    'Giấy quỳ chuyển xanh; pH khoảng 10.',
    'Bazơ làm quỳ tím chuyển xanh. Trong thực tế không chạm hoặc nếm hóa chất.',
    10,
    Color(0xff7b9cff),
  ),
  Chemical(
    'Nước muối',
    'NaCl',
    'Muối',
    'Gần trung tính; dung dịch dẫn điện.',
    'Muối ăn tan tạo ion trong nước nên dung dịch có thể dẫn điện.',
    7,
    Color(0xffb8e0d2),
  ),
  Chemical(
    'Nước tinh khiết',
    'H₂O',
    'Trung tính',
    'pH xấp xỉ 7; dẫn điện rất kém khi tinh khiết.',
    'Nước tinh khiết gần trung tính và có độ dẫn điện rất thấp.',
    7,
    Color(0xff8bd3e6),
  ),
  Chemical(
    'Giấm ăn mô phỏng',
    'CH₃COOH',
    'Axit',
    'Quỳ tím chuyển đỏ; pH khoảng 3.',
    'Axit axetic là thành phần tạo vị chua đặc trưng của giấm.',
    3,
    Color(0xfff4a261),
  ),
  Chemical(
    'Nước soda mô phỏng',
    'H₂CO₃',
    'Axit yếu',
    'Có tính axit nhẹ; pH khoảng 4.',
    'Axit cacbonic yếu hình thành khi CO₂ hòa tan trong nước.',
    4,
    Color(0xffcdb4db),
  ),
];

class GameScreen extends StatefulWidget {
  const GameScreen({super.key});
  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen> {
  final _random = Random();
  late Chemical current;
  int score = 0, round = 1, seconds = 35, selectedClue = 0;
  int? chosen;
  bool answered = false, showIntro = true, gameOver = false;
  Timer? timer;
  final List<String> clueNames = [
    'Thử giấy quỳ',
    'Đo pH',
    'Kiểm tra độ dẫn điện',
  ];

  @override
  void initState() {
    super.initState();
    _newRound();
  }

  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  void _newRound() {
    timer?.cancel();
    setState(() {
      current = chemicals[_random.nextInt(chemicals.length)];
      chosen = null;
      answered = false;
      selectedClue = 0;
      seconds = 35;
      gameOver = false;
    });
    timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted || answered || showIntro || gameOver) return;
      if (seconds <= 1) {
        t.cancel();
        setState(() {
          seconds = 0;
          answered = true;
        });
      } else {
        setState(() => seconds--);
      }
    });
  }

  String get clueText {
    switch (selectedClue) {
      case 0:
        if (current.category.contains('Axit'))
          return 'Kết quả: quỳ tím chuyển ĐỎ.';
        if (current.category == 'Bazơ') return 'Kết quả: quỳ tím chuyển XANH.';
        return 'Kết quả: quỳ tím gần như KHÔNG ĐỔI MÀU.';
      case 1:
        return 'Kết quả: pH ≈ ${current.ph}. ${current.ph < 7
            ? 'Có tính axit.'
            : current.ph > 7
            ? 'Có tính bazơ.'
            : 'Gần trung tính.'}';
      default:
        return current.name == 'Nước muối'
            ? 'Kết quả: dung dịch dẫn điện tốt hơn nước tinh khiết.'
            : current.name == 'Nước tinh khiết'
            ? 'Kết quả: độ dẫn điện rất thấp.'
            : 'Kết quả: độ dẫn điện không phải dấu hiệu phân biệt chính trong lượt này.';
    }
  }

  void _answer(int index) {
    if (answered || showIntro || gameOver) return;
    timer?.cancel();
    final correct = chemicals[index].name == current.name;
    setState(() {
      chosen = index;
      answered = true;
      if (correct) score += 100 + seconds * 3;
    });
  }

  void _next() {
    if (round >= 10) {
      setState(() => gameOver = true);
      return;
    }
    setState(() => round++);
    _newRound();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xff102b3b), Color(0xff071722)],
          ),
        ),
        child: SafeArea(
          child: Stack(
            children: [
              Positioned(
                top: -50,
                right: -45,
                child: _orb(180, const Color(0xff1b5961)),
              ),
              Positioned(
                bottom: 80,
                left: -65,
                child: _orb(180, const Color(0xff163e54)),
              ),
              if (showIntro)
                _intro()
              else if (gameOver)
                _endScreen()
              else
                _game(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _orb(double size, Color color) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: color.withOpacity(.22),
      boxShadow: [
        BoxShadow(
          color: color.withOpacity(.2),
          blurRadius: 50,
          spreadRadius: 12,
        ),
      ],
    ),
  );

  Widget _intro() => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Text('🧪', style: TextStyle(fontSize: 70)),
          const SizedBox(height: 14),
          const Text(
            'PHÒNG THÍ NGHIỆM\nMẤT NHÃN',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 30,
              height: 1.12,
              fontWeight: FontWeight.w900,
              letterSpacing: 1.2,
            ),
          ),
          const SizedBox(height: 18),
          _scientist(size: 150),
          const SizedBox(height: 12),
          const Text(
            'Tiến sĩ An cần bạn giúp nhận diện 10 lọ hóa chất bị mất nhãn. Hãy dùng các phép thử an toàn để tìm manh mối!',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 15,
              color: Color(0xffc1d7df),
              height: 1.5,
            ),
          ),
          const SizedBox(height: 24),
          _primaryButton('BẮT ĐẦU THÍ NGHIỆM', () {
            setState(() => showIntro = false);
          }),
          const SizedBox(height: 12),
          const Text(
            'Chọn đúng để ghi điểm | Có giới hạn thời gian',
            style: TextStyle(fontSize: 12, color: Colors.white54),
          ),
        ],
      ),
    ),
  );

  Widget _game() => Column(
    children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(18, 10, 18, 8),
        child: Row(
          children: [
            const Icon(Icons.science_outlined, color: Color(0xff5ee1cb)),
            const SizedBox(width: 8),
            const Expanded(
              child: Text(
                'LAB MYSTERY',
                style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: 2),
              ),
            ),
            _pill('VÒNG $round/10'),
            const SizedBox(width: 7),
            _pill('⭐ $score'),
          ],
        ),
      ),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 18),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: LinearProgressIndicator(
            value: seconds / 35,
            minHeight: 6,
            backgroundColor: Colors.white12,
            color: seconds <= 10
                ? const Color(0xffff7777)
                : const Color(0xff5ee1cb),
          ),
        ),
      ),
      Expanded(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 18),
          child: Column(
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(child: _scientist(size: 116)),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 2,
                    child: _speech(
                      'Chào cộng sự! Lọ này bị mất nhãn. Hãy kiểm tra manh mối rồi chọn đúng chất nhé.',
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              _bottlePanel(),
              const SizedBox(height: 14),
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'CHỌN PHÉP THỬ',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 1.5,
                        color: Color(0xff8eabb8),
                      ),
                    ),
                  ),
                  Text(
                    '⏱ $seconds giây',
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      color: seconds <= 10
                          ? const Color(0xffff8585)
                          : Colors.white,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 9),
              Row(
                children: List.generate(
                  3,
                  (i) => Expanded(
                    child: Padding(
                      padding: EdgeInsets.only(right: i == 2 ? 0 : 7),
                      child: _clueButton(i),
                    ),
                  ),
                ),
              ),
              if (selectedClue > 0 || answered)
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: _clueResult(),
                ),
              const SizedBox(height: 16),
              Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'LOẠI CHẤT NÀO TRONG LỌ?',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 1.4,
                    color: Color(0xff8eabb8),
                  ),
                ),
              ),
              const SizedBox(height: 9),
              ...List.generate(chemicals.length, (i) => _answerTile(i)),
              if (answered)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: _feedback(),
                ),
            ],
          ),
        ),
      ),
    ],
  );

  Widget _pill(String text) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
    decoration: BoxDecoration(
      color: Colors.white.withOpacity(.09),
      borderRadius: BorderRadius.circular(30),
      border: Border.all(color: Colors.white12),
    ),
    child: Text(
      text,
      style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800),
    ),
  );

  Widget _scientist({double size = 120}) => SizedBox(
    width: size,
    height: size * 1.25,
    child: CustomPaint(painter: ScientistPainter()),
  );

  Widget _speech(String text) => Container(
    padding: const EdgeInsets.all(13),
    decoration: BoxDecoration(
      color: const Color(0xffe8f4f1),
      borderRadius: BorderRadius.circular(17),
      boxShadow: const [
        BoxShadow(color: Colors.black26, blurRadius: 12, offset: Offset(0, 5)),
      ],
    ),
    child: Text(
      text,
      style: const TextStyle(
        color: Color(0xff17333c),
        fontSize: 12,
        height: 1.4,
        fontWeight: FontWeight.w600,
      ),
    ),
  );

  Widget _bottlePanel() => Container(
    width: double.infinity,
    padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 14),
    decoration: BoxDecoration(
      color: const Color(0xff173746).withOpacity(.9),
      borderRadius: BorderRadius.circular(24),
      border: Border.all(color: const Color(0xff3a6872).withOpacity(.7)),
    ),
    child: Column(
      children: [
        Text(
          'MẪU VẬT SỐ 0$round',
          style: const TextStyle(
            fontSize: 11,
            color: Color(0xff91b6c0),
            fontWeight: FontWeight.w800,
            letterSpacing: 2,
          ),
        ),
        const SizedBox(height: 6),
        SizedBox(
          height: 145,
          child: CustomPaint(
            size: const Size(130, 145),
            painter: BottlePainter(liquid: current.color),
          ),
        ),
        const Text(
          '⚠  KHÔNG NHÃN | CHƯA XÁC ĐỊNH',
          style: TextStyle(
            fontSize: 10,
            color: Color(0xffffc857),
            fontWeight: FontWeight.w900,
            letterSpacing: 1,
          ),
        ),
      ],
    ),
  );

  Widget _clueButton(int i) => GestureDetector(
    onTap: answered ? null : () => setState(() => selectedClue = i + 1),
    child: AnimatedContainer(
      duration: const Duration(milliseconds: 160),
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
      decoration: BoxDecoration(
        color: selectedClue == i + 1
            ? const Color(0xff236c6b)
            : const Color(0xff1a3544),
        borderRadius: BorderRadius.circular(13),
        border: Border.all(
          color: selectedClue == i + 1
              ? const Color(0xff5ee1cb)
              : Colors.white12,
        ),
      ),
      child: Column(
        children: [
          Text(['🧻', '🌡️', '⚡'][i], style: const TextStyle(fontSize: 21)),
          const SizedBox(height: 5),
          Text(
            clueNames[i],
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w800),
          ),
        ],
      ),
    ),
  );

  Widget _clueResult() => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: const Color(0xff1b4a4d),
      borderRadius: BorderRadius.circular(13),
      border: Border.all(color: const Color(0xff3b8f84)),
    ),
    child: Row(
      children: [
        const Icon(Icons.lightbulb_outline, color: Color(0xffffd166)),
        const SizedBox(width: 9),
        Expanded(
          child: Text(
            selectedClue == 0 ? 'Chọn một phép thử để xem kết quả.' : clueText,
            style: const TextStyle(fontSize: 12, height: 1.4),
          ),
        ),
      ],
    ),
  );

  Widget _answerTile(int i) {
    final c = chemicals[i];
    final isChosen = chosen == i;
    final isCorrect = answered && c.name == current.name;
    Color border = Colors.white12;
    Color bg = const Color(0xff17313f);
    if (isCorrect) {
      border = const Color(0xff5ee1a0);
      bg = const Color(0xff174b42);
    } else if (isChosen && answered) {
      border = const Color(0xffff7777);
      bg = const Color(0xff522f39);
    }
    return GestureDetector(
      onTap: answered ? null : () => _answer(i),
      child: Container(
        margin: const EdgeInsets.only(bottom: 7),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: border, width: 1.2),
        ),
        child: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: c.color.withOpacity(.2),
                shape: BoxShape.circle,
              ),
              child: Icon(Icons.water_drop, color: c.color, size: 19),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    c.name,
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 13,
                    ),
                  ),
                  Text(
                    '${c.formula}  |  ${c.category}',
                    style: const TextStyle(color: Colors.white60, fontSize: 10),
                  ),
                ],
              ),
            ),
            if (isCorrect)
              const Icon(Icons.check_circle, color: Color(0xff5ee1a0))
            else if (isChosen && answered)
              const Icon(Icons.cancel, color: Color(0xffff8585))
            else
              const Icon(Icons.chevron_right, color: Colors.white38),
          ],
        ),
      ),
    );
  }

  Widget _feedback() {
    final correct = chosen != null && chemicals[chosen!].name == current.name;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: correct ? const Color(0xff16483d) : const Color(0xff4b3038),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: correct ? const Color(0xff4ecb91) : const Color(0xffff8585),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            seconds == 0 && chosen == null
                ? 'HẾT GIỜ!'
                : correct
                ? 'CHÍNH XÁC! + ĐIỂM'
                : 'CHƯA ĐÚNG RỒI!',
            style: const TextStyle(
              fontWeight: FontWeight.w900,
              letterSpacing: 1,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            'Đáp án: ${current.name} (${current.formula})',
            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
          ),
          const SizedBox(height: 4),
          Text(
            current.explanation,
            style: const TextStyle(
              fontSize: 11,
              height: 1.4,
              color: Colors.white70,
            ),
          ),
          const SizedBox(height: 12),
          _primaryButton(
            round == 10 ? 'XEM KẾT QUẢ' : 'SANG LỌ TIẾP THEO',
            _next,
          ),
        ],
      ),
    );
  }

  Widget _primaryButton(String label, VoidCallback onTap) => SizedBox(
    width: double.infinity,
    child: ElevatedButton(
      onPressed: onTap,
      style: ElevatedButton.styleFrom(
        backgroundColor: const Color(0xff5ee1cb),
        foregroundColor: const Color(0xff08252d),
        padding: const EdgeInsets.symmetric(vertical: 15),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
        elevation: 0,
      ),
      child: Text(
        label,
        style: const TextStyle(fontWeight: FontWeight.w900, letterSpacing: .7),
      ),
    ),
  );

  Widget _endScreen() => Center(
    child: Padding(
      padding: const EdgeInsets.all(26),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Text('🏆', style: TextStyle(fontSize: 76)),
          const Text(
            'CA THÍ NGHIỆM HOÀN TẤT!',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 25, fontWeight: FontWeight.w900),
          ),
          const SizedBox(height: 12),
          _scientist(size: 140),
          const SizedBox(height: 12),
          Text(
            'Bạn đạt $score điểm',
            style: const TextStyle(
              fontSize: 23,
              color: Color(0xff5ee1cb),
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'Tiến sĩ An: “Tuyệt vời! Bạn đã giúp phòng thí nghiệm nhận diện các mẫu vật.”',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.white70, height: 1.5),
          ),
          const SizedBox(height: 24),
          _primaryButton('CHƠI LẠI', () {
            setState(() {
              score = 0;
              round = 1;
              gameOver = false;
              showIntro = true;
            });
            _newRound();
          }),
        ],
      ),
    ),
  );
}

class BottlePainter extends CustomPainter {
  final Color liquid;
  BottlePainter({required this.liquid});
  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final glass = Paint()
      ..color = const Color(0xffd8f4ef).withOpacity(.18)
      ..style = PaintingStyle.fill;
    final stroke = Paint()
      ..color = const Color(0xffc6f0e9).withOpacity(.85)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3;
    final cap = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset(cx, 12), width: 34, height: 20),
      const Radius.circular(4),
    );
    canvas.drawRRect(cap, Paint()..color = const Color(0xfff0bd68));
    final path = Path()
      ..moveTo(cx - 12, 22)
      ..lineTo(cx - 12, 43)
      ..cubicTo(cx - 12, 50, cx - 36, 58, cx - 36, 72)
      ..lineTo(cx - 36, 128)
      ..quadraticBezierTo(cx - 36, 138, cx - 26, 138)
      ..lineTo(cx + 26, 138)
      ..quadraticBezierTo(cx + 36, 138, cx + 36, 128)
      ..lineTo(cx + 36, 72)
      ..cubicTo(cx + 36, 58, cx + 12, 50, cx + 12, 43)
      ..lineTo(cx + 12, 22)
      ..close();
    canvas.drawPath(path, glass);
    canvas.save();
    canvas.clipPath(path);
    canvas.drawRect(
      Rect.fromLTWH(cx - 38, 88, 76, 55),
      Paint()..color = liquid.withOpacity(.78),
    );
    final wave = Path()
      ..moveTo(cx - 38, 88)
      ..quadraticBezierTo(cx - 12, 80, cx + 5, 88)
      ..quadraticBezierTo(cx + 25, 96, cx + 38, 86)
      ..lineTo(cx + 38, 100)
      ..lineTo(cx - 38, 100)
      ..close();
    canvas.drawPath(wave, Paint()..color = liquid);
    canvas.restore();
    canvas.drawPath(path, stroke);
    canvas.drawLine(
      Offset(cx - 22, 70),
      Offset(cx - 22, 116),
      Paint()
        ..color = Colors.white.withOpacity(.35)
        ..strokeWidth = 4
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(cx, 92), width: 43, height: 27),
        const Radius.circular(4),
      ),
      Paint()..color = const Color(0xffeaf7f1),
    );
    canvas.drawLine(
      Offset(cx - 12, 92),
      Offset(cx + 12, 92),
      Paint()
        ..color = const Color(0xff9bbab2)
        ..strokeWidth = 2,
    );
    canvas.drawLine(
      Offset(cx - 12, 99),
      Offset(cx + 12, 99),
      Paint()
        ..color = const Color(0xff9bbab2)
        ..strokeWidth = 2,
    );
  }

  @override
  bool shouldRepaint(covariant BottlePainter oldDelegate) =>
      oldDelegate.liquid != liquid;
}

class ScientistPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 120;
    canvas.save();
    canvas.scale(s);
    final skin = Paint()..color = const Color(0xffe9b995);
    final hair = Paint()..color = const Color(0xff26313d);
    final coat = Paint()..color = const Color(0xffedf5f2);
    final dark = Paint()..color = const Color(0xff244456);
    final line = Paint()
      ..color = const Color(0xff193442)
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    // legs and shoes
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(37, 96, 17, 34),
        const Radius.circular(7),
      ),
      dark,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(66, 96, 17, 34),
        const Radius.circular(7),
      ),
      dark,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(31, 123, 27, 9),
        const Radius.circular(5),
      ),
      Paint()..color = const Color(0xff172a38),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(63, 123, 27, 9),
        const Radius.circular(5),
      ),
      Paint()..color = const Color(0xff172a38),
    );
    // body / lab coat
    final body = Path()
      ..moveTo(36, 53)
      ..quadraticBezierTo(60, 44, 84, 54)
      ..lineTo(94, 108)
      ..quadraticBezierTo(61, 118, 26, 108)
      ..close();
    canvas.drawPath(body, coat);
    canvas.drawPath(body, line);
    canvas.drawPath(
      Path()
        ..moveTo(59, 54)
        ..lineTo(49, 83)
        ..lineTo(61, 94)
        ..lineTo(72, 83)
        ..lineTo(59, 54),
      Paint()..color = const Color(0xffa5d5cd),
    );
    canvas.drawLine(const Offset(61, 55), const Offset(61, 108), line);
    canvas.drawLine(const Offset(38, 77), const Offset(51, 82), line);
    // arms
    canvas.drawLine(
      const Offset(34, 62),
      const Offset(18, 91),
      Paint()
        ..color = const Color(0xffedf5f2)
        ..strokeWidth = 11
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawLine(
      const Offset(85, 62),
      const Offset(101, 85),
      Paint()
        ..color = const Color(0xffedf5f2)
        ..strokeWidth = 11
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawCircle(const Offset(17, 93), 6, skin);
    canvas.drawCircle(const Offset(103, 87), 6, skin);
    // neck and head
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(52, 42, 18, 18),
        const Radius.circular(6),
      ),
      skin,
    );
    canvas.drawOval(const Rect.fromLTWH(38, 9, 46, 48), skin);
    // hair silhouette and fringe
    final hairPath = Path()
      ..moveTo(37, 31)
      ..quadraticBezierTo(31, 4, 58, 3)
      ..quadraticBezierTo(87, 0, 86, 28)
      ..lineTo(79, 22)
      ..lineTo(73, 31)
      ..lineTo(66, 21)
      ..lineTo(58, 31)
      ..lineTo(49, 23)
      ..lineTo(42, 34)
      ..close();
    canvas.drawPath(hairPath, hair);
    // ears, eyes, smile
    canvas.drawCircle(const Offset(38, 34), 4, skin);
    canvas.drawCircle(const Offset(84, 34), 4, skin);
    canvas.drawCircle(const Offset(52, 35), 2, dark);
    canvas.drawCircle(const Offset(70, 35), 2, dark);
    canvas.drawArc(
      const Rect.fromLTWH(52, 37, 19, 12),
      .15,
      2.8,
      false,
      Paint()
        ..color = const Color(0xffa85e57)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8,
    );
    // goggles on head
    canvas.drawArc(
      const Rect.fromLTWH(39, 12, 44, 20),
      3.2,
      2.9,
      false,
      Paint()
        ..color = const Color(0xff77d8d0)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3,
    );
    // badge
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(72, 73, 13, 17),
        const Radius.circular(3),
      ),
      Paint()..color = const Color(0xff5ec7b7),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant ScientistPainter oldDelegate) => false;
}
