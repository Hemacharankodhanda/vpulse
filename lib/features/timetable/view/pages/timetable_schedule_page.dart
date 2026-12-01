import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/common/widgets/app_empty_state.dart';
import '../../../../core/common/widgets/error_panel.dart';
import '../../../../core/common/widgets/pixel_grouped_list.dart';
import '../../../../core/common/widgets/pixel_loading.dart';
import '../../../../core/common/widgets/pressable_scale.dart';
import '../../../../core/common/widgets/rounded_pill.dart';
import '../../../../core/common/widgets/shimmer_skeleton.dart';
import '../../../../core/common/widgets/status_dot.dart';
import '../../../../core/errors/failure.dart';
import '../../../../core/theme/radii.dart';
import '../../../../core/theme/spacing.dart';
import '../../../../core/theme/status_colors.dart';
import '../../../../core/theme/tokens.dart';
import '../../../auth/view/pages/semester_selection_page.dart';
import '../../../auth/viewmodel/semester_viewmodel.dart';
import '../../../dashboard/viewmodel/dashboard_viewmodel.dart';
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
  late final ScrollController _dayStripController;

  @override
  void initState() {
    super.initState();
    final initialIndex = ref.read(timetableProvider).selectedDayIndex;
    _pageController = PageController(initialPage: initialIndex);
    _dayStripController = ScrollController();
  }

  @override
  void dispose() {
    _pageController.dispose();
    _dayStripController.dispose();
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
    _scrollToDay(index);
  }

  void _scrollToDay(int index) {
    if (!_dayStripController.hasClients) return;
    final targetOffset = (index * 72.0 - 100.0).clamp(
      0.0,
      _dayStripController.position.maxScrollExtent,
    );
    _dayStripController.animateTo(
      targetOffset,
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
    final status = context.statusColors;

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
        _scrollToDay(next.selectedDayIndex);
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
                        ],
                      ),
                    ],
                  ),
                ],
              ),
            ),

            // 2. Material You Day Strip
            SizedBox(
              height: 46,
              child: ListView.separated(
                controller: _dayStripController,
                scrollDirection: Axis.horizontal,
                physics: const BouncingScrollPhysics(),
                padding:
                    const EdgeInsets.symmetric(horizontal: AppSpacing.gutter),
                itemCount: TimetableState.dayNames.length,
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (context, index) {
                  final dayName = TimetableState.dayNames[index];

                  final currentMonday =
                      now.subtract(Duration(days: now.weekday - 1));
                  final dayDate = currentMonday.add(Duration(days: index));
                  final isToday = now.day == dayDate.day &&
                      now.month == dayDate.month &&
                      now.year == dayDate.year;
                  final shortDay = dayName.substring(0, 3).toUpperCase();

                  return AnimatedBuilder(
                    animation: _pageController,
                    builder: (context, _) {
                      final double currentPage = (_pageController.hasClients &&
                              _pageController.position.hasContentDimensions)
                          ? (_pageController.page ??
                              state.selectedDayIndex.toDouble())
                          : state.selectedDayIndex.toDouble();
                      final closeness =
                          (1.0 - (currentPage - index).abs()).clamp(0.0, 1.0);
                      final pillColor = Color.lerp(
                        context.surfaceColor,
                        colors.primary,
                        closeness,
                      )!;
                      final textColor = Color.lerp(
                        context.textSecondaryColor,
                        colors.onPrimary,
                        closeness,
                      )!;
                      final dotColor = Color.lerp(
                        status.healthy,
                        colors.onPrimary,
                        closeness,
                      )!;
                      final borderAlpha = 0.55 * (1.0 - closeness);

                      return Center(
                        child: Transform.scale(
                          scale: 1.0 + 0.04 * closeness,
                          child: PressableScale(
                            onTap: () => _onDayTapped(index),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 15,
                                vertical: 8,
                              ),
                              decoration: BoxDecoration(
                                color: pillColor,
                                borderRadius: AppRadii.pillBorder,
                                border: borderAlpha > 0.02
                                    ? Border.all(
                                        color: colors.outlineVariant
                                            .withValues(alpha: borderAlpha),
                                      )
                                    : null,
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    '$shortDay ${dayDate.day}',
                                    style: TextStyle(
                                      fontFamily: context.rowTitle.fontFamily,
                                      fontSize: 13,
                                      fontWeight: closeness > 0.5
                                          ? FontWeight.w600
                                          : FontWeight.w500,
                                      color: textColor,
                                      fontFeatures: const [
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
                                  ),
                                  if (isToday) ...[
                                    const SizedBox(width: 6),
                                    StatusDot(
                                      color: dotColor,
                                      size: 5.5,
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  );
                },
              ),
            ),

            const SizedBox(height: 10),

            // 3. Day Summary
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.gutter,
                8,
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
                      '${state.currentDayClasses.length} classes',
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
                                _scrollToDay(index);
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
                                dayContent = ListView.separated(
                                  physics: const AlwaysScrollableScrollPhysics(
                                    parent: BouncingScrollPhysics(),
                                  ),
                                  padding: const EdgeInsets.fromLTRB(
                                    AppSpacing.gutter,
                                    4,
                                    AppSpacing.gutter,
                                    112,
                                  ),
                                  itemCount: dayClasses.length,
                                  separatorBuilder: (_, _) =>
                                      const SizedBox(height: 3),
                                  itemBuilder: (context, index) {
                                    final c = dayClasses[index];
                                    final isOngoing =
                                        c.isOngoingAt(now, dayName);
                                    final currentMinutes =
                                        now.hour * 60 + now.minute;
                                    final isPast =
                                        currentMinutes >= c.endMinutes &&
                                            !isOngoing;
                                    final durationMins =
                                        c.endMinutes - c.startMinutes;

                                    return Opacity(
                                      opacity: isPast ? 0.52 : 1.0,
                                      child: Container(
                                        padding: const EdgeInsets.all(16),
                                        decoration: BoxDecoration(
                                          color: isOngoing
                                              ? colors.primaryContainer
                                              : context.surfaceColor,
                                          borderRadius:
                                              PixelGroupedList.radiusFor(
                                            index,
                                            dayClasses.length,
                                          ),
                                        ),
                                        child: Row(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.center,
                                          children: [
                                            Container(
                                              width: 72,
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                horizontal: 8,
                                                vertical: 8,
                                              ),
                                              decoration: BoxDecoration(
                                                color: isOngoing
                                                    ? colors.primary
                                                    : context.surfaceWellColor,
                                                borderRadius:
                                                    AppRadii.innerBorder,
                                              ),
                                              child: Column(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  Text(
                                                    c.startTime,
                                                    style: TextStyle(
                                                      fontFamily: context
                                                          .rowTitle.fontFamily,
                                                      fontSize: 13.5,
                                                      fontWeight:
                                                          FontWeight.w700,
                                                      color: isOngoing
                                                          ? colors.onPrimary
                                                          : context
                                                              .textPrimaryColor,
                                                      fontFeatures: const [
                                                        FontFeature
                                                            .tabularFigures(),
                                                      ],
                                                    ),
                                                  ),
                                                  const SizedBox(height: 2),
                                                  Text(
                                                    '${durationMins}m',
                                                    style:
                                                        context.meta.copyWith(
                                                      color: isOngoing
                                                          ? colors.onPrimary
                                                              .withValues(
                                                                  alpha: 0.85)
                                                          : context
                                                              .textMetaColor,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                            const SizedBox(width: 14),
                                            Expanded(
                                              child: Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  Row(
                                                    children: [
                                                      Expanded(
                                                        child: Text(
                                                          c.courseName,
                                                          style: context
                                                              .rowTitle
                                                              .copyWith(
                                                            color: isOngoing
                                                                ? colors
                                                                    .onPrimaryContainer
                                                                : context
                                                                    .textPrimaryColor,
                                                          ),
                                                          maxLines: 2,
                                                          overflow: TextOverflow
                                                              .ellipsis,
                                                        ),
                                                      ),
                                                      if (isOngoing) ...[
                                                        const SizedBox(
                                                            width: 6),
                                                        StatusDot(
                                                          color: status.healthy,
                                                          size: 7,
                                                        ),
                                                      ],
                                                    ],
                                                  ),
                                                  const SizedBox(height: 4),
                                                  Text(
                                                    'Room ${c.venue.isNotEmpty ? c.venue : "—"} · ${c.faculty}',
                                                    style: context.secondary
                                                        .copyWith(
                                                      color: isOngoing
                                                          ? colors
                                                              .onPrimaryContainer
                                                              .withValues(
                                                                  alpha: 0.82)
                                                          : context
                                                              .textSecondaryColor,
                                                    ),
                                                    maxLines: 2,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                  ),
                                                  if (isOngoing) ...[
                                                    const SizedBox(height: 12),
                                                    PixelWavyProgress(
                                                      value: c
                                                          .progress(now)
                                                          .clamp(0.0, 1.0),
                                                      height: 11,
                                                      strokeWidth: 3.2,
                                                      waveAmplitude: 2.0,
                                                      color: status.healthy,
                                                      trackColor: colors
                                                          .onPrimaryContainer
                                                          .withValues(
                                                              alpha: 0.16),
                                                    ),
                                                  ],
                                                ],
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    );
                                  },
                                );
                              }

                              return RefreshIndicator(
                                onRefresh: () => ref
                                    .read(dashboardViewModelProvider.notifier)
                                    .refresh(),
                                color: colors.primary,
                                backgroundColor: context.surfaceColor,
                                child: dayContent,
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
}
