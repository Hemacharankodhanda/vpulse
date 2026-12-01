import 'package:flutter/material.dart';
import '../../theme/status_colors.dart';
import '../../theme/tokens.dart';

enum StatusTone { safe, warning, danger, info, neutral }

/// Google Pixel Material You tonal status pill chip.
class StatusChip extends StatelessWidget {
  final String label;
  final IconData? icon;
  final bool showDot;
  final StatusTone tone;
  final Color? customColor;
  final EdgeInsetsGeometry padding;

  const StatusChip({
    super.key,
    required this.label,
    this.icon,
    this.showDot = false,
    this.tone = StatusTone.neutral,
    this.customColor,
    this.padding = const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
  });

  const StatusChip.safe({
    super.key,
    required this.label,
    this.icon,
    this.showDot = false,
    this.padding = const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
  })  : tone = StatusTone.safe,
        customColor = null;

  const StatusChip.warning({
    super.key,
    required this.label,
    this.icon,
    this.showDot = false,
    this.padding = const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
  })  : tone = StatusTone.warning,
        customColor = null;

  const StatusChip.danger({
    super.key,
    required this.label,
    this.icon,
    this.showDot = false,
    this.padding = const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
  })  : tone = StatusTone.danger,
        customColor = null;

  const StatusChip.info({
    super.key,
    required this.label,
    this.icon,
    this.showDot = false,
    this.padding = const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
  })  : tone = StatusTone.info,
        customColor = null;

  @override
  Widget build(BuildContext context) {
    final status = context.statusColors;
    final (fg, bg) = switch (tone) {
      StatusTone.safe => (status.onHealthyContainer, status.healthyContainer),
      StatusTone.warning => (status.onWarningContainer, status.warningContainer),
      StatusTone.danger => (
          status.onDestructiveContainer,
          status.destructiveContainer,
        ),
      StatusTone.info => (
          context.colors.onSecondaryContainer,
          context.colors.secondaryContainer,
        ),
      StatusTone.neutral => (
          context.textSecondaryColor,
          context.surfaceWellColor,
        ),
    };

    final effectiveFg = customColor ?? fg;
    final effectiveBg =
        customColor != null ? customColor!.withValues(alpha: 0.14) : bg;

    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: effectiveBg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          if (showDot) ...[
            Container(
              width: 5.5,
              height: 5.5,
              decoration: BoxDecoration(
                color: effectiveFg,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 5),
          ] else if (icon != null) ...[
            Icon(icon, size: 13, color: effectiveFg),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: TextStyle(
              fontFamily: context.rowTitle.fontFamily,
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: effectiveFg,
            ),
          ),
        ],
      ),
    );
  }
}
