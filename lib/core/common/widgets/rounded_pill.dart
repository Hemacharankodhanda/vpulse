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
/// with subtle `outlineVariant` border, tonal `secondaryContainer` selection,
/// and animated checkmark icon.
class RoundedSegmentedTabs extends StatelessWidget {
  final List<String> labels;
  final int selectedIndex;
  final ValueChanged<int> onChanged;
  final bool expandItems;

  const RoundedSegmentedTabs({
    super.key,
    required this.labels,
    required this.selectedIndex,
    required this.onChanged,
    this.expandItems = false,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;

    final rowChildren = <Widget>[];
    for (int i = 0; i < labels.length; i++) {
      final option = _SegmentedTabOption(
        label: labels[i],
        isSelected: selectedIndex == i,
        onTap: () => onChanged(i),
      );
      rowChildren.add(expandItems ? Expanded(child: option) : option);

      if (i < labels.length - 1) {
        final hideDivider = selectedIndex == i || selectedIndex == i + 1;
        rowChildren.add(
          AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            width: 1,
            height: 20,
            color: hideDivider
                ? Colors.transparent
                : colors.outlineVariant.withValues(alpha: 0.65),
          ),
        );
      }
    }

    final capsule = Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: context.surfaceColor,
        borderRadius: AppRadii.pillBorder,
        border: Border.all(
          color: colors.outlineVariant.withValues(alpha: 0.75),
          width: 1.0,
        ),
      ),
      child: Row(
        mainAxisSize: expandItems ? MainAxisSize.max : MainAxisSize.min,
        children: rowChildren,
      ),
    );

    if (expandItems) {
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
  final VoidCallback onTap;

  const _SegmentedTabOption({
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final fg = isSelected ? colors.onSecondaryContainer : context.textSecondaryColor;

    return PressableScale(
      onTap: () {
        HapticFeedback.selectionClick();
        onTap();
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: isSelected ? colors.secondaryContainer : Colors.transparent,
          borderRadius: AppRadii.pillBorder,
        ),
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
