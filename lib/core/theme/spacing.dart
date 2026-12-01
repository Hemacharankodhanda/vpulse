import 'package:flutter/material.dart';

/// Clean, minimal page rhythm and spacing tokens.
/// 24px screen padding, 32px between sections, 16px inside rows.
abstract final class AppSpacing {
  static const double xxs = 4.0;
  static const double xs = 8.0;
  static const double sm = 12.0;
  static const double md = 16.0;
  static const double lg = 20.0;
  static const double xl = 24.0;
  static const double xxl = 32.0;

  // Key system spacing
  static const double gutter = 24.0; // 24px screen padding
  static const double sectionSpacing = 32.0; // 32px between sections
  static const double sectionAbove = 32.0;
  static const double sectionBelow = 16.0;
  static const double rowInternal = 16.0; // 16px inside rows

  static const EdgeInsets screenPadding = EdgeInsets.symmetric(horizontal: gutter);
  static const EdgeInsets cardPadding = EdgeInsets.all(rowInternal);
  static const EdgeInsets compactCardPadding = EdgeInsets.all(sm);
  static const EdgeInsets rowPadding = EdgeInsets.symmetric(horizontal: rowInternal, vertical: rowInternal);
}
