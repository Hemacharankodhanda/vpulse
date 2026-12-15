import 'package:flutter/material.dart';
import '../../theme/spacing.dart';
import '../../theme/tokens.dart';

/// Consistent Material 3 screen header: overline label + large title + trailing action(s).
class ScreenHeader extends StatelessWidget {
  final String overline;
  final String title;
  final Widget? leading;
  final Widget? action;
  final EdgeInsetsGeometry padding;

  const ScreenHeader({
    super.key,
    required this.overline,
    required this.title,
    this.leading,
    this.action,
    this.padding = const EdgeInsets.fromLTRB(
      AppSpacing.gutter,
      16,
      AppSpacing.gutter,
      12,
    ),
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.colors;

    final overlineStyle = (theme.textTheme.labelMedium ?? context.eyebrow)
        .copyWith(
      letterSpacing: 1.2,
      color: colors.onSurfaceVariant,
    );
    final titleStyle = (theme.textTheme.headlineLarge ?? context.pageTitle)
        .copyWith(
      color: colors.onSurface,
      fontWeight: FontWeight.w500,
    );

    return Padding(
      padding: padding,
      child: leading != null
          ? Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                leading!,
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        overline.toUpperCase(),
                        style: overlineStyle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        title,
                        style: titleStyle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                if (action != null) ...[
                  const SizedBox(width: 8),
                  action!,
                ],
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  overline.toUpperCase(),
                  style: overlineStyle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 4),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(
                      child: Text(
                        title,
                        style: titleStyle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (action != null) ...[
                      const SizedBox(width: 8),
                      action!,
                    ],
                  ],
                ),
              ],
            ),
    );
  }
}
