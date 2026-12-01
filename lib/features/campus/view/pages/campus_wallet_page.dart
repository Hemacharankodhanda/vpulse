import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/common/widgets/pixel_motion.dart';
import '../../../../core/common/widgets/pixel_shapes.dart';
import '../../../../core/common/widgets/pressable_scale.dart';
import '../../../../core/common/widgets/rounded_pill.dart';
import '../../../../core/common/widgets/status_dot.dart';
import '../../../../core/services/downloads/downloaded_item.dart';
import '../../../../core/services/downloads/downloads_service.dart';
import '../../../../core/theme/radii.dart';
import '../../../../core/theme/spacing.dart';
import '../../../../core/theme/status_colors.dart';
import '../../../../core/theme/tokens.dart';
import '../../../academics/view/pages/academics_analytics_page.dart';
import '../../../course_page/view/pages/course_page_screen.dart';
import '../../../dashboard/viewmodel/dashboard_viewmodel.dart';
import '../../../downloads/view/pages/downloads_page.dart';
import '../../../timetable/model/timetable_class.dart';
import '../../../timetable/view/widgets/calendar_sync_sheet.dart';
import '../../viewmodel/campus_viewmodel.dart';
import 'campus_service_detail_page.dart';

/// Google Pixel Material You Services Hub:
/// Prominent Calendar Sync card at the top followed by Pixel Settings-style
/// grouped service cards.
class CampusWalletPage extends ConsumerWidget {
  const CampusWalletPage({super.key});

  String _subtitleFor(CampusServiceType type, CampusHubData? data) {
    if (data == null) return type.subtitle;

    return switch (type) {
      CampusServiceType.outings => data.outings.isEmpty
          ? type.subtitle
          : '${data.outings.length} outing ${data.outings.length == 1 ? 'request' : 'requests'}',
      CampusServiceType.biometric => data.biometrics.isEmpty
          ? 'No punches recorded today'
          : '${data.biometrics.length} ${data.biometrics.length == 1 ? 'punch' : 'punches'} today · Last ${data.biometrics.first.inTime}',
      CampusServiceType.finance => () {
          final totalPending = data.pendingFees.fold<double>(
            0.0,
            (acc, f) => acc + f.amount,
          );
          if (totalPending > 0) {
            return '₹${totalPending.toStringAsFixed(0)} dues pending';
          }
          return data.feeReceipts.isEmpty
              ? 'All cleared'
              : 'All cleared · ${data.feeReceipts.length} ${data.feeReceipts.length == 1 ? 'receipt' : 'receipts'}';
        }(),
      CampusServiceType.tasks => () {
          if (data.assignments.isEmpty) return 'No assignments uploaded';
          final pendingCount =
              data.assignments.where((a) => !a.isSubmitted).length;
          return pendingCount > 0
              ? '$pendingCount pending · ${data.assignments.length} total'
              : '${data.assignments.length} assignments · All submitted';
        }(),
      CampusServiceType.faculty => data.facultyList.isEmpty
          ? type.subtitle
          : '${data.facultyList.length} faculty members',
      CampusServiceType.mentor => data.mentor != null
          ? '${data.mentor!.name} · ${data.mentor!.school}'
          : type.subtitle,
      CampusServiceType.calendar => data.calendarDays.isEmpty
          ? type.subtitle
          : '${data.calendarDays.length} academic calendar events',
    };
  }

  Color? _statusColorFor(
    BuildContext context,
    CampusServiceType type,
    CampusHubData? data,
  ) {
    if (data == null) return null;
    final status = context.statusColors;

    return switch (type) {
      CampusServiceType.finance => data.pendingFees.fold<double>(
                0.0,
                (acc, f) => acc + f.amount,
              ) >
              0
          ? status.destructive
          : null,
      CampusServiceType.tasks => data.assignments.any((a) => !a.isSubmitted)
          ? status.warning
          : null,
      _ => null,
    };
  }

