import 'package:flutter/physics.dart';

/// Shared spring physics definitions for tactile Material 3 / Pixel motion.
abstract final class AppSprings {
  /// Snappy spring for card press release and selection indicator sliding.
  static const SpringDescription snappy = SpringDescription(
    mass: 1.0,
    stiffness: 420.0,
    damping: 28.0,
  );

  /// Gentle spring for drag-to-dismiss and scroll settling.
  static const SpringDescription gentle = SpringDescription(
    mass: 1.0,
    stiffness: 320.0,
    damping: 26.0,
  );

  /// Firm spring for crisp UI snaps.
  static const SpringDescription firm = SpringDescription(
    mass: 1.0,
    stiffness: 480.0,
    damping: 30.0,
  );

  static SpringSimulation simulation({
    SpringDescription spring = snappy,
    required double start,
    required double end,
    double velocity = 0.0,
  }) {
    return SpringSimulation(spring, start, end, velocity);
  }
}
