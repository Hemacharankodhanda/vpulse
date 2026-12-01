import 'package:flutter/material.dart';
import '../../theme/tokens.dart';

/// Minimal StatusDot:
/// Clean 6px solid colored circle (green/amber/red/gray). No glow, no shadow, no pulse.
class StatusDot extends StatelessWidget {
  final Color? color;
  final double size;

  const StatusDot({
    super.key,
    this.color = AppTheme.safeGreen,
    this.size = 6.0,
  });

  const StatusDot.safe({super.key, this.size = 6.0}) : color = AppTheme.safeGreen;
  const StatusDot.warning({super.key, this.size = 6.0}) : color = AppTheme.warningAmber;
  const StatusDot.danger({super.key, this.size = 6.0}) : color = AppTheme.dangerRed;
  const StatusDot.neutral({super.key, this.size = 6.0}) : color = null;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: color ?? context.textMetaColor,
        shape: BoxShape.circle,
      ),
    );
  }
}