  (Color bg, Color fg) _badgeColorsFor(
    BuildContext context,
    CampusServiceType type,
  ) {
    final colors = context.colors;
    return switch (type) {
      CampusServiceType.outings => (
          colors.primaryContainer,
          colors.onPrimaryContainer,
        ),
      CampusServiceType.biometric => (
          colors.tertiaryContainer,
          colors.onTertiaryContainer,
        ),
      CampusServiceType.finance => (
          colors.secondaryContainer,
          colors.onSecondaryContainer,
        ),
      CampusServiceType.tasks => (
          colors.primaryContainer,
          colors.onPrimaryContainer,
        ),
      CampusServiceType.faculty => (
          colors.tertiaryContainer,
          colors.onTertiaryContainer,
        ),
      CampusServiceType.mentor => (
          colors.secondaryContainer,
          colors.onSecondaryContainer,
        ),
      CampusServiceType.calendar => (
          colors.primaryContainer,
          colors.onPrimaryContainer,
        ),
    };
  }

  PixelShapeKind _shapeFor(CampusServiceType type) {
    return switch (type) {
      CampusServiceType.outings => PixelShapeKind.squircle,
      CampusServiceType.biometric => PixelShapeKind.clover4,
      CampusServiceType.finance => PixelShapeKind.scallop8,
      CampusServiceType.tasks => PixelShapeKind.softBurst,
      CampusServiceType.faculty => PixelShapeKind.clover4,
      CampusServiceType.mentor => PixelShapeKind.scallop12,
      CampusServiceType.calendar => PixelShapeKind.arch3,
    };
  }

  void _openService(BuildContext context, CampusServiceType type) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => CampusServiceDetailPage(serviceType: type),
      ),
    );
  }

  void _openCalendarSync(BuildContext context, WidgetRef ref) {
    Map<String, List<TimetableClass>> weeklyClasses = {};
    try {
      final dashboardState = ref.read(dashboardViewModelProvider);
      if (dashboardState is AsyncData) {
        weeklyClasses = dashboardState.value?.timetable ?? {};
      }
    } catch (_) {}

    CalendarSyncSheet.show(
      context,
      weeklyClasses: weeklyClasses,
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state =
        ref.watch<AsyncValue<CampusHubData>?>(campusViewModelProvider);
    final data = switch (state) {
      AsyncData(:final value) => value,
      _ => null,
    };
    final colors = context.colors;
    final services = CampusServiceType.values;

    return Scaffold(
      backgroundColor: context.canvasColor,
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          onRefresh: () =>
              ref.read(campusViewModelProvider.notifier).refresh(),
          color: colors.primary,
          backgroundColor: context.surfaceColor,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(
              parent: BouncingScrollPhysics(),
            ),
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.gutter,
              20,
              AppSpacing.gutter,
              112,
            ),
            children: [
              // 1. Page Header
              const Align(
                alignment: Alignment.centerLeft,
                child: RoundedEyebrow('CAMPUS SERVICES'),
              ),
              const SizedBox(height: 6),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Flexible(
                    child: Text(
                      'Campus & Services',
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
                        icon: Icons.calendar_month_rounded,
                        tintColor: colors.primaryContainer,
                        onTap: () => _openCalendarSync(context, ref),
                      ),
                      const SizedBox(width: 8),
                      RoundedIconButton(
                        icon: Icons.refresh_rounded,
                        onTap: () => ref
                            .read(campusViewModelProvider.notifier)
                            .refresh(),
                      ),
                    ],
                  ),
                ],
              ),

              const SizedBox(height: 18),

              // Featured Top Action: Google Calendar Timetable Sync (Pixel Primary Banner)
              PixelEntrance(
                index: 0,
                child: PressableScale(
                  onTap: () => _openCalendarSync(context, ref),
                  child: Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: colors.primaryContainer,
                      borderRadius: AppRadii.heroBorder,
                    ),
                    child: Row(
                      children: [
                        PixelShapeBadge(
                          kind: PixelShapeKind.scallop12,
                          size: 46,
                          backgroundColor: colors.primary,
                          icon: Icons.calendar_month_rounded,
                          iconSize: 21,
                          iconColor: colors.onPrimary,
                        ),
                        const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    'Google Calendar Sync',
                                    style: context.rowTitle.copyWith(
                                      color: colors.onPrimaryContainer,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: colors.primary,
                                    borderRadius: AppRadii.pillBorder,
                                  ),
                                  child: Text(
                                    'SYNC',
                                    style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w700,
                                      color: colors.onPrimary,
                                      letterSpacing: 0.6,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 3),
                            Text(
                              'Sync daily timetable & classes to your calendar',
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
                      const SizedBox(width: 8),
                      Icon(
                        Icons.chevron_right_rounded,
                        size: 20,
                        color: colors.onPrimaryContainer,
                      ),
                    ],
                  ),
                ),
              ),
              ),

              const SizedBox(height: 14),

              // 2. Pixel Settings-style grouped service list (Academics, Course Page, Downloads + 7 Campus Services)
              ...() {
                final downloaded = switch (ref.watch(downloadsProvider)) {
                  AsyncData(:final value) => value,
                  _ => const <DownloadedItem>[],
                };
                final downloadsSubtitle = downloaded.isEmpty
                    ? 'Materials & outing passes'
                    : '${downloaded.length} saved ${downloaded.length == 1 ? 'file' : 'files'} offline';
                final totalItems = services.length + 3;

                return [
                  _ServiceOptionCard(
                    title: 'Academics',
                    icon: Icons.school_outlined,
                    shape: PixelShapeKind.scallop12,
                    subtitle: 'Grades, CGPA, marks & exam schedule',
                    statusColor: null,
                    badgeColors: (
                      colors.tertiaryContainer,
                      colors.onTertiaryContainer,
                    ),
                    isFirst: true,
                    isLast: false,
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const AcademicsAnalyticsPage(),
                      ),
                    ),
                  ),
                  const SizedBox(height: 3),
                  _ServiceOptionCard(
                    title: 'Course Page',
                    icon: Icons.auto_stories_outlined,
                    shape: PixelShapeKind.squircle,
                    subtitle: 'Course materials & semester downloads',
                    statusColor: null,
                    badgeColors: (
                      colors.primaryContainer,
                      colors.onPrimaryContainer,
                    ),
                    isFirst: false,
                    isLast: false,
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const CoursePageScreen(),
                      ),
                    ),
                  ),
                  const SizedBox(height: 3),
                  _ServiceOptionCard(
                    title: 'Downloads',
                    icon: Icons.download_for_offline_outlined,
                    shape: PixelShapeKind.clover4,
                    subtitle: downloadsSubtitle,
                    statusColor: null,
                    badgeColors: (
                      colors.secondaryContainer,
                      colors.onSecondaryContainer,
                    ),
                    isFirst: false,
                    isLast: false,
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const DownloadsPage(),
                      ),
                    ),
                  ),
                  const SizedBox(height: 3),
                  for (int i = 0; i < services.length; i++) ...[
                    _ServiceOptionCard(
                      title: services[i].title,
                      icon: services[i].icon,
                      shape: _shapeFor(services[i]),
                      subtitle: _subtitleFor(services[i], data),
                      statusColor: _statusColorFor(context, services[i], data),
                      badgeColors: _badgeColorsFor(context, services[i]),
                      isFirst: false,
                      isLast: (i + 3) == totalItems - 1,
                      onTap: () => _openService(context, services[i]),
                    ),
                    if (i < services.length - 1) const SizedBox(height: 3),
                  ],
                ];
              }(),
            ],
          ),
        ),
      ),
    );
  }
}

