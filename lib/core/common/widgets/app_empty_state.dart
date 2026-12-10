import 'package:flutter/material.dart';
import '../../theme/radii.dart';
import '../../theme/tokens.dart';
import 'pixel_shapes.dart';
import 'pressable_scale.dart';

/// Google Pixel Material You Empty State on flat tonal surfaceContainer.
class AppEmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String description;
  final String? actionLabel;
  final VoidCallback? onAction;
  final Color? accentColor;

  const AppEmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.description,
    this.actionLabel,
    this.onAction,
    this.accentColor,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final accent = accentColor ?? colors.onPrimaryContainer;

    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
        child: Container(
          decoration: BoxDecoration(
            color: context.surfaceColor,
            borderRadius: AppRadii.cardBorder,
            border: context.cardBorder,
            boxShadow: context.cardShadow,
          ),
          child: ClipRRect(
            borderRadius: AppRadii.cardBorder,
            child: Stack(
              children: [
                Positioned(
                  right: -28,
                  top: -32,
                  child: PixelWatermarkShape(
                    kind: PixelShapeKind.scallop12,
                    size: 140,
                    color: colors.primary.withValues(alpha: 0.06),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 28),
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        PixelShapeBadge(
                          kind: PixelShapeKind.scallop8,
                          size: 64,
                          backgroundColor: colors.primaryContainer,
                          icon: icon,
                          iconSize: 28,
                          iconColor: accent,
                        ),
                        const SizedBox(height: 16),
                        Text(
                          title,
                          textAlign: TextAlign.center,
                          style: context.rowTitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 6),
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 300),
                          child: Text(
                            description,
                            textAlign: TextAlign.center,
                            style: context.secondary,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (actionLabel != null && onAction != null) ...[
                          const SizedBox(height: 18),
                          PressableScale(
                            onTap: onAction,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 22,
                                vertical: 11,
                              ),
                              decoration: BoxDecoration(
                                color: colors.primary,
                                borderRadius: AppRadii.pillBorder,
                              ),
                              child: Text(
                                actionLabel!,
                                style: TextStyle(
                                  fontFamily: context.rowTitle.fontFamily,
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w600,
                                  color: colors.onPrimary,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
