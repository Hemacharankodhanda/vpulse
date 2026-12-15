import 'package:animations/animations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/common/widgets/rolling_text.dart';
import '../../../../core/common/widgets/stat_chip.dart';
import '../../../../core/theme/app_shape.dart';
import '../../../../core/theme/radii.dart';
import '../../model/timetable_class.dart';
import '../../viewmodel/timetable_viewmodel.dart';

/// Single 1-second clock stream shared by countdown text widgets.
final liveClockProvider = StreamProvider.autoDispose<DateTime>((ref) {
  return Stream<DateTime>.periodic(
    const Duration(seconds: 1),
    (_) => DateTime.now(),
  );
});

enum _HeroPhase { beforeFirst, inClass, inBreak, finished }

/// State-morphing Today/Timetable hero card driven by [liveClockProvider].
class TimetableHeroCard extends ConsumerWidget {
  final Map<String, List<TimetableClass>> weeklyClasses;
  final VoidCallback? onTapCurrentOrNext;

  const TimetableHeroCard({
    super.key,
    required this.weeklyClasses,
    this.onTapCurrentOrNext,
  });

  ({String block, String room}) _roomParts(TimetableClass c) {
    if (c.roomNo.isNotEmpty) {
      return (
        block: c.block.replaceAll(' ALL', '').trim(),
        room: c.roomNo,
      );
    }
    final raw = c.venue.trim();
    if (raw.isEmpty) return (block: '', room: '');
    final idx = raw.indexOf('-');
    if (idx > 0 && idx < raw.length - 1) {
      return (
        block: raw.substring(0, idx).trim(),
        room: raw.substring(idx + 1).trim(),
      );
    }
    return (block: '', room: raw);
  }

  String _formatRoom(TimetableClass c) {
    final parts = _roomParts(c);
    if (parts.block.isNotEmpty && parts.room.isNotEmpty) {
      return '${parts.block} · ${parts.room}';
    }
    return parts.room.isNotEmpty ? parts.room : parts.block;
  }

  String _formatDurationSeconds(int totalSeconds) {
    final clamped = totalSeconds.clamp(0, 86400);
    final h = clamped ~/ 3600;
    final m = (clamped % 3600) ~/ 60;
    final s = clamped % 60;
    if (h > 0) {
      return '${h}h ${m.toString().padLeft(2, '0')}m';
    }
    if (m > 0) {
      return '${m}m ${s.toString().padLeft(2, '0')}s';
    }
    return '${s}s';
  }

