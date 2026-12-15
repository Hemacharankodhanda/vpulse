import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/common/widgets/liquid_glass.dart';
import '../../../../core/common/widgets/pressable_scale.dart';
import '../../../../core/common/widgets/status_badge.dart';
import '../../../../core/haptics.dart';
import '../../../../core/theme/radii.dart';
import '../../../../core/theme/spacing.dart';
import '../../../../core/theme/tokens.dart';
import '../../viewmodel/spotlight_viewmodel.dart';

class SpotlightSheet extends ConsumerStatefulWidget {
  const SpotlightSheet({super.key});

  static Future<void> show(BuildContext context) {
    Haptics.mediumImpact();
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => const SpotlightSheet(),
    );
  }

  @override
  ConsumerState<SpotlightSheet> createState() => _SpotlightSheetState();
}

class _SpotlightSheetState extends ConsumerState<SpotlightSheet> {
  final TextEditingController _controller = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.colors;
    final results = ref.watch(spotlightSearchProvider(_query));

    return DraggableScrollableSheet(
      initialChildSize: 0.75,
      minChildSize: 0.4,
      maxChildSize: 0.92,
      builder: (context, scrollController) {
        return LiquidGlassSheet(
          child: Expanded(
            child: Column(
              children: [
                // Pixel M3 Search Bar pill
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.gutter,
                    vertical: 8,
                  ),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    decoration: BoxDecoration(
                      color: context.surfaceWellColor,
                      borderRadius: AppRadii.pillBorder,
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.search_rounded,
                          color: colors.primary,
                          size: 19,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: TextField(
                            controller: _controller,
                            autofocus: true,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: theme.colorScheme.onSurface,
                            ),
                            decoration: InputDecoration(
                              hintText:
                                  'Search courses, faculty, slots, or rooms...',
                              hintStyle: TextStyle(
                                color: theme.colorScheme.onSurfaceVariant,
                                fontSize: 13,
                              ),
                              border: InputBorder.none,
                            ),
                            onChanged: (val) => setState(() => _query = val),
                          ),
                        ),
                        if (_query.isNotEmpty)
                          IconButton(
                            icon: const Icon(Icons.clear_rounded, size: 16),
                            onPressed: () {
                              _controller.clear();
                              setState(() => _query = '');
                            },
                          ),
                      ],
                    ),
                  ),
                ),

                Divider(
                  height: 1,
                  color: context.hairlineColor,
                ),

                Expanded(
                  child: _query.isEmpty
                      ? _buildQuickShortcuts(context)
                      : results.isEmpty
                          ? Center(
                              child: Text(
                                'No matching courses, faculty, or rooms found.',
                                style: TextStyle(
                                  color: theme.colorScheme.onSurfaceVariant,
                                  fontSize: 13,
                                ),
                              ),
                            )
                          : ListView.separated(
                              controller: scrollController,
                              padding: const EdgeInsets.all(AppSpacing.gutter),
                              itemCount: results.length,
                              separatorBuilder: (_, _) =>
                                  const SizedBox(height: 8),
                              itemBuilder: (context, index) {
                                final item = results[index];
                                return PressableScale(
                                  onTap: () {
                                    Navigator.pop(context);
                                    item.onSelected?.call();
                                  },
                                  child: Container(
                                    padding: const EdgeInsets.all(14),
                                    decoration: BoxDecoration(
                                      color: context.surfaceWellColor,
                                      borderRadius: AppRadii.cardBorder,
                                    ),
                                    child: Row(
                                      children: [
                                        Container(
                                          padding: const EdgeInsets.all(9),
                                          decoration: BoxDecoration(
                                            color: colors.primaryContainer,
                                            borderRadius: AppRadii.innerBorder,
                                          ),
                                          child: Icon(
                                            item.icon,
                                            size: 17,
                                            color: colors.onPrimaryContainer,
                                          ),
                                        ),
                                        const SizedBox(width: 12),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                item.title,
                                                style: const TextStyle(
                                                  fontWeight: FontWeight.w600,
                                                  fontSize: 13.5,
                                                ),
                                              ),
                                              const SizedBox(height: 2),
                                              Text(
                                                item.subtitle,
                                                style: TextStyle(
                                                  fontSize: 12,
                                                  color: theme.colorScheme
                                                      .onSurfaceVariant,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        if (item.badge.isNotEmpty)
                                          StatusBadge(
                                            label: item.badge,
                                            tone: item.badge.contains('Safe')
                                                ? BadgeTone.healthy
                                                : BadgeTone.warning,
                                          ),
                                      ],
                                    ),
                                  ),
                                );
                              },
                            ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildQuickShortcuts(BuildContext context) {
    final colors = context.colors;
    final suggestions = [
      'CSE3011',
      'Machine Learning',
      'CB-304',
      'Dr. Sample',
      'CAT-1',
      'Assignment',
    ];

    return Padding(
      padding: const EdgeInsets.all(AppSpacing.gutter),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Quick Suggestions',
            style: TextStyle(
              color: colors.primary,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: suggestions.map((tag) {
              return ActionChip(
                label: Text(
                  tag,
                  style: TextStyle(
                    fontSize: 12,
                    color: colors.onSecondaryContainer,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                backgroundColor: colors.secondaryContainer,
                side: BorderSide.none,
                shape: const StadiumBorder(),
                onPressed: () {
                  _controller.text = tag;
                  setState(() => _query = tag);
                },
              );
            }).toList(),
          ),
        ],
      ),
    );
  }
}
