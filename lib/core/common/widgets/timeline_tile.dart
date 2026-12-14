import 'package:flutter/material.dart';
import '../../theme/tokens.dart';
import 'app_card.dart';
import 'status_chip.dart';

enum TimelineStatus { past, current, upcoming }

class TimelineTile extends StatelessWidget {
  final String startTime;
  final String? endTime;
  final String title;
  final String subtitle;
  final String? room;
  final String? slot;
  final TimelineStatus status;
  final Color courseColor;
  final bool isFirst;
  final bool isLast;
  final VoidCallback? onTap;

  const TimelineTile({
    super.key,
    required this.startTime,
    this.endTime,
    required this.title,
    required this.subtitle,
    this.room,
    this.slot,
    this.status = TimelineStatus.upcoming,
    required this.courseColor,
    this.isFirst = false,
    this.isLast = false,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final (Color dotColor, Widget dotContent, double opacity) = switch (status) {
      TimelineStatus.past => (
          colors.surfaceContainerHighest,
          Icon(Icons.check, size: 10, color: colors.onSurfaceVariant),
          0.6,
        ),
      TimelineStatus.current => (
          colors.primary,
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(
              color: colors.onPrimary,
              shape: BoxShape.circle,
            ),
          ),
          1.0,
        ),
      TimelineStatus.upcoming => (
          colors.outlineVariant,
          const SizedBox.shrink(),
          1.0,
        ),
    };

    return Opacity(
      opacity: opacity,
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              width: 54,
              child: Padding(
                padding: const EdgeInsets.only(top: 2.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      startTime,
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        color: colors.onSurface,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    if (endTime != null) ...[
                      const SizedBox(height: 2),
                      Text(
                        endTime!,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: colors.onSurfaceVariant,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(width: 12),
            SizedBox(
              width: 20,
              child: Stack(
                alignment: Alignment.topCenter,
                children: [
                  if (!isFirst)
                    Positioned(
                      top: 0,
                      bottom: null,
                      height: 12,
                      child: Container(
                        width: 2,
                        color: colors.outlineVariant.withValues(alpha: 0.45),
                      ),
                    ),
                  if (!isLast)
                    Positioned(
                      top: 12,
                      bottom: 0,
                      child: Container(
                        width: 2,
                        color: colors.outlineVariant.withValues(alpha: 0.45),
                      ),
                    ),
                  Positioned(
                    top: 4,
                    child: Container(
                      width: 16,
                      height: 16,
                      decoration: BoxDecoration(
                        color: dotColor,
                        shape: BoxShape.circle,
                      ),
                      child: Center(child: dotContent),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(bottom: 12.0),
                child: AppCard(
                  onTap: onTap,
                  courseAccentColor: courseColor,
                  variant: status == TimelineStatus.current
                      ? AppCardVariant.primary
                      : AppCardVariant.surface,
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                          ),
                          if (status == TimelineStatus.current) ...[
                            const SizedBox(width: 8),
                            const StatusChip(
                              label: 'LIVE',
                              showDot: true,
                              tone: StatusTone.safe,
                              padding: EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                      if (room != null || slot != null) ...[
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 6,
                          children: [
                            if (room != null && room!.isNotEmpty)
                              StatusChip(
                                label: room!,
                                icon: Icons.meeting_room_outlined,
                                tone: StatusTone.neutral,
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              ),
                            if (slot != null && slot!.isNotEmpty)
                              StatusChip(
                                label: slot!,
                                tone: StatusTone.neutral,
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
