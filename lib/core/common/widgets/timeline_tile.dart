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
    final (Color dotColor, Widget dotContent, double opacity) = switch (status) {
      TimelineStatus.past => (
          const Color(0xFF525252),
          const Icon(Icons.check, size: 10, color: Colors.white),
          0.55,
        ),
      TimelineStatus.current => (
          AppTheme.safeGreen,
          Container(
            width: 6,
            height: 6,
            decoration: const BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
            ),
          ),
          1.0,
        ),
      TimelineStatus.upcoming => (
          const Color(0xFF737373),
          const SizedBox.shrink(),
          0.95,
        ),
    };

    return Opacity(
      opacity: opacity,
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Left Time Column
            SizedBox(
              width: 54,
              child: Padding(
                padding: const EdgeInsets.only(top: 2.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      startTime,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFFFAFAFA),
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                    if (endTime != null) ...[
                      const SizedBox(height: 2),
                      Text(
                        endTime!,
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                          color: Color(0xFF737373),
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(width: 12),

            // Rail with Dot and Connecting Line
            SizedBox(
              width: 20,
              child: Stack(
                alignment: Alignment.topCenter,
                children: [
                  // Top line segment
                  if (!isFirst)
                    Positioned(
                      top: 0,
                      bottom: null,
                      height: 12,
                      child: Container(
                        width: 2,
                        color: const Color(0xFF262626),
                      ),
                    ),
                  // Bottom line segment
                  if (!isLast)
                    Positioned(
                      top: 12,
                      bottom: 0,
                      child: Container(
                        width: 2,
                        color: const Color(0xFF262626),
                      ),
                    ),
                  // The Rail Dot
                  Positioned(
                    top: 4,
                    child: Container(
                      width: 16,
                      height: 16,
                      decoration: BoxDecoration(
                        color: dotColor,
                        shape: BoxShape.circle,
                        boxShadow: status == TimelineStatus.current
                            ? [
                                BoxShadow(
                                  color: AppTheme.safeGreen.withValues(alpha: 0.45),
                                  blurRadius: 8,
                                  spreadRadius: 2,
                                ),
                              ]
                            : null,
                      ),
                      child: Center(child: dotContent),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),

            // Class Card on Right
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(bottom: 12.0),
                child: AppCard(
                  onTap: onTap,
                  courseAccentColor: courseColor,
                  variant: status == TimelineStatus.current
                      ? AppCardVariant.elevated
                      : AppCardVariant.surface,
                  glowColor: status == TimelineStatus.current ? AppTheme.safeGreen : null,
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
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: Color(0xFFFAFAFA),
                              ),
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
                        style: const TextStyle(
                          fontSize: 12,
                          color: Color(0xFFA3A3A3),
                        ),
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
