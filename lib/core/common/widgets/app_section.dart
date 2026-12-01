import 'package:flutter/material.dart';
import '../../theme/spacing.dart';
import '../../theme/tokens.dart';

/// Clean minimalist section container:
/// 32px vertical separation, 12sp letterspaced uppercase eyebrow, 28sp page title or 17sp section title.
class AppSection extends StatelessWidget {
  final String? eyebrow;
  final String? title;
  final Widget? trailing;
  final Widget? child;
  final EdgeInsetsGeometry padding;
  final bool isPageHeader;

  const AppSection({
    super.key,
    this.eyebrow,
    this.title,
    this.trailing,
    this.child,
    this.padding = EdgeInsets.zero,
    this.isPageHeader = false,
  });

  @override
  Widget build(BuildContext context) {
    final hasHeader = eyebrow != null || title != null || trailing != null;

    return Padding(
      padding: padding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (hasHeader) ...[
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (eyebrow != null && eyebrow!.trim().isNotEmpty) ...[
                        Text(
                          eyebrow!.toUpperCase(),
                          style: context.eyebrow,
                        ),
                        const SizedBox(height: 4),
                      ],
                      if (title != null && title!.trim().isNotEmpty)
                        Text(
                          title!,
                          style: isPageHeader ? context.pageTitle : context.rowTitle,
                        ),
                    ],
                  ),
                ),
                ...?trailing == null ? null : [trailing!],
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
          ],
          ...?child == null ? null : [child!],
        ],
      ),
    );
  }
}
