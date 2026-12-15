import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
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
import '../../../../core/haptics.dart';
import '../../../../core/semantic_colors.dart';
import '../../../../core/theme/radii.dart';
import '../../../../core/theme/spacing.dart';
import '../../../../core/theme/tokens.dart';
import '../../model/attendance_item.dart';
import '../../viewmodel/attendance_viewmodel.dart';

enum AttendanceCategory { theory, lab }

enum _AttendanceSort { lowestFirst, highestFirst, nameAZ }

const double _kAttendanceThreshold = 75.0;
const double _kNearLimitBuffer = 3.0;
const double _kSummaryWarningWindow = 5.0;

DateTime? _parseRegisterDate(String raw) {
  final trimmed = raw.trim();
  if (trimmed.isEmpty) return null;
  // Normalize uppercase month tokens like "10-DEC-2026" -> "10-Dec-2026"
  final normalized = trimmed.replaceAllMapped(
    RegExp(r'\b([A-Za-z]{3,})\b'),
    (m) {
      final w = m.group(1)!;
      return w[0].toUpperCase() + w.substring(1).toLowerCase();
    },
  );
  for (final fmt in const [
    'd-MMM-yyyy',
    'dd-MMM-yyyy',
    'd-MMM-yy',
    'dd-MMM-yy',
    'd MMM yyyy',
    'dd MMM yyyy',
    'dd-MM-yyyy',
    'd-M-yyyy',
    'yyyy-MM-dd',
    'dd/MM/yyyy',
    'd/M/yyyy',
  ]) {
    try {
      return DateFormat(fmt, 'en_US').parseStrict(normalized);
    } catch (_) {}
  }
  return DateTime.tryParse(normalized);
}

String _formatRegisterDate(String raw) {
  final dt = _parseRegisterDate(raw);
  if (dt == null) return raw;
  return DateFormat('EEE, d MMM', 'en_US').format(dt);
}

String _formatRegisterTime(String raw, String slot) {
  final trimmed = raw.trim();
  if (trimmed.isEmpty) {
    return slot.isNotEmpty ? 'Slot $slot' : '-';
  }
  // Strip leading weekday prefix like "MON / 09:00 - 09:50"
  final slashIdx = trimmed.indexOf('/');
  final timePart =
      slashIdx != -1 ? trimmed.substring(slashIdx + 1).trim() : trimmed;
  final match = RegExp(
    r'(\d{1,2}:\d{2})\s*(?:AM|PM)?\s*[-–to]+\s*(\d{1,2}:\d{2})\s*(?:AM|PM)?',
    caseSensitive: false,
  ).firstMatch(timePart);
  if (match != null) {
    String padHour(String t) => t.length == 4 ? '0$t' : t;
    return '${padHour(match.group(1)!)}-${padHour(match.group(2)!)}';
  }
  return timePart;
}