  String _formatNextDayClass(DateTime now) {
    final todayIdx = (now.weekday - 1).clamp(0, 6);
    for (int offset = 1; offset <= 7; offset++) {
      final idx = (todayIdx + offset) % 7;
      final dayName = TimetableState.dayNames[idx];
      final classes = List<TimetableClass>.from(weeklyClasses[dayName] ?? [])
        ..sort((a, b) => a.startMinutes.compareTo(b.startMinutes));
      if (classes.isNotEmpty) {
        final shortDay = dayName.substring(0, 3);
        return '$shortDay ${classes.first.startTime}';
      }
    }
    return 'No upcoming classes';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = ref.watch(liveClockProvider).value ?? DateTime.now();
    final todayIndex = (now.weekday - 1).clamp(0, 6);
    final todayName = TimetableState.dayNames[todayIndex];
    final todayClasses = List<TimetableClass>.from(
      weeklyClasses[todayName] ?? const [],
    )..sort((a, b) => a.startMinutes.compareTo(b.startMinutes));

    final currentSec = now.hour * 3600 + now.minute * 60 + now.second;
    final currentMin = now.hour * 60 + now.minute;

    TimetableClass? ongoing;
    TimetableClass? nextClass;
    TimetableClass? lastCompleted;
    int completedCount = 0;

    for (final c in todayClasses) {
      if (c.isOngoingAt(now, todayName)) {
        ongoing = c;
      } else if (currentMin >= c.endMinutes) {
        completedCount++;
        lastCompleted = c;
      } else if (nextClass == null && currentMin < c.startMinutes) {
        nextClass = c;
      }
    }

    final _HeroPhase phase;
    if (ongoing != null) {
      phase = _HeroPhase.inClass;
    } else if (todayClasses.isEmpty || nextClass == null) {
      phase = _HeroPhase.finished;
    } else if (completedCount == 0) {
      phase = _HeroPhase.beforeFirst;
    } else {
      phase = _HeroPhase.inBreak;
    }

    final disableAnimations =
        MediaQuery.maybeDisableAnimationsOf(context) ?? false;

    final Widget child = switch (phase) {
      _HeroPhase.beforeFirst => _buildBeforeFirst(
          context,
          nextClass!,
          nextClass.startMinutes * 60 - currentSec,
        ),
      _HeroPhase.inClass => _buildInClass(
          context,
          ongoing!,
          now,
          ongoing.endMinutes * 60 - currentSec,
        ),
      _HeroPhase.inBreak => _buildInBreak(
          context,
          nextClass!,
          nextClass.startMinutes * 60 - currentSec,
          lastCompleted != null
              ? ((currentSec - lastCompleted.endMinutes * 60) /
                      ((nextClass.startMinutes - lastCompleted.endMinutes) * 60)
                          .clamp(1, 86400))
                  .clamp(0.0, 1.0)
              : 0.0,
        ),
      _HeroPhase.finished => _buildFinished(
          context,
          completedCount,
          todayClasses.length,
          _formatNextDayClass(now),
        ),
    };

    return RepaintBoundary(
      child: AnimatedSize(
        duration: disableAnimations
            ? Duration.zero
            : const Duration(milliseconds: 280),
        curve: Curves.easeOutCubic,
        alignment: Alignment.topCenter,
        child: AnimatedSwitcher(
          duration: disableAnimations
              ? Duration.zero
              : const Duration(milliseconds: 300),
          transitionBuilder: (child, animation) {
            return FadeThroughTransition(
              animation: animation,
              secondaryAnimation: ReverseAnimation(animation),
              fillColor: Colors.transparent,
              child: child,
            );
          },
          child: KeyedSubtree(
            key: ValueKey<_HeroPhase>(phase),
            child: child,
          ),
        ),
      ),
    );
  }

