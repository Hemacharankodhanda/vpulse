import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/symbols.dart';
import '../../../../core/common/widgets/pixel_loading.dart';
import '../../../../core/common/widgets/pixel_motion.dart';
import '../../../../core/common/widgets/rounded_pill.dart';
import '../../../../core/common/widgets/screen_header.dart';
import '../../../../core/common/widgets/stat_chip.dart';
import '../../../../core/common/widgets/status_dot.dart';
import '../../../../core/services/downloads/downloaded_item.dart';
import '../../../../core/services/downloads/downloads_service.dart';
import '../../../../core/theme/radii.dart';
import '../../../../core/theme/spacing.dart';
import '../../../../core/theme/tokens.dart';
import '../../../academics/view/pages/academics_analytics_page.dart';
import '../../../course_page/view/pages/course_page_screen.dart';
import '../../../dashboard/viewmodel/dashboard_viewmodel.dart';
import '../../../downloads/view/pages/downloads_page.dart';
import '../../../timetable/model/timetable_class.dart';
import '../../../timetable/view/widgets/calendar_sync_sheet.dart';
import '../../viewmodel/campus_viewmodel.dart';
import 'campus_service_detail_page.dart';

/// Material 3 / Pixel Services Hub:
/// Google Calendar Sync hero banner followed by a bento layout grouped under
/// "Study & files" and "Campus life".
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
          : '${data.biometrics.length} ${data.biometrics.length == 1 ? 'punch' : 'punches'} today',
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
          : '${data.calendarDays.length} calendar events',
    };
  }

  Color? _statusColorFor(
    BuildContext context,
    CampusServiceType type,
    CampusHubData? data,
  ) {
    if (data == null) return null;
    final colors = context.colors;

    return switch (type) {
      CampusServiceType.finance => data.pendingFees.fold<double>(
                0.0,
                (acc, f) => acc + f.amount,
              ) >
              0
          ? colors.error
          : null,
      CampusServiceType.tasks => data.assignments.any((a) => !a.isSubmitted)
          ? colors.tertiary
          : null,
      _ => null,
    };
  }

  IconData _symbolFor(CampusServiceType type) {
    return switch (type) {
      CampusServiceType.outings => Symbols.directions_bus_rounded,
      CampusServiceType.biometric => Symbols.fingerprint_rounded,
      CampusServiceType.finance => Symbols.account_balance_wallet_rounded,
      CampusServiceType.tasks => Symbols.assignment_rounded,
      CampusServiceType.faculty => Symbols.groups_rounded,
      CampusServiceType.mentor => Symbols.person_pin_rounded,
      CampusServiceType.calendar => Symbols.event_note_rounded,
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
    final theme = Theme.of(context);

    final downloaded = switch (ref.watch(downloadsProvider)) {
      AsyncData(:final value) => value,
      _ => const <DownloadedItem>[],
    };
    final downloadsSubtitle = downloaded.isEmpty
        ? 'Offline materials & passes'
        : '${downloaded.length} saved offline';

    double cgpa = 0.0;
    try {
      final dashboardAsync = ref.watch(dashboardViewModelProvider);
      if (dashboardAsync case AsyncData(:final value)) {
        cgpa = value.gradeHistory.effectiveCgpa > 0
            ? value.gradeHistory.effectiveCgpa
            : value.gradeHistory.cgpa;
      }
    } catch (_) {}
    final academicsSubtitle = cgpa > 0
        ? 'CGPA ${cgpa.toStringAsFixed(2)} · Grades & exams'
        : 'Grades, CGPA & exams';

    return Scaffold(
      backgroundColor: context.canvasColor,
      body: SafeArea(
        bottom: false,
        child: PixelRefreshIndicator(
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
              4,
              AppSpacing.gutter,
              32,
            ),
            children: [
              ScreenHeader(
                overline: 'CAMPUS SERVICES',
                title: 'Campus & Services',
                padding: const EdgeInsets.only(top: 12, bottom: 16),
                action: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    RoundedIconButton(
                      icon: Symbols.calendar_month_rounded,
                      tintColor: colors.primaryContainer,
                      tooltip: 'Calendar sync',
                      onTap: () => _openCalendarSync(context, ref),
                    ),
                    const SizedBox(width: 4),
                    RoundedIconButton(
                      icon: Icons.refresh_rounded,
                      tooltip: 'Refresh services',
                      onTap: () => ref
                          .read(campusViewModelProvider.notifier)
                          .refresh(),
                    ),
                  ],
                ),
              ),

              // Featured Top Banner: Google Calendar Sync (primaryContainer hero card)
              RepaintBoundary(
                child: PixelEntrance(
                  index: 0,
                  child: Material(
                    color: colors.primaryContainer,
                    borderRadius: AppRadii.heroBorder,
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: () => _openCalendarSync(context, ref),
                      borderRadius: AppRadii.heroBorder,
                      child: Padding(
                        padding: const EdgeInsets.all(18),
                        child: Row(
                          children: [
                            Container(
                              width: 48,
                              height: 48,
                              decoration: BoxDecoration(
                                color: colors.primary,
                                borderRadius: AppRadii.innerBorder,
                              ),
                              alignment: Alignment.center,
                              child: Icon(
                                Symbols.calendar_month_rounded,
                                size: 24,
                                color: colors.onPrimary,
                              ),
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
                                          style: theme.textTheme.titleMedium
                                              ?.copyWith(
                                            color: colors.onPrimaryContainer,
                                          ),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      StatChip(
                                        label: 'SYNC',
                                        backgroundColor: colors.primary,
                                        foregroundColor: colors.onPrimary,
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                          vertical: 2,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    'Sync daily timetable & classes to your calendar',
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: colors.onPrimaryContainer
                                          .withValues(alpha: 0.85),
                                    ),
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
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
              ),

              const SizedBox(height: 24),

              // Section 1: Study & files (Wide Academics tile + 2-column grid)
              const _SectionLabel('Study & files'),
              const SizedBox(height: 10),
              RepaintBoundary(
                child: _ServiceWideTile(
                  title: 'Academics',
                  subtitle: academicsSubtitle,
                  icon: Symbols.school_rounded,
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const AcademicsAnalyticsPage(),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              _buildBentoRow(
                left: _ServiceBentoTile(
                  title: 'Course Page',
                  icon: Symbols.menu_book_rounded,
                  subtitle: 'Slides & materials',
                  statusColor: null,
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const CoursePageScreen(),
                    ),
                  ),
                ),
                right: _ServiceBentoTile(
                  title: 'Downloads',
                  icon: Symbols.download_for_offline_rounded,
                  subtitle: downloadsSubtitle,
                  statusColor: null,
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const DownloadsPage(),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              _buildBentoRow(
                left: _buildServiceTile(
                  context,
                  CampusServiceType.tasks,
                  data,
                ),
                right: _buildServiceTile(
                  context,
                  CampusServiceType.calendar,
                  data,
                ),
              ),

              const SizedBox(height: 24),

              // Section 2: Campus life (2-column grid + wide Mentor tile)
              const _SectionLabel('Campus life'),
              const SizedBox(height: 10),
              _buildBentoRow(
                left: _buildServiceTile(
                  context,
                  CampusServiceType.outings,
                  data,
                ),
                right: _buildServiceTile(
                  context,
                  CampusServiceType.biometric,
                  data,
                ),
              ),
              const SizedBox(height: 10),
              _buildBentoRow(
                left: _buildServiceTile(
                  context,
                  CampusServiceType.finance,
                  data,
                ),
                right: _buildServiceTile(
                  context,
                  CampusServiceType.faculty,
                  data,
                ),
              ),
              const SizedBox(height: 10),
              RepaintBoundary(
                child: _ServiceWideTile(
                  title: CampusServiceType.mentor.title,
                  subtitle: _subtitleFor(CampusServiceType.mentor, data),
                  icon: _symbolFor(CampusServiceType.mentor),
                  onTap: () => _openService(context, CampusServiceType.mentor),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBentoRow({required Widget left, required Widget right}) {
    return RepaintBoundary(
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(child: left),
            const SizedBox(width: 10),
            Expanded(child: right),
          ],
        ),
      ),
    );
  }

  Widget _buildServiceTile(
    BuildContext context,
    CampusServiceType type,
    CampusHubData? data,
  ) {
    return _ServiceBentoTile(
      title: type.title,
      icon: _symbolFor(type),
      subtitle: _subtitleFor(type, data),
      statusColor: _statusColorFor(context, type, data),
      onTap: () => _openService(context, type),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  final String text;

  const _SectionLabel(this.text);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.colors;
    return Text(
      text,
      style: (theme.textTheme.labelMedium ?? context.eyebrow).copyWith(
        letterSpacing: 1.2,
        color: colors.onSurfaceVariant,
      ),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    );
  }
}

class _ServiceWideTile extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final VoidCallback onTap;

  const _ServiceWideTile({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final theme = Theme.of(context);

    return Material(
      color: context.surfaceColor,
      borderRadius: AppRadii.cardBorder,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        borderRadius: AppRadii.cardBorder,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: colors.secondaryContainer,
                  borderRadius: AppRadii.innerBorder,
                ),
                alignment: Alignment.center,
                child: Icon(
                  icon,
                  size: 24,
                  color: colors.onSecondaryContainer,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      title,
                      style: theme.textTheme.titleMedium,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: theme.textTheme.bodySmall,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ServiceBentoTile extends StatelessWidget {
  final String title;
  final IconData icon;
  final String subtitle;
  final Color? statusColor;
  final VoidCallback onTap;

  const _ServiceBentoTile({
    required this.title,
    required this.icon,
    required this.subtitle,
    required this.statusColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final theme = Theme.of(context);

    return Material(
      color: context.surfaceColor,
      borderRadius: AppRadii.cardBorder,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        borderRadius: AppRadii.cardBorder,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: colors.secondaryContainer,
                      borderRadius: AppRadii.innerBorder,
                    ),
                    alignment: Alignment.center,
                    child: Icon(
                      icon,
                      size: 24,
                      color: colors.onSecondaryContainer,
                    ),
                  ),
                  if (statusColor != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: StatusDot(color: statusColor!, size: 8),
                    ),
                ],
              ),
              const SizedBox(height: 14),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    title,
                    style: theme.textTheme.titleMedium,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: theme.textTheme.bodySmall,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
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
