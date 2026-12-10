import 'package:flutter/material.dart';
import '../../theme/tokens.dart';
import 'rolling_text.dart';

/// Material You StatText:
/// Uppercase tonal label over tabular key number with optional secondary badge/text.
class StatText extends StatelessWidget {
  final String label;
  final String value;
  final String? secondary;
  final Color? valueColor;
  final CrossAxisAlignment crossAxisAlignment;

  const StatText({
    super.key,
    required this.label,
    required this.value,
    this.secondary,
    this.valueColor,
    this.crossAxisAlignment = CrossAxisAlignment.start,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: crossAxisAlignment,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          style: context.meta.copyWith(
            color: context.colors.primary,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.4,
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        const SizedBox(height: 4),
        Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8,
          runSpacing: 4,
          children: [
            RollingText(
              value,
              style: context.keyNumber.copyWith(
                color: valueColor ?? context.textPrimaryColor,
              ),
            ),
            if (secondary != null && secondary!.isNotEmpty)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                decoration: BoxDecoration(
                  color: context.colors.secondaryContainer.withValues(alpha: 0.65),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  secondary!,
                  style: context.meta.copyWith(
                    color: context.colors.onSecondaryContainer,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}