String _monthHeaderForDate(String raw) {
  final dt = _parseRegisterDate(raw);
  if (dt != null) return DateFormat('MMMM yyyy', 'en_US').format(dt);
  return 'Recent';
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
  if (total <= 0) return 'No classes yet';
  if (pct >= _kAttendanceThreshold) {
    final bunkMargin =
        _projectedMarginToBunk(attended, total, target: _kAttendanceThreshold);
    if (bunkMargin == 0) {
      return "At the limit · can't skip";
    }
    return 'Can skip $bunkMargin more';
  }
  final needed =
      _projectedClassesNeeded(attended, total, target: _kAttendanceThreshold);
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
  _AttendanceSort _sortOrder = _AttendanceSort.lowestFirst;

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
    Haptics.selectionClick();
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

    int compareCourses(AttendanceItem a, AttendanceItem b) {
      return switch (_sortOrder) {
        _AttendanceSort.lowestFirst =>
          a.marginToBunk(target: 75.0).compareTo(b.marginToBunk(target: 75.0)),
        _AttendanceSort.highestFirst =>
          b.attendancePercentage.compareTo(a.attendancePercentage),
        _AttendanceSort.nameAZ =>
          a.courseName.toLowerCase().compareTo(b.courseName.toLowerCase()),
      };
    }

    theoryList.sort(compareCourses);
    labList.sort(compareCourses);

    int totalAttended = 0;
    int totalConducted = 0;
    for (final a in list) {
      if (a.totalClasses <= 0) continue;
      totalAttended += a.attendedClasses;
      totalConducted += a.totalClasses;
    }
    final overallPct =
        totalConducted > 0 ? (totalAttended / totalConducted * 100.0) : 0.0;

    AttendanceItem? closestCourse;
    double bestDistance = double.infinity;
    for (final a in list) {
      if (a.totalClasses > 0 &&
          a.attendancePercentage <= _kAttendanceThreshold + _kSummaryWarningWindow) {
        final distance = (a.attendancePercentage - _kAttendanceThreshold).abs();
        if (closestCourse == null || distance < bestDistance) {
          closestCourse = a;
          bestDistance = distance;
        }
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
        Container(
          color: context.canvasColor,
          child: Column(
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
                  padding:
                      const EdgeInsets.symmetric(horizontal: AppSpacing.gutter),
                  child: _AttendanceSummaryCard(
                    overallPct: overallPct,
                    courseCount: list.length,
                    closestCourse: closestCourse,
                  ),
                ),
                const SizedBox(height: 14),
              ],
              Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: AppSpacing.gutter),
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
              const SizedBox(height: 2),
            ],
          ),
        ),

        Expanded(
          child: Stack(
            children: [
              PixelRefreshIndicator(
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
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                height: 16,
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          context.canvasColor,
                          context.canvasColor.withValues(alpha: 0.0),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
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
        padding: EdgeInsets.fromLTRB(
          AppSpacing.gutter,
          8,
          AppSpacing.gutter,
          MediaQuery.paddingOf(context).bottom + 104,
        ),
        itemCount: courses.length + 1,
        itemBuilder: (context, idx) {
          if (idx == 0) {
            final sortLabel = switch (_sortOrder) {
              _AttendanceSort.lowestFirst => 'Lowest first',
              _AttendanceSort.highestFirst => 'Highest first',
              _AttendanceSort.nameAZ => 'Name A–Z',
            };
            return Padding(
              padding: const EdgeInsets.only(top: 2, bottom: 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Flexible(
                    child: RoundedEyebrow(title),
                  ),
                  const SizedBox(width: 8),
                  PopupMenuButton<_AttendanceSort>(
                    initialValue: _sortOrder,
                    onSelected: (next) {
                      Haptics.selectionClick();
                      setState(() => _sortOrder = next);
                    },
                    itemBuilder: (context) => const [
                      PopupMenuItem(
                        value: _AttendanceSort.lowestFirst,
                        child: Text('Lowest first'),
                      ),
                      PopupMenuItem(
                        value: _AttendanceSort.highestFirst,
                        child: Text('Highest first'),
                      ),
                      PopupMenuItem(
                        value: _AttendanceSort.nameAZ,
                        child: Text('Name A–Z'),
                      ),
                    ],
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.sort_rounded,
                            size: 16,
                            color: colors.onSurfaceVariant,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            sortLabel,
                            style: Theme.of(context)
                                .textTheme
                                .labelMedium
                                ?.copyWith(
                                  color: colors.onSurfaceVariant,
                                  fontWeight: FontWeight.w600,
                                ),
                          ),
                        ],
                      ),
                    ),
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
    final tone = context.semanticColors.forAttendance(
      overallPct,
      threshold: _kAttendanceThreshold,
      cautionBuffer: _kNearLimitBuffer,
    );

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
                const SizedBox(height: 6),
                Text(
                  closestCourse != null
                      ? 'Closest to limit: ${closestCourse!.courseName}, ${closestCourse!.attendancePercentage.round()}%'
                      : 'All courses safe',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CourseAttendanceRow extends ConsumerStatefulWidget {
  final AttendanceItem item;

  const _CourseAttendanceRow({
    required this.item,
  });

  @override
  ConsumerState<_CourseAttendanceRow> createState() =>
      _CourseAttendanceRowState();
}

class _CourseAttendanceRowState extends ConsumerState<_CourseAttendanceRow> {
  bool _whatIfExpanded = false;

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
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
    final bool hasNoClasses = projectedTotal <= 0;

    final colors = context.colors;
    final theme = Theme.of(context);
    final tone = context.semanticColors.forAttendance(
      projectedPct,
      threshold: _kAttendanceThreshold,
      cautionBuffer: _kNearLimitBuffer,
    );
    final disableAnimations =
        MediaQuery.maybeDisableAnimationsOf(context) ?? false;

    final String statusLabel = _actionableAttendanceMessage(
      projectedAttended,
      projectedTotal,
      projectedPct,
    );

    final int bunkBudget = hasNoClasses
        ? 0
        : _projectedMarginToBunk(
            projectedAttended,
            projectedTotal,
            target: _kAttendanceThreshold,
          );
    const int maxVisiblePips = 8;
    final int visiblePips = bunkBudget.clamp(0, maxVisiblePips);
    final int overflowPips =
        bunkBudget > maxVisiblePips ? bunkBudget - maxVisiblePips : 0;
    final int sliderMax = math.max(10, bunkBudget + 4);

    return AppCard(
      onTap: () => _showCourseDetailSheet(context, ref, item),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              if (hasNoClasses) ...[
                PixelShapeBadge(
                  kind: PixelShapeKind.scallop8,
                  size: 56,
                  backgroundColor: colors.surfaceContainerHighest,
                  icon: Icons.hourglass_empty_rounded,
                  iconSize: 22,
                  iconColor: colors.onSurfaceVariant,
                ),
                const SizedBox(width: 14),
              ] else ...[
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
              ],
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
                        if (!hasNoClasses) ...[
                          const SizedBox(width: 8),
                          Text(
                            '$projectedAttended/$projectedTotal',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: colors.onSurface,
                              fontWeight: FontWeight.w600,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ],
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
          if (hasNoClasses) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: colors.surfaceContainerHighest,
                borderRadius: AppRadii.innerBorder,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.schedule_outlined,
                    size: 15,
                    color: colors.onSurfaceVariant,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    'No classes yet',
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: colors.onSurfaceVariant,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ] else ...[
            const SizedBox(height: 12),
            PixelLinearProgress(
              value: (projectedPct / 100.0).clamp(0.0, 1.0),
              height: 8,
              duration: const Duration(milliseconds: 400),
              color: tone.color,
              trackColor: tone.container,
              haloColor: context.surfaceColor,
              threshold: 0.75,
              thresholdColor: colors.onSurface,
            ),
            const SizedBox(height: 10),
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      if (visiblePips > 0) ...[
                        for (int p = 0; p < visiblePips; p++)
                          _BunkPip(
                            isSkipped: missOffset >= p + 1,
                            activeColor: tone.color,
                            inactiveColor: colors.surfaceContainerHighest,
                            onTap: () {
                              Haptics.lightImpact();
                              final notifier = ref
                                  .read(attendanceSimulationProvider.notifier);
                              if (missOffset == p + 1) {
                                notifier.setMissOffset(item.courseId, 0);
                              } else {
                                notifier.setMissOffset(item.courseId, p + 1);
                              }
                            },
                          ),
                        if (overflowPips > 0)
                          Text(
                            '+$overflowPips',
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: colors.onSurfaceVariant,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        Text(
                          statusLabel,
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: tone.color,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ] else
                        StatChip(
                          label: statusLabel,
                          backgroundColor: projectedPct >= _kAttendanceThreshold
                              ? context.semanticColors.cautionContainer
                              : tone.container,
                          foregroundColor: projectedPct >= _kAttendanceThreshold
                              ? context.semanticColors.onCautionContainer
                              : tone.onContainer,
                        ),
                    ],
                  ),
                ),
                if (hasSimulation)
                  TextButton(
                    onPressed: () {
                      Haptics.lightImpact();
                      ref
                          .read(attendanceSimulationProvider.notifier)
                          .reset(item.courseId);
                    },
                    style: TextButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                    ),
                    child: const Text('Reset'),
                  ),
                IconButton(
                  tooltip: 'What-if skip simulator',
                  onPressed: () {
                    Haptics.selectionClick();
                    setState(() => _whatIfExpanded = !_whatIfExpanded);
                  },
                  icon: Icon(
                    _whatIfExpanded
                        ? Icons.expand_less_rounded
                        : Icons.tune_rounded,
                    size: 18,
                    color: colors.onSurfaceVariant,
                  ),
                  visualDensity: VisualDensity.compact,
                ),
              ],
            ),
          ],
          AnimatedSize(
            duration: disableAnimations
                ? Duration.zero
                : const Duration(milliseconds: 250),
            curve: Curves.easeOutCubic,
            child: !_whatIfExpanded
                ? const SizedBox.shrink()
                : Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: Container(
                      padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
                      decoration: BoxDecoration(
                        color: colors.surfaceContainerHighest
                            .withValues(alpha: 0.55),
                        borderRadius: AppRadii.innerBorder,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Flexible(
                                child: Text(
                                  'If I skip $missOffset more ${missOffset == 1 ? 'class' : 'classes'}',
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: colors.onSurface,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ),
                              Text(
                                '${projectedPct.toStringAsFixed(1)}%',
                                style: theme.textTheme.labelMedium?.copyWith(
                                  letterSpacing: 0.2,
                                  color: tone.color,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                          Slider(
                            value: missOffset.clamp(0, sliderMax).toDouble(),
                            min: 0,
                            max: sliderMax.toDouble(),
                            divisions: sliderMax,
                            activeColor: tone.color,
                            onChanged: (value) {
                              final next = value.round();
                              if (next != missOffset) {
                                Haptics.selectionClick();
                                ref
                                    .read(attendanceSimulationProvider.notifier)
                                    .setMissOffset(item.courseId, next);
                              }
                            },
                          ),
                        ],
                      ),
                    ),
                  ),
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
    Haptics.mediumImpact();
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => _CourseDetailSheet(course: course),
    );
  }
}

class _BunkPip extends StatelessWidget {
  final bool isSkipped;
  final Color activeColor;
  final Color inactiveColor;
  final VoidCallback onTap;

  const _BunkPip({
    required this.isSkipped,
    required this.activeColor,
    required this.inactiveColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 1),
        child: AnimatedContainer(
          duration: (MediaQuery.maybeDisableAnimationsOf(context) ?? false)
              ? Duration.zero
              : const Duration(milliseconds: 180),
          curve: Curves.easeOutCubic,
          width: 14,
          height: 8,
          decoration: ShapeDecoration(
            color: isSkipped
                ? activeColor.withValues(alpha: 0.32)
                : activeColor,
            shape: StadiumBorder(
              side: isSkipped
                  ? BorderSide(color: activeColor, width: 1.2)
                  : BorderSide.none,
            ),
          ),
        ),
      ),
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
    final sem = context.semanticColors;
    final tone = sem.forAttendance(
      projectedPct,
      threshold: _kAttendanceThreshold,
      cautionBuffer: _kNearLimitBuffer,
    );
    final hasSimulation = missOffset > 0 || attendOffset > 0;
    final disableAnimations =
        MediaQuery.maybeDisableAnimationsOf(context) ?? false;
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
                      if (projectedTotal <= 0)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          child: Text(
                            'No classes yet',
                            style: Theme.of(context)
                                .textTheme
                                .bodyMedium
                                ?.copyWith(
                                  color: colors.onSurfaceVariant,
                                ),
                          ),
                        )
                      else ...[
                        TweenAnimationBuilder<Color?>(
                          tween: ColorTween(end: tone.color),
                          duration: disableAnimations
                              ? Duration.zero
                              : const Duration(milliseconds: 240),
                          builder: (context, animatedTone, _) {
                            final activeColor = animatedTone ?? tone.color;
                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.center,
                                  children: [
                                    Flexible(
                                      child: AnimatedSwitcher(
                                        duration: disableAnimations
                                            ? Duration.zero
                                            : const Duration(milliseconds: 220),
                                        child: hasSimulation
                                            ? Row(
                                                key: const ValueKey('delta'),
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  Text(
                                                    '${course.attendancePercentage.toStringAsFixed(1)}% → ',
                                                    style: Theme.of(context)
                                                        .textTheme
                                                        .titleLarge
                                                        ?.copyWith(
                                                          color: colors
                                                              .onSurfaceVariant,
                                                          fontFeatures: const [
                                                            FontFeature
                                                                .tabularFigures(),
                                                          ],
                                                        ),
                                                  ),
                                                  RollingText(
                                                    '${projectedPct.toStringAsFixed(1)}%',
                                                    style: Theme.of(context)
                                                        .textTheme
                                                        .headlineSmall
                                                        ?.copyWith(
                                                          color: activeColor,
                                                          fontWeight:
                                                              FontWeight.w700,
                                                          fontFeatures: const [
                                                            FontFeature
                                                                .tabularFigures(),
                                                          ],
                                                        ),
                                                  ),
                                                ],
                                              )
                                            : RollingText(
                                                '${projectedPct.toStringAsFixed(1)}%',
                                                key: const ValueKey('single'),
                                                style: context.keyNumber
                                                    .copyWith(
                                                  color: activeColor,
                                                ),
                                              ),
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    TweenAnimationBuilder<double>(
                                      tween: Tween<double>(
                                        begin: 0.0,
                                        end: projectedPct,
                                      ),
                                      duration: disableAnimations
                                          ? Duration.zero
                                          : const Duration(milliseconds: 400),
                                      curve: Curves.easeOutCubic,
                                      builder: (context, animatedPct, _) {
                                        return CustomPaint(
                                          size: const Size(24, 24),
                                          painter: AttendanceCirclePainter(
                                            percentage: animatedPct,
                                            greenColor: activeColor,
                                            redColor: tone.container,
                                            strokeWidth: 3.0,
                                          ),
                                        );
                                      },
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
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        'After: ${projectedPct.toStringAsFixed(1)}% · $actionableMsg',
                                        style: TextStyle(
                                          fontFamily:
                                              context.rowTitle.fontFamily,
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.w600,
                                          color: activeColor,
                                        ),
                                      ),
                                    ),
                                    if (hasSimulation)
                                      TextButton(
                                        onPressed: () {
                                          Haptics.lightImpact();
                                          ref
                                              .read(
                                                  attendanceSimulationProvider
                                                      .notifier)
                                              .reset(course.courseId);
                                        },
                                        style: TextButton.styleFrom(
                                          visualDensity: VisualDensity.compact,
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 10,
                                          ),
                                        ),
                                        child: const Text('Reset'),
                                      ),
                                  ],
                                ),
                              ],
                            );
                          },
                        ),
                        const SizedBox(height: 10),
                      ],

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
                        : _buildMonthlyGroupedRegister(
                            context,
                            records: value,
                            scrollController: scrollController,
                            sem: sem,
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
                    color: colors.primary,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.add_rounded,
                    size: 18,
                    color: colors.onPrimary,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMonthlyGroupedRegister(
    BuildContext context, {
    required List<AttendanceDetailRecord> records,
    required ScrollController scrollController,
    required SemanticColors sem,
  }) {
    final Map<String, List<AttendanceDetailRecord>> grouped = {};
    for (final rec in records) {
      final key = _monthHeaderForDate(rec.date);
      (grouped[key] ??= []).add(rec);
    }

    return CustomScrollView(
      controller: scrollController,
      slivers: [
        for (final entry in grouped.entries) ...[
          SliverPersistentHeader(
            pinned: true,
            delegate: _MonthStickyHeaderDelegate(
              title: entry.key,
              backgroundColor: context.surfaceElevatedColor,
              textColor: context.textSecondaryColor,
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.gutter),
            sliver: SliverList(
              delegate: SliverChildBuilderDelegate(
                (context, index) {
                  final rec = entry.value[index];
                  final isPresent = rec.isPresent;
                  final isAbsent = rec.isAbsent;
                  final isOnDuty = rec.isOnDuty;
                  final Color statusColor = isPresent
                      ? sem.safe
                      : (isOnDuty ? sem.caution : sem.danger);
                  final String statusText = rec.status.isNotEmpty
                      ? rec.status
                      : (isPresent
                          ? 'Present'
                          : (isAbsent ? 'Absent' : '-'));

                  return Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        child: Row(
                          children: [
                            SizedBox(
                              width: 85,
                              child: Text(
                                _formatRegisterDate(rec.date),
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
                                _formatRegisterTime(rec.dayTime, rec.slot),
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
                                mainAxisAlignment: MainAxisAlignment.end,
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
                                        fontFamily: context.rowTitle.fontFamily,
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
                      ),
                      if (index < entry.value.length - 1)
                        Divider(
                          height: 1,
                          thickness: 0.5,
                          color: context.hairlineColor,
                        ),
                    ],
                  );
                },
                childCount: entry.value.length,
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _MonthStickyHeaderDelegate extends SliverPersistentHeaderDelegate {
  final String title;
  final Color backgroundColor;
  final Color textColor;

  const _MonthStickyHeaderDelegate({
    required this.title,
    required this.backgroundColor,
    required this.textColor,
  });

  @override
  double get minExtent => 28;

  @override
  double get maxExtent => 28;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    return Container(
      height: 28,
      color: backgroundColor,
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.gutter),
      alignment: Alignment.centerLeft,
      child: Text(
        title.toUpperCase(),
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: textColor,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.6,
            ),
      ),
    );
  }

  @override
  bool shouldRebuild(covariant _MonthStickyHeaderDelegate oldDelegate) {
    return oldDelegate.title != title ||
        oldDelegate.backgroundColor != backgroundColor ||
        oldDelegate.textColor != textColor;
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
    final sweep = normalized * 2 * math.pi;

    final trackPaint = Paint()
      ..color = redColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    final activePaint = Paint()
      ..color = greenColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    canvas.drawCircle(center, radius, trackPaint);

    if (normalized > 0.0) {
      if (normalized >= 1.0) {
        canvas.drawCircle(center, radius, activePaint);
      } else {
        canvas.drawArc(rect, startAngle, sweep, false, activePaint);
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
