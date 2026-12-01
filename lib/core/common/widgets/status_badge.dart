import 'package:flutter/material.dart';
import '../../theme/status_colors.dart';
import '../../theme/tokens.dart';

enum BadgeTone { healthy, warning, destructive, accent, neutral }

class StatusBadge extends StatelessWidget {
  final String label;
  final IconData? icon;
  final BadgeTone tone;

  const StatusBadge({
    super.key,
    required this.label,
    this.icon,
    this.tone = BadgeTone.neutral,
  });

  @override
  Widget build(BuildContext context) {
    final status = context.statusColors;
    final (fg, bg) = switch (tone) {
      BadgeTone.healthy => (status.onHealthyContainer, status.healthyContainer),
      BadgeTone.warning => (status.onWarningContainer, status.warningContainer),
      BadgeTone.destructive => (status.onDestructiveContainer, status.destructiveContainer),
      BadgeTone.accent => (context.colors.onPrimaryContainer, context.colors.primaryContainer),
      BadgeTone.neutral => (context.textSecondaryColor, context.colors.surfaceContainerHighest),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 12, color: fg),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: TextStyle(
              fontFamily: context.rowTitle.fontFamily,
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: fg,
            ),
          ),
        ],
      ),
    );
  }
}
