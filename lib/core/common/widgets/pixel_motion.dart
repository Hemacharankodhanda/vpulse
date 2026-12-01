import 'package:flutter/material.dart';

/// Material 3 Expressive single-shot staggered entrance animation.
///
/// Uses an interval on a single finite [AnimationController] (zero timers, zero
/// repeating tickers) so staggered reveals glide smoothly at 120 FPS and settle
/// cleanly under widget test `pumpAndSettle()`.
class PixelEntrance extends StatefulWidget {
  final Widget child;
  final int index;
  final double slideOffsetY;
  final Duration duration;

  const PixelEntrance({
    super.key,
    required this.child,
    this.index = 0,
    this.slideOffsetY = 12.0,
    this.duration = const Duration(milliseconds: 420),
  });

  @override
  State<PixelEntrance> createState() => _PixelEntranceState();
}

class _PixelEntranceState extends State<PixelEntrance>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _opacity;
  late final Animation<Offset> _slide;
  late final Animation<double> _scale;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: widget.duration,
    );

    final start = (widget.index * 0.08).clamp(0.0, 0.45);
    final curve = CurvedAnimation(
      parent: _controller,
      curve: Interval(start, 1.0, curve: Curves.easeOutCubic),
    );

    _opacity = Tween<double>(begin: 0.0, end: 1.0).animate(curve);
    _slide = Tween<Offset>(
      begin: Offset(0, widget.slideOffsetY),
      end: Offset.zero,
    ).animate(curve);
    _scale = Tween<double>(begin: 0.97, end: 1.0).animate(curve);

    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      child: widget.child,
      builder: (context, child) {
        return Opacity(
          opacity: _opacity.value,
          child: Transform.translate(
            offset: _slide.value,
            child: Transform.scale(
              scale: _scale.value,
              alignment: Alignment.center,
              child: child,
            ),
          ),
        );
      },
    );
  }
}
