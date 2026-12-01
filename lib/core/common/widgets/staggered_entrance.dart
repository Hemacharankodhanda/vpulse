import 'package:flutter/material.dart';

/// Passive container that replaces staggered animations according to the minimal design system.
/// No staggered or count-up animations.
class StaggeredEntrance extends StatelessWidget {
  final int index;
  final Widget child;
  final Duration delayStep;
  final Duration duration;
  final double slideOffset;

  const StaggeredEntrance({
    super.key,
    required this.index,
    required this.child,
    this.delayStep = Duration.zero,
    this.duration = Duration.zero,
    this.slideOffset = 0.0,
  });

  @override
  Widget build(BuildContext context) {
    return child;
  }
}
