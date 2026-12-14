import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/common/widgets/app_card.dart';
import '../../../../core/common/widgets/app_empty_state.dart';
import '../../../../core/common/widgets/error_panel.dart';
import '../../../../core/common/widgets/liquid_glass.dart';
import '../../../../core/common/widgets/pixel_loading.dart';
import '../../../../core/common/widgets/pixel_motion.dart';
import '../../../../core/common/widgets/pixel_shapes.dart';
import '../../../../core/common/widgets/pressable_scale.dart';
import '../../../../core/common/widgets/rolling_text.dart';
import '../../../../core/common/widgets/rounded_pill.dart';
import '../../../../core/common/widgets/screen_header.dart';
import '../../../../core/common/widgets/shimmer_skeleton.dart';
import '../../../../core/common/widgets/stat_chip.dart';
import '../../../../core/common/widgets/status_dot.dart';
import '../../../../core/errors/failure.dart';
import '../../../../core/theme/radii.dart';
import '../../../../core/theme/spacing.dart';
import '../../../../core/theme/tokens.dart';
import '../../model/attendance_item.dart';
import '../../viewmodel/attendance_viewmodel.dart';

enum AttendanceCategory { theory, lab }

const double _kAttendanceThreshold = 75.0;
const double _kNearLimitBuffer = 3.0;

({Color accent, Color container, Color onContainer}) _attendanceTone(
  ColorScheme colors,
  double percentage,
) {
  if (percentage < _kAttendanceThreshold) {
    return (
      accent: colors.error,
      container: colors.errorContainer,
      onContainer: colors.onErrorContainer,
    );
  }
  if (percentage < _kAttendanceThreshold + _kNearLimitBuffer) {
    return (
      accent: colors.tertiary,
      container: colors.tertiaryContainer,
      onContainer: colors.onTertiaryContainer,
    );
  }
  return (
    accent: colors.primary,
    container: colors.primaryContainer,
    onContainer: colors.onPrimaryContainer,
  );
}

int _projectedMarginToBunk(int attended, int total, {double target = 75.0}) {
  if (total <= 0) return 0;
  final targetFrac = target / 100.0;
  final maxTotal = attended / targetFrac;
  final bunkable = (maxTotal - total).floor();
  return bunkable > 0 ? bunkable : 0;
}

int _projectedClassesNeeded(int attended, int total, {double target = 75.0}) {
  if (total <= 0) return 0;
  final pct = (attended / total) * 100.0;
  if (pct >= target) return 0;
  final targetFrac = target / 100.0;
  final numerator = targetFrac * total - attended;
  final denominator = 1.0 - targetFrac;
  if (denominator <= 0) return 0;
  return (numerator / denominator).ceil();
}

