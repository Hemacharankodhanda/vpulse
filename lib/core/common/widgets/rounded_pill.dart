import 'dart:math' as math;
import 'dart:ui' show lerpDouble;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../theme/radii.dart';
import '../../theme/tokens.dart';
import 'pressable_scale.dart';

/// Google Pixel Material You section header label in primary tonal accent.
class RoundedEyebrow extends StatelessWidget {
  final String text;
  final EdgeInsetsGeometry padding;
  final double? fontSize;

  const RoundedEyebrow(
    this.text, {
    super.key,
    this.padding = const EdgeInsets.symmetric(vertical: 2),
    this.fontSize,
  });

  @override
  Widget build(BuildContext context) {
    final baseStyle = context.eyebrow;
    return Padding(
      padding: padding,
      child: Text(
        text,
        style: fontSize != null ? baseStyle.copyWith(fontSize: fontSize) : baseStyle,
      ),
    );
  }
}

/// Authentic Google Pixel Material 3 SegmentedButton-style capsule switcher
/// with a continuous sliding `secondaryContainer` pill that tracks
/// [pageController] swipes in real time (or animates smoothly on tap).
class RoundedSegmentedTabs extends StatefulWidget {
  final List<String> labels;
  final int selectedIndex;
  final ValueChanged<int> onChanged;
  final bool expandItems;
  final PageController? pageController;

  const RoundedSegmentedTabs({
    super.key,
    required this.labels,
    required this.selectedIndex,
    required this.onChanged,
    this.expandItems = false,
    this.pageController,
  });

  @override
  State<RoundedSegmentedTabs> createState() => _RoundedSegmentedTabsState();
}

class _RoundedSegmentedTabsState extends State<RoundedSegmentedTabs> {
  final GlobalKey _stackKey = GlobalKey();
  late List<GlobalKey> _tabKeys;
  List<({double left, double width})> _measuredRects = const [];

  @override
  void initState() {
    super.initState();
    _tabKeys = List.generate(widget.labels.length, (_) => GlobalKey());
    _scheduleMeasure();
  }

  @override
  void didUpdateWidget(covariant RoundedSegmentedTabs oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.labels.length != widget.labels.length) {
      _tabKeys = List.generate(widget.labels.length, (_) => GlobalKey());
      _measuredRects = const [];
    }
    if (!widget.expandItems &&
        (oldWidget.selectedIndex != widget.selectedIndex ||
            oldWidget.labels != widget.labels)) {
      _scheduleMeasure();
    }
  }

  void _scheduleMeasure() {
    if (widget.expandItems) return;
    WidgetsBinding.instance.addPostFrameCallback((_) => _measureTabs());
  }

  void _measureTabs() {
    if (!mounted || widget.expandItems) return;
    final stackBox =
        _stackKey.currentContext?.findRenderObject() as RenderBox?;
    if (stackBox == null || !stackBox.hasSize) return;

    final next = <({double left, double width})>[];
    for (final key in _tabKeys) {
      final box = key.currentContext?.findRenderObject() as RenderBox?;
      if (box == null || !box.hasSize) return;
      final dx = box.localToGlobal(Offset.zero, ancestor: stackBox).dx;
      next.add((left: dx, width: box.size.width));
    }

    if (_measuredRects.length == next.length) {
      bool changed = false;
      for (int i = 0; i < next.length; i++) {
        if ((_measuredRects[i].left - next[i].left).abs() > 0.5 ||
            (_measuredRects[i].width - next[i].width).abs() > 0.5) {
          changed = true;
          break;
        }
      }
      if (!changed) return;
    }

    setState(() => _measuredRects = next);
  }

  double _currentPage() {
    final pc = widget.pageController;
    if (pc != null && pc.hasClients && pc.position.hasContentDimensions) {
      final p = pc.page;
      if (p != null) {
        return p.clamp(0.0, math.max(0, widget.labels.length - 1).toDouble());
      }
    }
    return widget.selectedIndex
        .toDouble()
        .clamp(0.0, math.max(0, widget.labels.length - 1).toDouble());
  }

  ({double left, double width})? _pillBoundsFor(
    double page,
    double totalWidth,
  ) {
    final count = widget.labels.length;
    if (count == 0) return null;

    if (widget.expandItems) {
      final dividerTotal = math.max(0, count - 1) * 1.0;
      final slotW = math.max(0.0, (totalWidth - dividerTotal) / count);
      final left = page * (slotW + 1.0);
      return (left: left, width: slotW);
    }

    if (_measuredRects.length != count) return null;
    final i0 = page.floor().clamp(0, count - 1);
    final i1 = page.ceil().clamp(0, count - 1);
    final t = page - i0;
    final left = lerpDouble(_measuredRects[i0].left, _measuredRects[i1].left, t)!;
    final width =
        lerpDouble(_measuredRects[i0].width, _measuredRects[i1].width, t)!;
    return (left: left, width: width);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;

    Widget buildWithPage(double page) {
      final count = widget.labels.length;

      return Container(
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(
          color: context.surfaceColor,
          borderRadius: AppRadii.pillBorder,
          border: Border.all(
            color: colors.outlineVariant.withValues(alpha: 0.75),
            width: 1.0,
          ),
        ),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final bounds = _pillBoundsFor(page, constraints.maxWidth);

            final rowChildren = <Widget>[];
            for (int i = 0; i < count; i++) {
              final closeness = (1.0 - (page - i).abs()).clamp(0.0, 1.0);
              final option = _SegmentedTabOption(
                key: _tabKeys[i],
                label: widget.labels[i],
                isSelected: widget.selectedIndex == i,
                closeness: closeness,
                onTap: () => widget.onChanged(i),
              );
              rowChildren.add(widget.expandItems ? Expanded(child: option) : option);

              if (i < count - 1) {
                final nextCloseness =
                    (1.0 - (page - (i + 1)).abs()).clamp(0.0, 1.0);
                final dividerAlpha =
                    (1.0 - math.max(closeness, nextCloseness)).clamp(0.0, 1.0);
                rowChildren.add(
                  Container(
                    width: 1,
                    height: 20,
                    color: colors.outlineVariant
                        .withValues(alpha: 0.65 * dividerAlpha),
                  ),
                );
              }
            }

            return Stack(
              key: _stackKey,
              children: [
                if (bounds != null)
                  Positioned(
                    left: bounds.left,
                    top: 0,
                    bottom: 0,
                    width: bounds.width,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: colors.secondaryContainer,
                        borderRadius: AppRadii.pillBorder,
                      ),
                    ),
                  ),
                Row(
                  mainAxisSize:
                      widget.expandItems ? MainAxisSize.max : MainAxisSize.min,
                  children: rowChildren,
                ),
              ],
            );
          },
        ),
      );
    }

    final Widget capsule;
    if (widget.pageController != null) {
      capsule = AnimatedBuilder(
        animation: widget.pageController!,
        builder: (context, _) => buildWithPage(_currentPage()),
      );
    } else {
      capsule = TweenAnimationBuilder<double>(
        tween: Tween<double>(end: widget.selectedIndex.toDouble()),
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOutCubic,
        builder: (context, animatedPage, _) => buildWithPage(animatedPage),
      );
    }

    if (widget.expandItems) {
      return capsule;
    }

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      physics: const BouncingScrollPhysics(),
      child: capsule,
    );
  }
}

