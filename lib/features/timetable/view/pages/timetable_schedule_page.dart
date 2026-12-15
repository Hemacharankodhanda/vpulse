import 'dart:async';
import 'dart:math' as math;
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
import '../../../../core/haptics.dart';
import '../../../../core/motion.dart';
import '../../../../core/semantic_colors.dart';
import '../../../../core/theme/radii.dart';
import '../../../../core/theme/spacing.dart';
import '../../../../core/theme/status_colors.dart';
import '../../../../core/theme/tokens.dart';
import '../../../attendance/model/attendance_item.dart';
import '../../../attendance/viewmodel/attendance_viewmodel.dart';
import '../../../course_page/view/pages/course_page_screen.dart';
import '../../../dashboard/view/widgets/spotlight_sheet.dart';
import '../../../dashboard/viewmodel/dashboard_viewmodel.dart';
import '../../../profile/view/pages/profile_page.dart';
import '../../model/timetable_class.dart';
import '../../viewmodel/timetable_viewmodel.dart';
import '../widgets/day_cell.dart';
import '../widgets/day_ribbon_scrubber.dart';
import '../widgets/timetable_hero.dart';

String _formatRoomLabel(TimetableClass item) {
  if (item.roomNo.isNotEmpty) {
    final block = item.block.replaceAll(' ALL', '').trim();
    return block.isNotEmpty ? '$block · ${item.roomNo}' : item.roomNo;
  }
  final raw = item.venue.trim();
  if (raw.isEmpty) return '';
  final idx = raw.indexOf('-');
  if (idx > 0 && idx < raw.length - 1) {
    final block = raw.substring(0, idx).trim();
    final room = raw.substring(idx + 1).trim();
    return block.isNotEmpty ? '$block · $room' : room;
  }
  return raw;
}

class TimetableSchedulePage extends ConsumerStatefulWidget {
  const TimetableSchedulePage({super.key});

  @override
  ConsumerState<TimetableSchedulePage> createState() =>
      _TimetableSchedulePageState();
}

class _TimetableSchedulePageState extends ConsumerState<TimetableSchedulePage> {
  static const int _initialWeekPage = 52;
  static const int _totalWeekPages = 105;

  late final PageController _pageController;
  late final PageController _weekPageController;
  final Set<int> _animatedDays = <int>{};
  int _displayedWeekOffset = 0;
  int _selectedWeekOffset = 0;
  int? _highlightedDayIndex;
  int? _highlightedClassIndex;
  Timer? _highlightTimer;
  final Map<int, GlobalKey> _activeDayCardKeys = {};

  @override
  void initState() {
    super.initState();
    final initialIndex = ref.read(timetableProvider).selectedDayIndex;
    _pageController = PageController(initialPage: initialIndex);
    _weekPageController = PageController(initialPage: _initialWeekPage);
  }

  @override
  void dispose() {
    _highlightTimer?.cancel();
    _pageController.dispose();
    _weekPageController.dispose();
    super.dispose();
  }

  void _focusClassFromRibbon(int dayIndex, int classIndex) {
    setState(() {
      _highlightedDayIndex = dayIndex;
      _highlightedClassIndex = classIndex;
    });
    _highlightTimer?.cancel();
    _highlightTimer = Timer(const Duration(milliseconds: 700), () {
      if (mounted) {
        setState(() {
          _highlightedClassIndex = null;
        });
      }
    });

    final key = _activeDayCardKeys[classIndex];
    final ctx = key?.currentContext;
    if (ctx != null) {
      final disableAnimations =
          MediaQuery.maybeDisableAnimationsOf(context) ?? false;
      Scrollable.ensureVisible(
        ctx,
        duration: disableAnimations
            ? Duration.zero
            : const Duration(milliseconds: 260),
        curve: Curves.easeOutCubic,
        alignment: 0.12,
      );
    }
  }

