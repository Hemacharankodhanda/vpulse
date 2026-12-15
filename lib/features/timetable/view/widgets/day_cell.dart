import 'package:flutter/material.dart';

/// Reusable Material 3 day cell for the Timetable week selector strip.
///
/// Fixed at 48w x 68h (scalable via [FittedBox] on narrow screens) with a
/// constant-height dot row container so days with 0–3 classes align evenly.
class DayCell extends StatelessWidget {
  final String weekdayLabel;
  final int dayNumber;
  final int classCount;
  final bool isSelected;
  final bool isToday;
  final bool isPast;
  final VoidCallback onTap;
  final bool paintSelectionBackground;

  const DayCell({
    super.key,
    required this.weekdayLabel,
    required this.dayNumber,
    required this.classCount,
    required this.isSelected,
    required this.isToday,
    required this.isPast,
    required this.onTap,
    this.paintSelectionBackground = false,
  });

  static const double width = 48.0;
  static const double height = 68.0;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    final int dotCount = classCount <= 0
        ? 0
        : classCount <= 2
            ? 1
            : classCount <= 4
                ? 2
                : 3;
    final bool isEmpty = classCount == 0;

    final double cellOpacity = isSelected
        ? 1.0
        : isPast
            ? 0.5
            : isEmpty
                ? 0.6
                : 1.0;

    final Color labelColor = isSelected
        ? colors.onPrimaryContainer
        : isToday
            ? colors.primary
            : colors.onSurface.withValues(alpha: 0.75);

    final Color dateColor = isSelected
        ? colors.onPrimaryContainer
        : isToday
            ? colors.primary
            : colors.onSurface.withValues(alpha: 0.8);

    final Color dotColor =
        isSelected ? colors.onPrimaryContainer : colors.onSurfaceVariant;

    final ShapeDecoration? decoration = (paintSelectionBackground && isSelected)
        ? ShapeDecoration(
            color: colors.primaryContainer,
            shape: const StadiumBorder(),
          )
        : (!isSelected && isToday)
            ? ShapeDecoration(
                shape: StadiumBorder(
                  side: BorderSide(
                    color: colors.primary,
                    width: 1.5,
                  ),
                ),
              )
            : null;

    Widget content = SizedBox(
      width: width,
      height: height,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: onTap,
          customBorder: const StadiumBorder(),
          child: DecoratedBox(
            decoration: decoration ?? const BoxDecoration(),
            child: Padding(
              padding: const EdgeInsets.only(top: 6, bottom: 7),
              child: MediaQuery.withClampedTextScaling(
                minScaleFactor: 1.0,
                maxScaleFactor: 1.3,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      weekdayLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.labelSmall?.copyWith(
                        letterSpacing: 0.2,
                        height: 1.1,
                        fontWeight: isSelected || isToday
                            ? FontWeight.w600
                            : FontWeight.w500,
                        color: labelColor,
                      ),
                    ),
                    const SizedBox(height: 2),
                    TweenAnimationBuilder<double>(
                      tween: Tween<double>(
                        end: isSelected ? 700.0 : 450.0,
                      ),
                      duration: (MediaQuery.maybeDisableAnimationsOf(context) ??
                              false)
                          ? Duration.zero
                          : const Duration(milliseconds: 220),
                      curve: Curves.easeOutCubic,
                      builder: (context, weight, _) {
                        return Text(
                          '$dayNumber',
                          maxLines: 1,
                          style: textTheme.titleMedium?.copyWith(
                            height: 1.1,
                            color: dateColor,
                            fontFeatures: const [FontFeature.tabularFigures()],
                            fontVariations: [FontVariation('wght', weight)],
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 3),
                    SizedBox(
                      height: 6,
                      child: dotCount == 0
                          ? null
                          : Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                for (int i = 0; i < dotCount; i++)
                                  Container(
                                    width: 4,
                                    height: 4,
                                    margin: const EdgeInsets.symmetric(
                                      horizontal: 1.5,
                                    ),
                                    decoration: BoxDecoration(
                                      color: dotColor,
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                              ],
                            ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );

    if (cellOpacity < 1.0) {
      content = Opacity(opacity: cellOpacity, child: content);
    }

    return content;
  }
}
