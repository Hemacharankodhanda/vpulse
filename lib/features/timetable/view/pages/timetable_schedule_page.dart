import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/common/widgets/app_empty_state.dart';
import '../../../../core/common/widgets/error_panel.dart';
import '../../../../core/common/widgets/liquid_glass.dart';
import '../../../../core/common/widgets/pixel_loading.dart';
import '../../../../core/common/widgets/pixel_shapes.dart';
import '../../../../core/common/widgets/pressable_scale.dart';
import '../../../../core/common/widgets/rounded_pill.dart';
import '../../../../core/common/widgets/shimmer_skeleton.dart';
import '../../../../core/common/widgets/stat_ring.dart';
import '../../../../core/common/widgets/status_dot.dart';
import '../../../../core/errors/failure.dart';
import '../../../../core/theme/radii.dart';
import '../../../../core/theme/spacing.dart';
import '../../../../core/theme/status_colors.dart';
import '../../../../core/theme/tokens.dart';
import '../../../attendance/model/attendance_item.dart';
import '../../../auth/view/pages/semester_selection_page.dart';
import '../../../auth/viewmodel/semester_viewmodel.dart';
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
    _pageController.animateToPage(
      index,
      duration: const Duration(milliseconds: 250),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(timetableProvider);
    final dashboardState = ref.watch(dashboardViewModelProvider);
    final currentSemester = ref.watch(selectedSemesterProvider);
    final now = DateTime.now();
    final isLoading = dashboardState.isLoading && state.weeklyClasses.isEmpty;
    final colors = context.colors;

    ref.listen<TimetableState>(timetableProvider, (previous, next) {
      if (previous?.selectedDayIndex != next.selectedDayIndex) {
        if (_pageController.hasClients &&
            _pageController.page?.round() != next.selectedDayIndex) {
          _pageController.animateToPage(
            next.selectedDayIndex,
            duration: const Duration(milliseconds: 250),
            curve: Curves.easeOutCubic,
          );
        }
      }
    });

    return Scaffold(
      backgroundColor: context.canvasColor,
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 1. Header & Semester Picker
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.gutter,
                20,
                AppSpacing.gutter,
                14,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const RoundedEyebrow('ACADEMIC SCHEDULE'),
                  const SizedBox(height: 6),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Flexible(
                        child: Text(
                          'Timetable',
                          style: context.pageTitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          RoundedIconButton(
                            icon: Icons.refresh_rounded,
                            onTap: () => ref
                                .read(dashboardViewModelProvider.notifier)
                                .refresh(),
                          ),
                          const SizedBox(width: 8),
                          RoundedSemesterChip(
                            label: currentSemester?.name ?? 'Semester',
                            onTap: () => SemesterSelectionPage
                                .showAsBottomSheet(context),
                          ),
                          if (dashboardState case AsyncData(:final value)) ...[
                            const SizedBox(width: 8),
                            PressableScale(
                              onTap: () {
                                Navigator.of(context).push(
                                  MaterialPageRoute<void>(
                                    builder: (_) => ProfilePage(data: value),
                                  ),
                                );
                              },
                              child: PixelShapeBadge(
                                kind: PixelShapeKind.clover4,
                                size: 38,
                                backgroundColor: colors.primaryContainer,
                                icon: Icons.person_outline_rounded,
                                iconSize: 19,
                                iconColor: colors.onPrimaryContainer,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ],
              ),
            ),

            // 2. vitap-mate Style 7-Day WeekStrip with Sliding Pill & Class Dots
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.gutter),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                decoration: BoxDecoration(
                  color: context.surfaceWellColor,
                  borderRadius: BorderRadius.circular(32),
                ),
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final count = TimetableState.dayNames.length;
                    final slotWidth = constraints.maxWidth / count;
                    final circleSize = (slotWidth + 4).clamp(48.0, 56.0);
                    final currentMonday =
                        now.subtract(Duration(days: now.weekday - 1));

                    final dayColumnsRow = Row(
                      children: [
                        for (int index = 0; index < count; index++)
                          Builder(
                            builder: (context) {
                              final dayName = TimetableState.dayNames[index];
                              final dayDate =
                                  currentMonday.add(Duration(days: index));
                              final isToday = now.day == dayDate.day &&
                                  now.month == dayDate.month &&
                                  now.year == dayDate.year;
                              final isSelected =
                                  state.selectedDayIndex == index;
                              final classCount =
                                  (state.weeklyClasses[dayName] ?? const [])
                                      .length;
                              final dotCount = classCount.clamp(0, 5);
                              final shortDay = dayName.substring(0, 3);

                              final labelColor = isSelected
                                  ? colors.onPrimary
                                  : isToday
                                      ? colors.primary
                                      : context.textMetaColor;
                              final numColor = isSelected
                                  ? colors.onPrimary
                                  : isToday
                                      ? colors.primary
                                      : context.textPrimaryColor;
                              final dotColor = isSelected
                                  ? colors.onPrimary.withValues(alpha: 0.9)
                                  : context.textMetaColor
                                      .withValues(alpha: 0.65);

                              return SizedBox(
                                width: slotWidth,
                                height: circleSize,
                                child: GestureDetector(
                                  behavior: HitTestBehavior.opaque,
                                  onTap: () => _onDayTapped(index),
                                  child: Center(
                                    child: Container(
                                      width: circleSize - 4,
                                      height: circleSize - 4,
                                      decoration: isToday && !isSelected
                                          ? BoxDecoration(
                                              shape: BoxShape.circle,
                                              border: Border.all(
                                                color: colors.primary
                                                    .withValues(alpha: 0.65),
                                                width: 1.5,
                                              ),
                                            )
                                          : null,
                                      child: Column(
                                        mainAxisAlignment:
                                            MainAxisAlignment.center,
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Text(
                                            shortDay,
                                            style: context.meta.copyWith(
                                              fontSize: 9.5,
                                              height: 1.05,
                                              fontWeight: isSelected || isToday
                                                  ? FontWeight.w700
                                                  : FontWeight.w500,
                                              color: labelColor,
                                            ),
                                          ),
                                          const SizedBox(height: 1),
                                          Text(
                                            '${dayDate.day}',
                                            style: TextStyle(
                                              fontFamily:
                                                  context.rowTitle.fontFamily,
                                              fontSize: 13.5,
                                              height: 1.05,
                                              fontWeight: FontWeight.w700,
                                              color: numColor,
                                              fontFeatures: const [
                                                FontFeature.tabularFigures(),
                                              ],
                                            ),
                                          ),
                                          const SizedBox(height: 2.5),
                                          SizedBox(
                                            height: 3.5,
                                            child: dotCount == 0
                                                ? null
                                                : Row(
                                                    mainAxisAlignment:
                                                        MainAxisAlignment
                                                            .center,
                                                    mainAxisSize:
                                                        MainAxisSize.min,
                                                    children: [
                                                      for (int d = 0;
                                                          d < dotCount;
                                                          d++)
                                                        Container(
                                                          width: 3.0,
                                                          height: 3.0,
                                                          margin:
                                                              const EdgeInsets
                                                                  .symmetric(
                                                            horizontal: 0.8,
                                                          ),
                                                          decoration:
                                                              BoxDecoration(
                                                            color: dotColor,
                                                            shape:
                                                                BoxShape.circle,
                                                          ),
                                                        ),
                                                    ],
                                                  ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                      ],
                    );

                    return AnimatedBuilder(
                      animation: _pageController,
                      child: dayColumnsRow,
                      builder: (context, child) {
                        final double currentPage = (_pageController.hasClients &&
                                _pageController.position.hasContentDimensions)
                            ? (_pageController.page ??
                                    state.selectedDayIndex.toDouble())
                                .clamp(0.0, (count - 1).toDouble())
                            : state.selectedDayIndex
                                .toDouble()
                                .clamp(0.0, (count - 1).toDouble());
                        final left = currentPage * slotWidth +
                            (slotWidth - circleSize) / 2;

                        return Stack(
                          clipBehavior: Clip.none,
                          alignment: Alignment.centerLeft,
                          children: [
                            Positioned(
                              left: left,
                              top: 0,
                              bottom: 0,
                              width: circleSize,
                              child: SizedBox(
                                width: circleSize,
                                height: circleSize,
                                child: CustomPaint(
                                  painter: _ScallopCirclePainter(
                                    color: colors.primary,
                                    rotation: currentPage * (math.pi / 2),
                                  ),
                                ),
                              ),
                            ),
                            child!,
                          ],
                        );
                      },
                    );
                  },
                ),
              ),
            ),

            const SizedBox(height: 10),

            // 3. Day Summary
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.gutter,
                6,
                AppSpacing.gutter,
                10,
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  RoundedEyebrow(state.currentDayName.toUpperCase()),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: context.surfaceWellColor,
                      borderRadius: AppRadii.pillBorder,
                    ),
                    child: Text(
                      _daySummaryText(state.currentDayClasses),
                      style: context.meta,
                    ),
                  ),
                ],
              ),
            ),

            // 4. Swipeable Day Timetable
            Expanded(
              child: RefreshIndicator(
                onRefresh: () =>
                    ref.read(dashboardViewModelProvider.notifier).refresh(),
                color: colors.primary,
                backgroundColor: context.surfaceColor,
                child: isLoading
                    ? ListView.builder(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.gutter,
                          vertical: 8,
                        ),
                        itemCount: 4,
                        itemBuilder: (_, index) => const Padding(
                          padding: EdgeInsets.symmetric(vertical: 6.0),
                          child: ShimmerSkeleton(
                            height: 78,
                            borderRadius: AppRadii.cardBorder,
                          ),
                        ),
                      )
                    : (dashboardState is AsyncError &&
                            state.weeklyClasses.isEmpty)
                        ? RefreshIndicator(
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
                                  112,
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
                              if (ref
                                      .read(timetableProvider)
                                      .selectedDayIndex !=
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

                              final Widget dayContent;
                              if (dayClasses.isEmpty) {
                                dayContent = const SingleChildScrollView(
                                  physics: AlwaysScrollableScrollPhysics(),
                                  child: Padding(
                                    padding: EdgeInsets.only(
                                      top: 32,
                                      bottom: 112,
                                    ),
                                    child: AppEmptyState(
                                      icon: Icons.event_available_outlined,
                                      title: 'No classes scheduled',
                                      description:
                                          'Enjoy your free day! No instructional lectures scheduled.',
                                    ),
                                  ),
                                );
                              } else {
                                final attendanceList = switch (dashboardState) {
                                  AsyncData(:final value) => value.attendance,
                                  _ => const <AttendanceItem>[],
                                };
                                final todayIndex =
                                    (now.weekday - 1).clamp(0, 6);
                                final todayName =
                                    TimetableState.dayNames[todayIndex];
                                final isTodayTab = dayIndex == todayIndex;
                                final currentMinutes =
                                    now.hour * 60 + now.minute;

                                dayContent = SingleChildScrollView(
                                  physics: const AlwaysScrollableScrollPhysics(
                                    parent: BouncingScrollPhysics(),
                                  ),
                                  padding: const EdgeInsets.fromLTRB(
                                    AppSpacing.gutter,
                                    4,
                                    AppSpacing.gutter,
                                    112,
                                  ),
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      for (int index = 0;
                                          index < dayClasses.length;
                                          index++)
                                        Builder(
                                          builder: (context) {
                                            final c = dayClasses[index];
                                            final isOngoing = isTodayTab &&
                                                c.isOngoingAt(now, todayName);
                                            final isPast = (dayIndex <
                                                    todayIndex) ||
                                                (isTodayTab &&
                                                    currentMinutes >=
                                                        c.endMinutes &&
                                                    !isOngoing);
                                            final attendance = _matchAttendance(
                                              c,
                                              attendanceList,
                                            );
                                            final nextClass = index + 1 <
                                                    dayClasses.length
                                                ? dayClasses[index + 1]
                                                : null;
                                            final gapMins = nextClass != null
                                                ? nextClass.startMinutes -
                                                    c.endMinutes
                                                : 0;
                                            final showGap = gapMins >= 15;
                                            final isInGapNow = isTodayTab &&
                                                showGap &&
                                                currentMinutes >=
                                                    c.endMinutes &&
                                                currentMinutes <
                                                    nextClass!.startMinutes;

                                            return Column(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                IntrinsicHeight(
                                                  child: Row(
                                                    crossAxisAlignment:
                                                        CrossAxisAlignment
                                                            .stretch,
                                                    children: [
                                                      _PeriodRailSegment(
                                                        item: c,
                                                        minuteNow: isTodayTab
                                                            ? currentMinutes
                                                            : null,
                                                        connectTop: index > 0,
                                                        connectBottom: index +
                                                                1 <
                                                            dayClasses.length,
                                                      ),
                                                      const SizedBox(width: 10),
                                                      Expanded(
                                                        child:
                                                            _TimetableAgendaRow(
                                                          item: c,
                                                          index: index,
                                                          total:
                                                              dayClasses.length,
                                                          isTodayTab:
                                                              isTodayTab,
                                                          isOngoing: isOngoing,
                                                          isPast: isPast,
                                                          now: now,
                                                          currentMinutes:
                                                              currentMinutes,
                                                          attendance:
                                                              attendance,
                                                          onTap: () =>
                                                              _showClassDetailSheet(
                                                            context,
                                                            c,
                                                            attendance,
                                                            isOngoing:
                                                                isOngoing,
                                                            now: now,
                                                          ),
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                                if (showGap)
                                                  IntrinsicHeight(
                                                    child: Row(
                                                      crossAxisAlignment:
                                                          CrossAxisAlignment
                                                              .stretch,
                                                      children: [
                                                        _GapRailConnector(
                                                          isNow: isInGapNow,
                                                          progress: isInGapNow &&
                                                                  gapMins > 0
                                                              ? ((currentMinutes -
                                                                          c.endMinutes) /
                                                                      gapMins)
                                                                  .clamp(
                                                                      0.0, 1.0)
                                                              : null,
                                                        ),
                                                        const SizedBox(
                                                            width: 10),
                                                        Expanded(
                                                          child:
                                                              _TimetableGapRow(
                                                            nextStartTime:
                                                                nextClass!
                                                                    .startTime,
                                                            gapMinutes: gapMins,
                                                            isNow: isInGapNow,
                                                            remainingMinutes:
                                                                isInGapNow
                                                                    ? nextClass
                                                                            .startMinutes -
                                                                        currentMinutes
                                                                    : gapMins,
                                                            isPast: (dayIndex <
                                                                    todayIndex) ||
                                                                (isTodayTab &&
                                                                    currentMinutes >=
                                                                        nextClass
                                                                            .startMinutes),
                                                          ),
                                                        ),
                                                      ],
                                                    ),
                                                  )
                                                else if (index + 1 <
                                                    dayClasses.length)
                                                  const SizedBox(
                                                    height: 8,
                                                    child: Row(
                                                      crossAxisAlignment:
                                                          CrossAxisAlignment
                                                              .stretch,
                                                      children: [
                                                        _GapRailConnector(
                                                          isNow: false,
                                                          progress: null,
                                                        ),
                                                        Expanded(
                                                          child:
                                                              SizedBox.shrink(),
                                                        ),
                                                      ],
                                                    ),
                                                  ),
                                              ],
                                            );
                                          },
                                        ),
                                    ],
                                  ),
                                );
                              }

                              return RepaintBoundary(
                                child: RefreshIndicator(
                                  onRefresh: () => ref
                                      .read(dashboardViewModelProvider.notifier)
                                      .refresh(),
                                  color: colors.primary,
                                  backgroundColor: context.surfaceColor,
                                  child: dayContent,
                                ),
                              );
                            },
                          ),
              ),
            ),
          ],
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

  AttendanceItem? _matchAttendance(
    TimetableClass c,
    List<AttendanceItem> list,
  ) {
    final code = c.courseCode.trim().toUpperCase();
    if (code.isEmpty) return null;
    for (final a in list) {
      if (a.courseCode.trim().toUpperCase() == code && a.isLab == c.isLab) {
        return a;
      }
    }
    for (final a in list) {
      if (a.courseCode.trim().toUpperCase() == code) {
        return a;
      }
    }
    return null;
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
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: c.isLab
                        ? colors.tertiaryContainer
                        : colors.secondaryContainer,
                    borderRadius: AppRadii.pillBorder,
                  ),
                  child: Text(
                    [
                      if (c.courseCode.isNotEmpty) c.courseCode,
                      c.isLab ? 'LAB' : 'THEORY',
                      if (c.credits.isNotEmpty) '${c.credits} cr',
                    ].join(' · '),
                    style: context.meta.copyWith(
                      color: c.isLab
                          ? colors.onTertiaryContainer
                          : colors.onSecondaryContainer,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const Spacer(),
                if (isOngoing)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: status.healthyContainer,
                      borderRadius: AppRadii.pillBorder,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        StatusDot(color: status.healthy, size: 6),
                        const SizedBox(width: 6),
                        Text(
                          'LIVE NOW',
                          style: context.meta.copyWith(
                            color: status.onHealthyContainer,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              c.courseName,
              style: context.pageTitle.copyWith(fontSize: 21),
            ),
            const SizedBox(height: 14),
            if (isOngoing) ...[
              PixelWavyProgress(
                value: c.progress(now).clamp(0.0, 1.0),
                height: 11,
                strokeWidth: 3.2,
                waveAmplitude: 2.0,
                color: status.healthy,
                trackColor: context.surfaceWellColor,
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
                                ? 'Safe to miss ${attendance.marginToBunk()} ${attendance.marginToBunk() == 1 ? 'class' : 'classes'}'
                                : 'Attend ${attendance.classesNeededToReach()} more for 75%',
                            style: context.meta.copyWith(
                              color: (attendance.attendancePercentage >= 75
                                      ? status.onHealthyContainer
                                      : colors.onErrorContainer)
                                  .withValues(alpha: 0.82),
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

class _TimetableAgendaRow extends StatelessWidget {
  final TimetableClass item;
  final int index;
  final int total;
  final bool isTodayTab;
  final bool isOngoing;
  final bool isPast;
  final DateTime now;
  final int currentMinutes;
  final AttendanceItem? attendance;
  final VoidCallback onTap;

  const _TimetableAgendaRow({
    required this.item,
    required this.index,
    required this.total,
    required this.isTodayTab,
    required this.isOngoing,
    required this.isPast,
    required this.now,
    required this.currentMinutes,
    required this.attendance,
    required this.onTap,
  });

  String? _countdownLabel() {
    if (!isTodayTab) return null;
    if (isOngoing) {
      final left = item.endMinutes - currentMinutes;
      return left > 0 ? '${left}m left' : null;
    }
    if (!isPast) {
      final until = item.startMinutes - currentMinutes;
      if (until > 0 && until <= 60) {
        return 'in ${until}m';
      }
    }
    return null;
  }

  ({String primary, String secondary}) _roomParts() {
    if (item.roomNo.isNotEmpty) {
      return (
        primary: item.roomNo,
        secondary: item.block.replaceAll(' ALL', '').trim(),
      );
    }
    final raw = item.venue.trim();
    if (raw.isEmpty) return (primary: '—', secondary: '');
    final idx = raw.indexOf('-');
    if (idx > 0 && idx < raw.length - 1) {
      return (
        primary: raw.substring(0, idx).trim(),
        secondary: raw.substring(idx + 1).trim(),
      );
    }
    return (primary: raw, secondary: '');
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final status = context.statusColors;
    final countdown = _countdownLabel();
    final room = _roomParts();
    final isLab = item.isLab;
    final att = attendance;

    final cardColor = isOngoing
        ? colors.primaryContainer
        : context.surfaceColor;
    final fade = isPast ? 0.56 : 1.0;
    final primaryText = (isOngoing
            ? colors.onPrimaryContainer
            : context.textPrimaryColor)
        .withValues(alpha: fade);
    final secondaryText = (isOngoing
            ? colors.onPrimaryContainer.withValues(alpha: 0.82)
            : context.textSecondaryColor)
        .withValues(alpha: fade);

    final roomBg = (isOngoing
            ? colors.primary
            : isLab
                ? colors.tertiaryContainer
                : context.surfaceWellColor)
        .withValues(alpha: isPast ? 0.65 : 1.0);
    final roomFg = (isOngoing
            ? colors.onPrimary
            : isLab
                ? colors.onTertiaryContainer
                : context.textPrimaryColor)
        .withValues(alpha: fade);

    return PressableScale(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.fromLTRB(22, 16, 12, 16),
        decoration: BoxDecoration(
          color: cardColor,
          borderRadius: BorderRadius.circular(999),
          border: isOngoing ? null : context.cardBorder,
          boxShadow: context.cardShadow,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        item.courseName,
                        style: context.rowTitle.copyWith(
                          color: primaryText,
                          fontSize: 15,
                          height: 1.2,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Text(
                            '${item.startTime} – ${item.endTime}',
                            style: TextStyle(
                              fontFamily: context.rowTitle.fontFamily,
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                              height: 1.15,
                              color: (isOngoing
                                      ? colors.primary
                                      : primaryText.withValues(alpha: 0.92))
                                  .withValues(alpha: fade),
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                          if (countdown != null) ...[
                            Flexible(
                              child: Text(
                                ' · $countdown',
                                style: context.meta.copyWith(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  height: 1.15,
                                  color: isOngoing
                                      ? status.healthy
                                      : colors.primary,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ],
                      ),
                      if (item.faculty.isNotEmpty ||
                          item.courseCode.isNotEmpty) ...[
                        const SizedBox(height: 3),
                        Row(
                          children: [
                            if (item.faculty.isNotEmpty)
                              Flexible(
                                child: Text(
                                  item.faculty,
                                  style: context.secondary.copyWith(
                                    color: secondaryText,
                                    fontSize: 12,
                                    height: 1.2,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            if (item.faculty.isNotEmpty &&
                                item.courseCode.isNotEmpty)
                              Text(
                                ' · ',
                                style: context.meta.copyWith(
                                  fontSize: 11.5,
                                  height: 1.2,
                                  color: secondaryText,
                                ),
                              ),
                            if (item.courseCode.isNotEmpty)
                              Text(
                                item.slot.isNotEmpty
                                    ? '${item.courseCode} · ${item.slot}'
                                    : item.courseCode,
                                style: context.meta.copyWith(
                                  fontSize: 11.5,
                                  height: 1.2,
                                  color: secondaryText,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                if (att != null) ...[
                  Container(
                    constraints: const BoxConstraints(minWidth: 60),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 5,
                    ),
                    decoration: const BoxDecoration(
                      color: Colors.black,
                      borderRadius: AppRadii.pillBorder,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        StatRing(
                          progress: (att.attendancePercentage / 100.0)
                              .clamp(0.0, 1.0),
                          size: 15,
                          strokeWidth: 2.2,
                          color: att.attendancePercentage >= 75
                              ? status.healthy
                              : colors.error,
                          trackColor: Colors.white.withValues(alpha: 0.22),
                        ),
                        const SizedBox(width: 5),
                        Text(
                          '${att.attendancePercentage.toStringAsFixed(0)}%',
                          style: context.meta.copyWith(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                ],
                // Fixed-width Pill Room Tile for crisp vertical alignment across cards
                Container(
                  width: 64,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 11,
                  ),
                  decoration: BoxDecoration(
                    color: roomBg,
                    borderRadius: AppRadii.pillBorder,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        room.primary,
                        style: TextStyle(
                          fontFamily: context.rowTitle.fontFamily,
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          color: roomFg,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                      ),
                      if (room.secondary.isNotEmpty)
                        Text(
                          room.secondary,
                          style: context.meta.copyWith(
                            fontSize: 10,
                            height: 1.1,
                            color: roomFg.withValues(alpha: 0.78),
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                        ),
                    ],
                  ),
                ),
              ],
            ),
            if (isOngoing) ...[
              const SizedBox(height: 8),
              Padding(
                padding: const EdgeInsets.only(left: 2, right: 10),
                child: PixelWavyProgress(
                  value: item.progress(now).clamp(0.0, 1.0),
                  height: 7,
                  strokeWidth: 2.5,
                  waveAmplitude: 1.4,
                  color: status.healthy,
                  trackColor:
                      colors.onPrimaryContainer.withValues(alpha: 0.16),
                ),
              ),
            ],
          ],
        ),
      ),
    );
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
    final fade = isPast ? 0.56 : 1.0;
    final accent =
        (isNow ? colors.primary : context.textMetaColor).withValues(alpha: fade);
    final label = isNow
        ? 'Free until $nextStartTime · ${_formatDuration(remainingMinutes)} left'
        : 'Free until $nextStartTime · ${_formatDuration(gapMinutes)}';

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          const SizedBox(width: 12),
          Container(
            width: 20,
            height: 20,
            decoration: BoxDecoration(
              color: context.surfaceWellColor,
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.coffee_outlined,
              size: 12,
              color: accent,
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 8),
              child: Text(
                label,
                style: context.meta.copyWith(
                  color: accent,
                  fontWeight: isNow ? FontWeight.w700 : FontWeight.w500,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Period segment of the vertical day progress bar aligned directly beside
/// its class card, centered vertically with the card height.
class _PeriodRailSegment extends StatelessWidget {
  final TimetableClass item;
  final int? minuteNow;
  final bool connectTop;
  final bool connectBottom;

  const _PeriodRailSegment({
    required this.item,
    required this.minuteNow,
    required this.connectTop,
    required this.connectBottom,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return SizedBox(
      width: 12,
      child: CustomPaint(
        painter: _PeriodRailSegmentPainter(
          item: item,
          minuteNow: minuteNow,
          connectTop: connectTop,
          connectBottom: connectBottom,
          trackColor: context.surfaceWellColor,
          theoryColor: colors.primary,
          labColor: colors.tertiary,
          nowMarkerColor: context.textPrimaryColor,
        ),
      ),
    );
  }
}

class _PeriodRailSegmentPainter extends CustomPainter {
  final TimetableClass item;
  final int? minuteNow;
  final bool connectTop;
  final bool connectBottom;
  final Color trackColor;
  final Color theoryColor;
  final Color labColor;
  final Color nowMarkerColor;

  const _PeriodRailSegmentPainter({
    required this.item,
    required this.minuteNow,
    required this.connectTop,
    required this.connectBottom,
    required this.trackColor,
    required this.theoryColor,
    required this.labColor,
    required this.nowMarkerColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    const w = 6.0;
    final left = (size.width - w) / 2;
    const r = Radius.circular(w / 2);
    final trackLeft = left + w / 2 - 1.0;

    final segTop = 4.0;
    final segBottom = (size.height - 4.0).clamp(segTop + w, size.height);
    final segHeight = segBottom - segTop;

    if (connectTop) {
      canvas.drawRect(
        Rect.fromLTWH(trackLeft, 0, 2.0, segTop + 2),
        Paint()..color = trackColor,
      );
    }
    if (connectBottom) {
      canvas.drawRect(
        Rect.fromLTWH(trackLeft, segBottom - 2, 2.0, size.height - segBottom + 2),
        Paint()..color = trackColor,
      );
    }

    final base = item.isLab ? labColor : theoryColor;
    final rect = Rect.fromLTWH(left, segTop, w, segHeight);
    final rrect = RRect.fromRectAndRadius(rect, r);

    canvas.drawRRect(
      rrect,
      Paint()..color = minuteNow == null ? base : base.withValues(alpha: 0.28),
    );

    if (minuteNow != null && minuteNow! > item.startMinutes) {
      final duration = (item.endMinutes - item.startMinutes).clamp(1, 24 * 60);
      final done = ((minuteNow! - item.startMinutes) / duration).clamp(0.0, 1.0);
      canvas.save();
      canvas.clipRect(Rect.fromLTWH(left, segTop, w, segHeight * done));
      canvas.drawRRect(rrect, Paint()..color = base);
      canvas.restore();

      if (minuteNow! < item.endMinutes) {
        final my = (segTop + segHeight * done - 1.5)
            .clamp(0.0, size.height - 3.0);
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(0, my, size.width, 3.0),
            const Radius.circular(1.5),
          ),
          Paint()..color = nowMarkerColor,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _PeriodRailSegmentPainter old) =>
      old.item != item ||
      old.minuteNow != minuteNow ||
      old.connectTop != connectTop ||
      old.connectBottom != connectBottom ||
      old.theoryColor != theoryColor ||
      old.labColor != labColor;
}

class _GapRailConnector extends StatelessWidget {
  final bool isNow;
  final double? progress;

  const _GapRailConnector({
    required this.isNow,
    required this.progress,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 12,
      child: CustomPaint(
        painter: _GapRailConnectorPainter(
          trackColor: context.surfaceWellColor,
          nowMarkerColor: context.textPrimaryColor,
          isNow: isNow,
          progress: progress,
        ),
      ),
    );
  }
}

class _GapRailConnectorPainter extends CustomPainter {
  final Color trackColor;
  final Color nowMarkerColor;
  final bool isNow;
  final double? progress;

  const _GapRailConnectorPainter({
    required this.trackColor,
    required this.nowMarkerColor,
    required this.isNow,
    required this.progress,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final trackLeft = size.width / 2 - 1.0;
    canvas.drawRect(
      Rect.fromLTWH(trackLeft, 0, 2.0, size.height),
      Paint()..color = trackColor,
    );
    if (isNow && progress != null) {
      final my = (size.height * progress! - 1.5).clamp(0.0, size.height - 3.0);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(0, my, size.width, 3.0),
          const Radius.circular(1.5),
        ),
        Paint()..color = nowMarkerColor,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _GapRailConnectorPainter old) =>
      old.isNow != isNow ||
      old.progress != progress ||
      old.trackColor != trackColor;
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
