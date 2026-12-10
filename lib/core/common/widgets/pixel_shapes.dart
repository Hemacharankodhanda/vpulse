import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../theme/tokens.dart';

/// Material 3 Expressive / Google Pixel OS organic polygon & container shapes.
enum PixelShapeKind {
  circle,
  squircle,
  scallop8,
  scallop12,
  clover4,
  softBurst,
  arch3,
}

/// Pure-Dart polar geometry generator and smooth interpolator for Pixel OS shapes.
/// Zero shader dependencies — 100% safe on Impeller, Skia, and headless test bindings.
class PixelShapePath {
  PixelShapePath._();

  static const int _sampleCount = 96;

  /// Evaluates the polar radius for [kind] at [angle] (radians) normalized to [maxRadius].
  static double radiusAt(PixelShapeKind kind, double angle, double maxRadius) {
    return switch (kind) {
      PixelShapeKind.circle => maxRadius * 0.96,
      PixelShapeKind.squircle => () {
          final c = math.cos(angle).abs();
          final s = math.sin(angle).abs();
          final denom = math.pow(
            math.pow(c, 3.6) + math.pow(s, 3.6),
            1.0 / 3.6,
          ).toDouble();
          // Keep corners comfortably within bounding box.
          return (maxRadius * 0.92 / (denom == 0 ? 1.0 : denom))
              .clamp(0.0, maxRadius);
        }(),
      PixelShapeKind.scallop8 =>
        maxRadius * (0.87 + 0.11 * math.cos(8 * angle)),
      PixelShapeKind.scallop12 =>
        maxRadius * (0.88 + 0.10 * math.cos(12 * angle)),
      PixelShapeKind.clover4 =>
        maxRadius * (0.80 + 0.18 * math.cos(4 * angle)),
      PixelShapeKind.softBurst =>
        maxRadius * (0.85 + 0.13 * math.cos(6 * angle)),
      PixelShapeKind.arch3 =>
        maxRadius * (0.83 + 0.15 * math.cos(3 * (angle + math.pi / 6))),
    };
  }

  /// Builds a centered [Path] for a single [PixelShapeKind].
  static Path build(
    PixelShapeKind kind,
    Size size, {
    double rotation = 0.0,
    double scale = 1.0,
  }) {
    return lerp(kind, kind, 0.0, size, rotation: rotation, scale: scale);
  }

  /// Smoothly interpolates between shapes [a] and [b] at fraction [t] in [0, 1].
  static Path lerp(
    PixelShapeKind a,
    PixelShapeKind b,
    double t,
    Size size, {
    double rotation = 0.0,
    double scale = 1.0,
  }) {
    final cx = size.width / 2;
    final cy = size.height / 2;
    final maxR = (math.min(size.width, size.height) / 2) * scale;
    final clampedT = t.clamp(0.0, 1.0);

    final path = Path();
    for (int i = 0; i <= _sampleCount; i++) {
      final theta = (i / _sampleCount) * 2 * math.pi;
      final rA = radiusAt(a, theta, maxR);
      final rB = a == b ? rA : radiusAt(b, theta, maxR);
      final r = rA + (rB - rA) * clampedT;
      final angle = theta + rotation;
      final x = cx + r * math.cos(angle);
      final y = cy + r * math.sin(angle);
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    path.close();
    return path;
  }
}

/// Clips any child widget into a [PixelShapeKind].
class PixelShapeClipper extends CustomClipper<Path> {
  final PixelShapeKind kind;
  final double rotation;

  const PixelShapeClipper({
    required this.kind,
    this.rotation = 0.0,
  });

  @override
  Path getClip(Size size) {
    return PixelShapePath.build(kind, size, rotation: rotation);
  }

  @override
  bool shouldReclip(covariant PixelShapeClipper oldClipper) {
    return oldClipper.kind != kind || oldClipper.rotation != rotation;
  }
}

class _PixelShapePainter extends CustomPainter {
  final PixelShapeKind kind;
  final Color color;
  final Color? borderColor;
  final double borderWidth;
  final double rotation;

  _PixelShapePainter({
    required this.kind,
    required this.color,
    this.borderColor,
    this.borderWidth = 1.5,
    this.rotation = 0.0,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final path = PixelShapePath.build(kind, size, rotation: rotation);
    final fillPaint = Paint()
      ..color = color
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;
    canvas.drawPath(path, fillPaint);

    if (borderColor != null && borderWidth > 0) {
      final strokePaint = Paint()
        ..color = borderColor!
        ..style = PaintingStyle.stroke
        ..strokeWidth = borderWidth
        ..isAntiAlias = true;
      canvas.drawPath(path, strokePaint);
    }
  }

  @override
  bool shouldRepaint(covariant _PixelShapePainter oldDelegate) {
    return oldDelegate.kind != kind ||
        oldDelegate.color != color ||
        oldDelegate.borderColor != borderColor ||
        oldDelegate.borderWidth != borderWidth ||
        oldDelegate.rotation != rotation;
  }
}

/// Google Pixel OS organic Material 3 Expressive icon/avatar badge.
class PixelShapeBadge extends StatelessWidget {
  final PixelShapeKind kind;
  final double size;
  final Color? backgroundColor;
  final Color? borderColor;
  final double borderWidth;
  final double rotation;
  final IconData? icon;
  final double? iconSize;
  final Color? iconColor;
  final Widget? child;

  const PixelShapeBadge({
    super.key,
    this.kind = PixelShapeKind.scallop12,
    this.size = 44.0,
    this.backgroundColor,
    this.borderColor,
    this.borderWidth = 0.0,
    this.rotation = 0.0,
    this.icon,
    this.iconSize,
    this.iconColor,
    this.child,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final bg = backgroundColor ?? colors.primaryContainer;
    final fg = iconColor ?? colors.onPrimaryContainer;

    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _PixelShapePainter(
          kind: kind,
          color: bg,
          borderColor: borderColor,
          borderWidth: borderWidth,
          rotation: rotation,
        ),
        child: Center(
          child: child ??
              (icon != null
                  ? Icon(
                      icon,
                      size: iconSize ?? (size * 0.48),
                      color: fg,
                    )
                  : const SizedBox.shrink()),
        ),
      ),
    );
  }
}

/// Decorative oversized organic silhouette tucked behind hero banners and
/// empty states, matching vitap-mate's `heroCookie()` motif.
class PixelWatermarkShape extends StatelessWidget {
  final PixelShapeKind kind;
  final double size;
  final Color color;
  final double rotation;

  const PixelWatermarkShape({
    super.key,
    this.kind = PixelShapeKind.scallop12,
    this.size = 180,
    required this.color,
    this.rotation = 0.25,
  });

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: SizedBox(
        width: size,
        height: size,
        child: CustomPaint(
          painter: _PixelShapePainter(
            kind: kind,
            color: color,
            rotation: rotation,
          ),
        ),
      ),
    );
  }
}
