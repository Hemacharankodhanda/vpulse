import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../../../core/haptics.dart';
import '../../../../core/theme/status_colors.dart';
import '../../model/timetable_class.dart';

/// Compact horizontal day timeline scrubber (09:00 to last class end).
///
/// Supports horizontal drag scrubbing and tap-to-jump with haptic ticks at
/// class boundaries.
class DayRibbonScrubber extends StatefulWidget {
  final List<TimetableClass> classes;
  final bool isToday;
  final DateTime now;
  final ValueChanged<int> onClassFocused;

  const DayRibbonScrubber({
    super.key,
    required this.classes,
    required this.isToday,
    required this.now,
    required this.onClassFocused,
  });

  @override
  State<DayRibbonScrubber> createState() => _DayRibbonScrubberState();
}

class _DayRibbonScrubberState extends State<DayRibbonScrubber> {
  double? _scrubFraction;
  int? _lastCrossedClassIndex;

  int get _startMin {
    if (widget.classes.isEmpty) return 9 * 60;
    return math.min(9 * 60, widget.classes.first.startMinutes);
  }

  int get _endMin {
    if (widget.classes.isEmpty) return 17 * 60;
    return math.max(_startMin + 60, widget.classes.last.endMinutes);
  }

  int? _classIndexForFraction(double fraction) {
    if (widget.classes.isEmpty) return null;
    final total = (_endMin - _startMin).clamp(1, 24 * 60);
    final targetMin = _startMin + (fraction.clamp(0.0, 1.0) * total).round();

    for (int i = 0; i < widget.classes.length; i++) {
      final c = widget.classes[i];
      if (targetMin >= c.startMinutes && targetMin <= c.endMinutes) {
        return i;
      }
    }

    int bestIdx = 0;
    int bestDist = 1 << 30;
    for (int i = 0; i < widget.classes.length; i++) {
      final c = widget.classes[i];
      final mid = (c.startMinutes + c.endMinutes) ~/ 2;
      final dist = (targetMin - mid).abs();
      if (dist < bestDist) {
        bestDist = dist;
        bestIdx = i;
      }
    }
    return bestIdx;
  }

  void _updateScrub(Offset localPosition, double width) {
    if (width <= 0 || widget.classes.isEmpty) return;
    final frac = (localPosition.dx / width).clamp(0.0, 1.0);
    setState(() => _scrubFraction = frac);
    final idx = _classIndexForFraction(frac);
    if (idx != null && idx != _lastCrossedClassIndex) {
      _lastCrossedClassIndex = idx;
      Haptics.selectionClick();
      widget.onClassFocused(idx);
    }
  }

  String _formatMin(int minutes) {
    final h = (minutes ~/ 60).toString().padLeft(2, '0');
    final m = (minutes % 60).toString().padLeft(2, '0');
    return '$h:$m';
  }

  @override
  Widget build(BuildContext context) {
    if (widget.classes.isEmpty) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final timeLabelStyle = theme.textTheme.labelSmall?.copyWith(
      color: colors.onSurfaceVariant,
      fontFeatures: const [FontFeature.tabularFigures()],
    );

    return RepaintBoundary(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Text(_formatMin(_startMin), style: timeLabelStyle),
          const SizedBox(width: 8),
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final width = constraints.maxWidth;
                return GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onHorizontalDragStart: (d) =>
                      _updateScrub(d.localPosition, width),
                  onHorizontalDragUpdate: (d) =>
                      _updateScrub(d.localPosition, width),
                  onHorizontalDragEnd: (_) {
                    setState(() => _scrubFraction = null);
                    _lastCrossedClassIndex = null;
                  },
                  onHorizontalDragCancel: () {
                    setState(() => _scrubFraction = null);
                    _lastCrossedClassIndex = null;
                  },
                  onTapUp: (d) {
                    _updateScrub(d.localPosition, width);
                    setState(() => _scrubFraction = null);
                    _lastCrossedClassIndex = null;
                  },
                  child: SizedBox(
                    height: 22,
                    width: double.infinity,
                    child: CustomPaint(
                      painter: _DayRibbonPainter(
                        classes: widget.classes,
                        startMin: _startMin,
                        endMin: _endMin,
                        isToday: widget.isToday,
                        nowMin: widget.now.hour * 60 + widget.now.minute,
                        scrubFraction: _scrubFraction,
                        colors: colors,
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(width: 8),
          Text(_formatMin(_endMin), style: timeLabelStyle),
        ],
      ),
    );
  }
}

class _DayRibbonPainter extends CustomPainter {
  final List<TimetableClass> classes;
  final int startMin;
  final int endMin;
  final bool isToday;
  final int nowMin;
  final double? scrubFraction;
  final ColorScheme colors;

  const _DayRibbonPainter({
    required this.classes,
    required this.startMin,
    required this.endMin,
    required this.isToday,
    required this.nowMin,
    required this.scrubFraction,
    required this.colors,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final total = (endMin - startMin).clamp(1, 24 * 60);
    const trackH = 8.0;
    final top = (size.height - trackH) / 2;

    // Subtle base track
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(0, top, size.width, trackH),
        const Radius.circular(trackH / 2),
      ),
      Paint()..color = colors.surfaceContainerHighest.withValues(alpha: 0.45),
    );

    // Proportional class segments
    for (final c in classes) {
      final left = ((c.startMinutes - startMin) / total).clamp(0.0, 1.0) *
          size.width;
      final right =
          ((c.endMinutes - startMin) / total).clamp(0.0, 1.0) * size.width;
      final segW = math.max(6.0, right - left);
      final courseColor = CourseColors.forCourse(c.courseCode, colors);

      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(left, top, segW, trackH),
          const Radius.circular(trackH / 2),
        ),
        Paint()..color = courseColor,
      );
    }

    // Current time marker when viewing today
    if (isToday && nowMin >= startMin && nowMin <= endMin) {
      final nowX = ((nowMin - startMin) / total).clamp(0.0, 1.0) * size.width;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(nowX - 1.5, 2, 3.0, size.height - 4),
          const Radius.circular(1.5),
        ),
        Paint()..color = colors.onSurface,
      );
    }

    // Scrub cursor
    if (scrubFraction != null) {
      final cursorX = scrubFraction!.clamp(0.0, 1.0) * size.width;
      canvas.drawCircle(
        Offset(cursorX, size.height / 2),
        6.0,
        Paint()..color = colors.primary,
      );
      canvas.drawCircle(
        Offset(cursorX, size.height / 2),
        3.0,
        Paint()..color = colors.onPrimary,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _DayRibbonPainter oldDelegate) {
    return oldDelegate.classes != classes ||
        oldDelegate.startMin != startMin ||
        oldDelegate.endMin != endMin ||
        oldDelegate.isToday != isToday ||
        oldDelegate.nowMin != nowMin ||
        oldDelegate.scrubFraction != scrubFraction ||
        oldDelegate.colors != colors;
  }
}
