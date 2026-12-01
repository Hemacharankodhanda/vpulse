import 'package:flutter/animation.dart';

/// Easing curves from attention-to-detail skill.
abstract final class Ease {
  static const out = Cubic(0.23, 1, 0.32, 1);
  static const inOut = Cubic(0.77, 0, 0.175, 1);
  static const drawer = Cubic(0.32, 0.72, 0, 1);
  static const crossfade = Cubic(0.2, 0, 0, 1);
}

/// Standardized animation durations under 300ms for responsiveness.
abstract final class MotionDurations {
  static const instant = Duration(milliseconds: 100);
  static const press = Duration(milliseconds: 140);
  static const fast = Duration(milliseconds: 180);
  static const standard = Duration(milliseconds: 250);
  static const sheet = Duration(milliseconds: 320);
}
