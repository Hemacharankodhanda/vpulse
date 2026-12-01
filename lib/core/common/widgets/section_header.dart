import 'package:flutter/material.dart';
import '../../theme/tokens.dart';

class SectionHeader extends StatelessWidget {
  final String title;
  final String? eyebrow;
  final Widget? trailing;
  final bool isPageHeader;
  final EdgeInsetsGeometry padding;

  const SectionHeader({
    super.key,
    required this.title,
    this.eyebrow,
    this.trailing,
    this.isPageHeader = false,
    this.padding = EdgeInsets.zero,
  });

  @override
  Widget build(BuildContext context) {
    final titleColumn = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (eyebrow != null) ...[
          Text(
            eyebrow!.toUpperCase(),
            style: context.eyebrow,
          ),
          const SizedBox(height: 3),
        ],
        Text(
          title,
          style: isPageHeader ? context.pageTitle : context.rowTitle,
        ),
      ],
    );

    if (trailing == null) {
      return Padding(
        padding: padding,
        child: titleColumn,
      );
    }

    return Padding(
      padding: padding,
      child: Row(
        crossAxisAlignment: isPageHeader ? CrossAxisAlignment.end : CrossAxisAlignment.center,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Flexible(child: titleColumn),
          trailing!,
        ],
      ),
    );
  }
}
