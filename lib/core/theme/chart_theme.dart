import 'package:flutter/material.dart';
import 'status_colors.dart';

abstract final class AppChartTheme {
  static Color primaryLine(BuildContext context) =>
      Theme.of(context).colorScheme.primary;

  static Color secondaryLine(BuildContext context) =>
      Theme.of(context).colorScheme.secondary;

  static Color gridColor(BuildContext context) =>
      Theme.of(context).colorScheme.outline.withValues(alpha: 0.3);

  static Color healthyBar(BuildContext context) =>
      context.statusColors.healthy;

  static Color warningBar(BuildContext context) =>
      context.statusColors.warning;

  static Color destructiveBar(BuildContext context) =>
      context.statusColors.destructive;
}
