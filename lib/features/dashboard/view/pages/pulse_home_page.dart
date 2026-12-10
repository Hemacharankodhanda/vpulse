import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/common/widgets/app_empty_state.dart';
import '../../../../core/common/widgets/error_panel.dart';
import '../../../../core/common/widgets/hero_card.dart';
import '../../../../core/common/widgets/pixel_grouped_list.dart';
import '../../../../core/common/widgets/pixel_loading.dart';
import '../../../../core/common/widgets/pixel_motion.dart';
import '../../../../core/common/widgets/pixel_shapes.dart';
import '../../../../core/common/widgets/pressable_scale.dart';
import '../../../../core/common/widgets/rounded_pill.dart';
import '../../../../core/common/widgets/shimmer_skeleton.dart';
import '../../../../core/common/widgets/stat_text.dart';
import '../../../../core/common/widgets/status_dot.dart';
import '../../../../core/errors/failure.dart';
import '../../../../core/theme/radii.dart';
import '../../../../core/theme/spacing.dart';
import '../../../../core/theme/status_colors.dart';
import '../../../../core/theme/tokens.dart';
import '../../../auth/view/pages/semester_selection_page.dart';
import '../../../auth/viewmodel/semester_viewmodel.dart';
import '../../../profile/view/pages/profile_page.dart';
import '../../../timetable/model/timetable_class.dart';
import '../../model/dashboard_data.dart';
import '../../viewmodel/dashboard_viewmodel.dart';

class PulseHomePage extends ConsumerWidget {
  final VoidCallback onNavigateToAttendance;
  final VoidCallback onNavigateToSchedule;
  final VoidCallback onNavigateToAcademics;
  final VoidCallback onNavigateToCampus;

