import 'dart:async';
import 'package:material_ui/material_ui.dart';

/// Hiển thị phần tử mượt mà một lần duy nhất (fade + trượt nhẹ lên)
/// khi mới mở trang ([immediate] = true) hoặc khi cuộn vào khung nhìn qua [scrollController].
class WebScrollReveal extends StatefulWidget {
  final ScrollController? scrollController;
  final bool immediate;
  final Duration delay;
  final Duration duration;
  final double slidePx;
  final Widget child;

  const WebScrollReveal({
    super.key,
    this.scrollController,
    this.immediate = false,
    this.delay = Duration.zero,
    this.duration = const Duration(milliseconds: 550),
    this.slidePx = 20.0,
    required this.child,
  });

  @override
  State<WebScrollReveal> createState() => _WebScrollRevealState();
}

class _WebScrollRevealState extends State<WebScrollReveal>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _curved;
  Timer? _delayTimer;
  bool _hasStarted = false;
  bool _initialized = false;
  double _viewportHeight = 0;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: widget.duration);
    _curved = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOutCubic,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _viewportHeight = MediaQuery.sizeOf(context).height;
    if (MediaQuery.disableAnimationsOf(context)) {
      if (!_hasStarted) {
        _hasStarted = true;
        widget.scrollController?.removeListener(_checkVisibility);
      }
      _controller.value = 1.0;
      _initialized = true;
      return;
    }

    if (_initialized) return;
    _initialized = true;

    if (widget.immediate) {
      _startReveal();
    } else {
      widget.scrollController?.addListener(_checkVisibility);
      WidgetsBinding.instance.addPostFrameCallback((_) => _checkVisibility());
    }
  }

  @override
  void didUpdateWidget(covariant WebScrollReveal oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.scrollController != widget.scrollController && !_hasStarted) {
      oldWidget.scrollController?.removeListener(_checkVisibility);
      widget.scrollController?.addListener(_checkVisibility);
      WidgetsBinding.instance.addPostFrameCallback((_) => _checkVisibility());
    }
  }

  void _checkVisibility() {
    if (!mounted || _hasStarted) return;
    final renderObject = context.findRenderObject();
    if (renderObject is RenderBox &&
        renderObject.hasSize &&
        renderObject.attached) {
      final topY = renderObject.localToGlobal(Offset.zero).dy;
      final viewportHeight = _viewportHeight > 0
          ? _viewportHeight
          : MediaQuery.sizeOf(context).height;
      if (topY <= viewportHeight * 0.92) {
        _startReveal();
      }
    }
  }

  void _startReveal() {
    if (_hasStarted) return;
    _hasStarted = true;
    widget.scrollController?.removeListener(_checkVisibility);

    if (widget.delay == Duration.zero) {
      _controller.forward();
    } else {
      _delayTimer = Timer(widget.delay, () {
        if (mounted) {
          _controller.forward();
        }
      });
    }
  }

  @override
  void dispose() {
    _delayTimer?.cancel();
    widget.scrollController?.removeListener(_checkVisibility);
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) {
      return widget.child;
    }
    return FadeTransition(
      opacity: _curved,
      child: AnimatedBuilder(
        animation: _curved,
        builder: (context, child) => Transform.translate(
          offset: Offset(0, widget.slidePx * (1.0 - _curved.value)),
          child: child,
        ),
        child: widget.child,
      ),
    );
  }
}

/// Theo dõi trạng thái hover trên Desktop Web và truyền [isHovered] vào [builder].
class WebHoverBuilder extends StatefulWidget {
  final MouseCursor cursor;
  final Widget Function(BuildContext context, bool isHovered) builder;

  const WebHoverBuilder({
    super.key,
    this.cursor = SystemMouseCursors.basic,
    required this.builder,
  });

  @override
  State<WebHoverBuilder> createState() => _WebHoverBuilderState();
}

class _WebHoverBuilderState extends State<WebHoverBuilder> {
  bool _isHovered = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: widget.cursor,
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() => _isHovered = false),
      child: widget.builder(context, _isHovered),
    );
  }
}