class _SegmentedTabOption extends StatelessWidget {
  final String label;
  final bool isSelected;
  final double closeness;
  final VoidCallback onTap;

  const _SegmentedTabOption({
    super.key,
    required this.label,
    required this.isSelected,
    required this.closeness,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final fg = Color.lerp(
      context.textSecondaryColor,
      colors.onSecondaryContainer,
      closeness,
    )!;

    return PressableScale(
      onTap: () {
        HapticFeedback.selectionClick();
        onTap();
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
        alignment: Alignment.center,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AnimatedSize(
              duration: const Duration(milliseconds: 180),
              curve: Curves.easeOutCubic,
              child: isSelected
                  ? Padding(
                      padding: const EdgeInsets.only(right: 4),
                      child: Icon(
                        Icons.check_rounded,
                        size: 14,
                        color: fg,
                      ),
                    )
                  : const SizedBox.shrink(),
            ),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: context.rowTitle.fontFamily,
                  fontSize: 13,
                  fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                  color: fg,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Google Pixel Material 3 FilterChip with 10px rounded corners and
/// animated leading checkmark when selected.
class RoundedFilterChip extends StatelessWidget {
  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  const RoundedFilterChip({
    super.key,
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;

    return PressableScale(
      onTap: () {
        HapticFeedback.selectionClick();
        onTap();
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOutCubic,
        padding: EdgeInsets.symmetric(
          horizontal: isSelected ? 12 : 14,
          vertical: 7,
        ),
        decoration: BoxDecoration(
          color: isSelected ? colors.secondaryContainer : context.surfaceColor,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: isSelected
                ? colors.secondaryContainer
                : colors.outlineVariant.withValues(alpha: 0.75),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (isSelected) ...[
              Icon(
                Icons.check_rounded,
                size: 15,
                color: colors.onSecondaryContainer,
              ),
              const SizedBox(width: 6),
            ],
            Text(
              label,
              style: TextStyle(
                fontFamily: context.rowTitle.fontFamily,
                fontSize: 13,
                fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                color: isSelected
                    ? colors.onSecondaryContainer
                    : context.textSecondaryColor,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Google Pixel M3 Filled Tonal circular icon button.
class RoundedIconButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  final double size;
  final EdgeInsetsGeometry padding;
  final String? tooltip;
  final Color? tintColor;

  const RoundedIconButton({
    super.key,
    required this.icon,
    required this.onTap,
    this.size = 20,
    this.padding = const EdgeInsets.all(10),
    this.tooltip,
    this.tintColor,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;

    final button = PressableScale(
      onTap: () {
        HapticFeedback.lightImpact();
        onTap();
      },
      child: ConstrainedBox(
        constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
        child: Center(
          child: Container(
            padding: padding,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: tintColor ?? context.surfaceWellColor,
            ),
            child: Icon(
              icon,
              size: size,
              color: colors.onSurface,
            ),
          ),
        ),
      ),
    );

    if (tooltip != null) {
      return Tooltip(message: tooltip!, child: button);
    }
    return button;
  }
}

/// Google Pixel Material You tonal dropdown chip for selecting the active semester.
class RoundedSemesterChip extends StatelessWidget {
  final String label;
  final VoidCallback onTap;
  final double maxWidth;

  const RoundedSemesterChip({
    super.key,
    required this.label,
    required this.onTap,
    this.maxWidth = 148,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;

    return PressableScale(
      onTap: () {
        HapticFeedback.lightImpact();
        onTap();
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: colors.secondaryContainer,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.school_outlined,
              size: 15,
              color: colors.onSecondaryContainer,
            ),
            const SizedBox(width: 6),
            ConstrainedBox(
              constraints: BoxConstraints(maxWidth: maxWidth),
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: context.meta.copyWith(
                  color: colors.onSecondaryContainer,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            const SizedBox(width: 3),
            Icon(
              Icons.arrow_drop_down_rounded,
              size: 18,
              color: colors.onSecondaryContainer,
            ),
          ],
        ),
      ),
    );
  }
}
