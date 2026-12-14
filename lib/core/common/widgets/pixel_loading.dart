import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../theme/radii.dart';
import '../../theme/tokens.dart';
import 'pixel_shapes.dart';

/// Signature Google Pixel Android 16 Material 3 Expressive morphing-shape
/// loading indicator.
///
/// Morphs smoothly through organic Pixel shapes (`scallop12` -> `clover4` ->
/// `squircle` -> `scallop8` -> `softBurst` -> `arch3`) while gently rotating.
/// Intended for active loading / syncing / submitting states.
class PixelLoadingIndicator extends StatefulWidget {
  final double size;
  final Color? color;
  final Color? containerColor;
  final bool contained;
  final double? progress;

  const PixelLoadingIndicator({
    super.key,
    this.size = 38.0,
    this.color,
    this.containerColor,
    this.contained = false,
    this.progress,
  });

  @override
  State<PixelLoadingIndicator> createState() => _PixelLoadingIndicatorState();
}

class _PixelLoadingIndicatorState extends State<PixelLoadingIndicator>
    with SingleTickerProviderStateMixin {
  static const List<PixelShapeKind> _sequence = [
    PixelShapeKind.scallop12,
    PixelShapeKind.clover4,
    PixelShapeKind.squircle,
    PixelShapeKind.scallop8,
    PixelShapeKind.softBurst,
    PixelShapeKind.arch3,
  ];

  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2600),
    );
    if (widget.progress == null) {
      _controller.repeat();
    }
  }

  @override
  void didUpdateWidget(covariant PixelLoadingIndicator oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.progress != null && widget.progress == null) {
      _controller.repeat();
    } else if (oldWidget.progress == null && widget.progress != null) {
      _controller.stop();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Widget _buildShapeForValue(double value, double shapeBoxSize, Color activeColor) {
    final rawProgress = value * _sequence.length;
    final idx = rawProgress.floor() % _sequence.length;
    final nextIdx = (idx + 1) % _sequence.length;
    final localT = rawProgress - rawProgress.floorToDouble();

    // Dwell slightly on each expressive shape then snap-morph quickly.
    final morphT = localT < 0.35
        ? 0.0
        : Curves.easeInOutCubic.transform(
            ((localT - 0.35) / 0.65).clamp(0.0, 1.0),
          );

    // Continuous slow rotation + extra quarter-turn twist during each morph.
    final rotation = (value * 2 * math.pi) + (idx + morphT) * (math.pi / 6);

    return SizedBox(
      width: shapeBoxSize,
      height: shapeBoxSize,
      child: CustomPaint(
        painter: _MorphingShapePainter(
          from: _sequence[idx],
          to: _sequence[nextIdx],
          morphT: morphT,
          rotation: rotation,
          color: activeColor,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final activeColor = widget.color ??
        (widget.contained ? colors.onPrimaryContainer : colors.primary);
    final plateColor = widget.containerColor ?? colors.primaryContainer;
    final shapeBoxSize = widget.contained ? widget.size * 0.62 : widget.size;

    final animatedShape = widget.progress != null
        ? _buildShapeForValue(
            (widget.progress!.clamp(0.0, 1.0)) * 0.55,
            shapeBoxSize,
            activeColor,
          )
        : AnimatedBuilder(
            animation: _controller,
            builder: (context, _) =>
                _buildShapeForValue(_controller.value, shapeBoxSize, activeColor),
          );

    if (!widget.contained) {
      return SizedBox(
        width: widget.size,
        height: widget.size,
        child: Center(child: animatedShape),
      );
    }

    return Container(
      width: widget.size,
      height: widget.size,
      decoration: BoxDecoration(
        color: plateColor,
        shape: BoxShape.circle,
      ),
      alignment: Alignment.center,
      child: animatedShape,
    );
  }
}

class _MorphingShapePainter extends CustomPainter {
  final PixelShapeKind from;
  final PixelShapeKind to;
  final double morphT;
  final double rotation;
  final Color color;

  _MorphingShapePainter({
    required this.from,
    required this.to,
    required this.morphT,
    required this.rotation,
    required this.color,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final path = PixelShapePath.lerp(
      from,
      to,
      morphT,
      size,
      rotation: rotation,
    );
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _MorphingShapePainter oldDelegate) {
    return oldDelegate.from != from ||
        oldDelegate.to != to ||
        oldDelegate.morphT != morphT ||
        oldDelegate.rotation != rotation ||
        oldDelegate.color != color;
  }
}

/// Material 3 Expressive pull-to-refresh wrapper showing the morphing
/// [PixelLoadingIndicator] inside a floating circular container while pulling
/// down and during refresh.
class PixelRefreshIndicator extends StatefulWidget {
  final Widget child;
  final Future<void> Function() onRefresh;
  final Color? color;
  final Color? backgroundColor;
  final double triggerDistance;

  const PixelRefreshIndicator({
    super.key,
    required this.child,
    required this.onRefresh,
    this.color,
    this.backgroundColor,
    this.triggerDistance = 80.0,
  });

  @override
  State<PixelRefreshIndicator> createState() => _PixelRefreshIndicatorState();
}

class _PixelRefreshIndicatorState extends State<PixelRefreshIndicator> {
  double _pullOffset = 0.0;
  bool _isRefreshing = false;
  bool _armed = false;

  bool _handleScrollNotification(ScrollNotification notification) {
    if (_isRefreshing) return false;
    if (notification.metrics.axis != Axis.vertical) return false;

    if (notification is ScrollUpdateNotification) {
      final pixels = notification.metrics.pixels;
      if (pixels < 0 && notification.dragDetails != null) {
        _updatePull(-pixels);
      } else if (_pullOffset > 0 && notification.dragDetails == null) {
        if (_armed) {
          _triggerRefresh();
        } else if (pixels >= 0) {
          _resetPull();
        } else {
          _updatePull(-pixels);
        }
      }
    } else if (notification is OverscrollNotification) {
      if (notification.overscroll < 0 && notification.dragDetails != null) {
        _updatePull(_pullOffset - notification.overscroll * 0.65);
      }
    } else if (notification is ScrollEndNotification) {
      if (_pullOffset >= widget.triggerDistance) {
        _triggerRefresh();
      } else if (_pullOffset > 0) {
        _resetPull();
      }
    }
    return false;
  }

  void _updatePull(double nextOffset) {
    final clamped = nextOffset.clamp(0.0, widget.triggerDistance * 1.4);
    final isNowArmed = clamped >= widget.triggerDistance;
    if (isNowArmed && !_armed) {
      HapticFeedback.mediumImpact();
    }
    setState(() {
      _pullOffset = clamped;
      _armed = isNowArmed;
    });
  }

  void _resetPull() {
    if (_pullOffset == 0 && !_armed) return;
    setState(() {
      _pullOffset = 0.0;
      _armed = false;
    });
  }

  Future<void> _triggerRefresh() async {
    setState(() {
      _isRefreshing = true;
      _pullOffset = widget.triggerDistance;
      _armed = false;
    });
    try {
      await Future.wait<void>([
        widget.onRefresh(),
        Future<void>.delayed(const Duration(milliseconds: 550)),
      ]);
    } finally {
      if (mounted) {
        setState(() {
          _isRefreshing = false;
          _pullOffset = 0.0;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final disableAnimations = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final progress = (_pullOffset / widget.triggerDistance).clamp(0.0, 1.0);
    final visible = _isRefreshing || _pullOffset > 2.0;

    return NotificationListener<ScrollNotification>(
      onNotification: _handleScrollNotification,
      child: Stack(
        alignment: Alignment.topCenter,
        children: [
          widget.child,
          if (visible)
            Positioned(
              top: _isRefreshing
                  ? 16.0
                  : (-46.0 + 62.0 * progress).clamp(-46.0, 26.0),
              child: IgnorePointer(
                child: AnimatedScale(
                  scale: _isRefreshing ? 1.0 : (0.5 + 0.5 * progress),
                  duration: disableAnimations
                      ? Duration.zero
                      : const Duration(milliseconds: 140),
                  curve: Curves.easeOutCubic,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: colors.scrim.withValues(alpha: 0.14),
                          blurRadius: 12,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: PixelLoadingIndicator(
                      size: 44,
                      contained: true,
                      color: widget.color ?? colors.onPrimaryContainer,
                      containerColor:
                          widget.backgroundColor ?? colors.primaryContainer,
                      progress: _isRefreshing ? null : progress,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Google Pixel Material 3 Expressive Wavy Circular Buffering / Progress Ring.
///
/// - Indeterminate (`value == null`): continuous rotating & undulating wavy arc
///   with track gap, matching Android 16 buffering rings.
/// - Determinate (`value != null`): animates progress smoothly via finite forward
///   curve (test-safe for `pumpAndSettle`) with wavy active arc + track gap.
class PixelWavyRing extends StatefulWidget {
  final double? value;
  final double size;
  final double strokeWidth;
  final double waveAmplitude;
  final int waveCount;
  final Color? color;
  final Color? trackColor;
  final Widget? centerChild;

  const PixelWavyRing({
    super.key,
    this.value,
    this.size = 48.0,
    this.strokeWidth = 3.5,
    this.waveAmplitude = 1.8,
    this.waveCount = 8,
    this.color,
    this.trackColor,
    this.centerChild,
  });

  @override
  State<PixelWavyRing> createState() => _PixelWavyRingState();
}

class _PixelWavyRingState extends State<PixelWavyRing>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  double _prevValue = 0.0;

  bool get _isIndeterminate => widget.value == null;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: _isIndeterminate ? 1600 : 650),
    );
    if (_isIndeterminate) {
      _controller.repeat();
    } else {
      _controller.forward();
    }
  }

  @override
  void didUpdateWidget(covariant PixelWavyRing oldWidget) {
    super.didUpdateWidget(oldWidget);
    final wasIndeterminate = oldWidget.value == null;
    if (_isIndeterminate != wasIndeterminate) {
      _controller.duration =
          Duration(milliseconds: _isIndeterminate ? 1600 : 650);
      if (_isIndeterminate) {
        _controller.repeat();
      } else {
        _prevValue = 0.0;
        _controller.forward(from: 0.0);
      }
    } else if (!_isIndeterminate && oldWidget.value != widget.value) {
      _prevValue = oldWidget.value!.clamp(0.0, 1.0);
      _controller.forward(from: 0.0);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final activeColor = widget.color ?? colors.primary;
    final track = widget.trackColor ??
        colors.secondaryContainer.withValues(alpha: 0.85);

    return SizedBox(
      width: widget.size,
      height: widget.size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          AnimatedBuilder(
            animation: _controller,
            builder: (context, _) {
              double sweepFrac;
              double startAngle;
              double phase;

              if (_isIndeterminate) {
                final t = _controller.value;
                startAngle = -math.pi / 2 + t * 2 * math.pi;
                sweepFrac = 0.28 + 0.42 * (0.5 - 0.5 * math.cos(t * 2 * math.pi));
                phase = t * 4 * math.pi;
              } else {
                final curved = Curves.easeOutCubic.transform(_controller.value);
                final target = widget.value!.clamp(0.0, 1.0);
                sweepFrac = _prevValue + (target - _prevValue) * curved;
                startAngle = -math.pi / 2;
                phase = 0.0;
              }

              return CustomPaint(
                size: Size(widget.size, widget.size),
                painter: _WavyRingPainter(
                  startAngle: startAngle,
                  sweepFrac: sweepFrac,
                  phase: phase,
                  strokeWidth: widget.strokeWidth,
                  waveAmplitude: widget.waveAmplitude,
                  waveCount: widget.waveCount,
                  color: activeColor,
                  trackColor: track,
                ),
              );
            },
          ),
          if (widget.centerChild != null) widget.centerChild!,
        ],
      ),
    );
  }
}

class _WavyRingPainter extends CustomPainter {
  final double startAngle;
  final double sweepFrac;
  final double phase;
  final double strokeWidth;
  final double waveAmplitude;
  final int waveCount;
  final Color color;
  final Color trackColor;

  _WavyRingPainter({
    required this.startAngle,
    required this.sweepFrac,
    required this.phase,
    required this.strokeWidth,
    required this.waveAmplitude,
    required this.waveCount,
    required this.color,
    required this.trackColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final baseRadius =
        (math.min(size.width, size.height) - strokeWidth) / 2 - waveAmplitude;
    if (baseRadius <= 0) return;

    final clampedSweep = sweepFrac.clamp(0.0, 1.0);
    final gapRad = clampedSweep > 0.03 && clampedSweep < 0.96
        ? ((strokeWidth + 4.0) / baseRadius).clamp(0.08, 0.45)
        : 0.0;

    final trackPaint = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..isAntiAlias = true;

    final rect = Rect.fromCircle(center: center, radius: baseRadius);
    final totalActiveRad = clampedSweep * 2 * math.pi;
    final trackSweep = 2 * math.pi - totalActiveRad - (gapRad * 2);

    if (clampedSweep <= 0.0) {
      canvas.drawCircle(center, baseRadius, trackPaint);
    } else if (trackSweep > 0.05) {
      canvas.drawArc(
        rect,
        startAngle + totalActiveRad + gapRad,
        trackSweep,
        false,
        trackPaint,
      );
    }

    if (clampedSweep > 0.005) {
      final steps = math.max(24, (clampedSweep * 88).round());
      final path = Path();
      for (int i = 0; i <= steps; i++) {
        final f = i / steps;
        final angle = startAngle + f * totalActiveRad;
        // Taper wave amplitude smoothly near both caps so rounded ends join cleanly.
        final capEnv = clampedSweep < 0.98
            ? math.sin(f * math.pi).clamp(0.25, 1.0)
            : 1.0;
        final r = baseRadius +
            waveAmplitude *
                capEnv *
                math.sin(waveCount * angle - phase);
        final pt = Offset(
          center.dx + r * math.cos(angle),
          center.dy + r * math.sin(angle),
        );
        if (i == 0) {
          path.moveTo(pt.dx, pt.dy);
        } else {
          path.lineTo(pt.dx, pt.dy);
        }
      }

      final activePaint = Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..isAntiAlias = true;

      canvas.drawPath(path, activePaint);
    }
  }

  @override
  bool shouldRepaint(covariant _WavyRingPainter oldDelegate) {
    return oldDelegate.startAngle != startAngle ||
        oldDelegate.sweepFrac != sweepFrac ||
        oldDelegate.phase != phase ||
        oldDelegate.strokeWidth != strokeWidth ||
        oldDelegate.waveAmplitude != waveAmplitude ||
        oldDelegate.waveCount != waveCount ||
        oldDelegate.color != color ||
        oldDelegate.trackColor != trackColor;
  }
}

/// Google Pixel Media Player / Android 16 Material 3 Expressive Wavy Linear
/// Progress Indicator with track gap, end stop indicator, and optional
/// threshold tick marker.
class PixelWavyProgress extends StatefulWidget {
  final double value;
  final bool indeterminate;
  final double height;
  final double strokeWidth;
  final double waveAmplitude;
  final double wavelength;
  final Color? color;
  final Color? trackColor;
  final double? threshold;
  final Color? thresholdColor;

  const PixelWavyProgress({
    super.key,
    required this.value,
    this.indeterminate = false,
    this.height = 10.0,
    this.strokeWidth = 3.5,
    this.waveAmplitude = 2.4,
    this.wavelength = 18.0,
    this.color,
    this.trackColor,
    this.threshold,
    this.thresholdColor,
  });

  @override
  State<PixelWavyProgress> createState() => _PixelWavyProgressState();
}

class _PixelWavyProgressState extends State<PixelWavyProgress>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: widget.indeterminate ? 1400 : 480),
    );
    if (widget.indeterminate) {
      _controller.repeat();
    } else {
      _controller.forward();
    }
  }

  @override
  void didUpdateWidget(covariant PixelWavyProgress oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.indeterminate != widget.indeterminate) {
      _controller.duration =
          Duration(milliseconds: widget.indeterminate ? 1400 : 480);
      if (widget.indeterminate) {
        _controller.repeat();
      } else {
        _controller.forward(from: 0.0);
      }
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final activeColor = widget.color ?? colors.primary;
    final track = widget.trackColor ??
        colors.secondaryContainer.withValues(alpha: 0.9);

    if (widget.indeterminate) {
      return SizedBox(
        height: widget.height,
        width: double.infinity,
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, _) {
            return CustomPaint(
              painter: _WavyLinearPainter(
                progress: 0.42,
                indeterminateOffset: _controller.value,
                indeterminate: true,
                strokeWidth: widget.strokeWidth,
                waveAmplitude: widget.waveAmplitude,
                wavelength: widget.wavelength,
                color: activeColor,
                trackColor: track,
                threshold: widget.threshold,
                thresholdColor: widget.thresholdColor ?? colors.onSurface,
              ),
            );
          },
        ),
      );
    }

    final disableAnimations = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    return SizedBox(
      height: widget.height,
      width: double.infinity,
      child: TweenAnimationBuilder<double>(
        tween: Tween<double>(begin: 0.0, end: widget.value.clamp(0.0, 1.0)),
        duration: disableAnimations
            ? Duration.zero
            : const Duration(milliseconds: 280),
        curve: Curves.easeOutCubic,
        builder: (context, animatedValue, _) {
          return CustomPaint(
            painter: _WavyLinearPainter(
              progress: animatedValue,
              indeterminateOffset: 0.0,
              indeterminate: false,
              strokeWidth: widget.strokeWidth,
              waveAmplitude: widget.waveAmplitude,
              wavelength: widget.wavelength,
              color: activeColor,
              trackColor: track,
              threshold: widget.threshold,
              thresholdColor: widget.thresholdColor ?? colors.onSurface,
            ),
          );
        },
      ),
    );
  }
}

class _WavyLinearPainter extends CustomPainter {
  final double progress;
  final double indeterminateOffset;
  final bool indeterminate;
  final double strokeWidth;
  final double waveAmplitude;
  final double wavelength;
  final Color color;
  final Color trackColor;
  final double? threshold;
  final Color thresholdColor;

  _WavyLinearPainter({
    required this.progress,
    required this.indeterminateOffset,
    required this.indeterminate,
    required this.strokeWidth,
    required this.waveAmplitude,
    required this.wavelength,
    required this.color,
    required this.trackColor,
    this.threshold,
    required this.thresholdColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final midY = size.height / 2;
    final capPad = strokeWidth / 2;
    final usableWidth = size.width - capPad * 2;
    if (usableWidth <= 4) return;

    final trackPaint = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..isAntiAlias = true;

    final activePaint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..isAntiAlias = true;

    if (indeterminate) {
      // Base track across entire width
      canvas.drawLine(
        Offset(capPad, midY),
        Offset(size.width - capPad, midY),
        trackPaint,
      );

      final segW = usableWidth * 0.42;
      final travel = usableWidth + segW;
      final segStart = (capPad - segW + indeterminateOffset * travel)
          .clamp(capPad, size.width - capPad);
      final segEnd = (capPad - segW + indeterminateOffset * travel + segW)
          .clamp(capPad, size.width - capPad);

      if (segEnd - segStart > 4) {
        _drawWaveSegment(
          canvas,
          startX: segStart,
          endX: segEnd,
          midY: midY,
          phase: indeterminateOffset * 2 * math.pi,
          paint: activePaint,
        );
      }
      return;
    }

    final activeEnd = capPad + usableWidth * progress.clamp(0.0, 1.0);
    const trackGap = 6.0;

    // 1. Flat remaining track (with M3 track gap from active segment)
    final trackStart = progress > 0.01 ? activeEnd + trackGap : capPad;
    if (size.width - capPad - trackStart > 2.0) {
      canvas.drawLine(
        Offset(trackStart, midY),
        Offset(size.width - capPad, midY),
        trackPaint,
      );
      // M3 Expressive stop indicator dot at end of track
      canvas.drawCircle(
        Offset(size.width - capPad, midY),
        strokeWidth * 0.55,
        Paint()..color = color.withValues(alpha: 0.72),
      );
    }

    // 2. Wavy active progress arc
    if (progress > 0.008) {
      _drawWaveSegment(
        canvas,
        startX: capPad,
        endX: activeEnd,
        midY: midY,
        phase: 0.0,
        paint: activePaint,
      );
    }

    // 3. Optional threshold tick (e.g., 75% attendance target)
    if (threshold != null) {
      final tickX = capPad + usableWidth * threshold!.clamp(0.0, 1.0);
      final tickPaint = Paint()
        ..color = thresholdColor.withValues(alpha: 0.8)
        ..strokeWidth = 2.0
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(
        Offset(tickX, 0),
        Offset(tickX, size.height),
        tickPaint,
      );
    }
  }

  void _drawWaveSegment(
    Canvas canvas, {
    required double startX,
    required double endX,
    required double midY,
    required double phase,
    required Paint paint,
  }) {
    final len = endX - startX;
    if (len <= 0) return;

    if (len < 6) {
      canvas.drawLine(Offset(startX, midY), Offset(endX, midY), paint);
      return;
    }

    final steps = math.max(16, (len / 2.2).round());
    final path = Path();
    for (int i = 0; i <= steps; i++) {
      final f = i / steps;
      final x = startX + f * len;
      final taper = (math.min(f * 5, (1 - f) * 5)).clamp(0.2, 1.0);
      final y = midY +
          waveAmplitude *
              taper *
              math.sin((x / wavelength) * 2 * math.pi - phase);
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _WavyLinearPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.indeterminateOffset != indeterminateOffset ||
        oldDelegate.indeterminate != indeterminate ||
        oldDelegate.strokeWidth != strokeWidth ||
        oldDelegate.waveAmplitude != waveAmplitude ||
        oldDelegate.wavelength != wavelength ||
        oldDelegate.color != color ||
        oldDelegate.trackColor != trackColor ||
        oldDelegate.threshold != threshold;
  }
}

/// Pixel Expressive halo pill wrapper for compact loading / status banners.
class PixelLiveBadge extends StatelessWidget {
  final String label;
  final Color color;
  final Color textColor;

  const PixelLiveBadge({
    super.key,
    required this.label,
    required this.color,
    required this.textColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color,
        borderRadius: AppRadii.pillBorder,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 10,
            height: 10,
            decoration: BoxDecoration(
              color: textColor.withValues(alpha: 0.25),
              shape: BoxShape.circle,
            ),
            alignment: Alignment.center,
            child: Container(
              width: 5,
              height: 5,
              decoration: BoxDecoration(
                color: textColor,
                shape: BoxShape.circle,
              ),
            ),
          ),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              fontFamily: context.rowTitle.fontFamily,
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.7,
              color: textColor,
            ),
          ),
        ],
      ),
    );
  }
}

/// Google Pixel OS Material 3 Expressive linear progress bar with a rounded
/// active pill, 4px track gap, and subtle end stop-indicator dot.
class PixelLinearProgress extends StatelessWidget {
  final double value;
  final double height;
  final Color? color;
  final Color? trackColor;
  final Color? haloColor;
  final double? threshold;
  final Color? thresholdColor;
  final Duration duration;

  const PixelLinearProgress({
    super.key,
    required this.value,
    this.height = 8.0,
    this.color,
    this.trackColor,
    this.haloColor,
    this.threshold,
    this.thresholdColor,
    this.duration = const Duration(milliseconds: 400),
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final activeColor = color ?? colors.primary;
    final bgColor = trackColor ?? colors.surfaceContainerHighest;
    final halo = haloColor ?? context.surfaceColor;
    final clamped = value.clamp(0.0, 1.0);
    final totalHeight = threshold != null ? height + 8.0 : height;
    final disableAnimations = MediaQuery.maybeDisableAnimationsOf(context) ?? false;

    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0.0, end: clamped),
      duration: disableAnimations ? Duration.zero : duration,
      curve: Curves.easeOutCubic,
      builder: (context, animatedValue, _) {
        return SizedBox(
          height: totalHeight,
          width: double.infinity,
          child: CustomPaint(
            painter: _PixelLinearProgressPainter(
              value: animatedValue,
              barHeight: height,
              color: activeColor,
              trackColor: bgColor,
              haloColor: halo,
              threshold: threshold,
              thresholdColor: thresholdColor ?? colors.onSurface,
            ),
          ),
        );
      },
    );
  }
}

class _PixelLinearProgressPainter extends CustomPainter {
  final double value;
  final double barHeight;
  final Color color;
  final Color trackColor;
  final Color haloColor;
  final double? threshold;
  final Color thresholdColor;

  const _PixelLinearProgressPainter({
    required this.value,
    required this.barHeight,
    required this.color,
    required this.trackColor,
    required this.haloColor,
    this.threshold,
    required this.thresholdColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final h = barHeight;
    final top = (size.height - h) / 2;
    final r = Radius.circular(h / 2);
    const gap = 4.0;
    final fillW = size.width * value.clamp(0.0, 1.0);

    // Active segment
    if (fillW > 0.5) {
      final activeW = fillW < h ? h : fillW;
      canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH(0, top, activeW, h), r),
        Paint()..color = color,
      );
    }

    // Track segment after the 4px gap
    final trackLeft = fillW > 0.5 ? (fillW < h ? h : fillW) + gap : 0.0;
    if (trackLeft < size.width - 1.0) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(trackLeft, top, size.width - trackLeft, h),
          r,
        ),
        Paint()..color = trackColor,
      );

      // Material 3 Expressive end stop-indicator dot
      final dotR = (h * 0.24).clamp(1.5, 2.5);
      canvas.drawCircle(
        Offset(size.width - h / 2, size.height / 2),
        dotR,
        Paint()..color = color,
      );
    }

    // Pixel OS Expressive haloed threshold marker (e.g., 75% attendance target)
    if (threshold != null) {
      final tx = size.width * threshold!.clamp(0.0, 1.0);
      const cap = 1.5;
      canvas.drawLine(
        Offset(tx, cap),
        Offset(tx, size.height - cap),
        Paint()
          ..color = haloColor
          ..strokeWidth = 7.0
          ..strokeCap = StrokeCap.round,
      );
      canvas.drawLine(
        Offset(tx, cap),
        Offset(tx, size.height - cap),
        Paint()
          ..color = thresholdColor
          ..strokeWidth = 3.0
          ..strokeCap = StrokeCap.round,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _PixelLinearProgressPainter old) =>
      old.value != value ||
      old.barHeight != barHeight ||
      old.color != color ||
      old.trackColor != trackColor ||
      old.haloColor != haloColor ||
      old.threshold != threshold ||
      old.thresholdColor != thresholdColor;
}