class _ServiceOptionCard extends StatelessWidget {
  final String title;
  final IconData icon;
  final PixelShapeKind shape;
  final String subtitle;
  final Color? statusColor;
  final (Color bg, Color fg) badgeColors;
  final bool isFirst;
  final bool isLast;
  final VoidCallback onTap;

  const _ServiceOptionCard({
    required this.title,
    required this.icon,
    required this.shape,
    required this.subtitle,
    required this.statusColor,
    required this.badgeColors,
    required this.isFirst,
    required this.isLast,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.vertical(
      top: Radius.circular(isFirst ? AppRadii.card : AppRadii.groupedInner),
      bottom: Radius.circular(isLast ? AppRadii.card : AppRadii.groupedInner),
    );

    return PressableScale(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 15),
        decoration: BoxDecoration(
          color: context.surfaceColor,
          borderRadius: radius,
        ),
        child: Row(
          children: [
            PixelShapeBadge(
              kind: shape,
              size: 44,
              backgroundColor: badgeColors.$1,
              icon: icon,
              iconSize: 20,
              iconColor: badgeColors.$2,
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          title,
                          style: context.rowTitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (statusColor != null) ...[
                        const SizedBox(width: 8),
                        StatusDot(color: statusColor!, size: 6.5),
                      ],
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: context.secondary,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Icon(
              Icons.chevron_right_rounded,
              size: 18,
              color: context.textMetaColor,
            ),
          ],
        ),
      ),
    );
  }
}
