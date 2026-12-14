import 'package:flutter/material.dart';
import '../../theme/status_colors.dart';
import '../../theme/tokens.dart';

enum StatusDotTone { safe, warning, danger, neutral }

/// Minimal StatusDot using ColorScheme/StatusColors roles.
class StatusDot extends StatelessWidget {
  final Color? color;
  final StatusDotTone? tone;
  final double size;

  const StatusDot({
    super.key,
    this.color,
    this.size = 6.0,
  }) : tone = null;

  const StatusDot.safe({super.key, this.size = 6.0})
      : color = null,
        tone = StatusDotTone.safe;

  const StatusDot.warning({super.key, this.size = 6.0})
      : color = null,
        tone = StatusDotTone.warning;

  const StatusDot.danger({super.key, this.size = 6.0})
      : color = null,
        tone = StatusDotTone.danger;

  const StatusDot.neutral({super.key, this.size = 6.0})
      : color = null,
        tone = StatusDotTone.neutral;

  @override
  Widget build(BuildContext context) {
    final status = context.statusColors;
    final resolved = color ??
        switch (tone) {
          StatusDotTone.safe => status.healthy,
          StatusDotTone.warning => status.warning,
          StatusDotTone.danger => status.destructive,
          StatusDotTone.neutral || null => context.colors.onSurfaceVariant,
        };

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: resolved,
        shape: BoxShape.circle,
      ),
    );
  }
}
