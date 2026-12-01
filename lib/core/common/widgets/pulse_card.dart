import 'package:flutter/material.dart';
import '../../theme/radii.dart';
import '../../theme/spacing.dart';
import 'app_card.dart';

/// Alias for AppCard ensuring cohesive Material You + Liquid Glass styling.
class PulseCard extends StatelessWidget {
  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry padding;
  final Color? backgroundColor;
  final Border? border;
  final BorderRadius borderRadius;
  final bool useBlur;

  const PulseCard({
    super.key,
    required this.child,
    this.onTap,
    this.padding = AppSpacing.cardPadding,
    this.backgroundColor,
    this.border,
    this.borderRadius = AppRadii.cardBorder,
    this.useBlur = true,
  });

  @override
  Widget build(BuildContext context) {
    return AppCard(
      onTap: onTap,
      padding: padding,
      borderRadius: borderRadius,
      tintColor: backgroundColor,
      useBlur: useBlur,
      child: child,
    );
  }
}
