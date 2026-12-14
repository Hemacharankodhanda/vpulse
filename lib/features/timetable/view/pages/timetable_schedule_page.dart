import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/common/widgets/app_card.dart';
import '../../../../core/common/widgets/app_empty_state.dart';
import '../../../../core/common/widgets/error_panel.dart';
import '../../../../core/common/widgets/liquid_glass.dart';
import '../../../../core/common/widgets/pixel_loading.dart';
import '../../../../core/common/widgets/pixel_shapes.dart';
import '../../../../core/common/widgets/pressable_scale.dart';
import '../../../../core/common/widgets/rounded_pill.dart';
import '../../../../core/common/widgets/shimmer_skeleton.dart';
import '../../../../core/common/widgets/stat_chip.dart';
import '../../../../core/common/widgets/stat_ring.dart';
import '../../../../core/errors/failure.dart';
import '../../../../core/theme/radii.dart';
import '../../../../core/theme/spacing.dart';
import '../../../../core/theme/status_colors.dart';
import '../../../../core/theme/tokens.dart';
import '../../../attendance/model/attendance_item.dart';
import '../../../dashboard/viewmodel/dashboard_viewmodel.dart';
import '../../../profile/view/pages/profile_page.dart';
import '../../model/timetable_class.dart';
import '../../viewmodel/timetable_viewmodel.dart';

class TimetableSchedulePage extends ConsumerStatefulWidget {
  const TimetableSchedulePage({super.key});

  @override
  ConsumerState<TimetableSchedulePage> createState() =>
      _TimetableSchedulePageState();
}

class _TimetableSchedulePageState extends ConsumerState<TimetableSchedulePage> {
  late final PageController _pageController;
  final Set<int> _animatedDays = <int>{};

