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
import '../../../../core/services/downloads/downloaded_item.dart';
import '../../../../core/services/downloads/downloads_service.dart';
import '../../../../core/theme/radii.dart';
import '../../../../core/theme/spacing.dart';
import '../../../../core/theme/status_colors.dart';
import '../../../../core/theme/tokens.dart';
import '../../../auth/view/pages/semester_selection_page.dart';
import '../../../auth/viewmodel/semester_viewmodel.dart';
import '../../../downloads/view/pages/downloads_page.dart';
import '../../model/course_page_models.dart';
import '../../viewmodel/course_page_viewmodel.dart';

/// Google Pixel Material You Course Page:
/// Browse courses for the selected semester, inspect VTOP course materials,
/// and download individual files or all semester materials offline.
class CoursePageScreen extends ConsumerStatefulWidget {
  const CoursePageScreen({super.key});

  @override
  ConsumerState<CoursePageScreen> createState() => _CoursePageScreenState();
}

class _CoursePageScreenState extends ConsumerState<CoursePageScreen> {
  final Set<String> _expandedCourses = {};

  void _toggleCourse(CoursePageCourse course) {
    HapticFeedback.selectionClick();
    final isOpening = !_expandedCourses.contains(course.courseCode);
    setState(() {
      if (isOpening) {
        _expandedCourses.add(course.courseCode);
      } else {
        _expandedCourses.remove(course.courseCode);
      }
    });
    if (isOpening && !course.materialsLoaded && !course.isLoading) {
      ref
          .read(coursePageViewModelProvider.notifier)
          .loadMaterialsForCourse(course.courseCode);
    }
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

  Future<void> _downloadSingle(CourseMaterialItem material) async {
    unawaited(HapticFeedback.lightImpact());
    final res = await ref
        .read(coursePageViewModelProvider.notifier)
        .downloadMaterial(material);
    if (!mounted) return;
    if (res.item != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Saved ${res.item!.fileName}')),
      );
    } else if (res.error != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(res.error!)),
      );
    }
  }

  Future<void> _downloadCourseAll(CoursePageCourse course) async {
    unawaited(HapticFeedback.mediumImpact());
    final count = await ref
        .read(coursePageViewModelProvider.notifier)
        .downloadAllForCourse(course.courseCode);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          count > 0
              ? 'Saved $count files from ${course.courseCode}'
              : 'No materials available for ${course.courseCode}',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(coursePageViewModelProvider);
    final semester = ref.watch(selectedSemesterProvider);
    final downloadedList = switch (ref.watch(downloadsProvider)) {
      AsyncData(:final value) => value,
      _ => const <DownloadedItem>[],
    };
    final downloadedById = {
      for (final d in downloadedList) d.id: d,
    };

    final colors = context.colors;

    return Scaffold(
      backgroundColor: context.canvasColor,
      body: SafeArea(
        child: RefreshIndicator(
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
              Row(
                children: [
                  RoundedIconButton(
                    icon: Icons.arrow_back_rounded,
                    onTap: () => Navigator.of(context).maybePop(),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const RoundedEyebrow('VTOP COURSE PAGE'),
                        const SizedBox(height: 2),
                        Text(
                          'Course Page',
                          style: context.pageTitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  RoundedIconButton(
                    icon: Icons.folder_copy_outlined,
                    tintColor: colors.secondaryContainer,
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const DownloadsPage(initialTab: 0),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  RoundedSemesterChip(
                    label: semester?.name ?? 'Semester',
                    maxWidth: 108,
                    onTap: () => SemesterSelectionPage.showAsBottomSheet(context),
                  ),
                ],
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
                PixelGroupedList(
                  children: [
                    for (int i = 0; i < state.courses.length; i++)
                      _CourseAccordionCard(
                        index: i,
                        total: state.courses.length,
                        course: state.courses[i],
                        isExpanded: _expandedCourses
                            .contains(state.courses[i].courseCode),
                        activeDownloadId: state.activeDownloadId,
                        downloadedById: downloadedById,
                        onToggle: () => _toggleCourse(state.courses[i]),
                        onDownloadAll: () =>
                            _downloadCourseAll(state.courses[i]),
                        onDownloadMaterial: _downloadSingle,
                        onOpenDownloaded: (item) => ref
                            .read(downloadsServiceProvider)
                            .shareOrOpen(item),
                      ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CourseAccordionCard extends StatelessWidget {
  final int index;
  final int total;
  final CoursePageCourse course;
  final bool isExpanded;
  final String? activeDownloadId;
  final Map<String, DownloadedItem> downloadedById;
  final VoidCallback onToggle;
  final VoidCallback onDownloadAll;
  final ValueChanged<CourseMaterialItem> onDownloadMaterial;
  final ValueChanged<DownloadedItem> onOpenDownloaded;

  const _CourseAccordionCard({
    required this.index,
    required this.total,
    required this.course,
    required this.isExpanded,
    required this.activeDownloadId,
    required this.downloadedById,
    required this.onToggle,
    required this.onDownloadAll,
    required this.onDownloadMaterial,
    required this.onOpenDownloaded,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final status = context.statusColors;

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
                    backgroundColor: colors.secondaryContainer,
                    icon: Icons.folder_open_rounded,
                    iconSize: 19,
                    iconColor: colors.onSecondaryContainer,
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          course.courseTitle,
                          style: context.rowTitle,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          [
                            course.courseCode,
                            course.courseType,
                            if (course.materialsLoaded)
                              '${course.materials.length} files',
                          ].join(' · '),
                          style: context.secondary,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  AnimatedRotation(
                    turns: isExpanded ? 0.5 : 0.0,
                    duration: const Duration(milliseconds: 200),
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
            duration: const Duration(milliseconds: 240),
            curve: Curves.easeOutCubic,
            child: isExpanded
                ? Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Divider(color: context.hairlineColor, height: 1),
                        const SizedBox(height: 12),
                        if (course.isLoading)
                          const Center(
                            child: Padding(
                              padding: EdgeInsets.symmetric(vertical: 16),
                              child: PixelLoadingIndicator(
                                contained: true,
                                size: 38,
                              ),
                            ),
                          )
                        else if (course.materials.isEmpty)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            child: Text(
                              'No materials uploaded on VTOP Course Page for this course.',
                              style: context.secondary,
                            ),
                          )
                        else ...[
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                '${course.materials.length} Materials',
                                style: context.meta.copyWith(
                                  fontWeight: FontWeight.w700,
                                  color: colors.primary,
                                ),
                              ),
                              PressableScale(
                                onTap: onDownloadAll,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 6,
                                  ),
                                  decoration: BoxDecoration(
                                    color: colors.secondaryContainer,
                                    borderRadius: AppRadii.pillBorder,
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        Icons.download_rounded,
                                        size: 14,
                                        color: colors.onSecondaryContainer,
                                      ),
                                      const SizedBox(width: 5),
                                      Text(
                                        'Download All',
                                        style: context.meta.copyWith(
                                          color: colors.onSecondaryContainer,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          for (final m in course.materials) ...[
                            Builder(
                              builder: (_) {
                                final savedItem = downloadedById[m.id];
                                final isDownloading = activeDownloadId == m.id;

                                return Container(
                                  margin: const EdgeInsets.only(bottom: 8),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 10,
                                  ),
                                  decoration: BoxDecoration(
                                    color: context.surfaceWellColor,
                                    borderRadius: AppRadii.innerBorder,
                                  ),
                                  child: Row(
                                    children: [
                                      Icon(
                                        Icons.description_outlined,
                                        size: 18,
                                        color: colors.primary,
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              m.title,
                                              style: context.rowTitle
                                                  .copyWith(fontSize: 14),
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                            Text(
                                              [
                                                m.topic,
                                                if (m.date.isNotEmpty) m.date,
                                              ].join(' · '),
                                              style: context.meta,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      if (isDownloading)
                                        const Padding(
                                          padding: EdgeInsets.all(6),
                                          child: PixelLoadingIndicator(size: 20),
                                        )
                                      else if (savedItem != null)
                                        PressableScale(
                                          onTap: () =>
                                              onOpenDownloaded(savedItem),
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 10,
                                              vertical: 6,
                                            ),
                                            decoration: BoxDecoration(
                                              color: status.healthyContainer,
                                              borderRadius: AppRadii.pillBorder,
                                            ),
                                            child: Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                Icon(
                                                  Icons.check_circle_rounded,
                                                  size: 14,
                                                  color:
                                                      status.onHealthyContainer,
                                                ),
                                                const SizedBox(width: 4),
                                                Text(
                                                  'Open',
                                                  style: context.meta.copyWith(
                                                    color: status
                                                        .onHealthyContainer,
                                                    fontWeight: FontWeight.w600,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        )
                                      else
                                        PressableScale(
                                          onTap: () => onDownloadMaterial(m),
                                          child: Container(
                                            padding: const EdgeInsets.all(8),
                                            decoration: BoxDecoration(
                                              color: colors.primaryContainer,
                                              shape: BoxShape.circle,
                                            ),
                                            child: Icon(
                                              Icons.download_rounded,
                                              size: 16,
                                              color: colors.onPrimaryContainer,
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                );
                              },
                            ),
                          ],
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
}