  void _onDayTapped(int weekOffset, int index) {
    Haptics.selectionClick();
    if (_selectedWeekOffset != weekOffset) {
      setState(() {
        _selectedWeekOffset = weekOffset;
      });
    }
    if (ref.read(timetableProvider).selectedDayIndex == index) return;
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

  void _onWeekPageChanged(int pageIndex) {
    final nextOffset = pageIndex - _initialWeekPage;
    if (_displayedWeekOffset == nextOffset) return;
    setState(() {
      _displayedWeekOffset = nextOffset;
    });
  }

  void _jumpToToday() {
    Haptics.selectionClick();
    final now = DateTime.now();
    final todayIndex = (now.weekday - 1).clamp(0, 6);
    final disableAnimations =
        MediaQuery.maybeDisableAnimationsOf(context) ?? false;

    setState(() {
      _displayedWeekOffset = 0;
      _selectedWeekOffset = 0;
    });

    if (_weekPageController.hasClients) {
      if (disableAnimations) {
        _weekPageController.jumpToPage(_initialWeekPage);
      } else {
        _weekPageController.animateToPage(
          _initialWeekPage,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOutCubic,
        );
      }
    }

    if (ref.read(timetableProvider).selectedDayIndex != todayIndex) {
      ref.read(timetableProvider.notifier).selectDay(todayIndex);
      if (_pageController.hasClients) {
        if (disableAnimations) {
          _pageController.jumpToPage(todayIndex);
        } else {
          _pageController.animateToPage(
            todayIndex,
            duration: const Duration(milliseconds: 250),
            curve: Curves.easeOutCubic,
          );
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(timetableProvider);
    final dashboardState = ref.watch(dashboardViewModelProvider);
    final now = ref.watch(liveClockProvider).value ?? DateTime.now();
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

    const double toolbarH = 56.0;
    const double expandedHeaderH = 74.0;
    final currentClasses = state.currentDayClasses;
    final bool hasRibbon = currentClasses.isNotEmpty;
    final double pinnedStripHeaderH = hasRibbon ? 166.0 : 138.0;
    final todayIndex = (now.weekday - 1).clamp(0, 6);
    final showTodayChip =
        _displayedWeekOffset != 0 || state.selectedDayIndex != todayIndex;

    return Scaffold(
      backgroundColor: context.canvasColor,
      body: SafeArea(
        bottom: false,
        child: NestedScrollView(
          headerSliverBuilder: (context, innerBoxIsScrolled) {
            return [
              SliverAppBar(
                pinned: true,
                primary: false,
                expandedHeight: expandedHeaderH,
                collapsedHeight: toolbarH,
                toolbarHeight: toolbarH,
                automaticallyImplyLeading: false,
                backgroundColor: context.canvasColor,
                surfaceTintColor: Colors.transparent,
                elevation: 0,
                scrolledUnderElevation: 0,
                actions: [
                  Padding(
                    padding: const EdgeInsets.only(right: AppSpacing.gutter - 4),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        RoundedIconButton(
                          icon: Icons.search_rounded,
                          tooltip: 'Search courses, rooms & services',
                          onTap: () => SpotlightSheet.show(context),
                        ),
                        const SizedBox(width: 4),
                        RoundedIconButton(
                          icon: Icons.refresh_rounded,
                          tooltip: 'Refresh timetable',
                          onTap: () => ref
                              .read(dashboardViewModelProvider.notifier)
                              .refresh(),
                        ),
                        if (dashboardState case AsyncData(:final value)) ...[
                          const SizedBox(width: 4),
                          PressableScale(
                            onTap: () {
                              Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) => ProfilePage(data: value),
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
                                  backgroundColor: colors.primaryContainer,
                                  icon: Icons.person_outline_rounded,
                                  iconSize: 20,
                                  iconColor: colors.onPrimaryContainer,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
                flexibleSpace: LayoutBuilder(
                  builder: (context, constraints) {
                    final collapseT =
                        ((expandedHeaderH - constraints.maxHeight) /
                                (expandedHeaderH - toolbarH))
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
                      padding: const EdgeInsets.only(
                        left: AppSpacing.gutter,
                        right: 120,
                      ),
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (overlineOpacity > 0.02)
                              ClipRect(
                                child: Align(
                                  alignment: Alignment.topLeft,
                                  heightFactor: overlineOpacity,
                                  child: Opacity(
                                    opacity: overlineOpacity,
                                    child: Padding(
                                      padding: const EdgeInsets.only(bottom: 2),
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
                    );
                  },
                ),
              ),
              SliverOverlapAbsorber(
                handle: NestedScrollView.sliverOverlapAbsorberHandleFor(context),
                sliver: SliverPersistentHeader(
                  pinned: true,
                  delegate: _PinnedWeekHeaderDelegate(
                    height: pinnedStripHeaderH,
                    backgroundColor: context.canvasColor,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const SizedBox(height: 8),
                        _WeekDateStrip(
                          now: now,
                          selectedDayIndex: state.selectedDayIndex,
                          selectedWeekOffset: _selectedWeekOffset,
                          initialWeekPage: _initialWeekPage,
                          totalWeekPages: _totalWeekPages,
                          weekPageController: _weekPageController,
                          weeklyClasses: state.weeklyClasses,
                          onWeekChanged: _onWeekPageChanged,
                          onDayTapped: _onDayTapped,
                        ),
                        if (hasRibbon) ...[
                          const SizedBox(height: 6),
                          Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.gutter + 4,
                            ),
                            child: DayRibbonScrubber(
                              classes: currentClasses,
                              isToday: state.selectedDayIndex == todayIndex &&
                                  _selectedWeekOffset == 0,
                              now: now,
                              onClassFocused: (idx) => _focusClassFromRibbon(
                                state.selectedDayIndex,
                                idx,
                              ),
                            ),
                          ),
                        ],
                        const SizedBox(height: 8),
                        Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.gutter,
                          ),
                          child: SizedBox(
                            height: 32,
                            child: Row(
                              children: [
                                Flexible(
                                  child: RoundedEyebrow(
                                    state.currentDayName.toUpperCase(),
                                  ),
                                ),
                                if (showTodayChip) ...[
                                  const SizedBox(width: 8),
                                  ActionChip(
                                    onPressed: _jumpToToday,
                                    label: const Text('Today'),
                                    shape: const StadiumBorder(),
                                    side: BorderSide.none,
                                    backgroundColor:
                                        colors.surfaceContainerHighest,
                                    labelStyle:
                                        theme.textTheme.labelMedium?.copyWith(
                                      letterSpacing: 0.2,
                                      color: colors.onSurface,
                                    ),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 4,
                                    ),
                                    visualDensity: VisualDensity.compact,
                                    materialTapTargetSize:
                                        MaterialTapTargetSize.shrinkWrap,
                                  ),
                                ],
                                const Spacer(),
                                const SizedBox(width: 8),
                                StatChip(
                                  label: _daySummaryText(state.currentDayClasses),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 6),
                      ],
                    ),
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
                        if (_selectedWeekOffset != _displayedWeekOffset) {
                          setState(() {
                            _selectedWeekOffset = _displayedWeekOffset;
                          });
                        }
                        if (ref.read(timetableProvider).selectedDayIndex !=
                            index) {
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
                              weeklyClasses: state.weeklyClasses,
                              attendanceList: attendanceList,
                              now: now,
                              shouldAnimate: shouldAnimate,
                              highlightedIndex: _highlightedDayIndex == dayIndex
                                  ? _highlightedClassIndex
                                  : null,
                              cardKeys: dayIndex == state.selectedDayIndex
                                  ? _activeDayCardKeys
                                  : null,
                              onClassTap: (c, attendance, isOngoing) =>
                                  _showClassDetailSheet(
                                context,
                                c,
                                attendance,
                                isOngoing: isOngoing,
                                now: now,
                              ),
                              onClassLongPress: (c, attendance) =>
                                  _showClassQuickActions(
                                context,
                                c,
                                attendance,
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

  void _showClassQuickActions(
    BuildContext context,
    TimetableClass c,
    AttendanceItem? attendance,
  ) {
    unawaited(Haptics.mediumImpact());
    final colors = context.colors;
    final roomText = c.venue.isNotEmpty
        ? c.venue
        : [
            if (c.block.isNotEmpty) c.block.replaceAll(' ALL', '').trim(),
            if (c.roomNo.isNotEmpty) c.roomNo,
          ].join(' · ');

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) => LiquidGlassSheet(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              c.courseName,
              style: Theme.of(sheetCtx).textTheme.titleMedium,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            if (c.courseCode.isNotEmpty) ...[
              const SizedBox(height: 2),
              Text(
                '${c.courseCode} · ${c.startTime}–${c.endTime}',
                style: Theme.of(sheetCtx).textTheme.bodySmall,
              ),
            ],
            const SizedBox(height: 12),
            if (roomText.isNotEmpty)
              ListTile(
                leading: Icon(Icons.copy_rounded, color: colors.primary),
                title: Text('Copy room ($roomText)'),
                onTap: () async {
                  Navigator.of(sheetCtx).pop();
                  await Clipboard.setData(ClipboardData(text: roomText));
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('Copied "$roomText"')),
                    );
                  }
                },
              ),
            ListTile(
              leading: Icon(Icons.menu_book_rounded, color: colors.primary),
              title: const Text('Open course page'),
              onTap: () {
                Navigator.of(sheetCtx).pop();
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const CoursePageScreen(),
                  ),
                );
              },
            ),
            if (attendance != null)
              ListTile(
                leading: Icon(
                  Icons.event_busy_rounded,
                  color: colors.tertiary,
                ),
                title: const Text('Simulate skip (+1 class)'),
                subtitle: Text(
                  'Projects ${attendance.projectPercentage(additionalMissed: (ref.read(attendanceSimulationProvider).missOffsets[attendance.courseId] ?? 0) + 1).toStringAsFixed(1)}%',
                ),
                onTap: () {
                  Navigator.of(sheetCtx).pop();
                  Haptics.lightImpact();
                  final notifier =
                      ref.read(attendanceSimulationProvider.notifier);
                  final current = ref
                          .read(attendanceSimulationProvider)
                          .missOffsets[attendance.courseId] ??
                      0;
                  notifier.setMissOffset(attendance.courseId, current + 1);
                  final nextPct = attendance.projectPercentage(
                    additionalMissed: current + 1,
                  );
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        'Simulated skip for ${c.courseCode}: ${nextPct.toStringAsFixed(1)}%',
                      ),
                    ),
                  );
                },
              ),
          ],
        ),
      ),
    );
  }

  void _showClassDetailSheet(
    BuildContext context,
    TimetableClass c,
    AttendanceItem? attendance, {
    required bool isOngoing,
    required DateTime now,
  }) {
    unawaited(Haptics.mediumImpact());
    final colors = context.colors;
    final durationMins = c.durationMinutes;
    final formattedRoom = _formatRoomLabel(c);
    final semTone = attendance != null
        ? context.semanticColors.forAttendance(attendance.attendancePercentage)
        : null;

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
                  if (formattedRoom.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    _ClassDetailRow(
                      icon: Icons.location_on_outlined,
                      label: 'Venue',
                      value: formattedRoom,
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
              if (attendance.totalClasses <= 0)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: colors.surfaceContainerHighest,
                    borderRadius: AppRadii.cardBorder,
                  ),
                  child: Text(
                    'No classes yet',
                    style: context.meta.copyWith(
                      color: colors.onSurfaceVariant,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                )
              else if (semTone != null)
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: semTone.container,
                    borderRadius: AppRadii.cardBorder,
                  ),
                  child: Row(
                    children: [
                      StatRing(
                        progress: (attendance.attendancePercentage / 100.0)
                            .clamp(0.0, 1.0),
                        size: 32,
                        strokeWidth: 3.0,
                        color: semTone.color,
                        trackColor: colors.surface.withValues(alpha: 0.35),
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
                                color: semTone.onContainer,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              attendance.attendancePercentage >= 75
                                  ? (attendance.marginToBunk() == 0
                                      ? "At the limit · can't skip"
                                      : 'Can skip ${attendance.marginToBunk()} more')
                                  : 'Attend ${attendance.classesNeededToReach()} more to reach 75%',
                              style: context.meta.copyWith(
                                color:
                                    semTone.onContainer.withValues(alpha: 0.85),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
            ],
            const SizedBox(height: 14),
            Row(
              children: [
                if (attendance != null) ...[
                  Expanded(
                    child: FilledButton.tonalIcon(
                      onPressed: () {
                        Haptics.lightImpact();
                        final simNotifier =
                            ref.read(attendanceSimulationProvider.notifier);
                        final current = ref
                                .read(attendanceSimulationProvider)
                                .missOffsets[attendance.courseId] ??
                            0;
                        simNotifier.setMissOffset(
                          attendance.courseId,
                          current + 1,
                        );
                        Navigator.of(context).pop();
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              'Simulated skipping 1 ${c.courseCode.isNotEmpty ? c.courseCode : c.courseName} class',
                            ),
                          ),
                        );
                      },
                      style: FilledButton.styleFrom(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 10,
                        ),
                        textStyle: const TextStyle(letterSpacing: 0),
                      ),
                      icon: const Icon(Icons.event_busy_rounded, size: 16),
                      label: const Text(
                        'Skip',
                        maxLines: 1,
                        softWrap: false,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                ],
                Expanded(
                  child: FilledButton.tonalIcon(
                    onPressed: () {
                      Haptics.lightImpact();
                      Navigator.of(context).pop();
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const CoursePageScreen(),
                        ),
                      );
                    },
                    style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 10,
                      ),
                      textStyle: const TextStyle(letterSpacing: 0),
                    ),
                    icon: const Icon(Icons.menu_book_rounded, size: 16),
                    label: const Text(
                      'Course',
                      maxLines: 1,
                      softWrap: false,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
                if (formattedRoom.isNotEmpty) ...[
                  const SizedBox(width: 8),
                  Expanded(
                    child: FilledButton.tonalIcon(
                      onPressed: () {
                        Haptics.lightImpact();
                        Clipboard.setData(ClipboardData(text: formattedRoom));
                        Navigator.of(context).pop();
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text('Copied $formattedRoom')),
                        );
                      },
                      style: FilledButton.styleFrom(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 10,
                        ),
                        textStyle: const TextStyle(letterSpacing: 0),
                      ),
                      icon: const Icon(Icons.copy_rounded, size: 16),
                      label: const Text(
                        'Copy',
                        maxLines: 1,
                        softWrap: false,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _PinnedWeekHeaderDelegate extends SliverPersistentHeaderDelegate {
  final double height;
  final Color backgroundColor;
  final Widget child;

  const _PinnedWeekHeaderDelegate({
    required this.height,
    required this.backgroundColor,
    required this.child,
  });

  @override
  double get minExtent => height;

  @override
  double get maxExtent => height;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    return SizedBox(
      height: height,
      child: ColoredBox(
        color: backgroundColor,
        child: child,
      ),
    );
  }

  @override
  bool shouldRebuild(covariant _PinnedWeekHeaderDelegate oldDelegate) {
    return oldDelegate.height != height ||
        oldDelegate.backgroundColor != backgroundColor ||
        oldDelegate.child != child;
  }
}

class _WeekDateStrip extends StatelessWidget {
  final DateTime now;
  final int selectedDayIndex;
  final int selectedWeekOffset;
  final int initialWeekPage;
  final int totalWeekPages;
  final PageController weekPageController;
  final Map<String, List<TimetableClass>> weeklyClasses;
  final ValueChanged<int> onWeekChanged;
  final void Function(int weekOffset, int dayIndex) onDayTapped;

  const _WeekDateStrip({
    required this.now,
    required this.selectedDayIndex,
    required this.selectedWeekOffset,
    required this.initialWeekPage,
    required this.totalWeekPages,
    required this.weekPageController,
    required this.weeklyClasses,
    required this.onWeekChanged,
    required this.onDayTapped,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final disableAnimations =
        MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final today = DateTime(now.year, now.month, now.day);
    final currentWeekMonday =
        today.subtract(Duration(days: today.weekday - 1));

    return RepaintBoundary(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.gutter),
        child: Container(
          height: 84,
          decoration: ShapeDecoration(
            color: colors.surfaceContainerHigh,
            shape: const StadiumBorder(),
          ),
          clipBehavior: Clip.antiAlias,
          child: ScrollConfiguration(
            behavior: ScrollConfiguration.of(context).copyWith(overscroll: false),
            child: PageView.builder(
              controller: weekPageController,
              itemCount: totalWeekPages,
              onPageChanged: onWeekChanged,
              itemBuilder: (context, pageIndex) {
                final weekOffset = pageIndex - initialWeekPage;
                final weekMonday =
                    currentWeekMonday.add(Duration(days: weekOffset * 7));
                final isSelectedWeek = weekOffset == selectedWeekOffset;

                return Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 8,
                  ),
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      const int count = 7;
                      final double slotWidth = constraints.maxWidth / count;
                      final double cellWidth =
                          math.min(DayCell.width, slotWidth);
                      final double gap = math.max(
                        0.0,
                        (constraints.maxWidth - count * cellWidth) /
                            (count + 1),
                      );
                      final double indicatorLeft =
                          gap + selectedDayIndex * (cellWidth + gap);

                      return Stack(
                        children: [
                          if (isSelectedWeek)
                            _SpringSlidingSelection(
                              targetLeft: indicatorLeft,
                              width: cellWidth,
                              height: DayCell.height,
                              disableAnimations: disableAnimations,
                              color: colors.primaryContainer,
                            ),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                            children: [
                              for (int index = 0;
                                  index < TimetableState.dayNames.length;
                                  index++)
                                Builder(
                                  builder: (context) {
                                    final dayName =
                                        TimetableState.dayNames[index];
                                    final dayDate = weekMonday.add(
                                      Duration(days: index),
                                    );
                                    final isToday = dayDate == today;
                                    final isPast = dayDate.isBefore(today);
                                    final isSelected = isSelectedWeek &&
                                        selectedDayIndex == index;
                                    final classCount =
                                        (weeklyClasses[dayName] ?? const [])
                                            .length;
                                    final shortDay = dayName.substring(0, 3);

                                    return SizedBox(
                                      width: cellWidth,
                                      height: DayCell.height,
                                      child: FittedBox(
                                        fit: BoxFit.scaleDown,
                                        child: DayCell(
                                          weekdayLabel: shortDay,
                                          dayNumber: dayDate.day,
                                          classCount: classCount,
                                          isSelected: isSelected,
                                          isToday: isToday,
                                          isPast: isPast,
                                          onTap: () =>
                                              onDayTapped(weekOffset, index),
                                        ),
                                      ),
                                    );
                                  },
                                ),
                            ],
                          ),
                        ],
                      );
                    },
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _SpringSlidingSelection extends StatefulWidget {
  final double targetLeft;
  final double width;
  final double height;
  final bool disableAnimations;
  final Color color;

  const _SpringSlidingSelection({
    required this.targetLeft,
    required this.width,
    required this.height,
    required this.disableAnimations,
    required this.color,
  });

  @override
  State<_SpringSlidingSelection> createState() =>
      _SpringSlidingSelectionState();
}

class _SpringSlidingSelectionState extends State<_SpringSlidingSelection>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController.unbounded(
      vsync: this,
      value: widget.targetLeft,
    );
  }

  @override
  void didUpdateWidget(covariant _SpringSlidingSelection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.targetLeft != widget.targetLeft) {
      if (widget.disableAnimations) {
        _controller.value = widget.targetLeft;
      } else {
        _controller.animateWith(
          AppSprings.simulation(
            spring: AppSprings.snappy,
            start: _controller.value,
            end: widget.targetLeft,
          ),
        );
      }
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        return Positioned(
          left: _controller.value,
          top: 0,
          width: widget.width,
          height: widget.height,
          child: child!,
        );
      },
      child: DecoratedBox(
        decoration: ShapeDecoration(
          color: widget.color,
          shape: const StadiumBorder(),
        ),
      ),
    );
  }
}

class _TimetableDayList extends StatelessWidget {
  final int dayIndex;
  final List<TimetableClass> dayClasses;
  final Map<String, List<TimetableClass>> weeklyClasses;
  final List<AttendanceItem> attendanceList;
  final DateTime now;
  final bool shouldAnimate;
  final int? highlightedIndex;
  final Map<int, GlobalKey>? cardKeys;
  final void Function(
    TimetableClass c,
    AttendanceItem? attendance,
    bool isOngoing,
  ) onClassTap;
  final void Function(
    TimetableClass c,
    AttendanceItem? attendance,
  )? onClassLongPress;

  const _TimetableDayList({
    required this.dayIndex,
    required this.dayClasses,
    required this.weeklyClasses,
    required this.attendanceList,
    required this.now,
    required this.shouldAnimate,
    this.highlightedIndex,
    this.cardKeys,
    required this.onClassTap,
    this.onClassLongPress,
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
    final todayIndex = (now.weekday - 1).clamp(0, 6);
    final todayName = TimetableState.dayNames[todayIndex];
    final isTodayTab = dayIndex == todayIndex;
    final currentMinutes = now.hour * 60 + now.minute;

    TimetableClass? heroTarget;
    bool heroIsOngoing = false;
    if (isTodayTab) {
      for (final c in dayClasses) {
        if (c.isOngoingAt(now, todayName)) {
          heroTarget = c;
          heroIsOngoing = true;
          break;
        }
        if (heroTarget == null && currentMinutes < c.startMinutes) {
          heroTarget = c;
        }
      }
    }

    final Widget? heroSliver = isTodayTab
        ? SliverPadding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.gutter,
              10,
              AppSpacing.gutter,
              4,
            ),
            sliver: SliverToBoxAdapter(
              child: TimetableHeroCard(
                weeklyClasses: weeklyClasses,
                onTapCurrentOrNext: heroTarget == null
                    ? null
                    : () => onClassTap(
                          heroTarget!,
                          _matchAttendance(heroTarget),
                          heroIsOngoing,
                        ),
              ),
            ),
          )
        : null;

    if (dayClasses.isEmpty) {
      return CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(
          parent: BouncingScrollPhysics(),
        ),
        slivers: [
          SliverOverlapInjector(handle: overlapHandle),
          ?heroSliver,
          SliverPadding(
            padding: EdgeInsets.fromLTRB(
              AppSpacing.gutter,
              16,
              AppSpacing.gutter,
              MediaQuery.paddingOf(context).bottom + 104,
            ),
            sliver: const SliverToBoxAdapter(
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
        ?heroSliver,
        SliverPadding(
          padding: EdgeInsets.fromLTRB(
            AppSpacing.gutter,
            10,
            AppSpacing.gutter,
            MediaQuery.paddingOf(context).bottom + 104,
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
                key: cardKeys?.putIfAbsent(index, () => GlobalKey()),
                item: c,
                isOngoing: isOngoing,
                isNext: isNext,
                isPast: isPast,
                isHighlighted: highlightedIndex == index,
                now: now,
                currentMinutes: currentMinutes,
                onTap: () => onClassTap(c, attendance, isOngoing),
                onLongPress: onClassLongPress == null
                    ? null
                    : () => onClassLongPress!(c, attendance),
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
                    if (showGap && !isInGapNow)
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
  final bool isHighlighted;
  final DateTime now;
  final int currentMinutes;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;

  const _TimetableClassCard({
    super.key,
    required this.item,
    required this.isOngoing,
    required this.isNext,
    required this.isPast,
    this.isHighlighted = false,
    required this.now,
    required this.currentMinutes,
    required this.onTap,
    this.onLongPress,
  });

  String _roomLabel() => _formatRoomLabel(item);

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final theme = Theme.of(context);
    final roomLabel = _roomLabel();
    final courseAccent = CourseColors.forCourse(item.courseCode, colors);
    final remainingMinutes = (item.endMinutes - currentMinutes).clamp(0, 300);

    final titleColor =
        isOngoing ? colors.onPrimaryContainer : colors.onSurface;
    final metaColor = isOngoing
        ? colors.onPrimaryContainer.withValues(alpha: 0.85)
        : colors.onSurfaceVariant;

    Widget card = AppCard(
      onTap: onTap,
      onLongPress: onLongPress,
      variant: isOngoing
          ? AppCardVariant.primary
          : isHighlighted
              ? AppCardVariant.elevated
              : AppCardVariant.surface,
      tintColor: isHighlighted && !isOngoing ? colors.primary : null,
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

              if (roomLabel.isNotEmpty) ...[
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
                  child: Text(
                    roomLabel,
                    style: theme.textTheme.labelMedium?.copyWith(
                      letterSpacing: 0.3,
                      color: isOngoing
                          ? colors.onPrimaryContainer
                          : colors.onSurfaceVariant,
                      fontWeight: FontWeight.w600,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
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
