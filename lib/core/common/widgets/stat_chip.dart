import 'package:flutter/material.dart';
import '../../theme/tokens.dart';

enum StatChipTone { neutral, primary, secondary, tertiary, error }

/// Compact Material 3 stadium-shaped tonal stat/status chip using ColorScheme roles.
class StatChip extends StatelessWidget {
  final String label;
  final IconData? icon;
  final StatChipTone tone;
  final Color? backgroundColor;
  final Color? foregroundColor;
  final Color? dotColor;
  final EdgeInsetsGeometry padding;

  const StatChip({
    super.key,
    required this.label,
    this.icon,
    this.tone = StatChipTone.neutral,
    this.backgroundColor,
    this.foregroundColor,
    this.dotColor,
    this.padding = const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
  });

  const StatChip.primary({
    super.key,
    required this.label,
    this.icon,
    this.dotColor,
    this.padding = const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
  })  : tone = StatChipTone.primary,
        backgroundColor = null,
        foregroundColor = null;

  const StatChip.secondary({
    super.key,
    required this.label,
    this.icon,
    this.dotColor,
    this.padding = const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
  })  : tone = StatChipTone.secondary,
        backgroundColor = null,
        foregroundColor = null;

  const StatChip.tertiary({
    super.key,
    required this.label,
    this.icon,
    this.dotColor,
    this.padding = const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
  })  : tone = StatChipTone.tertiary,
        backgroundColor = null,
        foregroundColor = null;

  const StatChip.error({
    super.key,
    required this.label,
    this.icon,
    this.dotColor,
    this.padding = const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
  })  : tone = StatChipTone.error,
        backgroundColor = null,
        foregroundColor = null;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final theme = Theme.of(context);

    final (Color defaultBg, Color defaultFg) = switch (tone) {
      StatChipTone.primary => (colors.primaryContainer, colors.onPrimaryContainer),
      StatChipTone.secondary => (
          colors.secondaryContainer,
          colors.onSecondaryContainer,
        ),
      StatChipTone.tertiary => (
          colors.tertiaryContainer,
          colors.onTertiaryContainer,
        ),
      StatChipTone.error => (colors.errorContainer, colors.onErrorContainer),
      StatChipTone.neutral => (
          colors.surfaceContainerHighest,
          colors.onSurfaceVariant,
        ),
    };

    final bg = backgroundColor ?? defaultBg;
    final fg = foregroundColor ?? defaultFg;

    return Container(
      padding: padding,
      decoration: ShapeDecoration(
        color: bg,
        shape: const StadiumBorder(),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (dotColor != null) ...[
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(
                color: dotColor,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 6),
          ] else if (icon != null) ...[
            Icon(icon, size: 14, color: fg),
            const SizedBox(width: 5),
          ],
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: (theme.textTheme.labelMedium ?? context.meta).copyWith(
                fontSize: 12,
                letterSpacing: 0.1,
                fontWeight: FontWeight.w500,
                color: fg,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
