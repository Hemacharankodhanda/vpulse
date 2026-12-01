import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/common/widgets/app_empty_state.dart';
import '../../../../core/common/widgets/error_panel.dart';
import '../../../../core/common/widgets/flat_row.dart';
import '../../../../core/common/widgets/liquid_glass.dart';
import '../../../../core/common/widgets/pixel_grouped_list.dart';
import '../../../../core/common/widgets/pixel_loading.dart';
import '../../../../core/common/widgets/pixel_motion.dart';
import '../../../../core/common/widgets/pixel_shapes.dart';
import '../../../../core/common/widgets/pressable_scale.dart';
import '../../../../core/common/widgets/rounded_pill.dart';
import '../../../../core/common/widgets/shimmer_skeleton.dart';
import '../../../../core/errors/failure.dart';
import '../../../../core/theme/radii.dart';
import '../../../../core/theme/spacing.dart';
import '../../../../core/theme/status_colors.dart';
import '../../../../core/theme/tokens.dart';
import '../../../auth/view/pages/semester_selection_page.dart';
import '../../../auth/viewmodel/semester_viewmodel.dart';
import '../../../dashboard/viewmodel/dashboard_viewmodel.dart';
import '../../model/academic_models.dart';

class AcademicsAnalyticsPage extends ConsumerStatefulWidget {
  const AcademicsAnalyticsPage({super.key});

  @override
  ConsumerState<AcademicsAnalyticsPage> createState() =>
      _AcademicsAnalyticsPageState();
}

