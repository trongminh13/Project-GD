import 'package:material_ui/material_ui.dart';

/// Nền xanh navy/hoàng gia chuẩn dùng chung từ `PostLoginSplash` / `PostLoginSplashGate`.
const Color kSplashBackdropCenter = Color(0xFF26376B);
const Color kSplashBackdropMid = Color(0xFF121A38);
const Color kSplashBackdropEdge = Color(0xFF0A0F22);

const BoxDecoration kSplashBackdropDecoration = BoxDecoration(
  gradient: RadialGradient(
    center: Alignment(0, -0.12), // ~44% chiều cao màn hình
    radius: 1.0,
    colors: [kSplashBackdropCenter, kSplashBackdropMid, kSplashBackdropEdge],
    stops: [0.0, 0.55, 1.0],
  ),
);

/// Widget nền toàn màn hình đồng bộ cho các màn khởi động / chờ máy chủ.
class SplashBackdrop extends StatelessWidget {
  const SplashBackdrop({super.key});

  @override
  Widget build(BuildContext context) {
    return const DecoratedBox(
      decoration: kSplashBackdropDecoration,
      child: SizedBox.expand(),
    );
  }
}
