import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/common/widgets/app_empty_state.dart';
import '../../../../core/common/widgets/pixel_grouped_list.dart';
import '../../../../core/common/widgets/pixel_loading.dart';
import '../../../../core/common/widgets/pixel_motion.dart';
import '../../../../core/common/widgets/pixel_shapes.dart';
import '../../../../core/common/widgets/pressable_scale.dart';
import '../../../../core/common/widgets/rounded_pill.dart';
import '../../../../core/common/widgets/screen_header.dart';
import '../../../../core/common/widgets/stat_chip.dart';
import '../../../../core/theme/radii.dart';
import '../../../../core/theme/spacing.dart';
import '../../../../core/theme/status_colors.dart';
import '../../../../core/theme/tokens.dart';
import '../../../auth/viewmodel/semester_viewmodel.dart';
import '../../../downloads/view/pages/downloads_page.dart';
import '../../model/course_page_models.dart';
import '../../viewmodel/course_page_viewmodel.dart';
import 'course_materials_page.dart';

/// Google Pixel Material You Course Page:
/// Browse courses for the selected semester, inspect VTOP course materials,
/// and download individual files or all semester materials offline.
class CoursePageScreen extends ConsumerStatefulWidget {
  const CoursePageScreen({super.key});

  @override
  ConsumerState<CoursePageScreen> createState() => _CoursePageScreenState();
}

class _CoursePageScreenState extends ConsumerState<CoursePageScreen> {
  final Set<String> _expandedCourseCodes = {};

  void _toggleCourseGroup(_GroupedCourse group) {
    HapticFeedback.selectionClick();
    final key = group.groupKey;
    final isOpening = !_expandedCourseCodes.contains(key);
    setState(() {
      if (isOpening) {
        _expandedCourseCodes.add(key);
      } else {
        _expandedCourseCodes.remove(key);
      }
    });
    if (isOpening) {
      for (final course in group.variants) {
        if (!course.teachersLoaded && !course.isLoadingTeachers) {
          ref.read(coursePageViewModelProvider.notifier).loadTeachersForCourse(
                course.courseCode,
                courseType: course.courseType,
                classId: course.classId,
              );
        }
      }
    }
  }

  List<_GroupedCourse> _groupCourses(List<CoursePageCourse> courses) {
    final Map<String, List<CoursePageCourse>> byCode = {};
    for (final c in courses) {
      final key = c.courseCode.trim().isNotEmpty
          ? c.courseCode.trim().toUpperCase()
          : c.uniqueKey;
      (byCode[key] ??= []).add(c);
    }
    return [
      for (final entry in byCode.entries)
        _GroupedCourse(
          groupKey: entry.key,
          courseCode: entry.value.first.courseCode,
          courseTitle: entry.value.first.courseTitle,
          variants: entry.value,
        ),
    ];
  }

