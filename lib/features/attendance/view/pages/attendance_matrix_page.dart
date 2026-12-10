import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/common/widgets/app_empty_state.dart';
import '../../../../core/common/widgets/error_panel.dart';
import '../../../../core/common/widgets/liquid_glass.dart';
import '../../../../core/common/widgets/pixel_loading.dart';
import '../../../../core/common/widgets/pixel_motion.dart';
import '../../../../core/common/widgets/pixel_shapes.dart';
import '../../../../core/common/widgets/pressable_scale.dart';
import '../../../../core/common/widgets/rolling_text.dart';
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
import '../../model/attendance_item.dart';
import '../../viewmodel/attendance_viewmodel.dart';

enum AttendanceCategory { theory, lab }

class AttendanceMatrixPage extends ConsumerStatefulWidget {
  const AttendanceMatrixPage({super.key});

  @override
  ConsumerState<AttendanceMatrixPage> createState() =>
      _AttendanceMatrixPageState();
}

class _AttendanceMatrixPageState extends ConsumerState<AttendanceMatrixPage> {
  late final PageController _pageController;
  AttendanceCategory _selectedCategory = AttendanceCategory.theory;

  @override
  void initState() {
    super.initState();
    _pageController = PageController(initialPage: _selectedCategory.index);
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _onCategoryTapped(AttendanceCategory category) {
    if (_selectedCategory == category) return;
    HapticFeedback.selectionClick();
    setState(() {
      _selectedCategory = category;
    });
    _pageController.animateToPage(
      category.index,
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(attendanceViewModelProvider);

    return Scaffold(
      backgroundColor: context.canvasColor,
      body: SafeArea(
        bottom: false,
        child: switch (state) {
          AsyncLoading() => _buildSkeleton(context),
          AsyncError(:final error) => RefreshIndicator(
              onRefresh: () =>
                  ref.read(attendanceViewModelProvider.notifier).refresh(),
              color: context.colors.primary,
              backgroundColor: context.surfaceColor,
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(
                  parent: BouncingScrollPhysics(),
                ),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.gutter,
                    24,
                    AppSpacing.gutter,
                    112,
                  ),
                  child: ErrorPanel(
                    failure: error is Failure
                        ? error
                        : UnexpectedFailure(error.toString()),
                    onRetry: () => ref
                        .read(attendanceViewModelProvider.notifier)
                        .refresh(),
                  ),
                ),
              ),
            ),
          AsyncData(:final value) => _buildContent(context, value),
        },
      ),
    );
  }

  Widget _buildContent(BuildContext context, List<AttendanceItem> list) {
    final currentSemester = ref.watch(selectedSemesterProvider);
    final colors = context.colors;

    final theoryList = list.where((a) => a.isTheory).toList();
    final labList = list.where((a) => a.isLab).toList();

    theoryList.sort(
      (a, b) =>
          a.marginToBunk(target: 75.0).compareTo(b.marginToBunk(target: 75.0)),
    );
    labList.sort(
      (a, b) =>
          a.marginToBunk(target: 75.0).compareTo(b.marginToBunk(target: 75.0)),
    );

    int theoryAttended = 0;
    int theoryConducted = 0;
    for (final a in theoryList) {
      theoryAttended += a.attendedClasses;
      theoryConducted += a.totalClasses;
    }
    final theoryPct =
        theoryConducted > 0 ? (theoryAttended / theoryConducted * 100) : 0.0;

    int labAttended = 0;
    int labConducted = 0;
    for (final a in labList) {
      labAttended += a.attendedClasses;
      labConducted += a.totalClasses;
    }
    final labPct = labConducted > 0 ? (labAttended / labConducted * 100) : 0.0;

    final (activePct, _) = switch (_selectedCategory) {
      AttendanceCategory.theory => (theoryPct, theoryList.length),
      AttendanceCategory.lab => (labPct, labList.length),
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // 1. Page Header & Semester Picker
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
              const RoundedEyebrow('ACADEMIC COMPLIANCE'),
              const SizedBox(height: 6),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Flexible(
                    child: Text(
                      'Attendance',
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
                            .read(attendanceViewModelProvider.notifier)
                            .refresh(),
                      ),
                      const SizedBox(width: 8),
                      RoundedSemesterChip(
                        label: currentSemester?.name ?? 'Semester',
                        onTap: () =>
                            SemesterSelectionPage.showAsBottomSheet(context),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ),

        // 2. Material You Overall Attendance Hero Card
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.gutter),
          child: PixelEntrance(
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
                      right: -30,
                      top: -40,
                      child: PixelWatermarkShape(
                        kind: PixelShapeKind.scallop12,
                        size: 165,
                        color: colors.primary.withValues(alpha: 0.11),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    RollingText(
                                      '${activePct.toStringAsFixed(1)}%',
                                      style: context.keyNumber.copyWith(
                                        color: colors.onPrimaryContainer,
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 11,
                                        vertical: 4,
                                      ),
                                      decoration: BoxDecoration(
                                        color: colors.primary,
                                        borderRadius: AppRadii.pillBorder,
                                      ),
                                      child: Text(
                                        'Overall Attendance',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontFamily: context.rowTitle.fontFamily,
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                          color: colors.onPrimary,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 12),
                              PixelWavyRing(
                                value: (activePct / 100.0).clamp(0.0, 1.0),
                                size: 54,
                                strokeWidth: 3.5,
                                waveAmplitude: 1.6,
                                waveCount: 7,
                                color: colors.primary,
                                trackColor: colors.onPrimaryContainer
                                    .withValues(alpha: 0.16),
                                centerChild: Icon(
                                  Icons.fact_check_outlined,
                                  size: 20,
                                  color: colors.primary,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),
                          PixelLinearProgress(
                            value: (activePct / 100.0).clamp(0.0, 1.0),
                            height: 10,
                            color: colors.primary,
                            trackColor: colors.onPrimaryContainer
                                .withValues(alpha: 0.16),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),

        const SizedBox(height: AppSpacing.md),

        // 3. Theory / Lab M3 pill segmented switcher
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.gutter),
          child: RoundedSegmentedTabs(
            labels: const ['Theory', 'Lab'],
            selectedIndex: _selectedCategory.index,
            expandItems: true,
            pageController: _pageController,
            onChanged: (index) =>
                _onCategoryTapped(AttendanceCategory.values[index]),
          ),
        ),

        const SizedBox(height: 12),

        // 4. Sliding List Views
        Expanded(
          child: RefreshIndicator(
            onRefresh: () =>
                ref.read(attendanceViewModelProvider.notifier).refresh(),
            color: colors.primary,
            backgroundColor: context.surfaceColor,
            child: list.isEmpty
                ? ListView(
                    physics: const AlwaysScrollableScrollPhysics(
                      parent: BouncingScrollPhysics(),
                    ),
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.gutter,
                      32,
                      AppSpacing.gutter,
                      112,
                    ),
                    children: const [
                      AppEmptyState(
                        icon: Icons.assignment_turned_in_outlined,
                        title: 'No attendance records',
                        description:
                            'Attendance records for the current semester have not been registered yet.',
                      ),
                    ],
                  )
                : PageView(
                    controller: _pageController,
                    physics: const AlwaysScrollableScrollPhysics(
                      parent: BouncingScrollPhysics(),
                    ),
                    onPageChanged: (index) {
                      final newCategory = AttendanceCategory.values[index];
                      if (_selectedCategory != newCategory) {
                        HapticFeedback.selectionClick();
                        setState(() {
                          _selectedCategory = newCategory;
                        });
                      }
                    },
                    children: [
                      _buildCategoryListView(
                        context,
                        courses: theoryList,
                        categoryPct: theoryPct,
                        category: AttendanceCategory.theory,
                      ),
                      _buildCategoryListView(
                        context,
                        courses: labList,
                        categoryPct: labPct,
                        category: AttendanceCategory.lab,
                      ),
                    ],
                  ),
          ),
        ),
      ],
    );
  }

  Widget _buildCategoryListView(
    BuildContext context, {
    required List<AttendanceItem> courses,
    required double categoryPct,
    required AttendanceCategory category,
  }) {
    final isTheory = category == AttendanceCategory.theory;
    final title = isTheory ? 'Theory Courses' : 'Laboratory Courses';
    final colors = context.colors;

    final Widget content;
    if (courses.isEmpty) {
      content = ListView(
        physics: const AlwaysScrollableScrollPhysics(
          parent: BouncingScrollPhysics(),
        ),
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.gutter,
          28,
          AppSpacing.gutter,
          112,
        ),
        children: [
          AppEmptyState(
            icon: isTheory ? Icons.menu_book_outlined : Icons.science_outlined,
            title: 'No $title',
            description:
                'No ${isTheory ? 'theory' : 'laboratory'} subjects registered in this semester.',
          ),
        ],
      );
    } else {
      content = ListView(
        physics: const AlwaysScrollableScrollPhysics(
          parent: BouncingScrollPhysics(),
        ),
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.gutter,
          4,
          AppSpacing.gutter,
          112,
        ),
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 4, bottom: 10),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                RoundedEyebrow(title),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: context.surfaceWellColor,
                    borderRadius: AppRadii.pillBorder,
                  ),
                  child: Text(
                    '${courses.length} courses · ${categoryPct.toStringAsFixed(1)}%',
                    style: context.meta,
                  ),
                ),
              ],
            ),
          ),
          for (int i = 0; i < courses.length; i++) ...[
            PixelEntrance(
              index: i,
              slideOffsetY: 8,
              child: _CourseAttendanceRow(
                item: courses[i],
                showDivider: false,
              ),
            ),
            if (i < courses.length - 1) const SizedBox(height: 12),
          ],
        ],
      );
    }

    return RefreshIndicator(
      onRefresh: () => ref.read(attendanceViewModelProvider.notifier).refresh(),
      color: colors.primary,
      backgroundColor: context.surfaceColor,
      child: content,
    );
  }

  Widget _buildSkeleton(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.symmetric(horizontal: AppSpacing.gutter, vertical: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ShimmerSkeleton(width: 120, height: 14),
                    SizedBox(height: 8),
                    ShimmerSkeleton(width: 160, height: 28),
                  ],
                ),
              ),
              PixelLoadingIndicator(contained: true, size: 42),
            ],
          ),
          SizedBox(height: 18),
          ShimmerSkeleton(height: 108, borderRadius: AppRadii.heroBorder),
          SizedBox(height: 16),
          ShimmerSkeleton(height: 46, borderRadius: AppRadii.pillBorder),
          SizedBox(height: 20),
          ShimmerSkeleton(height: 64, borderRadius: AppRadii.cardBorder),
          SizedBox(height: 10),
          ShimmerSkeleton(height: 64, borderRadius: AppRadii.cardBorder),
          SizedBox(height: 10),
          ShimmerSkeleton(height: 64, borderRadius: AppRadii.cardBorder),
        ],
      ),
    );
  }
}