  Widget _buildBeforeFirst(
    BuildContext context,
    TimetableClass nextClass,
    int secondsUntil,
  ) {
    final colors = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final room = _formatRoom(nextClass);

    return Material(
      color: colors.primaryContainer,
      shape: AppShape.card(),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTapCurrentOrNext,
        customBorder: AppShape.card(),
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  StatChip(
                    label: 'Up next · ${nextClass.startTime}',
                    backgroundColor: colors.primary,
                    foregroundColor: colors.onPrimary,
                  ),
                  const Spacer(),
                  if (room.isNotEmpty)
                    StatChip(
                      label: room,
                      backgroundColor: colors.surface.withValues(alpha: 0.22),
                      foregroundColor: colors.onPrimaryContainer,
                    ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                nextClass.courseName,
                style: textTheme.titleLarge?.copyWith(
                  color: colors.onPrimaryContainer,
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Text(
                    'Starts in ',
                    style: textTheme.bodyMedium?.copyWith(
                      color: colors.onPrimaryContainer.withValues(alpha: 0.85),
                    ),
                  ),
                  TweenAnimationBuilder<double>(
                    tween: Tween<double>(begin: 450.0, end: 700.0),
                    duration:
                        (MediaQuery.maybeDisableAnimationsOf(context) ?? false)
                            ? Duration.zero
                            : const Duration(milliseconds: 280),
                    curve: Curves.easeOutCubic,
                    builder: (context, weight, _) {
                      return RollingText(
                        _formatDurationSeconds(secondsUntil),
                        style: textTheme.titleMedium?.copyWith(
                          color: colors.onPrimaryContainer,
                          fontVariations: [FontVariation('wght', weight)],
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      );
                    },
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildInClass(
    BuildContext context,
    TimetableClass ongoing,
    DateTime now,
    int secondsLeft,
  ) {
    final colors = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final room = _formatRoom(ongoing);
    final minsLeft = (secondsLeft / 60).ceil().clamp(1, 300);

    return Material(
      color: colors.tertiaryContainer,
      shape: AppShape.card(),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTapCurrentOrNext,
        customBorder: AppShape.card(),
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  StatChip(
                    label: 'In class',
                    dotColor: colors.tertiary,
                    backgroundColor: colors.surface.withValues(alpha: 0.24),
                    foregroundColor: colors.onTertiaryContainer,
                  ),
                  const Spacer(),
                  if (room.isNotEmpty)
                    StatChip(
                      label: room,
                      backgroundColor: colors.surface.withValues(alpha: 0.24),
                      foregroundColor: colors.onTertiaryContainer,
                    ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                ongoing.courseName,
                style: textTheme.titleLarge?.copyWith(
                  color: colors.onTertiaryContainer,
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 12),
              ClipRRect(
                borderRadius: AppRadii.pillBorder,
                child: LinearProgressIndicator(
                  value: ongoing.progress(now).clamp(0.0, 1.0),
                  minHeight: 8,
                  color: colors.tertiary,
                  backgroundColor:
                      colors.onTertiaryContainer.withValues(alpha: 0.18),
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Text(
                    'Ends in ',
                    style: textTheme.bodySmall?.copyWith(
                      color: colors.onTertiaryContainer.withValues(alpha: 0.85),
                    ),
                  ),
                  TweenAnimationBuilder<double>(
                    tween: Tween<double>(begin: 450.0, end: 700.0),
                    duration:
                        (MediaQuery.maybeDisableAnimationsOf(context) ?? false)
                            ? Duration.zero
                            : const Duration(milliseconds: 280),
                    curve: Curves.easeOutCubic,
                    builder: (context, weight, _) {
                      return RollingText(
                        '$minsLeft min',
                        style: textTheme.titleSmall?.copyWith(
                          color: colors.onTertiaryContainer,
                          fontVariations: [FontVariation('wght', weight)],
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      );
                    },
                  ),
                  const Spacer(),
                  RollingText(
                    _formatDurationSeconds(secondsLeft),
                    style: textTheme.bodySmall?.copyWith(
                      color: colors.onTertiaryContainer.withValues(alpha: 0.85),
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildInBreak(
    BuildContext context,
    TimetableClass nextClass,
    int secondsUntil,
    double elapsedFraction,
  ) {
    final colors = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final room = _formatRoom(nextClass);

    return Material(
      color: colors.surfaceContainerHigh,
      shape: AppShape.card(),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTapCurrentOrNext,
        customBorder: AppShape.card(),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.schedule_outlined,
                    size: 18,
                    color: colors.primary,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          children: [
                            Text(
                              'Free for ',
                              style: textTheme.labelMedium?.copyWith(
                                letterSpacing: 0.2,
                                color: colors.primary,
                              ),
                            ),
                            TweenAnimationBuilder<double>(
                              tween: Tween<double>(begin: 450.0, end: 700.0),
                              duration: (MediaQuery.maybeDisableAnimationsOf(
                                          context) ??
                                      false)
                                  ? Duration.zero
                                  : const Duration(milliseconds: 280),
                              curve: Curves.easeOutCubic,
                              builder: (context, weight, _) {
                                return RollingText(
                                  _formatDurationSeconds(secondsUntil),
                                  style: textTheme.labelMedium?.copyWith(
                                    letterSpacing: 0.2,
                                    color: colors.primary,
                                    fontVariations: [
                                      FontVariation('wght', weight),
                                    ],
                                    fontFeatures: const [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                );
                              },
                            ),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${nextClass.courseName} · ${nextClass.startTime}',
                          style: textTheme.titleSmall?.copyWith(
                            color: colors.onSurface,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  if (room.isNotEmpty) ...[
                    const SizedBox(width: 8),
                    StatChip(label: room),
                  ],
                ],
              ),
              const SizedBox(height: 10),
              ClipRRect(
                borderRadius: AppRadii.pillBorder,
                child: LinearProgressIndicator(
                  value: elapsedFraction,
                  minHeight: 4,
                  backgroundColor: colors.surfaceContainerHighest,
                  valueColor: AlwaysStoppedAnimation<Color>(colors.primary),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFinished(
    BuildContext context,
    int completedCount,
    int totalToday,
    String nextDayText,
  ) {
    final colors = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    final summary = totalToday == 0
        ? 'No classes today'
        : '$completedCount of $totalToday ${totalToday == 1 ? 'class' : 'classes'} completed today';

    return Material(
      color: colors.surfaceContainer,
      shape: AppShape.card(),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: [
            Icon(
              Icons.check_circle_outline_rounded,
              size: 20,
              color: colors.primary,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    summary,
                    style: textTheme.titleSmall?.copyWith(
                      color: colors.onSurface,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Next class: $nextDayText',
                    style: textTheme.bodySmall?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
