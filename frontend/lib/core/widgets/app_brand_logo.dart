import 'package:material_ui/material_ui.dart';

/// Logo thương hiệu dùng chung cho in-app UI.
///
/// Dùng bản asset đã resize (512px) để tránh decode ảnh gốc lớn.
/// Nếu load asset lỗi, fallback về icon cũ để không vỡ layout.
class AppBrandLogo extends StatelessWidget {
  const AppBrandLogo({
    super.key,
    this.size = 40,
    this.borderRadius,
    this.circular = false,
    this.fit = BoxFit.cover,
    this.padding = EdgeInsets.zero,
    this.backgroundColor,
    this.fallbackIcon = Icons.school_rounded,
    this.fallbackIconColor = const Color(0xFFFBBF24),
    this.showFallbackDot = false,
  });

  static const String assetPath = 'assets/branding/app_logo_512.png';

  final double size;
  final BorderRadiusGeometry? borderRadius;
  final bool circular;
  final BoxFit fit;
  final EdgeInsetsGeometry padding;
  final Color? backgroundColor;
  final IconData fallbackIcon;
  final Color fallbackIconColor;
  final bool showFallbackDot;

  @override
  Widget build(BuildContext context) {
    final dpr = MediaQuery.devicePixelRatioOf(context);
    final insets = padding.resolve(Directionality.of(context));
    final innerWidth = (size - insets.horizontal).clamp(1.0, size).toDouble();
    final innerHeight = (size - insets.vertical).clamp(1.0, size).toDouble();
    final innerShortest = innerWidth < innerHeight ? innerWidth : innerHeight;
    final cacheWidth = (innerWidth * dpr).round().clamp(64, 1024);
    final cacheHeight = (innerHeight * dpr).round().clamp(64, 1024);
    final radius = borderRadius ?? BorderRadius.circular(size * 0.25);

    Widget image = Image.asset(
      assetPath,
      width: innerWidth,
      height: innerHeight,
      fit: fit,
      cacheWidth: cacheWidth,
      cacheHeight: cacheHeight,
      errorBuilder: (context, error, stackTrace) => _Fallback(
        size: innerShortest,
        icon: fallbackIcon,
        iconColor: fallbackIconColor,
        showDot: showFallbackDot,
      ),
    );

    image = Padding(padding: padding, child: image);

    Widget clipped;
    if (circular) {
      clipped = ClipOval(
        child: ColoredBox(
          color: backgroundColor ?? Colors.transparent,
          child: image,
        ),
      );
    } else {
      clipped = ClipRRect(
        borderRadius: radius,
        child: ColoredBox(
          color: backgroundColor ?? Colors.transparent,
          child: image,
        ),
      );
    }

    return SizedBox(width: size, height: size, child: clipped);
  }
}

class _Fallback extends StatelessWidget {
  const _Fallback({
    required this.size,
    required this.icon,
    required this.iconColor,
    required this.showDot,
  });

  final double size;
  final IconData icon;
  final Color iconColor;
  final bool showDot;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF0E1F4D), Color(0xFF1E40AF)],
        ),
        borderRadius: BorderRadius.circular(size * 0.25),
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          Icon(icon, size: size * 0.52, color: iconColor),
          if (showDot)
            Positioned(
              right: size * 0.12,
              bottom: size * 0.12,
              child: Container(
                width: size * 0.16,
                height: size * 0.16,
                decoration: const BoxDecoration(
                  color: Color(0xFF38BDF8),
                  shape: BoxShape.circle,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