class _CourseAttendanceRow extends ConsumerWidget {
  final AttendanceItem item;
  final bool showDivider;

  const _CourseAttendanceRow({
    required this.item,
    required this.showDivider,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final simState = ref.watch(attendanceSimulationProvider);
    final missOffset = simState.missOffsets[item.courseId] ?? 0;
    final attendOffset = simState.attendOffsets[item.courseId] ?? 0;

    final projectedPct = item.projectPercentage(
      additionalAttended: attendOffset,
      additionalMissed: missOffset,
    );

    final bunkMargin = item.marginToBunk(target: 75.0);
    final classesNeeded = item.classesNeededToReach(target: 75.0);
    final colors = context.colors;
    final status = context.statusColors;

    final bool isBelow = projectedPct < 75.0;
    final bool isEdge = !isBelow && bunkMargin == 0;
    final Color statusColor = isBelow
        ? status.destructive
        : isEdge
            ? status.warning
            : status.healthy;
    final Color statusContainer = isBelow
        ? status.destructiveContainer
        : isEdge
            ? status.warningContainer
            : status.healthyContainer;
    final Color onStatusContainer = isBelow
        ? status.onDestructiveContainer
        : isEdge
            ? status.onWarningContainer
            : status.onHealthyContainer;
    final PixelShapeKind badgeShape = isBelow
        ? PixelShapeKind.softBurst
        : isEdge
            ? PixelShapeKind.clover4
            : PixelShapeKind.scallop8;

    final int projectedAttended = item.attendedClasses + attendOffset;
    final int projectedTotal = item.totalClasses + attendOffset + missOffset;
    final bool hasSimulation = attendOffset > 0 || missOffset > 0;

    final String statusLabel = projectedPct >= 75.0
        ? (bunkMargin > 0 ? 'Can skip $bunkMargin' : 'At limit')
        : 'Attend $classesNeeded more';

    return PressableScale(
      onTap: () => _showCourseDetailSheet(context, ref, item),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: context.surfaceColor,
          borderRadius: AppRadii.cardBorder,
          border: context.cardBorder,
          boxShadow: context.cardShadow,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                PixelShapeBadge(
                  kind: badgeShape,
                  size: 60,
                  backgroundColor: statusContainer,
                  child: RollingText(
                    '${projectedPct.round()}%',
                    style: TextStyle(
                      fontFamily: context.keyNumber.fontFamily,
                      fontSize: projectedPct.round() >= 100 ? 15.5 : 17.5,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.5,
                      color: onStatusContainer,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.courseName,
                        style: context.rowTitle.copyWith(fontSize: 15),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 5),
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: item.isLab
                                  ? colors.tertiaryContainer
                                  : colors.secondaryContainer,
                              borderRadius: AppRadii.pillBorder,
                            ),
                            child: Text(
                              item.isLab ? 'LAB' : 'THEORY',
                              style: TextStyle(
                                fontFamily: context.meta.fontFamily,
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                color: item.isLab
                                    ? colors.onTertiaryContainer
                                    : colors.onSecondaryContainer,
                              ),
                            ),
                          ),
                          Text(
                            [
                              item.courseCode,
                              if (item.courseSlot.isNotEmpty) item.courseSlot,
                            ].join(' · '),
                            style: context.meta,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            PixelLinearProgress(
              value: (projectedPct / 100.0).clamp(0.0, 1.0),
              height: 8,
              color: statusColor,
              trackColor: context.surfaceWellColor,
              threshold: 0.75,
              thresholdColor: context.textMetaColor,
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                RollingText(
                  '$projectedAttended',
                  style: context.rowTitle.copyWith(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  '/$projectedTotal',
                  style: context.secondary.copyWith(
                    fontSize: 13.5,
                    color: context.textSecondaryColor,
                  ),
                ),
                if (hasSimulation) ...[
                  const SizedBox(width: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: colors.primaryContainer,
                      borderRadius: AppRadii.pillBorder,
                    ),
                    child: Text(
                      'Sim',
                      style: context.meta.copyWith(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: colors.onPrimaryContainer,
                      ),
                    ),
                  ),
                ],
                const Spacer(),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: statusContainer,
                    borderRadius: AppRadii.pillBorder,
                  ),
                  child: Text(
                    statusLabel,
                    style: context.meta.copyWith(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: onStatusContainer,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  void _showCourseDetailSheet(
    BuildContext context,
    WidgetRef ref,
    AttendanceItem course,
  ) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => _CourseDetailSheet(course: course),
    );
  }
}

class _CourseDetailSheet extends ConsumerWidget {
  final AttendanceItem course;

  const _CourseDetailSheet({required this.course});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final simState = ref.watch(attendanceSimulationProvider);
    final missOffset = simState.missOffsets[course.courseId] ?? 0;
    final attendOffset = simState.attendOffsets[course.courseId] ?? 0;

    final projectedPct = course.projectPercentage(
      additionalAttended: attendOffset,
      additionalMissed: missOffset,
    );
    final isProjectedSafe = projectedPct >= 75.0;

    final bunkMargin = course.marginToBunk(target: 75.0);
    final classesNeeded = course.classesNeededToReach(target: 75.0);
    final status = context.statusColors;
    final colors = context.colors;

    final effectiveCourseId =
        course.courseId.isNotEmpty ? course.courseId : course.courseCode;
    final effectiveCourseTypeCode = course.courseTypeCode.isNotEmpty
        ? course.courseTypeCode
        : (course.isLab ? 'LO' : 'ETH');

    final detailAsync = ref.watch(
      attendanceDetailProvider((
        courseId: effectiveCourseId,
        courseType: effectiveCourseTypeCode,
      )),
    );

    return DraggableScrollableSheet(
      initialChildSize: 0.85,
      minChildSize: 0.45,
      maxChildSize: 0.95,
      builder: (context, scrollController) {
        return LiquidGlassSheet(
          showHandle: true,
          child: Expanded(
            child: Column(
              children: [
                // Sheet Header
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.gutter,
                    6,
                    AppSpacing.gutter,
                    10,
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              course.courseName,
                              style: context.rowTitle,
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${course.courseCode} · Slot ${course.courseSlot} · ${course.faculty}',
                              style: context.secondary,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: colors.secondaryContainer,
                          borderRadius: AppRadii.pillBorder,
                        ),
                        child: Text(
                          course.isLab ? 'LAB' : 'THEORY',
                          style: context.meta.copyWith(
                            color: colors.onSecondaryContainer,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                Divider(color: context.hairlineColor),

                // Bunk simulator header
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.gutter,
                    vertical: 10,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Text(
                            '${projectedPct.toStringAsFixed(1)}%',
                            style: context.keyNumber.copyWith(
                              color: isProjectedSafe
                                  ? status.healthy
                                  : status.destructive,
                            ),
                          ),
                          const SizedBox(width: 12),
                          CustomPaint(
                            size: const Size(18, 18),
                            painter: AttendanceCirclePainter(
                              percentage: projectedPct,
                              greenColor: status.healthy,
                              redColor: status.destructive,
                              strokeWidth: 2.2,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Text(
                            '${course.attendedClasses + attendOffset} / ${course.totalClasses + attendOffset + missOffset}',
                            style: context.secondary.copyWith(
                              fontWeight: FontWeight.w600,
                              color: context.textPrimaryColor,
                            ),
                          ),
                          const SizedBox(width: 4),
                          Flexible(
                            child: Text(
                              'classes attended',
                              overflow: TextOverflow.ellipsis,
                              style: context.meta,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'After: ${projectedPct.toStringAsFixed(1)}% · ${isProjectedSafe ? (bunkMargin > 0 ? "Safe to skip $bunkMargin more" : "At limit") : "Attend $classesNeeded more"}',
                        style: TextStyle(
                          fontFamily: context.rowTitle.fontFamily,
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          color: isProjectedSafe
                              ? status.healthy
                              : status.destructive,
                        ),
                      ),
                      const SizedBox(height: 10),

                      Row(
                        children: [
                          Expanded(
                            child: _buildTonalStepper(
                              context: context,
                              label: 'Miss class',
                              count: missOffset,
                              onDecrement: () {
                                if (missOffset > 0) {
                                  ref
                                      .read(attendanceSimulationProvider.notifier)
                                      .setMissOffset(
                                          course.courseId, missOffset - 1);
                                }
                              },
                              onIncrement: () {
                                ref
                                    .read(attendanceSimulationProvider.notifier)
                                    .setMissOffset(
                                        course.courseId, missOffset + 1);
                              },
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: _buildTonalStepper(
                              context: context,
                              label: 'Attend class',
                              count: attendOffset,
                              onDecrement: () {
                                if (attendOffset > 0) {
                                  ref
                                      .read(attendanceSimulationProvider.notifier)
                                      .setAttendOffset(
                                          course.courseId, attendOffset - 1);
                                }
                              },
                              onIncrement: () {
                                ref
                                    .read(attendanceSimulationProvider.notifier)
                                    .setAttendOffset(
                                        course.courseId, attendOffset + 1);
                              },
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                Divider(color: context.hairlineColor),

                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.gutter,
                    10,
                    AppSpacing.gutter,
                    4,
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const RoundedEyebrow('ATTENDANCE REGISTER'),
                      if (missOffset > 0 || attendOffset > 0)
                        PressableScale(
                          onTap: () => ref
                              .read(attendanceSimulationProvider.notifier)
                              .reset(course.courseId),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: colors.primaryContainer,
                              borderRadius: AppRadii.pillBorder,
                            ),
                            child: Text(
                              'Reset',
                              style: context.meta.copyWith(
                                color: colors.onPrimaryContainer,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),

                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.gutter,
                    8,
                    AppSpacing.gutter,
                    8,
                  ),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 85,
                        child: Text(
                          'Date',
                          style: context.meta.copyWith(
                            fontWeight: FontWeight.w600,
                            color: context.textSecondaryColor,
                          ),
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Text(
                          'Day / Time',
                          style: context.meta.copyWith(
                            fontWeight: FontWeight.w600,
                            color: context.textSecondaryColor,
                          ),
                        ),
                      ),
                      const SizedBox(width: 14),
                      SizedBox(
                        width: 110,
                        child: Text(
                          'Present / Absent',
                          textAlign: TextAlign.end,
                          style: context.meta.copyWith(
                            fontWeight: FontWeight.w600,
                            color: context.textSecondaryColor,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Divider(height: 1, thickness: 1, color: context.hairlineColor),

                Expanded(
                  child: switch (detailAsync) {
                    AsyncLoading() => const SingleChildScrollView(
                        physics: NeverScrollableScrollPhysics(),
                        padding: EdgeInsets.symmetric(
                          horizontal: AppSpacing.gutter,
                          vertical: 12,
                        ),
                        child: Column(
                          children: [
                            Center(
                              child: PixelLoadingIndicator(
                                contained: true,
                                size: 42,
                              ),
                            ),
                            SizedBox(height: 14),
                            ShimmerSkeleton(height: 44),
                            SizedBox(height: 8),
                            ShimmerSkeleton(height: 44),
                            SizedBox(height: 8),
                            ShimmerSkeleton(height: 44),
                          ],
                        ),
                      ),
                    AsyncError(:final error) => Center(
                        child: Text(
                          'Failed to load register: $error',
                          style: context.secondary,
                        ),
                      ),
                    AsyncData(:final value) => value.isEmpty
                        ? Center(
                            child: Text(
                              'No attendance register logs recorded.',
                              style: context.meta,
                            ),
                          )
                        : ListView.separated(
                            controller: scrollController,
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.gutter,
                              vertical: 4,
                            ),
                            itemCount: value.length,
                            separatorBuilder: (context, index) => Divider(
                              height: 1,
                              thickness: 0.5,
                              color: context.hairlineColor,
                            ),
                            itemBuilder: (context, index) {
                              final rec = value[index];
                              final isPresent = rec.isPresent;
                              final isAbsent = rec.isAbsent;
                              final isOnDuty = rec.isOnDuty;
                              final Color statusColor = isPresent
                                  ? status.healthy
                                  : (isOnDuty
                                      ? status.warning
                                      : status.destructive);
                              final String statusText = rec.status.isNotEmpty
                                  ? rec.status
                                  : (isPresent
                                      ? 'Present'
                                      : (isAbsent ? 'Absent' : '-'));

                              return Padding(
                                padding:
                                    const EdgeInsets.symmetric(vertical: 12),
                                child: Row(
                                  children: [
                                    SizedBox(
                                      width: 85,
                                      child: Text(
                                        rec.date,
                                        style: context.secondary.copyWith(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w500,
                                          color: context.textPrimaryColor,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 14),
                                    Expanded(
                                      child: Text(
                                        rec.dayTime.isNotEmpty
                                            ? rec.dayTime
                                            : (rec.slot.isNotEmpty
                                                ? 'Slot ${rec.slot}'
                                                : '-'),
                                        style: context.secondary.copyWith(
                                          fontSize: 13,
                                        ),
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                    const SizedBox(width: 14),
                                    SizedBox(
                                      width: 110,
                                      child: Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.end,
                                        children: [
                                          StatusDot(
                                            color: statusColor,
                                            size: 6,
                                          ),
                                          const SizedBox(width: 6),
                                          Flexible(
                                            child: Text(
                                              statusText,
                                              textAlign: TextAlign.end,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                fontFamily:
                                                    context.rowTitle.fontFamily,
                                                fontSize: 13,
                                                fontWeight: FontWeight.w600,
                                                color: statusColor,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            },
                          ),
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildTonalStepper({
    required BuildContext context,
    required String label,
    required int count,
    required VoidCallback onDecrement,
    required VoidCallback onIncrement,
  }) {
    final colors = context.colors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: context.surfaceWellColor,
        borderRadius: AppRadii.innerBorder,
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          PressableScale(
            onTap: onDecrement,
            child: Container(
              width: 30,
              height: 30,
              decoration: BoxDecoration(
                color: context.surfaceColor,
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.remove_rounded,
                size: 16,
                color: colors.onSurface,
              ),
            ),
          ),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '$count',
                style: TextStyle(
                  fontFamily: context.rowTitle.fontFamily,
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: context.textPrimaryColor,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              Text(
                label,
                style: context.meta.copyWith(fontSize: 11),
              ),
            ],
          ),
          PressableScale(
            onTap: onIncrement,
            child: Container(
              width: 30,
              height: 30,
              decoration: BoxDecoration(
                color: colors.primaryContainer,
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.add_rounded,
                size: 16,
                color: colors.onPrimaryContainer,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class AttendanceCirclePainter extends CustomPainter {
  final double percentage;
  final Color greenColor;
  final Color redColor;
  final double strokeWidth;

  AttendanceCirclePainter({
    required this.percentage,
    required this.greenColor,
    required this.redColor,
    this.strokeWidth = 10.0,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (size.width - strokeWidth) / 2;
    if (radius <= 0) return;
    final rect = Rect.fromCircle(center: center, radius: radius);

    final normalized = (percentage / 100.0).clamp(0.0, 1.0);
    const startAngle = -math.pi / 2;
    final hasGap = normalized > 0.03 && normalized < 0.97;
    final gapRad = hasGap ? ((strokeWidth + 4.0) / radius).clamp(0.08, 0.35) : 0.0;
    final greenSweep = (normalized * 2 * math.pi - gapRad).clamp(0.0, 2 * math.pi);
    final redSweep = ((1.0 - normalized) * 2 * math.pi - gapRad).clamp(0.0, 2 * math.pi);

    final redPaint = Paint()
      ..color = redColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    final greenPaint = Paint()
      ..color = greenColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    if (normalized < 1.0) {
      if (normalized <= 0.0) {
        canvas.drawCircle(center, radius, redPaint);
      } else if (redSweep > 0.04) {
        canvas.drawArc(
          rect,
          startAngle + greenSweep + gapRad,
          redSweep,
          false,
          redPaint,
        );
      }
    }

    if (normalized > 0.0) {
      if (normalized >= 1.0) {
        canvas.drawCircle(center, radius, greenPaint);
      } else if (greenSweep > 0.04) {
        canvas.drawArc(rect, startAngle, greenSweep, false, greenPaint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant AttendanceCirclePainter oldDelegate) {
    return oldDelegate.percentage != percentage ||
        oldDelegate.greenColor != greenColor ||
        oldDelegate.redColor != redColor ||
        oldDelegate.strokeWidth != strokeWidth;
  }
}
