import 'package:flutter/material.dart';
import '../../theme/radii.dart';
import '../../theme/spacing.dart';
import '../../theme/tokens.dart';
import 'pressable_scale.dart';

/// Google Pixel Material You HeroCard:
/// Solid tonal container (`surfaceContainerHigh` or subtle `primaryContainer` wash),
/// generous 28px radius, flat M3 elevation without glass blur or drop shadows.
class HeroCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final double? width;
  final double? height;
  final Color? tintColor;

  const HeroCard({
    super.key,
    required this.child,
    this.padding = AppSpacing.cardPadding,
    this.onTap,
    this.width,
    this.height,
    this.tintColor,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final isDark = context.isDark;

    final bgColor = tintColor != null
        ? Color.alphaBlend(
            tintColor!.withValues(alpha: isDark ? 0.16 : 0.11),
            context.surfaceColor,
          )
        : Color.alphaBlend(
            colors.primaryContainer.withValues(alpha: isDark ? 0.32 : 0.45),
            context.surfaceColor,
          );

    final Widget card = Container(
      width: width,
      height: height,
      padding: padding,
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: AppRadii.heroBorder,
        border: context.cardBorder,
        boxShadow: context.cardShadow,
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
