import 'package:flutter/material.dart';

/// Material 3 / Pixel shape radii:
/// 28dp cards & hero containers, 16dp inner icon containers, StadiumBorder pills.
abstract final class AppRadii {
  static const double card = 28.0;
  static const double hero = 28.0;
  static const double groupedInner = 6.0;
  static const double inner = 16.0;
  static const double input = 16.0;
  static const double sheet = 28.0;
  static const double pill = 999.0;

  static const BorderRadius cardBorder = BorderRadius.all(Radius.circular(card));
  static const BorderRadius heroBorder = BorderRadius.all(Radius.circular(hero));
  static const BorderRadius innerBorder = BorderRadius.all(Radius.circular(inner));
  static const BorderRadius inputBorder = BorderRadius.all(Radius.circular(input));
  static const BorderRadius sheetBorder = BorderRadius.vertical(top: Radius.circular(sheet));
  static const BorderRadius pillBorder = BorderRadius.all(Radius.circular(pill));
}
