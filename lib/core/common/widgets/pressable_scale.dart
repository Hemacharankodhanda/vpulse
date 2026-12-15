import 'package:flutter/material.dart';
import '../../motion.dart';

/// Micro-interaction widget that scales down to 0.97 on pointer-down and
/// springs back via [AppSprings.snappy] on release, without competing with
/// nested [InkWell] ripples.
class PressableScale extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final HitTestBehavior behavior;
  final double pressedScale;

  const PressableScale({
    super.key,
    required this.child,
    this.onTap,
    this.behavior = HitTestBehavior.opaque,
    this.pressedScale = 0.97,
  });

  @override
  State<PressableScale> createState() => _PressableScaleState();
}

class _PressableScaleState extends State<PressableScale>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      value: 1.0,
      lowerBound: 0.9,
      upperBound: 1.1,
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _animateTo(double target) {
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
      _controller.value = target;
      return;
    }
    _controller.animateWith(
      AppSprings.simulation(
        spring: AppSprings.snappy,
        start: _controller.value,
        end: target,
      ),
    );
  }

  void _handlePointerDown(PointerDownEvent _) {
    _animateTo(widget.pressedScale);
  }

  void _handlePointerEnd() {
    _animateTo(1.0);
  }

  @override
  Widget build(BuildContext context) {
    Widget content = ScaleTransition(
      scale: _controller,
      child: widget.child,
    );

    if (widget.onTap != null) {
      content = GestureDetector(
        behavior: widget.behavior,
        onTap: widget.onTap,
        child: content,
      );
    }

    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: _handlePointerDown,
      onPointerUp: (_) => _handlePointerEnd(),
      onPointerCancel: (_) => _handlePointerEnd(),
      child: content,
    );
  }
}
