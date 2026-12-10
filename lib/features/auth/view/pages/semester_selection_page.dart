import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/common/widgets/liquid_glass.dart';
import '../../../../core/common/widgets/pixel_loading.dart';
import '../../../../core/common/widgets/pressable_scale.dart';
import '../../../../core/common/widgets/rounded_pill.dart';
import '../../../../core/common/widgets/skeleton_box.dart';
import '../../../../core/models/semester_info.dart';
import '../../../../core/theme/radii.dart';
import '../../../../core/theme/spacing.dart';
import '../../../../core/theme/tokens.dart';
import '../../viewmodel/semester_viewmodel.dart';

class SemesterSelectionPage extends ConsumerStatefulWidget {
  final bool canPop;

  const SemesterSelectionPage({
    super.key,
    this.canPop = true,
  });

  @override
  ConsumerState<SemesterSelectionPage> createState() =>
      _SemesterSelectionPageState();

  static Future<void> showAsBottomSheet(BuildContext context) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => const _SemesterSelectionModalSheet(),
    );
  }
}

class _SemesterSelectionPageState extends ConsumerState<SemesterSelectionPage> {
  SemesterInfo? _pendingSelection;
  bool _hasAutoRetried = false;

  @override
  void initState() {
    super.initState();
    _pendingSelection = ref.read(selectedSemesterProvider);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.colors;
    final semestersAsync = ref.watch(semestersListProvider);
    final activeSemester = ref.watch(selectedSemesterProvider);

    return Scaffold(
      backgroundColor: context.canvasColor,
      appBar: AppBar(
        title: const Text(
          'Select Semester',
          style: TextStyle(fontWeight: FontWeight.w700, fontSize: 18),
        ),
        centerTitle: false,
        automaticallyImplyLeading: widget.canPop,
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: RoundedIconButton(
              icon: Icons.refresh_rounded,
              tooltip: 'Refresh semesters',
              onTap: () => ref.read(semestersListProvider.notifier).refresh(),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: PixelRefreshIndicator(
                onRefresh: () =>
                    ref.read(semestersListProvider.notifier).refresh(),
                color: colors.primary,
                backgroundColor: context.surfaceColor,
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(
                    parent: BouncingScrollPhysics(),
                  ),
                  padding: AppSpacing.screenPadding,
                  children: [
                    const SizedBox(height: 8),
                    Text(
                      'Which semester do you need to see data of?',
                      style: theme.textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.4,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Your attendance, timetable, and courses will be loaded according to the registered semester selected below. You can change this anytime.',
                      style: TextStyle(
                        fontSize: 13.5,
                        height: 1.45,
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 24),

                    semestersAsync.when<Widget>(
                      data: (List<SemesterInfo> semesters) {
                        if (semesters.isEmpty) {
                          if (!_hasAutoRetried) {
                            _hasAutoRetried = true;
                            WidgetsBinding.instance.addPostFrameCallback((_) {
                              Future.delayed(
                                const Duration(milliseconds: 1000),
                                () {
                                  if (mounted) {
                                    ref
                                        .read(semestersListProvider.notifier)
                                        .refresh();
                                  }
                                },
                              );
                            });
                          }

                          return Center(
                            child: Padding(
                              padding:
                                  const EdgeInsets.symmetric(vertical: 32),
                              child: Column(
                                children: [
                                  Icon(
                                    Icons.inbox_outlined,
                                    size: 40,
                                    color: colors.outline,
                                  ),
                                  const SizedBox(height: 12),
                                  const Text(
                                    'No registered semesters found',
                                    style: TextStyle(
                                        fontWeight: FontWeight.w600),
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    'Could not detect registered semesters yet.\nTap below to retry.',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontSize: 13,
                                      color: colors.onSurfaceVariant,
                                    ),
                                  ),
                                  const SizedBox(height: 16),
                                  OutlinedButton.icon(
                                    onPressed: () => ref
                                        .read(semestersListProvider.notifier)
                                        .refresh(),
                                    icon: const Icon(Icons.refresh_rounded,
                                        size: 18),
                                    label: const Text('Retry Fetch'),
                                  ),
                                ],
                              ),
                            ),
                          );
                        }

                        final effectiveSelected = _pendingSelection ??
                            activeSemester ??
                            semesters.first;

                        return Column(
                          children: semesters.map<Widget>((SemesterInfo sem) {
                            final isSelected = effectiveSelected.id == sem.id;
                            return Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: PressableScale(
                                onTap: () {
                                  setState(() {
                                    _pendingSelection = sem;
                                  });
                                },
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 180),
                                  padding: const EdgeInsets.all(16),
                                  decoration: BoxDecoration(
                                    color: isSelected
                                        ? colors.primaryContainer
                                        : context.surfaceColor,
                                    borderRadius: AppRadii.cardBorder,
                                  ),
                                  child: Row(
                                    children: [
                                      AnimatedContainer(
                                        duration:
                                            const Duration(milliseconds: 180),
                                        width: 22,
                                        height: 22,
                                        decoration: BoxDecoration(
                                          shape: BoxShape.circle,
                                          color: isSelected
                                              ? colors.primary
                                              : Colors.transparent,
                                          border: Border.all(
                                            color: isSelected
                                                ? colors.primary
                                                : colors.outline,
                                            width: 1.6,
                                          ),
                                        ),
                                        child: isSelected
                                            ? Icon(
                                                Icons.check_rounded,
                                                size: 14,
                                                color: colors.onPrimary,
                                              )
                                            : null,
                                      ),
                                      const SizedBox(width: 14),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              sem.name,
                                              style: TextStyle(
                                                fontWeight: isSelected
                                                    ? FontWeight.w700
                                                    : FontWeight.w500,
                                                fontSize: 15,
                                                color: isSelected
                                                    ? colors.onPrimaryContainer
                                                    : context.textPrimaryColor,
                                              ),
                                            ),
                                            const SizedBox(height: 5),
                                            Row(
                                              children: [
                                                Container(
                                                  padding:
                                                      const EdgeInsets.symmetric(
                                                    horizontal: 8,
                                                    vertical: 2,
                                                  ),
                                                  decoration: BoxDecoration(
                                                    color: isSelected
                                                        ? colors.primary
                                                            .withValues(
                                                                alpha: 0.14)
                                                        : context
                                                            .surfaceWellColor,
                                                    borderRadius:
                                                        AppRadii.pillBorder,
                                                  ),
                                                  child: Text(
                                                    sem.id,
                                                    style: TextStyle(
                                                      fontFamily: 'monospace',
                                                      fontSize: 11,
                                                      fontWeight:
                                                          FontWeight.w600,
                                                      color: isSelected
                                                          ? colors
                                                              .onPrimaryContainer
                                                          : colors
                                                              .onSurfaceVariant,
                                                    ),
                                                  ),
                                                ),
                                                if (activeSemester?.id ==
                                                    sem.id) ...[
                                                  const SizedBox(width: 8),
                                                  Container(
                                                    padding: const EdgeInsets
                                                        .symmetric(
                                                      horizontal: 8,
                                                      vertical: 2,
                                                    ),
                                                    decoration: BoxDecoration(
                                                      color: colors.primary,
                                                      borderRadius:
                                                          AppRadii.pillBorder,
                                                    ),
                                                    child: Text(
                                                      'CURRENT',
                                                      style: TextStyle(
                                                        fontSize: 10,
                                                        fontWeight:
                                                            FontWeight.w700,
                                                        color: colors.onPrimary,
                                                        letterSpacing: 0.5,
                                                      ),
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
                                ),
                              ),
                            );
                          }).toList(),
                        );
                      },
                      loading: () => Column(
                        children: List.generate(
                          3,
                          (index) => const Padding(
                            padding: EdgeInsets.only(bottom: 12),
                            child: SkeletonBox(
                              height: 74,
                              borderRadius: AppRadii.cardBorder,
                            ),
                          ),
                        ),
                      ),
                      error: (Object err, _) => Center(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 24),
                          child: Column(
                            children: [
                              Text(
                                'Failed to load semesters: $err',
                                style: TextStyle(
                                    color: colors.error, fontSize: 13),
                                textAlign: TextAlign.center,
                              ),
                              const SizedBox(height: 12),
                              OutlinedButton(
                                onPressed: () => ref
                                    .read(semestersListProvider.notifier)
                                    .refresh(),
                                child: const Text('Retry'),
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

            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.gutter,
                10,
                AppSpacing.gutter,
                20,
              ),
              child: PressableScale(
                onTap: () async {
                  final currentList = switch (semestersAsync) {
                    AsyncData(:final value) => value,
                    _ => const <SemesterInfo>[],
                  };
                  final target = _pendingSelection ??
                      activeSemester ??
                      (currentList.isNotEmpty ? currentList.first : null);

                  if (target == null) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text(
                          'Please select a registered semester to continue.',
                        ),
                      ),
                    );
                    return;
                  }

                  await ref
                      .read(selectedSemesterProvider.notifier)
                      .selectSemester(target);

                  if (!context.mounted) return;
                  if (widget.canPop && Navigator.canPop(context)) {
                    Navigator.pop(context);
                  } else {
                    try {
                      context.go('/');
                    } catch (_) {
                      if (Navigator.canPop(context)) {
                        Navigator.pop(context);
                      }
                    }
                  }
                },
                child: Container(
                  width: double.infinity,
                  height: 50,
                  decoration: BoxDecoration(
                    color: colors.primary,
                    borderRadius: AppRadii.pillBorder,
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    'Confirm & View Data',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 14.5,
                      color: colors.onPrimary,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SemesterSelectionModalSheet extends ConsumerStatefulWidget {
  const _SemesterSelectionModalSheet();

  @override
  ConsumerState<_SemesterSelectionModalSheet> createState() =>
      _SemesterSelectionModalSheetState();
}

class _SemesterSelectionModalSheetState
    extends ConsumerState<_SemesterSelectionModalSheet> {
  SemesterInfo? _selected;

  @override
  void initState() {
    super.initState();
    _selected = ref.read(selectedSemesterProvider);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.colors;
    final semestersAsync = ref.watch(semestersListProvider);
    final activeSemester = ref.watch(selectedSemesterProvider);

    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.75,
      ),
      child: LiquidGlassSheet(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.gutter,
          8,
          AppSpacing.gutter,
          24,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const RoundedEyebrow('ACTIVE TERM'),
                    const SizedBox(height: 6),
                    Text(
                      'Switch Semester',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                        fontSize: 20,
                      ),
                    ),
                  ],
                ),
                RoundedIconButton(
                  icon: Icons.refresh_rounded,
                  tooltip: 'Refresh registered semesters',
                  onTap: () =>
                      ref.read(semestersListProvider.notifier).refresh(),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              'Choose which registered semester\'s timetable and attendance to display.',
              style: TextStyle(
                fontSize: 12.5,
                color: colors.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 16),
            Flexible(
              child: semestersAsync.when<Widget>(
                data: (List<SemesterInfo> semesters) {
                  if (semesters.isEmpty) {
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 24),
                      child: Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.inbox_outlined,
                                size: 36, color: colors.outline),
                            const SizedBox(height: 8),
                            const Text(
                              'No registered semesters found',
                              style: TextStyle(fontWeight: FontWeight.w600),
                            ),
                            const SizedBox(height: 12),
                            OutlinedButton.icon(
                              onPressed: () => ref
                                  .read(semestersListProvider.notifier)
                                  .refresh(),
                              icon: const Icon(Icons.refresh_rounded, size: 16),
                              label: const Text('Retry Fetch'),
                            ),
                          ],
                        ),
                      ),
                    );
                  }

                  final chosen =
                      _selected ?? activeSemester ?? semesters.first;

                  return PixelRefreshIndicator(
                    onRefresh: () =>
                        ref.read(semestersListProvider.notifier).refresh(),
                    color: colors.primary,
                    backgroundColor: context.surfaceColor,
                    child: ListView.builder(
                      physics: const AlwaysScrollableScrollPhysics(
                        parent: BouncingScrollPhysics(),
                      ),
                      shrinkWrap: true,
                      itemCount: semesters.length,
                      itemBuilder: (context, index) {
                        final sem = semesters[index];
                        final isSelected = chosen.id == sem.id;

                        return Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: PressableScale(
                            onTap: () async {
                              setState(() {
                                _selected = sem;
                              });
                              await ref
                                  .read(selectedSemesterProvider.notifier)
                                  .selectSemester(sem);
                              if (context.mounted) {
                                Navigator.pop(context);
                              }
                            },
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 13,
                              ),
                              decoration: BoxDecoration(
                                color: isSelected
                                    ? colors.primaryContainer
                                    : context.surfaceWellColor,
                                borderRadius: AppRadii.cardBorder,
                              ),
                              child: Row(
                                children: [
                                  AnimatedContainer(
                                    duration: const Duration(milliseconds: 180),
                                    width: 20,
                                    height: 20,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: isSelected
                                          ? colors.primary
                                          : Colors.transparent,
                                      border: Border.all(
                                        color: isSelected
                                            ? colors.primary
                                            : colors.outline,
                                        width: 1.5,
                                      ),
                                    ),
                                    child: isSelected
                                        ? Icon(
                                            Icons.check_rounded,
                                            size: 13,
                                            color: colors.onPrimary,
                                          )
                                        : null,
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Text(
                                      sem.name,
                                      style: TextStyle(
                                        fontWeight: isSelected
                                            ? FontWeight.w700
                                            : FontWeight.w500,
                                        fontSize: 14.5,
                                        color: isSelected
                                            ? colors.onPrimaryContainer
                                            : context.textPrimaryColor,
                                      ),
                                    ),
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 3,
                                    ),
                                    decoration: BoxDecoration(
                                      color: isSelected
                                          ? colors.primary
                                              .withValues(alpha: 0.14)
                                          : context.surfaceColor,
                                      borderRadius: AppRadii.pillBorder,
                                    ),
                                    child: Text(
                                      sem.id,
                                      style: TextStyle(
                                        fontFamily: 'monospace',
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w600,
                                        color: isSelected
                                            ? colors.onPrimaryContainer
                                            : colors.onSurfaceVariant,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  );
                },
                loading: () => const Center(
                  child: Padding(
                    padding: EdgeInsets.all(24),
                    child: PixelLoadingIndicator(contained: true, size: 46),
                  ),
                ),
                error: (Object err, _) => Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(
                    'Error: $err',
                    style: TextStyle(color: colors.error),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
