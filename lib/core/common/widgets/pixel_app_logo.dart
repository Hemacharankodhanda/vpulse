import 'package:flutter/material.dart';
import '../../theme/tokens.dart';
import 'pixel_shapes.dart';

/// Dynamic Material You Google Pixel app logo for VIT-AP Pulse:
/// Layers a soft tonal `primaryContainer` halo with a `scallop12` Pixel seal,
/// rounded Pulse waveform, and tonal live node dot that adapts automatically to
/// Dynamic Color and all seed palettes.
class PixelAppLogo extends StatelessWidget {
  final double size;

  const PixelAppLogo({
    super.key,
    this.size = 76.0,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;

    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          PixelShapeBadge(
            kind: PixelShapeKind.scallop12,
            size: size,
            backgroundColor: colors.primaryContainer,
          ),
          PixelShapeBadge(
            kind: PixelShapeKind.scallop12,
            size: size * 0.86,
            backgroundColor: colors.primary,
            child: CustomPaint(
              size: Size.square(size * 0.86),
              painter: _PulseGlyphPainter(
                strokeColor: colors.onPrimary,
                dotColor: colors.tertiaryContainer,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PulseGlyphPainter extends CustomPainter {
  final Color strokeColor;
  final Color dotColor;

  _PulseGlyphPainter({
    required this.strokeColor,
    required this.dotColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2 - 0.03 * (size.width * 0.44);
    final cy = size.height / 2;
    final unit = size.width * 0.42;
    final strokeWidth = size.width * 0.088;

    final path = Path()
      ..moveTo(cx - 0.44 * unit, cy + 0.05 * unit)
      ..lineTo(cx - 0.23 * unit, cy + 0.05 * unit)
      ..lineTo(cx - 0.06 * unit, cy - 0.40 * unit)
      ..lineTo(cx + 0.12 * unit, cy + 0.36 * unit)
      ..lineTo(cx + 0.27 * unit, cy + 0.05 * unit)
      ..lineTo(cx + 0.32 * unit, cy + 0.05 * unit);

    final wavePaint = Paint()
      ..color = strokeColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..isAntiAlias = true;

    canvas.drawPath(path, wavePaint);

    canvas.drawCircle(
      Offset(cx + 0.56 * unit, cy + 0.05 * unit),
      strokeWidth * 0.58,
      Paint()
        ..color = dotColor
        ..isAntiAlias = true,
    );
  }

  @override
  bool shouldRepaint(covariant _PulseGlyphPainter oldDelegate) {
    return oldDelegate.strokeColor != strokeColor ||
        oldDelegate.dotColor != dotColor;
  }
}
