import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../../core/common/widgets/app_empty_state.dart';
import '../../../../core/common/widgets/pixel_grouped_list.dart';
import '../../../../core/common/widgets/pixel_loading.dart';
import '../../../../core/common/widgets/pixel_shapes.dart';
import '../../../../core/common/widgets/pressable_scale.dart';
import '../../../../core/common/widgets/rounded_pill.dart';
import '../../../../core/services/downloads/downloaded_item.dart';
import '../../../../core/services/downloads/downloads_service.dart';
import '../../../../core/theme/radii.dart';
import '../../../../core/theme/spacing.dart';
import '../../../../core/theme/tokens.dart';
import '../../../campus/view/pages/campus_service_detail_page.dart';
import '../../../course_page/view/pages/course_page_screen.dart';

/// Dedicated Offline Downloads section with swipable Materials / Passes tabs
/// matching the Attendance Theory / Lab swipe interaction.
class DownloadsPage extends ConsumerStatefulWidget {
  final int initialTab;

  const DownloadsPage({
    super.key,
    this.initialTab = 0,
  });

  @override
  ConsumerState<DownloadsPage> createState() => _DownloadsPageState();
}

class _DownloadsPageState extends ConsumerState<DownloadsPage> {
  late int _selectedTab;
  late final PageController _pageController;

  @override
  void initState() {
    super.initState();
    _selectedTab = widget.initialTab.clamp(0, 1);
    _pageController = PageController(initialPage: _selectedTab);
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _onTabTapped(int index) {
    if (_selectedTab == index) return;
    HapticFeedback.selectionClick();
    setState(() => _selectedTab = index);
    _pageController.animateToPage(
      index,
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    final downloadsAsync = ref.watch(downloadsProvider);

    return Scaffold(
      backgroundColor: context.canvasColor,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 1. Header
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.gutter,
                16,
                AppSpacing.gutter,
                14,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const RoundedEyebrow('OFFLINE LIBRARY'),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      RoundedIconButton(
                        icon: Icons.arrow_back_rounded,
                        onTap: () => Navigator.of(context).maybePop(),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Downloads',
                          style: context.pageTitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      RoundedIconButton(
                        icon: Icons.refresh_rounded,
                        onTap: () =>
                            ref.read(downloadsProvider.notifier).refresh(),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            // 2. Swipable Materials / Passes Segmented Switcher (like Attendance Theory / Lab)
            Padding(
              padding:
                  const EdgeInsets.symmetric(horizontal: AppSpacing.gutter),
              child: RoundedSegmentedTabs(
                labels: const ['Materials', 'Passes'],
                selectedIndex: _selectedTab,
                expandItems: true,
                pageController: _pageController,
                onChanged: _onTabTapped,
              ),
            ),

            const SizedBox(height: 12),

            // 3. Sliding PageView Content
            Expanded(
              child: switch (downloadsAsync) {
                AsyncLoading() => const Center(
                    child: PixelLoadingIndicator(contained: true, size: 46),
                  ),
                AsyncError(:final error) => Center(
                    child: Padding(
                      padding: AppSpacing.screenPadding,
                      child: Text(
                        'Failed to load downloads: $error',
                        style: context.secondary,
                      ),
                    ),
                  ),
                AsyncData(:final value) => PageView(
                    controller: _pageController,
                    physics: const BouncingScrollPhysics(),
                    onPageChanged: (index) {
                      if (_selectedTab != index) {
                        HapticFeedback.selectionClick();
                        setState(() => _selectedTab = index);
                      }
                    },
                    children: [
                      _buildCategoryList(
                        context,
                        items: value
                            .where(
                                (e) => e.category == DownloadCategory.materials)
                            .toList(),
                        category: DownloadCategory.materials,
                      ),
                      _buildCategoryList(
                        context,
                        items: value
                            .where((e) => e.category == DownloadCategory.passes)
                            .toList(),
                        category: DownloadCategory.passes,
                      ),
                    ],
                  ),
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCategoryList(
    BuildContext context, {
    required List<DownloadedItem> items,
    required DownloadCategory category,
  }) {
    final isMaterials = category == DownloadCategory.materials;
    final colors = context.colors;

    if (items.isEmpty) {
      return RefreshIndicator(
        onRefresh: () => ref.read(downloadsProvider.notifier).refresh(),
        color: colors.primary,
        backgroundColor: context.surfaceColor,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(
            parent: BouncingScrollPhysics(),
          ),
          children: [
            const SizedBox(height: 48),
            AppEmptyState(
              icon: isMaterials
                  ? Icons.auto_stories_outlined
                  : Icons.confirmation_number_outlined,
              title: isMaterials
                  ? 'No course materials yet'
                  : 'No outpasses saved yet',
              description: isMaterials
                  ? 'Download lecture notes or all semester materials from Course Page.'
                  : 'Download approved hostel outpasses from the Outings section.',
              actionLabel: isMaterials ? 'Open Course Page' : 'Open Outings',
              onAction: () {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => isMaterials
                        ? const CoursePageScreen()
                        : const CampusServiceDetailPage(
                            serviceType: CampusServiceType.outings,
                          ),
                  ),
                );
              },
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: () => ref.read(downloadsProvider.notifier).refresh(),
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
          32,
        ),
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              RoundedEyebrow(
                isMaterials ? 'COURSE MATERIALS' : 'OUTING PASSES',
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: context.surfaceWellColor,
                  borderRadius: AppRadii.pillBorder,
                ),
                child: Text(
                  '${items.length} ${items.length == 1 ? 'file' : 'files'}',
                  style: context.meta,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          PixelGroupedList(
            children: [
              for (int i = 0; i < items.length; i++)
                _DownloadedFileCard(
                  index: i,
                  total: items.length,
                  item: items[i],
                  onOpen: () => ref
                      .read(downloadsServiceProvider)
                      .openItem(context, items[i]),
                  onDelete: () async {
                    unawaited(HapticFeedback.lightImpact());
                    await ref
                        .read(downloadsProvider.notifier)
                        .deleteItem(items[i].id);
                  },
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _DownloadedFileCard extends StatelessWidget {
  final int index;
  final int total;
  final DownloadedItem item;
  final VoidCallback onOpen;
  final VoidCallback onDelete;

  const _DownloadedFileCard({
    required this.index,
    required this.total,
    required this.item,
    required this.onOpen,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final isMaterial = item.category == DownloadCategory.materials;
    final dateStr = DateFormat('d MMM').format(item.downloadedAt);

    return PixelGroupedItem(
      index: index,
      total: total,
      onTap: onOpen,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Row(
        children: [
          PixelShapeBadge(
            kind: isMaterial ? PixelShapeKind.squircle : PixelShapeKind.clover4,
            size: 42,
            backgroundColor: isMaterial
                ? colors.primaryContainer
                : colors.tertiaryContainer,
            icon: isMaterial
                ? Icons.picture_as_pdf_rounded
                : Icons.badge_outlined,
            iconSize: 20,
            iconColor: isMaterial
                ? colors.onPrimaryContainer
                : colors.onTertiaryContainer,
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.title,
                  style: context.rowTitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  '${item.subtitle} · ${item.formattedSize} · $dateStr',
                  style: context.secondary,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          PressableScale(
            onTap: onOpen,
            child: Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: colors.secondaryContainer,
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.open_in_new_rounded,
                size: 16,
                color: colors.onSecondaryContainer,
              ),
            ),
          ),
          const SizedBox(width: 6),
          PressableScale(
            onTap: onDelete,
            child: Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: context.surfaceWellColor,
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.delete_outline_rounded,
                size: 16,
                color: context.textSecondaryColor,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
