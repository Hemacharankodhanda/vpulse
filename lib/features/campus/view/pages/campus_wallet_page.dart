import 'package:animations/animations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_symbols_icons/symbols.dart';
import '../../../../core/common/widgets/pixel_loading.dart';
import '../../../../core/common/widgets/pixel_motion.dart';
import '../../../../core/common/widgets/pressable_scale.dart';
import '../../../../core/common/widgets/rounded_pill.dart';
import '../../../../core/common/widgets/screen_header.dart';
import '../../../../core/common/widgets/status_dot.dart';
import '../../../../core/providers/core_providers.dart';
import '../../../../core/services/downloads/downloaded_item.dart';
import '../../../../core/services/downloads/downloads_service.dart';
import '../../../../core/theme/app_shape.dart';
import '../../../../core/theme/spacing.dart';
import '../../../../core/theme/tokens.dart';
import '../../../academics/view/pages/academics_analytics_page.dart';
import '../../../course_page/view/pages/course_page_screen.dart';
import '../../../dashboard/viewmodel/dashboard_viewmodel.dart';
import '../../../downloads/view/pages/downloads_page.dart';
import '../../../timetable/model/timetable_class.dart';
import '../../../timetable/view/widgets/calendar_sync_sheet.dart';
import '../../model/campus_models.dart';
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
      CampusServiceType.calendar => _nextUpcomingEventSubtitle(data.calendarDays),
    };
  }

  DateTime? _parseEventDate(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return null;
    final normalized = trimmed.replaceAllMapped(
      RegExp(r'\b([A-Za-z]{3,})\b'),
      (m) {
        final w = m.group(1)!;
        return w[0].toUpperCase() + w.substring(1).toLowerCase();
      },
    );
    for (final fmt in const [
      'dd-MMM-yyyy',
      'd-MMM-yyyy',
      'dd-MMM-yy',
      'd-MMM-yy',
      'd MMM yyyy',
      'dd MMM yyyy',
      'yyyy-MM-dd',
      'dd/MM/yyyy',
      'dd-MM-yyyy',
    ]) {
      try {
        return DateFormat(fmt, 'en_US').parseStrict(normalized);
      } catch (_) {}
    }
    return DateTime.tryParse(normalized);
  }

  String _cleanEventTitle(String raw, {bool isHoliday = false}) {
    var cleaned = raw
        .replaceFirst(
          RegExp(
            r'^(?:Instructional Day|Holiday)\s*-\s*General\s*\(Semester\)\s*-\s*',
            caseSensitive: false,
          ),
          '',
        )
        .replaceFirst(
          RegExp(
            r'^(?:Instructional Day|Holiday)\s*-\s*',
            caseSensitive: false,
          ),
          '',
        )
        .trim();
    if (cleaned.startsWith('(') &&
        cleaned.endsWith(')') &&
        cleaned.length > 2) {
      cleaned = cleaned.substring(1, cleaned.length - 1).trim();
    }
    if (cleaned.isEmpty) {
      return isHoliday ? 'Holiday' : raw.trim();
    }
    return cleaned;
  }

  String _nextUpcomingEventSubtitle(List<AcademicCalendarDay> days) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    ({DateTime date, AcademicCalendarDay day})? nextSpecial;
    ({DateTime date, AcademicCalendarDay day})? nextAny;

    for (final d in days) {
      final parsed = _parseEventDate(d.date);
      if (parsed == null) continue;
      final normalized = DateTime(parsed.year, parsed.month, parsed.day);
      if (normalized.isBefore(today)) continue;

      if (nextAny == null || normalized.isBefore(nextAny.date)) {
        nextAny = (date: normalized, day: d);
      }
      if (!d.isInstructionalDay) {
        if (nextSpecial == null || normalized.isBefore(nextSpecial.date)) {
          nextSpecial = (date: normalized, day: d);
        }
      }
    }

    final chosen = nextSpecial ?? nextAny;
    if (chosen == null) return 'No upcoming events';
    final diffDays = chosen.date.difference(today).inDays;
    final when = diffDays == 0
        ? 'today'
        : diffDays == 1
            ? 'tomorrow'
            : 'in $diffDays days';
    final rawTitle = chosen.day.description.trim().isNotEmpty
        ? chosen.day.description.trim()
        : chosen.day.eventType.trim();
    final cleanTitle =
        _cleanEventTitle(rawTitle, isHoliday: chosen.day.isHoliday);
    return '$cleanTitle · $when';
  }

  String _syncStatusText(WidgetRef ref) {
    int? syncMs;
    try {
      final prefs = ref.watch(sharedPreferencesProvider);
      syncMs = prefs.getInt(kPrefLastCalendarSyncMs);
    } catch (_) {}
    if (syncMs == null || syncMs <= 0) return 'Not synced';
    final diff = DateTime.now().difference(
      DateTime.fromMillisecondsSinceEpoch(syncMs),
    );
    if (diff.inMinutes < 1) return 'Synced just now';
    if (diff.inHours < 1) return 'Synced ${diff.inMinutes}m ago';
    if (diff.inDays < 1) return 'Synced ${diff.inHours}h ago';
    return 'Synced ${diff.inDays}d ago';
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
      CampusServiceType.biometric => Icons.fingerprint_rounded,
      CampusServiceType.finance => Symbols.account_balance_wallet_rounded,
      CampusServiceType.tasks => Symbols.assignment_rounded,
      CampusServiceType.faculty => Symbols.groups_rounded,
      CampusServiceType.mentor => Symbols.person_pin_rounded,
      CampusServiceType.calendar => Symbols.event_note_rounded,
    };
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

    final syncStatus = _syncStatusText(ref);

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
            padding: EdgeInsets.fromLTRB(
              AppSpacing.gutter,
              4,
              AppSpacing.gutter,
              MediaQuery.paddingOf(context).bottom + 104,
            ),
            children: [
              ScreenHeader(
                overline: 'CAMPUS SERVICES',
                title: 'Campus & Services',
                padding: const EdgeInsets.only(top: 12, bottom: 16),
                action: RoundedIconButton(
                  icon: Icons.refresh_rounded,
                  tooltip: 'Refresh services',
                  onTap: () => ref
                      .read(campusViewModelProvider.notifier)
                      .refresh(),
                ),
              ),

              // Featured Top Banner: Google Calendar Sync (primaryContainer hero card)
              RepaintBoundary(
                child: PixelEntrance(
                  index: 0,
                  child: Material(
                    color: colors.primaryContainer,
                    shape: AppShape.card(),
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: () => _openCalendarSync(context, ref),
                      customBorder: AppShape.card(),
                      child: Padding(
                        padding: const EdgeInsets.all(18),
                        child: Row(
                          children: [
                            Container(
                              width: 48,
                              height: 48,
                              decoration: ShapeDecoration(
                                color: colors.primary,
                                shape: AppShape.inner(),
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
                                  Text(
                                    'Google Calendar Sync',
                                    style: theme.textTheme.titleMedium?.copyWith(
                                      color: colors.onPrimaryContainer,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    syncStatus,
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: colors.onPrimaryContainer
                                          .withValues(alpha: 0.85),
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 10),
                            FilledButton(
                              onPressed: () => _openCalendarSync(context, ref),
                              style: FilledButton.styleFrom(
                                backgroundColor: colors.primary,
                                foregroundColor: colors.onPrimary,
                                visualDensity: VisualDensity.compact,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 8,
                                ),
                              ),
                              child: Text(
                                syncStatus == 'Not synced' ? 'Sync now' : 'Sync',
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
                  openBuilder: (_) => const AcademicsAnalyticsPage(),
                ),
              ),
              const SizedBox(height: 10),
              _buildBentoRow(
                left: _ServiceBentoTile(
                  title: 'Course Page',
                  icon: Symbols.menu_book_rounded,
                  subtitle: 'Slides & materials',
                  statusColor: null,
                  openBuilder: (_) => const CoursePageScreen(),
                ),
                right: _ServiceBentoTile(
                  title: 'Downloads',
                  icon: Symbols.download_for_offline_rounded,
                  subtitle: downloadsSubtitle,
                  statusColor: null,
                  openBuilder: (_) => const DownloadsPage(),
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
                  openBuilder: (_) => const CampusServiceDetailPage(
                    serviceType: CampusServiceType.mentor,
                  ),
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
      openBuilder: (_) => CampusServiceDetailPage(serviceType: type),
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
  final WidgetBuilder openBuilder;

  const _ServiceWideTile({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.openBuilder,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final theme = Theme.of(context);
    final disableAnimations =
        MediaQuery.maybeDisableAnimationsOf(context) ?? false;

    return PressableScale(
      child: OpenContainer<void>(
        transitionDuration: disableAnimations
            ? Duration.zero
            : const Duration(milliseconds: 300),
        closedElevation: 0,
        openElevation: 0,
        closedColor: context.surfaceColor,
        openColor: context.canvasColor,
        middleColor: context.surfaceColor,
        closedShape: AppShape.card(),
        openBuilder: (context, _) => openBuilder(context),
        closedBuilder: (context, openContainer) => Material(
          type: MaterialType.transparency,
          child: InkWell(
            onTap: openContainer,
            customBorder: AppShape.card(),
            child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: ShapeDecoration(
                    color: colors.secondaryContainer,
                    shape: AppShape.inner(),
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
  final WidgetBuilder openBuilder;

  const _ServiceBentoTile({
    required this.title,
    required this.icon,
    required this.subtitle,
    required this.statusColor,
    required this.openBuilder,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final theme = Theme.of(context);
    final disableAnimations =
        MediaQuery.maybeDisableAnimationsOf(context) ?? false;

    return PressableScale(
      child: OpenContainer<void>(
        transitionDuration: disableAnimations
            ? Duration.zero
            : const Duration(milliseconds: 300),
        closedElevation: 0,
        openElevation: 0,
        closedColor: context.surfaceColor,
        openColor: context.canvasColor,
        middleColor: context.surfaceColor,
        closedShape: AppShape.card(),
        openBuilder: (context, _) => openBuilder(context),
        closedBuilder: (context, openContainer) => Material(
          type: MaterialType.transparency,
          child: InkWell(
            onTap: openContainer,
            customBorder: AppShape.card(),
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
                      decoration: ShapeDecoration(
                        color: colors.secondaryContainer,
                        shape: AppShape.inner(),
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
        ),
      ),
    );
  }
}