class _AcademicsAnalyticsPageState
    extends ConsumerState<AcademicsAnalyticsPage> {
  late final PageController _pageController;
  int _selectedSubTab = 0; // 0: Grades & CGPA, 1: Marks, 2: Exams
  String _selectedExamMonth = 'All';
  String _marksCategoryFilter = 'All';
  final Set<String> _expandedCourseIds = {};

  @override
  void initState() {
    super.initState();
    _pageController = PageController(initialPage: _selectedSubTab);
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _onTabSelected(int index) {
    if (_selectedSubTab == index) return;
    HapticFeedback.selectionClick();
    setState(() => _selectedSubTab = index);
    _pageController.animateToPage(
      index,
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    final dashboardState = ref.watch(dashboardViewModelProvider);
    final dashboard = switch (dashboardState) {
      AsyncData(:final value) => value,
      _ => null,
    };
    final colors = context.colors;

    if (dashboardState is AsyncError && dashboard == null) {
      return Scaffold(
        backgroundColor: context.canvasColor,
        body: SafeArea(
          bottom: false,
          child: RefreshIndicator(
            onRefresh: () =>
                ref.read(dashboardViewModelProvider.notifier).refresh(),
            color: colors.primary,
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
                  failure: dashboardState.error is Failure
                      ? dashboardState.error as Failure
                      : UnexpectedFailure(dashboardState.error.toString()),
                  onRetry: () =>
                      ref.read(dashboardViewModelProvider.notifier).refresh(),
                ),
              ),
            ),
          ),
        ),
      );
    }

    if (dashboard == null) {
      return Scaffold(
        backgroundColor: context.canvasColor,
        body: SafeArea(
          bottom: false,
          child: _buildSkeleton(context),
        ),
      );
    }

    final currentSemester = ref.watch(selectedSemesterProvider);
    final canPop = Navigator.of(context).canPop();

    return Scaffold(
      backgroundColor: context.canvasColor,
      body: SafeArea(
        bottom: false,
        child: Column(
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
                  const RoundedEyebrow('SCHOLASTIC PERFORMANCE'),
                  const SizedBox(height: 6),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      if (canPop) ...[
                        RoundedIconButton(
                          icon: Icons.arrow_back_rounded,
                          onTap: () => Navigator.of(context).maybePop(),
                        ),
                        const SizedBox(width: 10),
                      ],
                      Expanded(
                        child: Text(
                          'Academics',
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
                            maxWidth: 110,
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

            // 2. Material 3 Segmented Pill Switcher
            Padding(
              padding:
                  const EdgeInsets.symmetric(horizontal: AppSpacing.gutter),
              child: RoundedSegmentedTabs(
                labels: const ['Grades & CGPA', 'Marks', 'Exams'],
                selectedIndex: _selectedSubTab,
                pageController: _pageController,
                onChanged: _onTabSelected,
              ),
            ),

            const SizedBox(height: 14),

            // 3. Tab Content
            Expanded(
              child: RefreshIndicator(
                onRefresh: () =>
                    ref.read(dashboardViewModelProvider.notifier).refresh(),
                color: colors.primary,
                backgroundColor: context.surfaceColor,
                child: PageView(
                  controller: _pageController,
                  physics: const AlwaysScrollableScrollPhysics(
                    parent: BouncingScrollPhysics(),
                  ),
                  onPageChanged: (index) {
                    if (_selectedSubTab != index) {
                      HapticFeedback.selectionClick();
                      setState(() => _selectedSubTab = index);
                    }
                  },
                  children: [
                    _buildGradesTab(context, dashboard.gradeHistory),
                    _buildMarksTab(context, dashboard.marks),
                    _buildExamsTab(context, dashboard.examSchedule),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildGradesTab(BuildContext context, GradeHistory history) {
    final isFiltered = _selectedExamMonth != 'All';
    final examMonths = history.examMonths;
    final colors = context.colors;

    final filteredCourses = isFiltered
        ? history.courses
            .where((c) =>
                c.examMonth.trim().toLowerCase() ==
                _selectedExamMonth.trim().toLowerCase())
            .toList()
        : history.courses;

    final displayGpa = isFiltered
        ? history.semesterGpa(_selectedExamMonth)
        : (history.effectiveCgpa > 0.0 ? history.effectiveCgpa : history.cgpa);

    final displayCredits = isFiltered
        ? filteredCourses
            .where((c) => c.isPassed)
            .fold<int>(0, (acc, c) => acc + c.credits)
        : (history.creditsEarned > 0
            ? history.creditsEarned
            : history.courses
                .where((c) => c.isPassed)
                .fold<int>(0, (acc, c) => acc + c.credits));

    return RefreshIndicator(
      onRefresh: () => ref.read(dashboardViewModelProvider.notifier).refresh(),
      color: colors.primary,
      backgroundColor: context.surfaceColor,
      child: ListView(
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
          PixelEntrance(
            index: 0,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
              decoration: BoxDecoration(
                color: colors.primaryContainer,
                borderRadius: AppRadii.heroBorder,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          isFiltered
                              ? 'SEMESTER GPA ($_selectedExamMonth)'
                              : 'Cumulative GPA',
                          style: context.meta.copyWith(
                            color: colors.onPrimaryContainer,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Wrap(
                          crossAxisAlignment: WrapCrossAlignment.center,
                          spacing: 12,
                          runSpacing: 6,
                          children: [
                            Text(
                              displayGpa > 0.0
                                  ? displayGpa.toStringAsFixed(2)
                                  : '--',
                              style: context.keyNumber.copyWith(
                                color: colors.onPrimaryContainer,
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: colors.primary,
                                borderRadius: AppRadii.pillBorder,
                              ),
                              child: Text(
                                '$displayCredits credits',
                                style: context.meta.copyWith(
                                  color: colors.onPrimary,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  PixelWavyRing(
                    value: (displayGpa / 10.0).clamp(0.0, 1.0),
                    size: 56,
                    strokeWidth: 3.5,
                    waveAmplitude: 1.6,
                    waveCount: 8,
                    color: colors.primary,
                    trackColor: colors.onPrimaryContainer.withValues(alpha: 0.16),
                    centerChild: PixelShapeBadge(
                      kind: PixelShapeKind.scallop12,
                      size: 32,
                      backgroundColor: colors.primary.withValues(alpha: 0.14),
                      icon: Icons.auto_awesome_rounded,
                      iconSize: 16,
                      iconColor: colors.primary,
                    ),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: AppSpacing.md),

          if (examMonths.isNotEmpty) ...[
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              child: Row(
                children: [
                  RoundedFilterChip(
                    label: 'All',
                    isSelected: _selectedExamMonth == 'All',
                    onTap: () => setState(() => _selectedExamMonth = 'All'),
                  ),
                  ...examMonths.map(
                    (m) => Padding(
                      padding: const EdgeInsets.only(left: 8),
                      child: RoundedFilterChip(
                        label: m,
                        isSelected: _selectedExamMonth == m,
                        onTap: () => setState(() => _selectedExamMonth = m),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md),
          ],

          if (filteredCourses.isEmpty)
            const AppEmptyState(
              icon: Icons.history_edu_rounded,
              title: 'No grade records',
              description:
                  'Course grades have not been published for this semester yet.',
            )
          else
            ..._buildGroupedCourseList(context, filteredCourses, isFiltered),
        ],
      ),
    );
  }

  List<Widget> _buildGroupedCourseList(
    BuildContext context,
    List<GradedCourse> courses,
    bool isFiltered,
  ) {
    if (isFiltered) {
      return [
        PixelGroupedList(
          children: [
            for (int i = 0; i < courses.length; i++)
              PixelGroupedItem(
                index: i,
                total: courses.length,
                padding:
                    const EdgeInsets.symmetric(horizontal: 18, vertical: 2),
                child: _buildCourseGradeFlatRow(
                  context,
                  courses[i],
                  showDivider: false,
                ),
              ),
          ],
        ),
      ];
    }

    final Map<String, List<GradedCourse>> grouped = {};
    for (final c in courses) {
      final key = c.examMonth.isNotEmpty ? c.examMonth : 'General';
      grouped.putIfAbsent(key, () => []).add(c);
    }

    final List<Widget> widgets = [];

    grouped.forEach((month, groupCourses) {
      widgets.add(
        Padding(
          padding: const EdgeInsets.fromLTRB(0, 14, 0, 8),
          child: Align(
            alignment: Alignment.centerLeft,
            child: RoundedEyebrow(month.toUpperCase()),
          ),
        ),
      );

      widgets.add(
        PixelGroupedList(
          children: [
            for (int i = 0; i < groupCourses.length; i++)
              PixelGroupedItem(
                index: i,
                total: groupCourses.length,
                padding:
                    const EdgeInsets.symmetric(horizontal: 18, vertical: 2),
                child: _buildCourseGradeFlatRow(
                  context,
                  groupCourses[i],
                  showDivider: false,
                ),
              ),
          ],
        ),
      );
    });

    return widgets;
  }

  Widget _buildCourseGradeFlatRow(
    BuildContext context,
    GradedCourse course, {
    required bool showDivider,
  }) {
    final g = course.grade.trim().toUpperCase();
    final isTopGrade = g == 'S' || g == 'A' || g == 'A+';
    final status = context.statusColors;

    return FlatRow(
      showDivider: showDivider,
      title: course.courseTitle,
      subtitle: '${course.courseCode} · ${course.credits} credits',
      trailing: Container(
        constraints: const BoxConstraints(minWidth: 38),
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
        decoration: BoxDecoration(
          color: isTopGrade
              ? status.healthyContainer
              : context.surfaceWellColor,
          borderRadius: AppRadii.pillBorder,
        ),
        alignment: Alignment.center,
        child: Text(
          course.grade,
          style: TextStyle(
            fontFamily: context.rowTitle.fontFamily,
            fontSize: 15,
            fontWeight: FontWeight.w700,
            color: isTopGrade
                ? status.onHealthyContainer
                : context.textPrimaryColor,
          ),
        ),
      ),
    );
  }

  Widget _buildMarksTab(BuildContext context, List<CourseMarks> marks) {
    final colors = context.colors;
    if (marks.isEmpty) {
      return RefreshIndicator(
        onRefresh: () =>
            ref.read(dashboardViewModelProvider.notifier).refresh(),
        color: colors.primary,
        backgroundColor: context.surfaceColor,
        child: const SingleChildScrollView(
          physics: AlwaysScrollableScrollPhysics(),
          child: Padding(
            padding: EdgeInsets.only(top: 28, bottom: 112),
            child: AppEmptyState(
              icon: Icons.assignment_outlined,
              title: 'No assessment marks yet',
              description:
                  'Internal assessment scores will appear as faculty uploads them.',
            ),
          ),
        ),
      );
    }

    final theoryCourses = marks.where((c) => c.isTheory).toList();
    final labCourses = marks.where((c) => c.isLab).toList();
    final projectCourses = marks.where((c) => c.isProject).toList();

    final categories = <String>['All'];
    if (theoryCourses.isNotEmpty) categories.add('Theory');
    if (labCourses.isNotEmpty) categories.add('Lab');
    if (projectCourses.isNotEmpty) categories.add('Project');

    if (!categories.contains(_marksCategoryFilter)) {
      _marksCategoryFilter = 'All';
    }

    final List<CourseMarks> filteredCourses = switch (_marksCategoryFilter) {
      'Theory' => theoryCourses,
      'Lab' => labCourses,
      'Project' => projectCourses,
      _ => marks,
    };

    return RefreshIndicator(
      onRefresh: () => ref.read(dashboardViewModelProvider.notifier).refresh(),
      color: colors.primary,
      backgroundColor: context.surfaceColor,
      child: ListView(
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
          if (categories.length > 1) ...[
            Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                physics: const BouncingScrollPhysics(),
                child: Row(
                  children: categories.map((cat) {
                    final isSelected = _marksCategoryFilter == cat;
                    final count = switch (cat) {
                      'Theory' => theoryCourses.length,
                      'Lab' => labCourses.length,
                      'Project' => projectCourses.length,
                      _ => marks.length,
                    };
                    return Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: RoundedFilterChip(
                        label: '$cat ($count)',
                        isSelected: isSelected,
                        onTap: () =>
                            setState(() => _marksCategoryFilter = cat),
                      ),
                    );
                  }).toList(),
                ),
              ),
            ),
          ],
          if (_marksCategoryFilter == 'All') ...[
            if (theoryCourses.isNotEmpty) ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(0, 4, 0, 10),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: RoundedEyebrow(
                      'THEORY COURSES (${theoryCourses.length})'),
                ),
              ),
              ...theoryCourses.map((c) => _buildSubjectMarksCard(context, c)),
              const SizedBox(height: 6),
            ],
            if (labCourses.isNotEmpty) ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(0, 10, 0, 10),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: RoundedEyebrow(
                      'LABORATORY COURSES (${labCourses.length})'),
                ),
              ),
              ...labCourses.map((c) => _buildSubjectMarksCard(context, c)),
              const SizedBox(height: 6),
            ],
            if (projectCourses.isNotEmpty) ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(0, 10, 0, 10),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: RoundedEyebrow(
                      'PROJECT COURSES (${projectCourses.length})'),
                ),
              ),
              ...projectCourses.map((c) => _buildSubjectMarksCard(context, c)),
            ],
          ] else ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(0, 4, 0, 10),
              child: Align(
                alignment: Alignment.centerLeft,
                child: RoundedEyebrow(
                  switch (_marksCategoryFilter) {
                    'Theory' => 'THEORY COURSES (${filteredCourses.length})',
                    'Lab' => 'LABORATORY COURSES (${filteredCourses.length})',
                    'Project' => 'PROJECT COURSES (${filteredCourses.length})',
                    _ =>
                      '${_marksCategoryFilter.toUpperCase()} COURSES (${filteredCourses.length})',
                  },
                ),
              ),
            ),
            if (filteredCourses.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 24),
                child: Center(
                  child: Text(
                    'No $_marksCategoryFilter courses found',
                    style: context.secondary,
                  ),
                ),
              )
            else
              ...filteredCourses.map((c) => _buildSubjectMarksCard(context, c)),
          ],
        ],
      ),
    );
  }

  Widget _buildSubjectMarksCard(BuildContext context, CourseMarks course) {
    final courseKey =
        '${course.courseCode}_${course.slot}_${course.serialNumber}';
    final isExpanded = _expandedCourseIds.contains(courseKey);

    return _SubjectMarksCard(
      key: ValueKey(courseKey),
      course: course,
      isExpanded: isExpanded,
      onToggle: () {
        setState(() {
          if (isExpanded) {
            _expandedCourseIds.remove(courseKey);
          } else {
            _expandedCourseIds.add(courseKey);
          }
        });
      },
    );
  }

  Widget _buildExamsTab(BuildContext context, List<ExamScheduleGroup> groups) {
    final colors = context.colors;
    if (groups.isEmpty) {
      return RefreshIndicator(
        onRefresh: () =>
            ref.read(dashboardViewModelProvider.notifier).refresh(),
        color: colors.primary,
        backgroundColor: context.surfaceColor,
        child: const SingleChildScrollView(
          physics: AlwaysScrollableScrollPhysics(),
          child: Padding(
            padding: EdgeInsets.only(top: 28, bottom: 112),
            child: AppEmptyState(
              icon: Icons.event_available_rounded,
              title: 'No upcoming exam schedules',
              description:
                  'Exam seating arrangements will be posted before examinations.',
            ),
          ),
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: () => ref.read(dashboardViewModelProvider.notifier).refresh(),
      color: colors.primary,
      backgroundColor: context.surfaceColor,
      child: ListView.builder(
        physics: const AlwaysScrollableScrollPhysics(
          parent: BouncingScrollPhysics(),
        ),
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.gutter,
          4,
          AppSpacing.gutter,
          112,
        ),
        itemCount: groups.length,
        itemBuilder: (context, index) {
          final group = groups[index];
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(0, 12, 0, 8),
                child: RoundedEyebrow(group.examType.toUpperCase()),
              ),
              PixelGroupedList(
                children: [
                  for (int i = 0; i < group.subjects.length; i++)
                    PixelGroupedItem(
                      index: i,
                      total: group.subjects.length,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 2,
                      ),
                      child: _buildExamRow(
                        context,
                        group.subjects[i],
                        group.examType,
                        showDivider: false,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 12),
            ],
          );
        },
      ),
    );
  }

  Widget _buildExamRow(
    BuildContext context,
    ExamSubject sub,
    String examType, {
    required bool showDivider,
  }) {
    final colors = context.colors;
    return FlatRow(
      showDivider: showDivider,
      onTap: () => _showExamDetailSheet(context, sub, examType),
      title: sub.courseName,
      subtitle: '${sub.courseCode} · ${sub.examDate} · ${sub.examTime}',
      trailing: Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: colors.primaryContainer,
              borderRadius: AppRadii.pillBorder,
            ),
            child: Text(
              sub.venue.isNotEmpty ? sub.venue : '—',
              style: context.meta.copyWith(
                color: colors.onPrimaryContainer,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            sub.seatDisplay,
            style: context.meta,
          ),
        ],
      ),
    );
  }

  void _showExamDetailSheet(
    BuildContext context,
    ExamSubject sub,
    String examType,
  ) {
    HapticFeedback.lightImpact();
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return LiquidGlassSheet(
          child: SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.gutter,
              8,
              AppSpacing.gutter,
              28,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                RoundedEyebrow(examType.toUpperCase()),
                const SizedBox(height: 8),
                Text(
                  sub.courseName,
                  style: context.pageTitle.copyWith(fontSize: 21),
                ),
                const SizedBox(height: 4),
                Text(
                  '${sub.courseCode} · Slot ${sub.slot}',
                  style: context.secondary,
                ),
                const SizedBox(height: 16),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                  decoration: BoxDecoration(
                    color: context.surfaceWellColor,
                    borderRadius: AppRadii.cardBorder,
                  ),
                  child: Column(
                    children: [
                      _buildExamDetailItem(context, 'Date', sub.examDate),
                      _buildExamDetailItem(context, 'Exam Time', sub.examTime),
                      if (sub.reportingTime.isNotEmpty &&
                          sub.reportingTime != '-')
                        _buildExamDetailItem(
                            context, 'Reporting Time', sub.reportingTime),
                      if (sub.examSession.isNotEmpty && sub.examSession != '-')
                        _buildExamDetailItem(
                            context, 'Session', sub.examSession),
                      _buildExamDetailItem(context, 'Venue',
                          sub.venue.isNotEmpty ? sub.venue : '—'),
                      _buildExamDetailItem(
                          context,
                          'Seat Number',
                          sub.seatNumber.isNotEmpty ? sub.seatNumber : '—'),
                      _buildExamDetailItem(
                        context,
                        'Seat Location (RxCx)',
                        sub.seatLocation.isNotEmpty && sub.seatLocation != '-'
                            ? '${sub.seatLocation} (${sub.seatLocationDescription})'
                            : '—',
                        isLast: true,
                      ),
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

  Widget _buildExamDetailItem(
    BuildContext context,
    String label,
    String value, {
    bool isLast = false,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: isLast
          ? null
          : BoxDecoration(
              border: Border(
                bottom: BorderSide(color: context.hairlineColor),
              ),
            ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 2,
            child: Text(label, style: context.secondary),
          ),
          const SizedBox(width: 12),
          Expanded(
            flex: 3,
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: TextStyle(
                fontFamily: context.rowTitle.fontFamily,
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: context.textPrimaryColor,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSkeleton(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.symmetric(horizontal: AppSpacing.gutter, vertical: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ShimmerSkeleton(width: 120, height: 14),
          SizedBox(height: 8),
          ShimmerSkeleton(width: 160, height: 28),
          SizedBox(height: 18),
          ShimmerSkeleton(height: 46, borderRadius: AppRadii.pillBorder),
          SizedBox(height: 18),
          ShimmerSkeleton(height: 98, borderRadius: AppRadii.heroBorder),
          SizedBox(height: 22),
          ShimmerSkeleton(height: 60, borderRadius: AppRadii.cardBorder),
          SizedBox(height: 10),
          ShimmerSkeleton(height: 60, borderRadius: AppRadii.cardBorder),
          SizedBox(height: 10),
          ShimmerSkeleton(height: 60, borderRadius: AppRadii.cardBorder),
        ],
      ),
    );
  }
}

class _SubjectMarksCard extends StatefulWidget {
  final CourseMarks course;
  final bool isExpanded;
  final VoidCallback onToggle;

  const _SubjectMarksCard({
    super.key,
    required this.course,
    required this.isExpanded,
    required this.onToggle,
  });

  @override
  State<_SubjectMarksCard> createState() => _SubjectMarksCardState();
}

class _SubjectMarksCardState extends State<_SubjectMarksCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _expandAnimation;
  late final Animation<double> _chevronAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: const Duration(milliseconds: 240),
      vsync: this,
      value: widget.isExpanded ? 1.0 : 0.0,
    );
    _expandAnimation = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeInOutCubic,
    );
    _chevronAnimation =
        Tween<double>(begin: 0.0, end: 0.5).animate(_expandAnimation);
  }

  @override
  void didUpdateWidget(_SubjectMarksCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isExpanded != oldWidget.isExpanded) {
      if (widget.isExpanded) {
        _controller.forward();
      } else {
        _controller.reverse();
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
    final colors = context.colors;

    return PressableScale(
      onTap: () {
        HapticFeedback.lightImpact();
        widget.onToggle();
      },
      child: AnimatedBuilder(
        animation: _expandAnimation,
        builder: (context, _) {
          final isVisible = _controller.value > 0.0;
          return Container(
            margin: const EdgeInsets.only(bottom: 10),
            decoration: BoxDecoration(
              color: Color.lerp(
                context.surfaceColor,
                Color.alphaBlend(
                  colors.primaryContainer.withValues(alpha: 0.28),
                  context.surfaceColor,
                ),
                _expandAnimation.value,
              ),
              borderRadius: AppRadii.cardBorder,
              border: Border.all(
                color: Color.lerp(
                  colors.outlineVariant.withValues(alpha: 0.45),
                  colors.primary,
                  _expandAnimation.value,
                )!,
                width: 1.0,
              ),
            ),
            padding: const EdgeInsets.all(16),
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
                          Text(
                            widget.course.courseTitle,
                            style: context.rowTitle,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 5),
                          Wrap(
                            crossAxisAlignment: WrapCrossAlignment.center,
                            spacing: 8,
                            runSpacing: 4,
                            children: [
                              Text(
                                widget.course.slot.isNotEmpty &&
                                        widget.course.slot != '-'
                                    ? '${widget.course.courseCode} · Slot ${widget.course.slot}'
                                    : widget.course.courseCode,
                                style: context.secondary,
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: colors.secondaryContainer,
                                  borderRadius: AppRadii.pillBorder,
                                ),
                                child: Text(
                                  widget.course.categoryName.toUpperCase(),
                                  style: TextStyle(
                                    fontFamily: context.rowTitle.fontFamily,
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: 0.5,
                                    color: colors.onSecondaryContainer,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '${widget.course.totalScoredWeightage.toStringAsFixed(1)} / ${widget.course.totalMaxWeightage.toStringAsFixed(1)}',
                          style: TextStyle(
                            fontFamily: context.rowTitle.fontFamily,
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: colors.primary,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'WEIGHTAGE',
                          style: context.eyebrow.copyWith(fontSize: 9.5),
                        ),
                      ],
                    ),
                    const SizedBox(width: 6),
                    RotationTransition(
                      turns: _chevronAnimation,
                      child: Icon(
                        Icons.keyboard_arrow_down_rounded,
                        size: 20,
                        color: context.textSecondaryColor,
                      ),
                    ),
                  ],
                ),
                ClipRect(
                  child: Align(
                    alignment: Alignment.topLeft,
                    heightFactor: _expandAnimation.value,
                    child: FadeTransition(
                      opacity: _expandAnimation,
                      child: isVisible
                          ? _buildAssessmentDetails(context, widget.course)
                          : const SizedBox.shrink(),
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildAssessmentDetails(BuildContext context, CourseMarks course) {
    final colors = context.colors;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 12),
        Divider(color: context.hairlineColor, height: 1),
        const SizedBox(height: 6),
        if (course.assessments.isNotEmpty) ...[
          ...course.assessments.asMap().entries.map((entry) {
            final a = entry.value;
            final isLast = entry.key == course.assessments.length - 1;
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Column(
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              a.markTitle,
                              style: TextStyle(
                                fontFamily: context.rowTitle.fontFamily,
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: context.textPrimaryColor,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Weightage: ${a.weightageMark.toStringAsFixed(1)} / ${a.weightage.toStringAsFixed(1)}',
                              style: context.meta,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: colors.primaryContainer,
                          borderRadius: AppRadii.pillBorder,
                        ),
                        child: Text(
                          '${a.scoredMark.toStringAsFixed(0)} / ${a.maxMark.toStringAsFixed(0)}',
                          style: TextStyle(
                            fontFamily: context.rowTitle.fontFamily,
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: colors.onPrimaryContainer,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (!isLast) ...[
                    const SizedBox(height: 8),
                    Divider(color: context.hairlineColor, height: 1),
                  ],
                ],
              ),
            );
          }),
        ] else ...[
          const SizedBox(height: 12),
          Text(
            'No assessments uploaded yet',
            style: context.meta,
          ),
        ],
      ],
    );
  }
}