  const PulseHomePage({
    super.key,
    required this.onNavigateToAttendance,
    required this.onNavigateToSchedule,
    required this.onNavigateToAcademics,
    required this.onNavigateToCampus,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(dashboardViewModelProvider);

    return Scaffold(
      backgroundColor: context.canvasColor,
      body: SafeArea(
        bottom: false,
        child: switch (state) {
          AsyncLoading() => _buildSkeleton(context),
          AsyncError(:final error) => Center(
              child: Padding(
                padding: AppSpacing.screenPadding,
                child: ErrorPanel(
                  failure: error is Failure
                      ? error
                      : UnexpectedFailure(error.toString()),
                  onRetry: () =>
                      ref.read(dashboardViewModelProvider.notifier).refresh(),
                ),
              ),
            ),
          AsyncData(:final value) => _buildContent(context, ref, value),
        },
      ),
    );
  }

  Widget _buildContent(BuildContext context, WidgetRef ref, DashboardData data) {
    final now = DateTime.now();
    final todayClasses = data.getTodayClasses(now);
    final ongoing = data.getOngoingClass(now);
    final upcoming = data.getNextUpcomingClass(now);
    final currentSemester = ref.watch(selectedSemesterProvider);

    final overall = data.overallAttendancePercentage;
    final below75Count =
        data.attendance.where((a) => a.attendancePercentage < 75.0).length;
    final cgpaValue = data.gradeHistory.effectiveCgpa > 0.0
        ? data.gradeHistory.effectiveCgpa
        : data.gradeHistory.cgpa;
    final creditsEarned = data.gradeHistory.creditsEarned;
    final nowMinutes = now.hour * 60 + now.minute;
    final remainingClassesCount = todayClasses
        .where((c) => c.endMinutes > nowMinutes)
        .length;

    final colors = context.colors;
    final status = context.statusColors;

    return RefreshIndicator(
      onRefresh: () => ref.read(dashboardViewModelProvider.notifier).refresh(),
      color: colors.primary,
      backgroundColor: context.surfaceColor,
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(
          parent: BouncingScrollPhysics(),
        ),
        slivers: [
          // 1. Header
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.gutter,
                20,
                AppSpacing.gutter,
                20,
              ),
              child: _buildHeader(context, ref, data, currentSemester?.name),
            ),
          ),

          // 2. Current / Upcoming Lecture M3 Tonal Hero
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.gutter),
              child: PixelEntrance(
                index: 0,
                child: _buildCurrentClassHero(
                  context,
                  ongoing: ongoing,
                  upcoming: upcoming,
                ),
              ),
            ),
          ),

          const SliverToBoxAdapter(
            child: SizedBox(height: AppSpacing.sm),
          ),

          // 3. Google Pixel Tonal Bento Stat Cards side-by-side
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.gutter),
              child: PixelEntrance(
                index: 1,
                child: Row(
                  children: [
                    Expanded(
                      child: PressableScale(
                        onTap: onNavigateToAttendance,
                        child: Container(
                          padding: const EdgeInsets.all(18),
                          decoration: BoxDecoration(
                            color: colors.secondaryContainer,
                            borderRadius: AppRadii.cardBorder,
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  PixelShapeBadge(
                                    kind: PixelShapeKind.squircle,
                                    size: 32,
                                    backgroundColor: colors.onSecondaryContainer
                                        .withValues(alpha: 0.12),
                                    icon: Icons.check_circle_outline_rounded,
                                    iconSize: 17,
                                    iconColor: colors.onSecondaryContainer,
                                  ),
                                  Icon(
                                    Icons.arrow_outward_rounded,
                                    size: 15,
                                    color: colors.onSecondaryContainer
                                        .withValues(alpha: 0.65),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              StatText(
                                label: 'ATTENDANCE',
                                value: '${overall.toStringAsFixed(1)}%',
                                valueColor: colors.onSecondaryContainer,
                              ),
                              const SizedBox(height: 10),
                              PixelLinearProgress(
                                value: (overall / 100.0).clamp(0.0, 1.0),
                                height: 6,
                                color: colors.primary,
                                trackColor: colors.onSecondaryContainer
                                    .withValues(alpha: 0.14),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                data.attendance.isEmpty
                                    ? 'Target 75% per course'
                                    : below75Count > 0
                                        ? '$below75Count ${below75Count == 1 ? 'course' : 'courses'} below 75%'
                                        : 'All ${data.attendance.length} courses ≥ 75%',
                                style: context.meta.copyWith(
                                  fontSize: 11,
                                  color: colors.onSecondaryContainer
                                      .withValues(alpha: 0.78),
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: PressableScale(
                        onTap: onNavigateToAcademics,
                        child: Container(
                          padding: const EdgeInsets.all(18),
                          decoration: BoxDecoration(
                            color: colors.tertiaryContainer,
                            borderRadius: AppRadii.cardBorder,
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  PixelShapeBadge(
                                    kind: PixelShapeKind.scallop8,
                                    size: 32,
                                    backgroundColor: colors.onTertiaryContainer
                                        .withValues(alpha: 0.12),
                                    icon: Icons.school_outlined,
                                    iconSize: 17,
                                    iconColor: colors.onTertiaryContainer,
                                  ),
                                  Icon(
                                    Icons.arrow_outward_rounded,
                                    size: 15,
                                    color: colors.onTertiaryContainer
                                        .withValues(alpha: 0.65),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              StatText(
                                label: 'CGPA',
                                value: cgpaValue > 0.0
                                    ? cgpaValue.toStringAsFixed(2)
                                    : '—',
                                valueColor: colors.onTertiaryContainer,
                              ),
                              const SizedBox(height: 10),
                              PixelWavyProgress(
                                value: (cgpaValue / 10.0).clamp(0.0, 1.0),
                                height: 7,
                                strokeWidth: 2.2,
                                waveAmplitude: 1.3,
                                color: colors.tertiary,
                                trackColor: colors.onTertiaryContainer
                                    .withValues(alpha: 0.14),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                creditsEarned > 0
                                    ? '${creditsEarned.toStringAsFixed(creditsEarned % 1 == 0 ? 0 : 1)} credits earned'
                                    : 'Academic standing',
                                style: context.meta.copyWith(
                                  fontSize: 11,
                                  color: colors.onTertiaryContainer
                                      .withValues(alpha: 0.78),
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),

          const SliverToBoxAdapter(
            child: SizedBox(height: AppSpacing.xl),
          ),

          // 4. Section Header: Schedule
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.gutter),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const RoundedEyebrow("TODAY'S SCHEDULE"),
                      if (todayClasses.isNotEmpty) ...[
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: colors.primaryContainer,
                            borderRadius: AppRadii.pillBorder,
                          ),
                          child: Text(
                            remainingClassesCount > 0
                                ? '$remainingClassesCount left'
                                : 'Done',
                            style: context.meta.copyWith(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              color: colors.onPrimaryContainer,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  PressableScale(
                    onTap: onNavigateToSchedule,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: context.surfaceWellColor,
                        borderRadius: AppRadii.pillBorder,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'View all',
                            style: context.meta.copyWith(
                              color: colors.primary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(width: 2),
                          Icon(
                            Icons.chevron_right_rounded,
                            size: 16,
                            color: colors.primary,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          const SliverToBoxAdapter(
            child: SizedBox(height: AppSpacing.sm),
          ),

          // 5. Today's Schedule as Pixel Settings-style grouped cards
          if (todayClasses.isEmpty)
            const SliverToBoxAdapter(
              child: AppEmptyState(
                icon: Icons.calendar_today_outlined,
                title: 'No classes today',
                description:
                    'You have no scheduled instructional periods today.',
              ),
            )
          else
            SliverToBoxAdapter(
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: AppSpacing.gutter),
                child: PixelGroupedList(
                  children: [
                    for (int index = 0; index < todayClasses.length; index++)
                      PixelEntrance(
                        index: index,
                        slideOffsetY: 8,
                        child: PixelGroupedItem(
                          index: index,
                          total: todayClasses.length,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 12,
                          ),
                          child: _buildTodayClassRow(
                            context,
                            classItem: todayClasses[index],
                            now: now,
                            status: status,
                            showDivider: false,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),

          const SliverToBoxAdapter(
            child: SizedBox(height: 112),
          ),
        ],
      ),
    );
  }

  ({String primary, String secondary}) _roomParts(TimetableClass c) {
    if (c.roomNo.isNotEmpty) {
      return (
        primary: c.roomNo,
        secondary: c.block.replaceAll(' ALL', '').trim(),
      );
    }
    final raw = c.venue.trim();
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

  Widget _buildTodayClassRow(
    BuildContext context, {
    required TimetableClass classItem,
    required DateTime now,
    required StatusColors status,
    required bool showDivider,
  }) {
    final colors = context.colors;
    final currentMinutes = now.hour * 60 + now.minute;
    final isCurrent = classItem.isOngoingAt(now, classItem.day);
    final isPast = currentMinutes >= classItem.endMinutes && !isCurrent;
    final room = _roomParts(classItem);

    return PressableScale(
      onTap: onNavigateToSchedule,
      child: Opacity(
        opacity: isPast ? 0.50 : 1.0,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Container(
              width: 68,
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 7),
              decoration: BoxDecoration(
                color: isCurrent
                    ? status.healthyContainer
                    : context.surfaceWellColor,
                borderRadius: AppRadii.innerBorder,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (isCurrent) ...[
                        StatusDot(color: status.healthy, size: 5.5),
                        const SizedBox(width: 4),
                      ],
                      Text(
                        classItem.startTime,
                        style: TextStyle(
                          fontFamily: context.rowTitle.fontFamily,
                          fontSize: 12.5,
                          fontFeatures: const [FontFeature.tabularFigures()],
                          fontWeight:
                              isCurrent ? FontWeight.w700 : FontWeight.w600,
                          color: isCurrent
                              ? status.onHealthyContainer
                              : context.textPrimaryColor,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 1),
                  Text(
                    classItem.endTime,
                    style: context.meta.copyWith(
                      fontSize: 10.5,
                      fontFeatures: const [FontFeature.tabularFigures()],
                      color: isCurrent
                          ? status.onHealthyContainer.withValues(alpha: 0.78)
                          : context.textMetaColor,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    classItem.courseName,
                    style: context.rowTitle.copyWith(fontSize: 14),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (classItem.faculty.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      classItem.faculty,
                      style: context.secondary.copyWith(fontSize: 12),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                  if (classItem.courseCode.isNotEmpty ||
                      classItem.slot.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      [
                        if (classItem.courseCode.isNotEmpty)
                          classItem.courseCode,
                        if (classItem.slot.isNotEmpty) classItem.slot,
                      ].join(' · '),
                      style: context.meta.copyWith(fontSize: 11),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 10),
            Container(
              constraints: const BoxConstraints(minWidth: 50),
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              decoration: BoxDecoration(
                color: classItem.isLab
                    ? colors.tertiaryContainer
                    : context.surfaceWellColor,
                borderRadius: AppRadii.innerBorder,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    room.primary,
                    style: TextStyle(
                      fontFamily: context.rowTitle.fontFamily,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: classItem.isLab
                          ? colors.onTertiaryContainer
                          : context.textPrimaryColor,
                    ),
                  ),
                  if (room.secondary.isNotEmpty)
                    Text(
                      room.secondary,
                      style: context.meta.copyWith(
                        fontSize: 10,
                        color: (classItem.isLab
                                ? colors.onTertiaryContainer
                                : context.textMetaColor)
                            .withValues(alpha: 0.8),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(
    BuildContext context,
    WidgetRef ref,
    DashboardData data,
    String? semesterName,
  ) {
    final colors = context.colors;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _getGreeting(),
                    style: context.secondary.copyWith(
                      color: colors.primary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    data.profile.studentName.isNotEmpty
                        ? data.profile.studentName
                        : 'Student Overview',
                    style: context.pageTitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                RoundedIconButton(
                  icon: Icons.refresh_rounded,
                  onTap: () =>
                      ref.read(dashboardViewModelProvider.notifier).refresh(),
                ),
                const SizedBox(width: 8),
                PressableScale(
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (context) => ProfilePage(data: data),
                      ),
                    );
                  },
                  child: PixelShapeBadge(
                    kind: PixelShapeKind.clover4,
                    size: 40,
                    backgroundColor: colors.primaryContainer,
                    icon: Icons.person_outline_rounded,
                    iconSize: 20,
                    iconColor: colors.onPrimaryContainer,
                  ),
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 12),
        RoundedSemesterChip(
          label: semesterName ?? 'Select Semester',
          maxWidth: 230,
          onTap: () => SemesterSelectionPage.showAsBottomSheet(context),
        ),
      ],
    );
  }

  Widget _buildCurrentClassHero(
    BuildContext context, {
    required TimetableClass? ongoing,
    required TimetableClass? upcoming,
  }) {
    final target = ongoing ?? upcoming;
    final isOngoing = ongoing != null;
    final colors = context.colors;
    final status = context.statusColors;

    if (target == null) {
      return HeroCard(
        padding: EdgeInsets.zero,
        child: ClipRRect(
          borderRadius: AppRadii.heroBorder,
          child: Stack(
            children: [
              Positioned(
                right: -34,
                top: -42,
                child: PixelWatermarkShape(
                  kind: PixelShapeKind.scallop12,
                  size: 165,
                  color: colors.primary.withValues(alpha: 0.08),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(20),
                child: Row(
                  children: [
                    PixelShapeBadge(
                      kind: PixelShapeKind.scallop12,
                      size: 48,
                      backgroundColor: colors.primaryContainer,
                      icon: Icons.wb_sunny_outlined,
                      iconSize: 22,
                      iconColor: colors.onPrimaryContainer,
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'All clear for now',
                            style: context.rowTitle,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'No lectures scheduled right now',
                            style: context.secondary,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    }

    final now = DateTime.now();
    final remainingMinutes = isOngoing
        ? math.max(0, target.endMinutes - (now.hour * 60 + now.minute))
        : math.max(0, target.startMinutes - (now.hour * 60 + now.minute));

    final progressVal = isOngoing ? target.progress(now) : 0.0;
    final room = _roomParts(target);

    return PressableScale(
      onTap: onNavigateToSchedule,
      child: Container(
        decoration: BoxDecoration(
          color: colors.primaryContainer,
          borderRadius: AppRadii.heroBorder,
          boxShadow: context.cardShadow,
        ),
        child: ClipRRect(
          borderRadius: AppRadii.heroBorder,
          child: Stack(
            children: [
              Positioned(
                right: -32,
                top: -42,
                child: PixelWatermarkShape(
                  kind: PixelShapeKind.scallop12,
                  size: 175,
                  color: colors.primary.withValues(alpha: 0.11),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        PixelLiveBadge(
                          label: isOngoing ? 'LIVE NOW' : 'UP NEXT',
                          color: isOngoing ? status.healthy : colors.primary,
                          textColor: isOngoing ? Colors.white : colors.onPrimary,
                        ),
                        const Spacer(),
                        Text(
                          isOngoing
                              ? '$remainingMinutes min left'
                              : 'in $remainingMinutes min',
                          style: context.meta.copyWith(
                            color: colors.onPrimaryContainer,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                target.courseName,
                                style: TextStyle(
                                  fontFamily: context.pageTitle.fontFamily,
                                  fontSize: 20,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: -0.3,
                                  color: colors.onPrimaryContainer,
                                ),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                              const SizedBox(height: 5),
                              Text(
                                [
                                  '${target.startTime} – ${target.endTime}',
                                  if (target.faculty.isNotEmpty) target.faculty,
                                ].join(' · '),
                                style: context.secondary.copyWith(
                                  color: colors.onPrimaryContainer
                                      .withValues(alpha: 0.82),
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        Container(
                          constraints: const BoxConstraints(minWidth: 60),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: colors.primary,
                            borderRadius: AppRadii.innerBorder,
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
                                  color: colors.onPrimary,
                                ),
                              ),
                              if (room.secondary.isNotEmpty)
                                Text(
                                  room.secondary,
                                  style: context.meta.copyWith(
                                    fontSize: 10.5,
                                    color: colors.onPrimary
                                        .withValues(alpha: 0.82),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    PixelWavyProgress(
                      value: progressVal.clamp(0.0, 1.0),
                      height: 12,
                      strokeWidth: 3.5,
                      waveAmplitude: 2.2,
                      color: isOngoing ? status.healthy : colors.primary,
                      trackColor:
                          colors.onPrimaryContainer.withValues(alpha: 0.16),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSkeleton(BuildContext context) {
    return const Padding(
      padding: AppSpacing.screenPadding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(height: 20),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ShimmerSkeleton(width: 100, height: 14),
                    SizedBox(height: 8),
                    ShimmerSkeleton(width: 200, height: 28),
                  ],
                ),
              ),
              PixelLoadingIndicator(contained: true, size: 42),
            ],
          ),
          SizedBox(height: 24),
          ShimmerSkeleton(height: 132, borderRadius: AppRadii.heroBorder),
          SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: ShimmerSkeleton(
                  height: 92,
                  borderRadius: AppRadii.cardBorder,
                ),
              ),
              SizedBox(width: 12),
              Expanded(
                child: ShimmerSkeleton(
                  height: 92,
                  borderRadius: AppRadii.cardBorder,
                ),
              ),
            ],
          ),
          SizedBox(height: 28),
          ShimmerSkeleton(width: 130, height: 16),
          SizedBox(height: 16),
          ShimmerSkeleton(height: 64, borderRadius: AppRadii.cardBorder),
          SizedBox(height: 10),
          ShimmerSkeleton(height: 64, borderRadius: AppRadii.cardBorder),
        ],
      ),
    );
  }

  String _getGreeting() {
    final hour = DateTime.now().hour;
    if (hour < 12) return 'Good morning';
    if (hour < 17) return 'Good afternoon';
    return 'Good evening';
  }
}
