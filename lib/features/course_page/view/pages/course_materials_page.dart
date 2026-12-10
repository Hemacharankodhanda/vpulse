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
import '../../../downloads/view/pages/downloads_page.dart';
import '../../model/course_page_models.dart';
import '../../viewmodel/course_page_viewmodel.dart';

/// Dedicated page displaying all VTOP Course Page materials for a selected
/// course & faculty member, with one-tap Download All and Open/View actions.
class CourseMaterialsPage extends ConsumerStatefulWidget {
  final String courseCode;
  final String courseTitle;
  final String courseType;
  final String classId;
  final CourseTeacherSlot teacher;

  const CourseMaterialsPage({
    super.key,
    required this.courseCode,
    required this.courseTitle,
    this.courseType = '',
    this.classId = '',
    required this.teacher,
  });

  @override
  ConsumerState<CourseMaterialsPage> createState() =>
      _CourseMaterialsPageState();
}

class _CourseMaterialsPageState extends ConsumerState<CourseMaterialsPage> {
  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      ref.read(coursePageViewModelProvider.notifier).selectTeacherForCourse(
            widget.courseCode,
            widget.teacher,
            courseType: widget.courseType,
            classId: widget.classId,
          );
    });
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

  Future<void> _downloadAll() async {
    unawaited(HapticFeedback.mediumImpact());
    final count = await ref
        .read(coursePageViewModelProvider.notifier)
        .downloadAllForCourse(
          widget.courseCode,
          courseType: widget.courseType,
          classId: widget.classId,
        );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          count > 0
              ? 'Saved $count files from ${widget.teacher.facultyName}'
              : 'No materials available to download',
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
    final course = state.courses
            .where(
              (c) =>
                  c.courseCode == widget.courseCode &&
                  ((widget.classId.isNotEmpty && c.classId == widget.classId) ||
                      (widget.courseType.isNotEmpty &&
                          c.courseType == widget.courseType)),
            )
            .firstOrNull ??
        state.courses
            .where((c) => c.courseCode == widget.courseCode)
            .firstOrNull;
    final materials = course?.materials ?? const <CourseMaterialItem>[];
    final isLoading = course?.isLoading ?? true;

    final downloadedList = switch (ref.watch(downloadsProvider)) {
      AsyncData(:final value) => value,
      _ => const <DownloadedItem>[],
    };
    final downloadedById = {
      for (final d in downloadedList) d.id: d,
    };

    final colors = context.colors;
    final status = context.statusColors;

    return Scaffold(
      backgroundColor: context.canvasColor,
      body: SafeArea(
        child: PixelRefreshIndicator(
          onRefresh: () => ref
              .read(coursePageViewModelProvider.notifier)
              .selectTeacherForCourse(
                widget.courseCode,
                widget.teacher,
                courseType: widget.courseType,
                classId: widget.classId,
              ),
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
              // Header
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
                        RoundedEyebrow(widget.courseCode),
                        const SizedBox(height: 2),
                        Text(
                          widget.teacher.facultyName,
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
                ],
              ),

              const SizedBox(height: 18),

              // Faculty & Course Hero Card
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
                            kind: PixelShapeKind.clover4,
                            size: 46,
                            backgroundColor: colors.primary,
                            icon: Icons.person_outline_rounded,
                            iconSize: 22,
                            iconColor: colors.onPrimary,
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  widget.courseTitle,
                                  style: context.rowTitle.copyWith(
                                    color: colors.onPrimaryContainer,
                                  ),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  [
                                    if (widget.teacher.slot.isNotEmpty)
                                      'Slot ${widget.teacher.slot}',
                                    if (!isLoading)
                                      '${materials.length} ${materials.length == 1 ? 'file' : 'files'}',
                                  ].join(' · '),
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
                      if (state.isBatchDownloading) ...[
                        const SizedBox(height: 16),
                        PixelWavyProgress(
                          value: state.batchTotal > 0
                              ? (state.batchCompleted / state.batchTotal)
                                  .clamp(0.0, 1.0)
                              : 0.0,
                          height: 12,
                          strokeWidth: 3.5,
                          waveAmplitude: 2.2,
                          color: colors.primary,
                          trackColor:
                              colors.onPrimaryContainer.withValues(alpha: 0.16),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          '${state.batchCompleted}/${state.batchTotal} · ${state.batchCurrentTitle ?? ''}',
                          style: context.meta.copyWith(
                            color: colors.onPrimaryContainer,
                            fontWeight: FontWeight.w600,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ] else if (!isLoading && materials.isNotEmpty) ...[
                        const SizedBox(height: 16),
                        PressableScale(
                          onTap: _downloadAll,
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
                                Text(
                                  'Download All Materials',
                                  style: TextStyle(
                                    fontFamily: context.rowTitle.fontFamily,
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w600,
                                    color: colors.onPrimary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 22),
              const RoundedEyebrow('FACULTY MATERIALS'),
              const SizedBox(height: 10),

              if (isLoading)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 40),
                  child: Center(
                    child: PixelLoadingIndicator(contained: true, size: 46),
                  ),
                )
              else if (materials.isEmpty)
                AppEmptyState(
                  icon: state.errorMessage != null
                      ? Icons.refresh_rounded
                      : Icons.folder_off_outlined,
                  title: state.errorMessage != null
                      ? 'Could not load materials'
                      : 'No materials found',
                  description: state.errorMessage ??
                      '${widget.teacher.facultyName} has not uploaded materials for this course yet.',
                  actionLabel: state.errorMessage != null ? 'Retry' : null,
                  onAction: state.errorMessage != null
                      ? () => ref
                          .read(coursePageViewModelProvider.notifier)
                          .selectTeacherForCourse(
                            widget.courseCode,
                            widget.teacher,
                            courseType: widget.courseType,
                            classId: widget.classId,
                          )
                      : null,
                )
              else
                PixelGroupedList(
                  children: [
                    for (int i = 0; i < materials.length; i++)
                      Builder(
                        builder: (_) {
                          final m = materials[i];
                          final savedItem = downloadedById[m.id];
                          final isDownloading = state.activeDownloadId == m.id;

                          return PixelGroupedItem(
                            index: i,
                            total: materials.length,
                            onTap: savedItem != null
                                ? () => ref
                                    .read(downloadsServiceProvider)
                                    .openItem(context, savedItem)
                                : () => _downloadSingle(m),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 14,
                            ),
                            child: Row(
                              children: [
                                PixelShapeBadge(
                                  kind: PixelShapeKind.squircle,
                                  size: 40,
                                  backgroundColor: colors.secondaryContainer,
                                  icon: Icons.description_outlined,
                                  iconSize: 19,
                                  iconColor: colors.onSecondaryContainer,
                                ),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        m.title,
                                        style: context.rowTitle,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        [
                                          m.topic,
                                          if (m.date.isNotEmpty) m.date,
                                        ].join(' · '),
                                        style: context.secondary,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 10),
                                if (isDownloading)
                                  const PixelLoadingIndicator(size: 22)
                                else if (savedItem != null)
                                  PressableScale(
                                    onTap: () => ref
                                        .read(downloadsServiceProvider)
                                        .openItem(context, savedItem),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 12,
                                        vertical: 7,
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
                                            color: status.onHealthyContainer,
                                          ),
                                          const SizedBox(width: 4),
                                          Text(
                                            'Open',
                                            style: context.meta.copyWith(
                                              color: status.onHealthyContainer,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  )
                                else
                                  PressableScale(
                                    onTap: () => _downloadSingle(m),
                                    child: Container(
                                      padding: const EdgeInsets.all(9),
                                      decoration: BoxDecoration(
                                        color: colors.primaryContainer,
                                        shape: BoxShape.circle,
                                      ),
                                      child: Icon(
                                        Icons.download_rounded,
                                        size: 17,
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
                ),
            ],
          ),
        ),
      ),
    );
  }
}