String _actionableAttendanceMessage(int attended, int total, double pct) {
  if (pct >= _kAttendanceThreshold) {
    final bunkMargin = _projectedMarginToBunk(attended, total, target: _kAttendanceThreshold);
    final unit = bunkMargin == 1 ? 'class' : 'classes';
    return 'Can skip $bunkMargin more $unit';
  }
  final needed = _projectedClassesNeeded(attended, total, target: _kAttendanceThreshold);
  return 'Attend $needed more to reach 75%';
}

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
    final disableAnimations =
        MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (disableAnimations) {
      _pageController.jumpToPage(category.index);
    } else {
      _pageController.animateToPage(
        category.index,
        duration: const Duration(milliseconds: 240),
        curve: Curves.easeOutCubic,
      );
    }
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
          AsyncError(:final error) => PixelRefreshIndicator(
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
                    32,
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

    int totalAttended = 0;
    int totalConducted = 0;
    for (final a in list) {
      totalAttended += a.attendedClasses;
      totalConducted += a.totalClasses;
    }
    final overallPct =
        totalConducted > 0 ? (totalAttended / totalConducted * 100.0) : 0.0;

    AttendanceItem? closestCourse;
    double bestDistance = double.infinity;
    for (final a in list) {
      final distance = (a.attendancePercentage - _kAttendanceThreshold).abs();
      if (closestCourse == null ||
          distance < bestDistance ||
          (distance == bestDistance &&
              a.attendancePercentage < closestCourse.attendancePercentage)) {
        closestCourse = a;
        bestDistance = distance;
      }
    }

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

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ScreenHeader(
          overline: 'ACADEMIC COMPLIANCE',
          title: 'Attendance',
          action: RoundedIconButton(
            icon: Icons.refresh_rounded,
            tooltip: 'Refresh attendance',
            onTap: () =>
                ref.read(attendanceViewModelProvider.notifier).refresh(),
          ),
        ),

        if (list.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.gutter),
            child: _AttendanceSummaryCard(
              overallPct: overallPct,
              courseCount: list.length,
              closestCourse: closestCourse,
            ),
          ),
          const SizedBox(height: 14),
        ],

        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.gutter),
          child: SizedBox(
            width: double.infinity,
            child: SegmentedButton<AttendanceCategory>(
              segments: const [
                ButtonSegment<AttendanceCategory>(
                  value: AttendanceCategory.theory,
                  label: Text('Theory'),
                ),
                ButtonSegment<AttendanceCategory>(
                  value: AttendanceCategory.lab,
                  label: Text('Lab'),
                ),
              ],
              selected: {_selectedCategory},
              onSelectionChanged: (selection) {
                if (selection.isNotEmpty) {
                  _onCategoryTapped(selection.first);
                }
              },
            ),
          ),
        ),

        const SizedBox(height: 12),

        Expanded(
          child: PixelRefreshIndicator(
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
                      32,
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
          32,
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
      content = ListView.builder(
        physics: const AlwaysScrollableScrollPhysics(
          parent: BouncingScrollPhysics(),
        ),
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.gutter,
          4,
          AppSpacing.gutter,
          32,
        ),
        itemCount: courses.length + 1,
        itemBuilder: (context, idx) {
          if (idx == 0) {
            return Padding(
              padding: const EdgeInsets.only(top: 4, bottom: 10),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Flexible(
                    child: RoundedEyebrow(title),
                  ),
                  const SizedBox(width: 8),
                  StatChip(
                    label:
                        '${courses.length} ${courses.length == 1 ? 'course' : 'courses'} · ${categoryPct.toStringAsFixed(1)}%',
                  ),
                ],
              ),
            );
          }

          final courseIndex = idx - 1;
          return Padding(
            padding: EdgeInsets.only(
              bottom: courseIndex < courses.length - 1 ? 12 : 0,
            ),
            child: RepaintBoundary(
              child: PixelEntrance(
                index: courseIndex,
                slideOffsetY: 8,
                child: _CourseAttendanceRow(
                  item: courses[courseIndex],
                ),
              ),
            ),
          );
        },
      );
    }

    return PixelRefreshIndicator(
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
          SizedBox(height: 16),
          ShimmerSkeleton(height: 84, borderRadius: AppRadii.cardBorder),
          SizedBox(height: 14),
          ShimmerSkeleton(height: 44, borderRadius: AppRadii.pillBorder),
          SizedBox(height: 18),
          ShimmerSkeleton(height: 112, borderRadius: AppRadii.cardBorder),
          SizedBox(height: 12),
          ShimmerSkeleton(height: 112, borderRadius: AppRadii.cardBorder),
        ],
      ),
    );
  }
}

class _AttendanceSummaryCard extends StatelessWidget {
  final double overallPct;
  final int courseCount;
  final AttendanceItem? closestCourse;

