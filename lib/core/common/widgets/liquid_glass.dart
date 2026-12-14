import 'dart:ui';
import 'package:flutter/material.dart';
import '../../theme/radii.dart';
import '../../theme/tokens.dart';
import 'pressable_scale.dart';

/// Clean Material You solid canvas wrapper for screens.
class AmbientGlassBackground extends StatelessWidget {
  final Widget child;
  final bool subtle;

  const AmbientGlassBackground({
    super.key,
    required this.child,
    this.subtle = false,
  });

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: context.canvasColor,
      child: child,
    );
  }
}

/// Liquid Glass surface retained specifically for the floating navigation capsule.
class LiquidGlassSurface extends StatelessWidget {
  final Widget child;
  final BorderRadius borderRadius;
  final EdgeInsetsGeometry? padding;
  final Color? tintColor;
  final bool useBlur;
  final double blurSigma;
  final bool elevated;
  final VoidCallback? onTap;
  final double? width;
  final double? height;
  final BoxShadow? extraShadow;

  const LiquidGlassSurface({
    super.key,
    required this.child,
    this.borderRadius = AppRadii.cardBorder,
    this.padding,
    this.tintColor,
    this.useBlur = false,
    this.blurSigma = 18.0,
    this.elevated = false,
    this.onTap,
    this.width,
    this.height,
    this.extraShadow,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final isDark = context.isDark;

    final baseFill = tintColor != null
        ? Color.alphaBlend(
            tintColor!.withValues(alpha: isDark ? 0.22 : 0.28),
            elevated ? context.glassTintedFillColor : context.glassFillColor,
          )
        : (elevated ? context.glassTintedFillColor : context.glassFillColor);

    final topSheen = isDark
        ? colors.onSurface.withValues(alpha: elevated ? 0.08 : 0.04)
        : colors.surface.withValues(alpha: elevated ? 0.85 : 0.65);

    final bottomFill = isDark
        ? colors.surfaceContainer.withValues(alpha: elevated ? 0.48 : 0.42)
        : colors.surfaceContainerLow.withValues(alpha: elevated ? 0.68 : 0.58);

    final Widget surface = Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        borderRadius: borderRadius,
        boxShadow: [
          BoxShadow(
            color: context.glassShadowColor,
            blurRadius: elevated ? 26 : 16,
            spreadRadius: -4,
            offset: Offset(0, elevated ? 10 : 6),
          ),
          ?extraShadow,
        ],
      ),
      child: ClipRRect(
        borderRadius: borderRadius,
        child: _maybeBlur(
          enabled: useBlur,
          sigma: blurSigma,
          child: CustomPaint(
            foregroundPainter: _LiquidSpecularRimPainter(
              borderRadius: borderRadius,
              topSpecular: context.glassSpecularTop,
              bottomSpecular:
                  tintColor?.withValues(alpha: 0.35) ?? context.glassSpecularBottom,
              strokeWidth: elevated ? 1.25 : 1.0,
            ),
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: borderRadius,
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    Color.alphaBlend(topSheen, baseFill),
                    baseFill,
                    bottomFill,
                  ],
                  stops: const [0.0, 0.45, 1.0],
                ),
              ),
              child: padding != null
                  ? Padding(padding: padding!, child: child)
                  : child,
            ),
          ),
        ),
      ),
    );

    if (onTap != null) {
      return PressableScale(
        onTap: onTap,
        child: surface,
      );
    }

    return surface;
  }

  Widget _maybeBlur({
    required bool enabled,
    required double sigma,
    required Widget child,
  }) {
    if (!enabled) return child;
    return BackdropFilter(
      filter: ImageFilter.blur(sigmaX: sigma, sigmaY: sigma),
      child: child,
    );
  }
}

class _LiquidSpecularRimPainter extends CustomPainter {
  final BorderRadius borderRadius;
  final Color topSpecular;
  final Color bottomSpecular;
  final double strokeWidth;

  const _LiquidSpecularRimPainter({
    required this.borderRadius,
    required this.topSpecular,
    required this.bottomSpecular,
    required this.strokeWidth,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;

    final rect = Offset.zero & size;
    final rrect = borderRadius.toRRect(rect).deflate(strokeWidth / 2);

    final rimPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          topSpecular,
          topSpecular.withValues(alpha: topSpecular.a * 0.25),
          bottomSpecular.withValues(alpha: bottomSpecular.a * 0.45),
          bottomSpecular,
        ],
        stops: const [0.0, 0.35, 0.72, 1.0],
      ).createShader(rect);

    canvas.drawRRect(rrect, rimPaint);
  }

  @override
  bool shouldRepaint(covariant _LiquidSpecularRimPainter oldDelegate) {
    return oldDelegate.borderRadius != borderRadius ||
        oldDelegate.topSpecular != topSpecular ||
        oldDelegate.bottomSpecular != bottomSpecular ||
        oldDelegate.strokeWidth != strokeWidth;
  }
}

/// Google Pixel Material You Modal Bottom Sheet container with solid tonal
/// surface, 28px rounded top corners, and standard M3 drag handle.
class LiquidGlassSheet extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry? padding;
  final bool showHandle;

  const LiquidGlassSheet({
    super.key,
    required this.child,
    this.padding,
    this.showHandle = true,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;

    return Container(
      decoration: BoxDecoration(
        color: context.surfaceColor,
        borderRadius: AppRadii.sheetBorder,
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (showHandle)
              Center(
                child: Container(
                  margin: const EdgeInsets.only(top: 14, bottom: 8),
                  width: 32,
                  height: 4,
                  decoration: BoxDecoration(
                    color: colors.onSurfaceVariant.withValues(alpha: 0.40),
                    borderRadius: AppRadii.pillBorder,
                  ),
                ),
              ),
            if (padding != null)
              Padding(padding: padding!, child: child)
            else
              child,
          ],
        ),
      ),
    );
  }
}
