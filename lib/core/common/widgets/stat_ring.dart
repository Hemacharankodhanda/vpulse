import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../theme/tokens.dart';

class StatRing extends StatefulWidget {
  final double progress; // 0.0 to 1.0 (or >1.0)
  final double size;
  final double strokeWidth;
  final Color? color;
  final Color? trackColor;
  final Widget? centerChild;
  final bool showThresholdTick;
  final double threshold; // default 0.75
  final Duration animationDuration;

  const StatRing({
    super.key,
    required this.progress,
    this.size = 48.0,
    this.strokeWidth = 4.0,
    this.color,
    this.trackColor,
    this.centerChild,
    this.showThresholdTick = false,
    this.threshold = 0.75,
    this.animationDuration = const Duration(milliseconds: 400),
  });

  @override
  State<StatRing> createState() => _StatRingState();
}

class _StatRingState extends State<StatRing> with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _animation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: widget.animationDuration,
    );
    _animation = Tween<double>(begin: 0.0, end: widget.progress.clamp(0.0, 1.0)).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic),
    );
    _controller.forward();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    _controller.duration =
        disableAnimations ? Duration.zero : widget.animationDuration;
    if (disableAnimations && _controller.isAnimating) {
      _controller.value = 1.0;
    }
  }

  @override
  void didUpdateWidget(StatRing oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.progress != widget.progress) {
      final disableAnimations = MediaQuery.disableAnimationsOf(context);
      _controller.duration =
          disableAnimations ? Duration.zero : widget.animationDuration;
      _animation = Tween<double>(
        begin: _animation.value,
        end: widget.progress.clamp(0.0, 1.0),
      ).animate(
        CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic),
      );
      if (disableAnimations) {
        _controller.value = 1.0;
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
    final effectiveColor = widget.color ?? colors.primary;
    final effectiveTrackColor =
        widget.trackColor ?? colors.surfaceContainerHighest;
    final tickColor = colors.onSurface.withValues(alpha: 0.9);

    return SizedBox(
      width: widget.size,
      height: widget.size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          AnimatedBuilder(
            animation: _animation,
            builder: (context, child) {
              return CustomPaint(
                size: Size(widget.size, widget.size),
                painter: _StatRingPainter(
                  progress: _animation.value,
                  strokeWidth: widget.strokeWidth,
                  color: effectiveColor,
                  trackColor: effectiveTrackColor,
                  showThresholdTick: widget.showThresholdTick,
                  threshold: widget.threshold,
                  tickColor: tickColor,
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

class _StatRingPainter extends CustomPainter {
  final double progress;
  final double strokeWidth;
  final Color color;
  final Color trackColor;
  final bool showThresholdTick;
  final double threshold;
  final Color tickColor;

  _StatRingPainter({
    required this.progress,
    required this.strokeWidth,
    required this.color,
    required this.trackColor,
    required this.showThresholdTick,
    required this.threshold,
    required this.tickColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (size.width - strokeWidth) / 2;

    final rect = Rect.fromCircle(center: center, radius: radius);
    const startAngle = -math.pi / 2;
    final clamped = progress.clamp(0.0, 1.0);
    final sweepAngle = 2 * math.pi * clamped;

    // Full track circle in surfaceContainerHighest
    final trackPaint = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    canvas.drawCircle(center, radius, trackPaint);

    // Active progress arc
    if (clamped > 0.0) {
      final activePaint = Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.round;

      if (clamped >= 1.0) {
        canvas.drawCircle(center, radius, activePaint);
      } else {
        canvas.drawArc(
          rect,
          startAngle,
          sweepAngle,
          false,
          activePaint,
        );
      }
    }

    // Optional 75% tick marker
    if (showThresholdTick) {
      final tickAngle = -math.pi / 2 + 2 * math.pi * threshold;
      final innerRadius = radius - strokeWidth * 0.9;
      final outerRadius = radius + strokeWidth * 0.9;

      final p1 = Offset(
        center.dx + innerRadius * math.cos(tickAngle),
        center.dy + innerRadius * math.sin(tickAngle),
      );
      final p2 = Offset(
        center.dx + outerRadius * math.cos(tickAngle),
        center.dy + outerRadius * math.sin(tickAngle),
      );

      final tickPaint = Paint()
        ..color = tickColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0
        ..strokeCap = StrokeCap.round;

      canvas.drawLine(p1, p2, tickPaint);
    }
  }

  @override
  bool shouldRepaint(_StatRingPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.color != color ||
        oldDelegate.trackColor != trackColor ||
        oldDelegate.strokeWidth != strokeWidth ||
        oldDelegate.showThresholdTick != showThresholdTick ||
        oldDelegate.tickColor != tickColor;
  }
}