  const _AttendanceSummaryCard({
    required this.overallPct,
    required this.courseCount,
    required this.closestCourse,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final theme = Theme.of(context);
    final tone = _attendanceTone(colors, overallPct);

    return AppCard.elevated(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
      child: Row(
        children: [
          PixelShapeBadge(
            kind: PixelShapeKind.scallop12,
            size: 56,
            backgroundColor: tone.container,
            child: Text(
              '${overallPct.round()}%',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
                color: tone.onContainer,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Overall Attendance',
                        style: theme.textTheme.titleMedium,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 8),
                    StatChip(
                      label:
                          '$courseCount ${courseCount == 1 ? 'course' : 'courses'}',
                    ),
                  ],
                ),
                if (closestCourse != null) ...[
                  const SizedBox(height: 6),
                  Text(
                    'Closest to limit: ${closestCourse!.courseName}, ${closestCourse!.attendancePercentage.round()}%',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CourseAttendanceRow extends ConsumerWidget {
  final AttendanceItem item;

  const _CourseAttendanceRow({
    required this.item,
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
    final int projectedAttended = item.attendedClasses + attendOffset;
    final int projectedTotal = item.totalClasses + attendOffset + missOffset;
    final bool hasSimulation = attendOffset > 0 || missOffset > 0;

    final colors = context.colors;
    final theme = Theme.of(context);
    final tone = _attendanceTone(colors, projectedPct);

    final String statusLabel = _actionableAttendanceMessage(
      projectedAttended,
      projectedTotal,
      projectedPct,
    );

    return AppCard(
      onTap: () => _showCourseDetailSheet(context, ref, item),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              PixelShapeBadge(
                kind: PixelShapeKind.scallop8,
                size: 56,
                backgroundColor: tone.container,
                child: RollingText(
                  '${projectedPct.round()}%',
                  style: TextStyle(
                    fontFamily: context.keyNumber.fontFamily,
                    fontSize: projectedPct.round() >= 100 ? 15 : 17,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.4,
                    color: tone.onContainer,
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
                      style: theme.textTheme.titleMedium,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            [
                              item.courseCode,
                              if (item.courseSlot.isNotEmpty) item.courseSlot,
                            ].join(' · '),
                            style: theme.textTheme.bodySmall,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          '$projectedAttended/$projectedTotal',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colors.onSurface,
                            fontWeight: FontWeight.w600,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                        if (hasSimulation) ...[
                          const SizedBox(width: 6),
                          const StatChip.primary(
                            label: 'Sim',
                            padding: EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2,
                            ),
                          ),
                        ],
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
            duration: const Duration(milliseconds: 400),
            color: tone.accent,
            trackColor: colors.surfaceContainerHighest,
            haloColor: context.surfaceColor,
            threshold: 0.75,
            thresholdColor: colors.onSurface,
          ),
          const SizedBox(height: 10),
          StatChip(
            label: statusLabel,
            backgroundColor: tone.container,
            foregroundColor: tone.onContainer,
          ),
        ],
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
    final projectedAttended = course.attendedClasses + attendOffset;
    final projectedTotal = course.totalClasses + attendOffset + missOffset;

    final colors = context.colors;
    final tone = _attendanceTone(colors, projectedPct);
    final actionableMsg = _actionableAttendanceMessage(
      projectedAttended,
      projectedTotal,
      projectedPct,
    );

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
                      StatChip.secondary(
                        label: course.isLab ? 'LAB' : 'THEORY',
                      ),
                    ],
                  ),
                ),

                Divider(color: context.hairlineColor),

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
                              color: tone.accent,
                            ),
                          ),
                          const SizedBox(width: 12),
                          CustomPaint(
                            size: const Size(18, 18),
                            painter: AttendanceCirclePainter(
                              percentage: projectedPct,
                              greenColor: tone.accent,
                              redColor: colors.error,
                              strokeWidth: 2.2,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Text(
                            '$projectedAttended / $projectedTotal',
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
                        'After: ${projectedPct.toStringAsFixed(1)}% · $actionableMsg',
                        style: TextStyle(
                          fontFamily: context.rowTitle.fontFamily,
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          color: tone.accent,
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
                          child: const StatChip.primary(label: 'Reset'),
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
                                  ? colors.primary
                                  : (isOnDuty
                                      ? colors.tertiary
                                      : colors.error);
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
            child: ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
              child: Center(
                child: Container(
                  width: 32,
                  height: 32,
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
            child: ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
              child: Center(
                child: Container(
                  width: 32,
                  height: 32,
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
