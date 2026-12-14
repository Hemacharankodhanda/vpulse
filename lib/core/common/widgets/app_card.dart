import 'package:flutter/material.dart';
import '../../theme/radii.dart';
import '../../theme/spacing.dart';
import '../../theme/tokens.dart';
import 'pressable_scale.dart';

enum AppCardVariant { surface, elevated, primary, secondary }

/// Material 3 / Pixel tonal card using surface layering (no borders or shadows)
/// and a 28dp corner radius.
class AppCard extends StatelessWidget {
  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry padding;
  final BorderRadius borderRadius;
  final AppCardVariant variant;
  final Color? tintColor;
  final Color? glowColor;
  final Color? courseAccentColor;
  final double? width;
  final double? height;
  final bool useBlur;

  const AppCard({
    super.key,
    required this.child,
    this.onTap,
    this.padding = AppSpacing.cardPadding,
    this.borderRadius = AppRadii.cardBorder,
    this.variant = AppCardVariant.surface,
    this.tintColor,
    this.glowColor,
    this.courseAccentColor,
    this.width,
    this.height,
    this.useBlur = false,
  });

  const AppCard.elevated({
    super.key,
    required this.child,
    this.onTap,
    this.padding = AppSpacing.cardPadding,
    this.borderRadius = AppRadii.cardBorder,
    this.tintColor,
    this.glowColor,
    this.courseAccentColor,
    this.width,
    this.height,
    this.useBlur = false,
  }) : variant = AppCardVariant.elevated;

  const AppCard.primary({
    super.key,
    required this.child,
    this.onTap,
    this.padding = AppSpacing.cardPadding,
    this.borderRadius = AppRadii.cardBorder,
    this.tintColor,
    this.glowColor,
    this.courseAccentColor,
    this.width,
    this.height,
    this.useBlur = false,
  }) : variant = AppCardVariant.primary;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final baseColor = switch (variant) {
      AppCardVariant.surface => context.surfaceColor,
      AppCardVariant.elevated => colors.surfaceContainerHigh,
      AppCardVariant.primary => colors.primaryContainer,
      AppCardVariant.secondary => colors.secondaryContainer,
    };

    final effectiveTint = tintColor ?? courseAccentColor;
    final bgColor = effectiveTint != null
        ? Color.alphaBlend(
            effectiveTint.withValues(alpha: context.isDark ? 0.14 : 0.09),
            baseColor,
          )
        : baseColor;

    final Widget card = Container(
      width: width,
      height: height,
      padding: padding,
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: borderRadius,
      ),
      child: child,
    );

    if (onTap != null) {
      return PressableScale(
        onTap: onTap,
        child: card,
      );
    }

    return card;
  }
}
