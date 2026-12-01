import 'package:flutter/material.dart';
import '../../theme/spacing.dart';
import '../../theme/tokens.dart';
import 'pressable_scale.dart';

/// Material You FlatRow:
/// Clean list row separated by subtle tonal divider, 16px vertical padding.
class FlatRow extends StatelessWidget {
  final Widget? leading;
  final Widget? titleWidget;
  final String? title;
  final Widget? subtitleWidget;
  final String? subtitle;
  final Widget? trailing;
  final Widget? child;
  final VoidCallback? onTap;
  final bool showDivider;
  final EdgeInsetsGeometry padding;
  final double opacity;

  const FlatRow({
    super.key,
    this.leading,
    this.titleWidget,
    this.title,
    this.subtitleWidget,
    this.subtitle,
    this.trailing,
    this.child,
    this.onTap,
    this.showDivider = true,
    this.padding = const EdgeInsets.symmetric(vertical: 15.0),
    this.opacity = 1.0,
  });

  @override
  Widget build(BuildContext context) {
    Widget content = child ??
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            if (leading != null) ...[
              leading!,
              const SizedBox(width: AppSpacing.md),
            ],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (titleWidget != null)
                    titleWidget!
                  else if (title != null)
                    Text(
                      title!,
                      style: context.rowTitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  if (subtitleWidget != null) ...[
                    const SizedBox(height: 4),
                    subtitleWidget!,
                  ] else if (subtitle != null) ...[
                    const SizedBox(height: 4),
                    Text(
                      subtitle!,
                      style: context.secondary,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ],
              ),
            ),
            if (trailing != null) ...[
              const SizedBox(width: AppSpacing.sm),
              trailing!,
            ],
          ],
        );

    if (opacity < 1.0) {
      content = Opacity(opacity: opacity, child: content);
    }

    final rowWidget = Container(
      padding: padding,
      decoration: showDivider
          ? BoxDecoration(
              border: Border(
                bottom: BorderSide(
                  color: context.hairlineColor,
                  width: 1.0,
                ),
              ),
            )
          : null,
      child: content,
    );

    if (onTap != null) {
      return PressableScale(
        onTap: onTap,
        child: rowWidget,
      );
    }

    return rowWidget;
  }
}
