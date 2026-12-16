import 'dart:async';
import 'package:material_ui/material_ui.dart';

class FadeInListItem extends StatefulWidget {
  final int index;
  final Widget child;
  final Duration duration;
  final double offset;
  final bool animate;

  const FadeInListItem({
    super.key,
    required this.index,
    required this.child,
    this.duration = const Duration(milliseconds: 500),
    this.offset = 50.0,
    this.animate = true,
  });

  /// Preset chuẩn cho hiệu ứng trượt lên mềm mại dùng chung ở các portal Web/Mobile.
  const FadeInListItem.portal({
    super.key,
    required this.index,
    required this.child,
    this.animate = true,
  }) : duration = const Duration(milliseconds: 400),
       offset = 24.0;

  @override
  State<FadeInListItem> createState() => _FadeInListItemState();
}

class _FadeInListItemState extends State<FadeInListItem>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _opacityAnimation;
  late Animation<Offset> _slideAnimation;
  Timer? _delayTimer;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: widget.duration);

    // Staggered delay based on clamped index (max 800ms)
    if (widget.animate) {
      final clampedIndex = widget.index.clamp(0, 8);
      final delay = Duration(milliseconds: clampedIndex * 100);
      _delayTimer = Timer(delay, () {
        if (mounted) _controller.forward();
      });
    } else {
      _controller.value = 1.0;
    }

    _opacityAnimation = Tween<double>(
      begin: 0,
      end: 1,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeOut));

    _slideAnimation = Tween<Offset>(
      begin: Offset(0, widget.offset / 100),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeOut));
  }

  @override
  void dispose() {
    _delayTimer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.animate) {
      return widget.child;
    }
    return FadeTransition(
      opacity: _opacityAnimation,
      child: SlideTransition(position: _slideAnimation, child: widget.child),
    );
  }
}