  @override
  void initState() {
    super.initState();
    final initialIndex = ref.read(timetableProvider).selectedDayIndex;
    _pageController = PageController(initialPage: initialIndex);
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _onDayTapped(int index) {
    if (ref.read(timetableProvider).selectedDayIndex == index) return;
    HapticFeedback.selectionClick();
    ref.read(timetableProvider.notifier).selectDay(index);
    final disableAnimations =
        MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (disableAnimations) {
      _pageController.jumpToPage(index);
    } else {
      _pageController.animateToPage(
        index,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOutCubic,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(timetableProvider);
    final dashboardState = ref.watch(dashboardViewModelProvider);
    final now = DateTime.now();
    final isLoading = dashboardState.isLoading && state.weeklyClasses.isEmpty;
    final colors = context.colors;
    final theme = Theme.of(context);
    final disableAnimations =
        MediaQuery.maybeDisableAnimationsOf(context) ?? false;

    ref.listen<TimetableState>(timetableProvider, (previous, next) {
      if (previous?.selectedDayIndex != next.selectedDayIndex) {
        if (_pageController.hasClients &&
            _pageController.page?.round() != next.selectedDayIndex) {
          if (disableAnimations) {
            _pageController.jumpToPage(next.selectedDayIndex);
          } else {
            _pageController.animateToPage(
              next.selectedDayIndex,
              duration: const Duration(milliseconds: 250),
              curve: Curves.easeOutCubic,
            );
          }
        }
      }
    });

    return Scaffold(
      backgroundColor: context.canvasColor,
      body: SafeArea(
        bottom: false,
        child: NestedScrollView(
          headerSliverBuilder: (context, innerBoxIsScrolled) {
            return [
              SliverOverlapAbsorber(
                handle: NestedScrollView.sliverOverlapAbsorberHandleFor(context),
                sliver: SliverAppBar(
                  pinned: true,
                  expandedHeight: 112,
                  toolbarHeight: 60,
                  automaticallyImplyLeading: false,
                  backgroundColor: context.canvasColor,
                  surfaceTintColor: Colors.transparent,
                  elevation: 0,
                  scrolledUnderElevation: 0,
                  flexibleSpace: LayoutBuilder(
                    builder: (context, constraints) {
                      const minExtent = 60.0;
                      const maxExtent = 112.0;
                      final collapseT =
                          ((maxExtent - constraints.maxHeight) /
                                  (maxExtent - minExtent))
                              .clamp(0.0, 1.0);
                      final overlineOpacity =
                          (1.0 - collapseT * 2.2).clamp(0.0, 1.0);

                      final expandedStyle =
                          (theme.textTheme.headlineLarge ?? context.pageTitle)
                              .copyWith(
                        color: colors.onSurface,
                        fontWeight: FontWeight.w500,
                      );
                      final collapsedStyle =
                          (theme.textTheme.titleLarge ?? context.pageTitle)
                              .copyWith(
                        color: colors.onSurface,
                        fontWeight: FontWeight.w500,
                      );
                      final titleStyle = TextStyle.lerp(
                            expandedStyle,
                            collapsedStyle,
                            collapseT,
                          ) ??
                          expandedStyle;

                      return Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.gutter,
                        ),
                        child: Stack(
                          children: [
                            Positioned(
                              left: 0,
                              right: 108,
                              bottom: 12,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  if (overlineOpacity > 0.02)
                                    Opacity(
                                      opacity: overlineOpacity,
                                      child: Padding(
                                        padding:
                                            const EdgeInsets.only(bottom: 4),
                                        child: Text(
                                          'ACADEMIC SCHEDULE',
                                          style: (theme.textTheme.labelMedium ??
                                                  context.eyebrow)
                                              .copyWith(
                                            letterSpacing: 1.2,
                                            color: colors.onSurfaceVariant,
                                          ),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                    ),
                                  Text(
                                    'Timetable',
                                    style: titleStyle,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ],
                              ),
                            ),
                            Positioned(
                              right: 0,
                              top: 6,
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  RoundedIconButton(
                                    icon: Icons.refresh_rounded,
                                    tooltip: 'Refresh timetable',
                                    onTap: () => ref
                                        .read(
                                            dashboardViewModelProvider.notifier)
                                        .refresh(),
                                  ),
                                  if (dashboardState
                                      case AsyncData(:final value)) ...[
                                    const SizedBox(width: 4),
                                    PressableScale(
                                      onTap: () {
                                        Navigator.of(context).push(
                                          MaterialPageRoute<void>(
                                            builder: (_) =>
                                                ProfilePage(data: value),
                                          ),
                                        );
                                      },
                                      child: ConstrainedBox(
                                        constraints: const BoxConstraints(
                                          minWidth: 48,
                                          minHeight: 48,
                                        ),
                                        child: Center(
                                          child: PixelShapeBadge(
                                            kind: PixelShapeKind.clover4,
                                            size: 40,
                                            backgroundColor:
                                                colors.primaryContainer,
                                            icon: Icons.person_outline_rounded,
                                            iconSize: 20,
                                            iconColor:
                                                colors.onPrimaryContainer,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _WeekDateStrip(
                        now: now,
                        selectedDayIndex: state.selectedDayIndex,
                        weeklyClasses: state.weeklyClasses,
                        onDayTapped: _onDayTapped,
                      ),
                      const SizedBox(height: 12),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(
                          AppSpacing.gutter,
                          2,
                          AppSpacing.gutter,
                          10,
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            RoundedEyebrow(state.currentDayName.toUpperCase()),
                            StatChip(
                              label: _daySummaryText(state.currentDayClasses),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ];
          },
          body: isLoading
              ? ListView.builder(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.gutter,
                    12,
                    AppSpacing.gutter,
                    28,
                  ),
                  itemCount: 4,
                  itemBuilder: (_, index) => const Padding(
                    padding: EdgeInsets.symmetric(vertical: 6.0),
                    child: ShimmerSkeleton(
                      height: 82,
                      borderRadius: AppRadii.cardBorder,
                    ),
                  ),
                )
              : (dashboardState is AsyncError && state.weeklyClasses.isEmpty)
                  ? PixelRefreshIndicator(
                      onRefresh: () => ref
                          .read(dashboardViewModelProvider.notifier)
                          .refresh(),
                      color: colors.primary,
                      backgroundColor: context.surfaceColor,
                      child: SingleChildScrollView(
                        physics: const AlwaysScrollableScrollPhysics(
                          parent: BouncingScrollPhysics(),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(
                            AppSpacing.gutter,
                            16,
                            AppSpacing.gutter,
                            32,
                          ),
                          child: ErrorPanel(
                            failure: dashboardState.error is Failure
                                ? dashboardState.error as Failure
                                : UnexpectedFailure(
                                    dashboardState.error.toString()),
                            onRetry: () => ref
                                .read(dashboardViewModelProvider.notifier)
                                .refresh(),
                          ),
                        ),
                      ),
                    )
                  : PageView.builder(
                      controller: _pageController,
                      physics: const AlwaysScrollableScrollPhysics(
                        parent: BouncingScrollPhysics(),
                      ),
                      itemCount: TimetableState.dayNames.length,
                      onPageChanged: (index) {
                        if (ref.read(timetableProvider).selectedDayIndex !=
                            index) {
                          HapticFeedback.selectionClick();
                          ref
                              .read(timetableProvider.notifier)
                              .selectDay(index);
                        }
                      },
                      itemBuilder: (context, dayIndex) {
                        final dayName = TimetableState.dayNames[dayIndex];
                        final dayClasses = List<TimetableClass>.from(
                            state.weeklyClasses[dayName] ?? [])
                          ..sort((a, b) =>
                              a.startMinutes.compareTo(b.startMinutes));

                        final bool shouldAnimate = !disableAnimations &&
                            !_animatedDays.contains(dayIndex) &&
                            dayClasses.isNotEmpty;
                        if (shouldAnimate) {
                          WidgetsBinding.instance.addPostFrameCallback((_) {
                            _animatedDays.add(dayIndex);
                          });
                        }

                        final attendanceList = switch (dashboardState) {
                          AsyncData(:final value) => value.attendance,
                          _ => const <AttendanceItem>[],
                        };

                        return RepaintBoundary(
                          child: PixelRefreshIndicator(
                            onRefresh: () => ref
                                .read(dashboardViewModelProvider.notifier)
                                .refresh(),
                            color: colors.primary,
                            backgroundColor: context.surfaceColor,
                            child: _TimetableDayList(
                              dayIndex: dayIndex,
                              dayClasses: dayClasses,
                              attendanceList: attendanceList,
                              now: now,
                              shouldAnimate: shouldAnimate,
                              onClassTap: (c, attendance, isOngoing) =>
                                  _showClassDetailSheet(
                                context,
                                c,
                                attendance,
                                isOngoing: isOngoing,
                                now: now,
                              ),
                            ),
                          ),
                        );
                      },
                    ),
        ),
      ),
    );
  }

  String _daySummaryText(List<TimetableClass> classes) {
    if (classes.isEmpty) return '0 classes';
    final sorted = List<TimetableClass>.from(classes)
      ..sort((a, b) => a.startMinutes.compareTo(b.startMinutes));
    final count = sorted.length;
    final label = count == 1 ? '1 class' : '$count classes';
    return '$label · ${sorted.first.startTime}–${sorted.last.endTime}';
  }

  void _showClassDetailSheet(
    BuildContext context,
    TimetableClass c,
    AttendanceItem? attendance, {
    required bool isOngoing,
    required DateTime now,
  }) {
    unawaited(HapticFeedback.selectionClick());
    final colors = context.colors;
    final status = context.statusColors;
    final durationMins = c.durationMinutes;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => LiquidGlassSheet(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                StatChip(
                  label: [
                    if (c.courseCode.isNotEmpty) c.courseCode,
                    c.isLab ? 'LAB' : 'THEORY',
                    if (c.credits.isNotEmpty) '${c.credits} cr',
                  ].join(' · '),
                  tone: c.isLab ? StatChipTone.tertiary : StatChipTone.secondary,
                ),
                const Spacer(),
                if (isOngoing)
                  StatChip.primary(
                    label: 'LIVE NOW',
                    dotColor: colors.primary,
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              c.courseName,
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 14),
            if (isOngoing) ...[
              ClipRRect(
                borderRadius: AppRadii.pillBorder,
                child: LinearProgressIndicator(
                  value: c.progress(now).clamp(0.0, 1.0),
                  minHeight: 6,
                  color: colors.primary,
                  backgroundColor: colors.secondaryContainer,
                ),
              ),
              const SizedBox(height: 16),
            ],
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: context.surfaceWellColor,
                borderRadius: AppRadii.cardBorder,
              ),
              child: Column(
                children: [
                  _ClassDetailRow(
                    icon: Icons.schedule_rounded,
                    label: 'Time',
                    value: '${c.startTime} – ${c.endTime} (${durationMins}m)',
                  ),
                  if (c.venue.isNotEmpty || c.roomNo.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    _ClassDetailRow(
                      icon: Icons.location_on_outlined,
                      label: 'Venue',
                      value: c.venue.isNotEmpty
                          ? c.venue
                          : [
                              if (c.roomNo.isNotEmpty) c.roomNo,
                              if (c.block.isNotEmpty) c.block,
                            ].join(' · '),
                    ),
                  ],
                  if (c.faculty.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    _ClassDetailRow(
                      icon: Icons.person_outline_rounded,
                      label: 'Faculty',
                      value: c.faculty,
                    ),
                  ],
                  if (c.slot.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    _ClassDetailRow(
                      icon: Icons.grid_view_rounded,
                      label: 'Slot',
                      value: c.courseType.isNotEmpty
                          ? '${c.slot} (${c.courseType})'
                          : c.slot,
                    ),
                  ],
                ],
              ),
            ),
            if (attendance != null) ...[
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: attendance.attendancePercentage >= 75
                      ? status.healthyContainer
                      : colors.errorContainer,
                  borderRadius: AppRadii.cardBorder,
                ),
                child: Row(
                  children: [
                    StatRing(
                      progress: (attendance.attendancePercentage / 100.0)
                          .clamp(0.0, 1.0),
                      size: 32,
                      strokeWidth: 3.0,
                      color: attendance.attendancePercentage >= 75
                          ? status.healthy
                          : colors.error,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Attendance · ${attendance.attendancePercentage.toStringAsFixed(1)}% (${attendance.attendedClasses}/${attendance.totalClasses})',
                            style: context.rowTitle.copyWith(
                              fontSize: 13.5,
                              color: attendance.attendancePercentage >= 75
                                  ? status.onHealthyContainer
                                  : colors.onErrorContainer,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            attendance.attendancePercentage >= 75
                                ? 'Can skip ${attendance.marginToBunk()} more ${attendance.marginToBunk() == 1 ? 'class' : 'classes'}'
                                : 'Attend ${attendance.classesNeededToReach()} more to reach 75%',
                            style: context.meta.copyWith(
                              color: (attendance.attendancePercentage >= 75
                                      ? status.onHealthyContainer
                                      : colors.onErrorContainer)
                                  .withValues(alpha: 0.85),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _WeekDateStrip extends StatelessWidget {
  final DateTime now;
  final int selectedDayIndex;
  final Map<String, List<TimetableClass>> weeklyClasses;
  final ValueChanged<int> onDayTapped;

  const _WeekDateStrip({
    required this.now,
    required this.selectedDayIndex,
    required this.weeklyClasses,
    required this.onDayTapped,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final theme = Theme.of(context);
    final disableAnimations =
        MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final currentMonday = now.subtract(Duration(days: now.weekday - 1));

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.gutter),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
        decoration: BoxDecoration(
          color: context.surfaceColor,
          borderRadius: BorderRadius.circular(32),
        ),
        child: Row(
          children: [
            for (int index = 0; index < TimetableState.dayNames.length; index++)
              Expanded(
                child: Builder(
                  builder: (context) {
                    final dayName = TimetableState.dayNames[index];
                    final dayDate = currentMonday.add(Duration(days: index));
                    final isToday = now.day == dayDate.day &&
                        now.month == dayDate.month &&
                        now.year == dayDate.year;
                    final isSelected = selectedDayIndex == index;
                    final classCount =
                        (weeklyClasses[dayName] ?? const []).length;
                    final shortDay = dayName.substring(0, 3);

                    final labelColor = isSelected
                        ? colors.onPrimaryContainer
                        : isToday
                            ? colors.primary
                            : colors.onSurfaceVariant;
                    final numColor = isSelected
                        ? colors.onPrimaryContainer
                        : isToday
                            ? colors.primary
                            : colors.onSurface;

                    return GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => onDayTapped(index),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 54),
                        child: Center(
                          child: AnimatedContainer(
                            duration: disableAnimations
                                ? Duration.zero
                                : const Duration(milliseconds: 200),
                            curve: Curves.easeOutCubic,
                            width: 46,
                            height: 54,
                            decoration: !isSelected && isToday
                                ? BoxDecoration(
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: colors.primary,
                                      width: 1.5,
                                    ),
                                  )
                                : null,
                            child: CustomPaint(
                              painter: isSelected
                                  ? _ScallopCirclePainter(
                                      color: colors.primaryContainer,
                                      rotation: 0.0,
                                    )
                                  : null,
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    shortDay,
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      fontSize: 10,
                                      height: 1.05,
                                      fontWeight: isSelected || isToday
                                          ? FontWeight.w600
                                          : FontWeight.w400,
                                      color: labelColor,
                                    ),
                                  ),
                                  const SizedBox(height: 1),
                                  Text(
                                    '${dayDate.day}',
                                    style: theme.textTheme.titleSmall?.copyWith(
                                      fontSize: 14,
                                      height: 1.1,
                                      fontWeight: FontWeight.w600,
                                      color: numColor,
                                      fontFeatures: const [
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
                                  ),
                                  if (classCount > 0) ...[
                                    const SizedBox(height: 3),
                                    FittedBox(
                                      fit: BoxFit.scaleDown,
                                      child: Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.center,
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          for (int d = 0; d < classCount; d++)
                                            Container(
                                              width: 3.0,
                                              height: 3.0,
                                              margin:
                                                  const EdgeInsets.symmetric(
                                                horizontal: 0.8,
                                              ),
                                              decoration: BoxDecoration(
                                                color: colors.onSurfaceVariant,
                                                shape: BoxShape.circle,
                                              ),
                                            ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ),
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
  }
}

class _TimetableDayList extends StatelessWidget {
  final int dayIndex;
  final List<TimetableClass> dayClasses;
  final List<AttendanceItem> attendanceList;
  final DateTime now;
  final bool shouldAnimate;
  final void Function(
    TimetableClass c,
    AttendanceItem? attendance,
    bool isOngoing,
  ) onClassTap;

  const _TimetableDayList({
    required this.dayIndex,
    required this.dayClasses,
    required this.attendanceList,
    required this.now,
    required this.shouldAnimate,
    required this.onClassTap,
  });

  AttendanceItem? _matchAttendance(TimetableClass c) {
    final code = c.courseCode.trim().toUpperCase();
    if (code.isEmpty) return null;
    for (final a in attendanceList) {
      if (a.courseCode.trim().toUpperCase() == code && a.isLab == c.isLab) {
        return a;
      }
    }
    for (final a in attendanceList) {
      if (a.courseCode.trim().toUpperCase() == code) {
        return a;
      }
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final overlapHandle =
        NestedScrollView.sliverOverlapAbsorberHandleFor(context);

    if (dayClasses.isEmpty) {
      return CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(
          parent: BouncingScrollPhysics(),
        ),
        slivers: [
          SliverOverlapInjector(handle: overlapHandle),
          const SliverPadding(
            padding: EdgeInsets.fromLTRB(
              AppSpacing.gutter,
              24,
              AppSpacing.gutter,
              32,
            ),
            sliver: SliverToBoxAdapter(
              child: AppEmptyState(
                icon: Icons.event_available_outlined,
                title: 'No classes scheduled',
                description:
                    'Enjoy your free day! No instructional lectures scheduled.',
              ),
            ),
          ),
        ],
      );
    }

    final todayIndex = (now.weekday - 1).clamp(0, 6);
    final todayName = TimetableState.dayNames[todayIndex];
    final isTodayTab = dayIndex == todayIndex;
    final currentMinutes = now.hour * 60 + now.minute;

    int? nextClassIndex;
    if (isTodayTab) {
      for (int i = 0; i < dayClasses.length; i++) {
        final item = dayClasses[i];
        final isOngoing = item.isOngoingAt(now, todayName);
        final isUpcoming = item.startMinutes > currentMinutes;
        if (!isOngoing && isUpcoming) {
          nextClassIndex = i;
          break;
        }
      }
    }

    return CustomScrollView(
      physics: const AlwaysScrollableScrollPhysics(
        parent: BouncingScrollPhysics(),
      ),
      slivers: [
        SliverOverlapInjector(handle: overlapHandle),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.gutter,
            10,
            AppSpacing.gutter,
            32,
          ),
          sliver: SliverList.builder(
            itemCount: dayClasses.length,
            itemBuilder: (context, index) {
              final c = dayClasses[index];
              final isOngoing = isTodayTab && c.isOngoingAt(now, todayName);
              final isPast = (dayIndex < todayIndex) ||
                  (isTodayTab && currentMinutes >= c.endMinutes && !isOngoing);
              final isNext = nextClassIndex == index;
              final attendance = _matchAttendance(c);

              final nextClass =
                  index + 1 < dayClasses.length ? dayClasses[index + 1] : null;
              final gapMins =
                  nextClass != null ? nextClass.startMinutes - c.endMinutes : 0;
              final showGap = gapMins >= 15;
              final isInGapNow = isTodayTab &&
                  showGap &&
                  currentMinutes >= c.endMinutes &&
                  currentMinutes < nextClass!.startMinutes;

              Widget cardWidget = _TimetableClassCard(
                item: c,
                isOngoing: isOngoing,
                isNext: isNext,
                isPast: isPast,
                now: now,
                currentMinutes: currentMinutes,
                onTap: () => onClassTap(c, attendance, isOngoing),
              );

              if (shouldAnimate) {
                cardWidget = cardWidget
                    .animate(
                      delay: Duration(milliseconds: 30 * index),
                    )
                    .fadeIn(
                      duration: const Duration(milliseconds: 240),
                      curve: Curves.easeOutCubic,
                    )
                    .moveY(
                      begin: 8,
                      end: 0,
                      duration: const Duration(milliseconds: 240),
                      curve: Curves.easeOutCubic,
                    );
              }

              return RepaintBoundary(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    cardWidget,
                    if (showGap)
                      _TimetableGapRow(
                        nextStartTime: nextClass!.startTime,
                        gapMinutes: gapMins,
                        isNow: isInGapNow,
                        remainingMinutes: isInGapNow
                            ? nextClass.startMinutes - currentMinutes
                            : gapMins,
                        isPast: (dayIndex < todayIndex) ||
                            (isTodayTab &&
                                currentMinutes >= nextClass.startMinutes),
                      )
                    else if (index + 1 < dayClasses.length)
                      const SizedBox(height: 10),
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _TimetableClassCard extends StatelessWidget {
  final TimetableClass item;
  final bool isOngoing;
  final bool isNext;
  final bool isPast;
  final DateTime now;
  final int currentMinutes;
  final VoidCallback onTap;

  const _TimetableClassCard({
    required this.item,
    required this.isOngoing,
    required this.isNext,
    required this.isPast,
    required this.now,
    required this.currentMinutes,
    required this.onTap,
  });

  ({String primary, String secondary}) _roomParts() {
    if (item.roomNo.isNotEmpty) {
      return (
        primary: item.roomNo,
        secondary: item.block.replaceAll(' ALL', '').trim(),
      );
    }
    final raw = item.venue.trim();
    if (raw.isEmpty) return (primary: '', secondary: '');
    final idx = raw.indexOf('-');
    if (idx > 0 && idx < raw.length - 1) {
      return (
        primary: raw.substring(idx + 1).trim(),
        secondary: raw.substring(0, idx).trim(),
      );
    }
    return (primary: raw, secondary: '');
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final theme = Theme.of(context);
    final room = _roomParts();
    final courseAccent = CourseColors.forCourse(item.courseCode, colors);
    final remainingMinutes = (item.endMinutes - currentMinutes).clamp(0, 300);

    final titleColor =
        isOngoing ? colors.onPrimaryContainer : colors.onSurface;
    final metaColor = isOngoing
        ? colors.onPrimaryContainer.withValues(alpha: 0.85)
        : colors.onSurfaceVariant;

    Widget card = AppCard(
      onTap: onTap,
      variant: isOngoing ? AppCardVariant.primary : AppCardVariant.surface,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              // Leading time column
              SizedBox(
                width: 48,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      item.startTime,
                      style: theme.textTheme.titleSmall?.copyWith(
                        color: titleColor,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                      maxLines: 1,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      item.endTime,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: metaColor,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                      maxLines: 1,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),

              // Small 8dp tonal dot derived from ColorScheme
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color: isOngoing ? colors.primary : courseAccent,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 12),

              // Center: course code + state chip above course title (max 2 lines)
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (item.courseCode.isNotEmpty || isOngoing || isNext) ...[
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          if (item.courseCode.isNotEmpty)
                            Text(
                              item.courseCode,
                              style: theme.textTheme.labelMedium?.copyWith(
                                letterSpacing: 0.6,
                                color: metaColor,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          if (isOngoing)
                            Text(
                              'Ends in $remainingMinutes min',
                              style: theme.textTheme.labelMedium?.copyWith(
                                letterSpacing: 0.2,
                                color: colors.onPrimaryContainer,
                                fontWeight: FontWeight.w700,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            )
                          else if (isNext)
                            const StatChip.tertiary(
                              label: 'Up next',
                              padding: EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 2,
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 4),
                    ],
                    Text(
                      item.courseName,
                      style: theme.textTheme.titleMedium?.copyWith(
                        color: titleColor,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),

              if (room.primary.isNotEmpty) ...[
                const SizedBox(width: 10),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: ShapeDecoration(
                    color: isOngoing
                        ? colors.surface.withValues(alpha: 0.22)
                        : colors.surfaceContainerHighest,
                    shape: const StadiumBorder(),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (room.secondary.isNotEmpty) ...[
                        Text(
                          room.secondary,
                          style: theme.textTheme.labelMedium?.copyWith(
                            letterSpacing: 0.3,
                            color: isOngoing
                                ? colors.onPrimaryContainer
                                : colors.onSurfaceVariant,
                          ),
                        ),
                        Text(
                          ' · ',
                          style: theme.textTheme.labelMedium?.copyWith(
                            letterSpacing: 0,
                            color: isOngoing
                                ? colors.onPrimaryContainer
                                : colors.onSurfaceVariant,
                          ),
                        ),
                      ],
                      Text(
                        room.primary,
                        style: theme.textTheme.labelMedium?.copyWith(
                          letterSpacing: 0.3,
                          color: isOngoing
                              ? colors.onPrimaryContainer
                              : colors.onSurface,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
          if (isOngoing) ...[
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: AppRadii.pillBorder,
              child: LinearProgressIndicator(
                value: item.progress(now).clamp(0.0, 1.0),
                minHeight: 4,
                color: colors.primary,
                backgroundColor:
                    colors.onPrimaryContainer.withValues(alpha: 0.18),
              ),
            ),
          ],
        ],
      ),
    );

    if (isPast) {
      card = Opacity(opacity: 0.6, child: card);
    }

    return card;
  }
}

class _TimetableGapRow extends StatelessWidget {
  final String nextStartTime;
  final int gapMinutes;
  final bool isNow;
  final int remainingMinutes;
  final bool isPast;

  const _TimetableGapRow({
    required this.nextStartTime,
    required this.gapMinutes,
    required this.isNow,
    required this.remainingMinutes,
    required this.isPast,
  });

  String _formatDuration(int mins) {
    final h = mins ~/ 60;
    final m = mins % 60;
    if (h > 0 && m > 0) return '${h}h ${m}m';
    if (h > 0) return '${h}h';
    return '${m}m';
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final theme = Theme.of(context);
    final textColor =
        isNow ? colors.primary : colors.onSurfaceVariant;
    final label = isNow
        ? 'Free until $nextStartTime · ${_formatDuration(remainingMinutes)} left'
        : 'Free until $nextStartTime · ${_formatDuration(gapMinutes)}';

    final row = Padding(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.schedule_outlined,
            size: 14,
            color: textColor,
          ),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              label,
              style: theme.textTheme.bodySmall?.copyWith(
                color: textColor,
                fontWeight: isNow ? FontWeight.w600 : FontWeight.w400,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );

    if (isPast) {
      return Opacity(opacity: 0.6, child: row);
    }
    return row;
  }
}

class _ScallopCirclePainter extends CustomPainter {
  final Color color;
  final double rotation;

  const _ScallopCirclePainter({
    required this.color,
    required this.rotation,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final path = PixelShapePath.build(
      PixelShapeKind.scallop12,
      size,
      rotation: rotation,
    );
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.fill
        ..isAntiAlias = true,
    );
  }

  @override
  bool shouldRepaint(covariant _ScallopCirclePainter old) =>
      old.color != color || old.rotation != rotation;
}

class _ClassDetailRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  const _ClassDetailRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Row(
      children: [
        Icon(icon, size: 17, color: colors.primary),
        const SizedBox(width: 10),
        SizedBox(
          width: 64,
          child: Text(label, style: context.meta),
        ),
        Expanded(
          child: Text(
            value,
            style: context.rowTitle.copyWith(fontSize: 13.5),
            textAlign: TextAlign.end,
          ),
        ),
      ],
    );
  }
}