  Future<void> _downloadAllSemester() async {
    unawaited(HapticFeedback.mediumImpact());
    final count = await ref
        .read(coursePageViewModelProvider.notifier)
        .downloadAllForSemester();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          count > 0
              ? 'Downloaded $count course ${count == 1 ? 'material' : 'materials'}'
              : 'No downloadable materials found for this semester',
        ),
        action: count > 0
            ? SnackBarAction(
                label: 'Downloads',
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const DownloadsPage(initialTab: 0),
                    ),
                  );
                },
              )
            : null,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(coursePageViewModelProvider);
    final semester = ref.watch(selectedSemesterProvider);
    final colors = context.colors;

    return Scaffold(
      backgroundColor: context.canvasColor,
      body: SafeArea(
        child: PixelRefreshIndicator(
          onRefresh: () =>
              ref.read(coursePageViewModelProvider.notifier).loadCourses(),
          color: colors.primary,
          backgroundColor: context.surfaceColor,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(
              parent: BouncingScrollPhysics(),
            ),
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.gutter,
              16,
              AppSpacing.gutter,
              32,
            ),
            children: [
              // 1. Header
              ScreenHeader(
                overline: 'VTOP COURSE PAGE',
                title: 'Course Page',
                padding: EdgeInsets.zero,
                leading: RoundedIconButton(
                  icon: Icons.arrow_back_rounded,
                  onTap: () => Navigator.of(context).maybePop(),
                ),
                action: RoundedIconButton(
                  icon: Icons.folder_copy_outlined,
                  tintColor: colors.secondaryContainer,
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const DownloadsPage(initialTab: 0),
                    ),
                  ),
                ),
              ),

              const SizedBox(height: 18),

              // 2. Semester Batch Download Hero Card
              PixelEntrance(
                index: 0,
                child: Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: colors.primaryContainer,
                    borderRadius: AppRadii.heroBorder,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          PixelShapeBadge(
                            kind: PixelShapeKind.scallop12,
                            size: 46,
                            backgroundColor: colors.primary,
                            icon: Icons.auto_stories_rounded,
                            iconSize: 21,
                            iconColor: colors.onPrimary,
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  semester?.name ?? 'Selected Semester',
                                  style: context.rowTitle.copyWith(
                                    color: colors.onPrimaryContainer,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '${state.courses.length} ${state.courses.length == 1 ? 'course' : 'courses'} · Download all materials offline',
                                  style: context.secondary.copyWith(
                                    color: colors.onPrimaryContainer
                                        .withValues(alpha: 0.82),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      if (state.isBatchDownloading) ...[
                        PixelWavyProgress(
                          value: state.batchTotal > 0
                              ? (state.batchCompleted / state.batchTotal)
                                  .clamp(0.0, 1.0)
                              : 0.0,
                          indeterminate: state.batchTotal == 0,
                          height: 12,
                          strokeWidth: 3.5,
                          waveAmplitude: 2.2,
                          color: colors.primary,
                          trackColor:
                              colors.onPrimaryContainer.withValues(alpha: 0.16),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          '${state.batchCompleted}/${state.batchTotal} · ${state.batchCurrentTitle ?? 'Downloading...'}',
                          style: context.meta.copyWith(
                            color: colors.onPrimaryContainer,
                            fontWeight: FontWeight.w600,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ] else
                        PressableScale(
                          onTap: state.courses.isEmpty
                              ? null
                              : _downloadAllSemester,
                          child: Container(
                            width: double.infinity,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 12,
                            ),
                            decoration: BoxDecoration(
                              color: colors.primary,
                              borderRadius: AppRadii.pillBorder,
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  Icons.download_for_offline_rounded,
                                  size: 18,
                                  color: colors.onPrimary,
                                ),
                                const SizedBox(width: 8),
                                Flexible(
                                  child: Text(
                                    'Download All Semester Materials',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontFamily: context.rowTitle.fontFamily,
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w600,
                                      color: colors.onPrimary,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 22),

              const RoundedEyebrow('COURSES IN SEMESTER'),
              const SizedBox(height: 10),

              if (state.isLoadingCourses)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 40),
                  child: Center(
                    child: PixelLoadingIndicator(contained: true, size: 46),
                  ),
                )
              else if (state.courses.isEmpty)
                const AppEmptyState(
                  icon: Icons.menu_book_outlined,
                  title: 'No courses found',
                  description:
                      'Select an active semester or refresh your dashboard to view course materials.',
                )
              else
                Builder(
                  builder: (context) {
                    final groups = _groupCourses(state.courses);
                    return PixelGroupedList(
                      children: [
                        for (int i = 0; i < groups.length; i++)
                          _CourseAccordionCard(
                            index: i,
                            total: groups.length,
                            group: groups[i],
                            isExpanded: _expandedCourseCodes
                                .contains(groups[i].groupKey),
                            onToggle: () => _toggleCourseGroup(groups[i]),
                            onOpenFacultyMaterials: (course, teacher) {
                              unawaited(HapticFeedback.selectionClick());
                              Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) => CourseMaterialsPage(
                                    courseCode: course.courseCode,
                                    courseTitle: course.courseTitle,
                                    courseType: course.courseType,
                                    classId: course.classId,
                                    teacher: teacher,
                                  ),
                                ),
                              );
                            },
                          ),
                      ],
                    );
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _GroupedCourse {
  final String groupKey;
  final String courseCode;
  final String courseTitle;
  final List<CoursePageCourse> variants;

  const _GroupedCourse({
    required this.groupKey,
    required this.courseCode,
    required this.courseTitle,
    required this.variants,
  });
}

String _variantLabel(String courseType) {
  final t = courseType.trim().toUpperCase();
  if (t == 'ELA' || t == 'LO' || t.contains('LAB')) return 'Lab';
  if (t == 'ETH' || t == 'TH' || t.contains('THEORY')) return 'Theory';
  return courseType.trim().isEmpty ? 'Course' : courseType.trim();
}

class _CourseAccordionCard extends StatelessWidget {
  final int index;
  final int total;
  final _GroupedCourse group;
  final bool isExpanded;
  final VoidCallback onToggle;
  final void Function(CoursePageCourse course, CourseTeacherSlot teacher)
      onOpenFacultyMaterials;

  const _CourseAccordionCard({
    required this.index,
    required this.total,
    required this.group,
    required this.isExpanded,
    required this.onToggle,
    required this.onOpenFacultyMaterials,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final courseAccent = CourseColors.forCourse(group.courseCode, colors);
    final disableAnimations =
        MediaQuery.maybeDisableAnimationsOf(context) ?? false;

    return Container(
      decoration: BoxDecoration(
        color: context.surfaceColor,
        borderRadius: PixelGroupedList.radiusFor(index, total),
      ),
      child: Column(
        children: [
          InkWell(
            onTap: onToggle,
            borderRadius: PixelGroupedList.radiusFor(index, total),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 15),
              child: Row(
                children: [
                  PixelShapeBadge(
                    kind: PixelShapeKind.squircle,
                    size: 40,
                    backgroundColor: courseAccent.withValues(alpha: 0.18),
                    icon: Icons.folder_open_rounded,
                    iconSize: 19,
                    iconColor: courseAccent,
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          group.courseTitle,
                          style: context.rowTitle,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 4),
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(
                              group.courseCode,
                              style: context.secondary,
                            ),
                            for (final v in group.variants)
                              StatChip(
                                label: _variantLabel(v.courseType),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 2,
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  AnimatedRotation(
                    turns: isExpanded ? 0.5 : 0.0,
                    duration: disableAnimations
                        ? Duration.zero
                        : const Duration(milliseconds: 200),
                    child: Icon(
                      Icons.expand_more_rounded,
                      size: 20,
                      color: context.textMetaColor,
                    ),
                  ),
                ],
              ),
            ),
          ),
          AnimatedSize(
            duration: disableAnimations
                ? Duration.zero
                : const Duration(milliseconds: 240),
            curve: Curves.easeOutCubic,
            child: isExpanded
                ? Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Divider(color: context.hairlineColor, height: 1),
                        const SizedBox(height: 12),
                        for (int vi = 0; vi < group.variants.length; vi++) ...[
                          if (vi > 0) const SizedBox(height: 12),
                          _buildVariantSection(
                            context,
                            group.variants[vi],
                            showHeader: group.variants.length > 1,
                            colors: colors,
                          ),
                        ],
                      ],
                    ),
                  )
                : const SizedBox.shrink(),
          ),
        ],
      ),
    );
  }

  Widget _buildVariantSection(
    BuildContext context,
    CoursePageCourse course, {
    required bool showHeader,
    required ColorScheme colors,
  }) {
    final label = _variantLabel(course.courseType);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (showHeader) ...[
          Text(
            label,
            style: context.meta.copyWith(
              fontWeight: FontWeight.w700,
              color: colors.primary,
            ),
          ),
          const SizedBox(height: 8),
        ],
        if (course.isLoadingTeachers)
          const Center(
            child: Padding(
              padding: EdgeInsets.symmetric(vertical: 14),
              child: PixelLoadingIndicator(
                contained: true,
                size: 36,
              ),
            ),
          )
        else if (course.teachers.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Text(
              'No faculty slots found for $label.',
              style: context.secondary,
            ),
          )
        else ...[
          if (!showHeader) ...[
            Text(
              'Select Faculty',
              style: context.meta.copyWith(
                fontWeight: FontWeight.w700,
                color: colors.primary,
              ),
            ),
            const SizedBox(height: 8),
          ],
          for (final t in course.teachers)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: PressableScale(
                onTap: () => onOpenFacultyMaterials(course, t),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: context.surfaceWellColor,
                    borderRadius: AppRadii.innerBorder,
                  ),
                  child: Row(
                    children: [
                      PixelShapeBadge(
                        kind: PixelShapeKind.clover4,
                        size: 36,
                        backgroundColor: colors.primaryContainer,
                        icon: Icons.person_outline_rounded,
                        iconSize: 18,
                        iconColor: colors.onPrimaryContainer,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              t.facultyName,
                              style: context.rowTitle.copyWith(fontSize: 14.5),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            if (t.slot.isNotEmpty)
                              Text(
                                'Slot ${t.slot}',
                                style: context.meta,
                              ),
                          ],
                        ),
                      ),
                      Icon(
                        Icons.chevron_right_rounded,
                        size: 18,
                        color: context.textMetaColor,
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ],
    );
  }
}
