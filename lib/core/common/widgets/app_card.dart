import 'package:flutter/material.dart';
import '../../theme/app_shape.dart';
import '../../theme/spacing.dart';
import '../../theme/tokens.dart';
import 'pressable_scale.dart';

enum AppCardVariant { surface, elevated, primary, secondary }

/// Material 3 / Pixel tonal card using continuous [RoundedSuperellipseBorder]
/// corners (28dp), surface layering, spring press scale (0.97), and InkWell ripple.
class AppCard extends StatelessWidget {
  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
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
    this.onLongPress,
    this.padding = AppSpacing.cardPadding,
    this.borderRadius = const BorderRadius.all(Radius.circular(28)),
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
    this.onLongPress,
    this.padding = AppSpacing.cardPadding,
    this.borderRadius = const BorderRadius.all(Radius.circular(28)),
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
    this.onLongPress,
    this.padding = AppSpacing.cardPadding,
    this.borderRadius = const BorderRadius.all(Radius.circular(28)),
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

    final shape = AppShape.card(borderRadius.topLeft.x);
    final bool interactive = onTap != null || onLongPress != null;

    final Widget card = SizedBox(
      width: width,
      height: height,
      child: Material(
        color: bgColor,
        shape: shape,
        clipBehavior: Clip.antiAlias,
        child: interactive
            ? InkWell(
                onTap: onTap,
                onLongPress: onLongPress,
                customBorder: shape,
                child: Padding(padding: padding, child: child),
              )
            : Padding(padding: padding, child: child),
      ),
    );

    if (interactive) {
      return PressableScale(child: card);
    }

    return card;
  }
}
