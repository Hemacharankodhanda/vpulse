import 'package:flutter/material.dart';

/// Shared continuous-corner shape helper using Flutter 3.32+ [RoundedSuperellipseBorder].
abstract final class AppShape {
  static const double cardRadius = 28.0;
  static const double innerRadius = 16.0;

  static RoundedSuperellipseBorder card([double radius = cardRadius]) =>
      RoundedSuperellipseBorder(
        borderRadius: BorderRadius.circular(radius),
      );

  static RoundedSuperellipseBorder inner([double radius = innerRadius]) =>
      RoundedSuperellipseBorder(
        borderRadius: BorderRadius.circular(radius),
      );

  static const StadiumBorder pill = StadiumBorder();
}
