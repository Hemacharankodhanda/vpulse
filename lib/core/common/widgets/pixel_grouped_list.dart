import 'package:flutter/material.dart';
import '../../theme/radii.dart';
import '../../theme/tokens.dart';
import 'pressable_scale.dart';

/// Google Pixel Settings-style grouped card container list:
/// Outer corners use `24px` (`AppRadii.card`), adjacent inner corners use
/// `6px` (`AppRadii.groupedInner`), separated by crisp `3px` canvas gaps.
class PixelGroupedList extends StatelessWidget {
  final List<Widget> children;
  final double gap;

  const PixelGroupedList({
    super.key,
    required this.children,
    this.gap = 3.0,
  });

  static BorderRadius radiusFor(int index, int total) {
    final isFirst = index == 0;
    final isLast = index == total - 1;
    return BorderRadius.vertical(
      top: Radius.circular(isFirst ? AppRadii.card : AppRadii.groupedInner),
      bottom: Radius.circular(isLast ? AppRadii.card : AppRadii.groupedInner),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (children.isEmpty) return const SizedBox.shrink();
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (int i = 0; i < children.length; i++) ...[
          children[i],
          if (i < children.length - 1) SizedBox(height: gap),
        ],
      ],
    );
  }
}

/// Individual Pixel Material You grouped card item used inside [PixelGroupedList].
class PixelGroupedItem extends StatelessWidget {
  final Widget child;
  final int index;
  final int total;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry padding;
  final Color? color;
  final double opacity;

  const PixelGroupedItem({
    super.key,
    required this.child,
    required this.index,
    required this.total,
    this.onTap,
    this.padding = const EdgeInsets.symmetric(horizontal: 18, vertical: 15),
    this.color,
    this.opacity = 1.0,
  });

  @override
  Widget build(BuildContext context) {
    final radius = PixelGroupedList.radiusFor(index, total);
    Widget content = Container(
      padding: padding,
      decoration: BoxDecoration(
        color: color ?? context.surfaceColor,
        borderRadius: radius,
        border: context.cardBorder,
        boxShadow: context.cardShadow,
      ),
      child: child,
    );

    if (opacity < 1.0) {
      content = Opacity(opacity: opacity, child: content);
    }

    if (onTap != null) {
      return PressableScale(
        onTap: onTap,
        child: content,
      );
    }
    return content;
  }
}
