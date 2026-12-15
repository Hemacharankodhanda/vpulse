import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../../core/common/widgets/app_card.dart';
import '../../../../core/common/widgets/app_empty_state.dart';
import '../../../../core/common/widgets/error_panel.dart';
import '../../../../core/common/widgets/flat_row.dart';
import '../../../../core/common/widgets/liquid_glass.dart';
import '../../../../core/common/widgets/pixel_grouped_list.dart';
import '../../../../core/common/widgets/pixel_loading.dart';
import '../../../../core/common/widgets/pixel_shapes.dart';
import '../../../../core/common/widgets/pressable_scale.dart';
import '../../../../core/common/widgets/rounded_pill.dart';
import '../../../../core/common/widgets/screen_header.dart';
import '../../../../core/common/widgets/shimmer_skeleton.dart';
import '../../../../core/common/widgets/status_badge.dart';
import '../../../../core/common/widgets/status_dot.dart';
import '../../../../core/errors/failure.dart';
import '../../../../core/haptics.dart';
import '../../../../core/services/downloads/downloaded_item.dart';
import '../../../../core/services/downloads/downloads_service.dart';
import '../../../../core/theme/radii.dart';
import '../../../../core/theme/spacing.dart';
import '../../../../core/theme/status_colors.dart';
import '../../../../core/theme/tokens.dart';
import '../../../downloads/view/pages/downloads_page.dart';
import '../../model/campus_models.dart';
import '../../viewmodel/campus_viewmodel.dart';

enum CampusServiceType {
  outings(
    title: 'Outings',
    subtitle: 'General & weekend hostel passes',
    icon: Icons.directions_bus_outlined,
  ),
  biometric(
    title: 'Biometric',
    subtitle: "Today's gate & hostel punches",
    icon: Icons.fingerprint_rounded,
  ),
  finance(
    title: 'Finance',
    subtitle: 'Pending dues & payment receipts',
    icon: Icons.account_balance_wallet_outlined,
  ),
  tasks(
    title: 'Tasks',
    subtitle: 'Digital assignments & deadlines',
    icon: Icons.assignment_outlined,
  ),
  faculty(
    title: 'Faculty',
    subtitle: 'Directory, cabins & emails',
    icon: Icons.people_outline_rounded,
  ),
  mentor(
    title: 'Mentor',
    subtitle: 'Proctor details & contact',
    icon: Icons.person_pin_outlined,
  ),
  calendar(
    title: 'Calendar',
    subtitle: 'Academic schedule & holidays',
    icon: Icons.event_note_outlined,
  );

  final String title;
  final String subtitle;
  final IconData icon;

  const CampusServiceType({
    required this.title,
    required this.subtitle,
    required this.icon,
  });
}

/// Dedicated page for an individual campus service selected from the Services hub.
class CampusServiceDetailPage extends ConsumerStatefulWidget {
  final CampusServiceType serviceType;

  const CampusServiceDetailPage({
    super.key,
    required this.serviceType,
  });

  @override
  ConsumerState<CampusServiceDetailPage> createState() =>
      _CampusServiceDetailPageState();
}

class _CampusServiceDetailPageState
    extends ConsumerState<CampusServiceDetailPage> {
  // Filter states
  String _outingFilter = 'All';
  String _facultyQuery = '';
  String _facultySchoolFilter = 'All';
  String _calendarFilter = 'All';
  DateTime _calendarMonth =
      DateTime(DateTime.now().year, DateTime.now().month, 1);
  DateTime? _selectedCalendarDate;
  final Map<DateTime, GlobalKey> _calendarRowKeys = {};
  final Set<String> _expandedCalendarGroups = {};

  String? _downloadingPassId;

  Future<void> _downloadOutpass(OutingPass pass) async {
    if (_downloadingPassId != null) return;
    unawaited(HapticFeedback.lightImpact());
    setState(() => _downloadingPassId = pass.id);

    final res =
        await ref.read(campusViewModelProvider.notifier).downloadOutpass(pass);

    if (!mounted) return;
    setState(() => _downloadingPassId = null);

    if (res.item != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Outpass saved: ${res.item!.fileName}'),
          action: SnackBarAction(
            label: 'Downloads',
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const DownloadsPage(initialTab: 1),
                ),
              );
            },
          ),
        ),
      );
    } else if (res.error != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(res.error!)),
      );
    }
  }

  // Biometric date selection
  DateTime _selectedBiometricDate = DateTime(
    DateTime.now().year,
    DateTime.now().month,
    DateTime.now().day,
  );
  List<BiometricLog>? _customDateLogs;
  bool _isLoadingBiometricDate = false;

  Future<void> _onSelectBiometricDate(DateTime date, {bool forceRefresh = false}) async {
    final normalized = DateTime(date.year, date.month, date.day);
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final isToday = normalized.isAtSameMomentAs(today);

    setState(() {
      _selectedBiometricDate = normalized;
    });

    if (isToday) {
      setState(() {
        _customDateLogs = null;
        _isLoadingBiometricDate = false;
      });
      return;
    }

    setState(() {
      _isLoadingBiometricDate = true;
    });

    try {
      final logs = await ref
          .read(campusViewModelProvider.notifier)
          .getBiometricsForDate(normalized, forceRefresh: forceRefresh);
      if (mounted &&
          _selectedBiometricDate.year == normalized.year &&
          _selectedBiometricDate.month == normalized.month &&
          _selectedBiometricDate.day == normalized.day) {
        setState(() {
          _customDateLogs = logs;
          _isLoadingBiometricDate = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _customDateLogs = [];
          _isLoadingBiometricDate = false;
        });
      }
    }
  }

  static const List<String> _monthNames = [
    '', 'January', 'February', 'March', 'April', 'May', 'June',
    'July', 'August', 'September', 'October', 'November', 'December',
  ];

  final TextEditingController _facultySearchController =
      TextEditingController();

  @override
  void initState() {
    super.initState();
    _facultySearchController.addListener(() {
      final q = _facultySearchController.text.trim();
      if (q != _facultyQuery) {
        setState(() => _facultyQuery = q);
      }
    });
  }

  @override
  void dispose() {
    _facultySearchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch<AsyncValue<CampusHubData>?>(campusViewModelProvider);

    return Scaffold(
      backgroundColor: context.canvasColor,
      body: AmbientGlassBackground(
        child: SafeArea(
          child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ScreenHeader(
              overline: 'CAMPUS SERVICE',
              title: widget.serviceType.title,
              leading: RoundedIconButton(
                icon: Icons.arrow_back_rounded,
                onTap: () => Navigator.of(context).maybePop(),
              ),
              action: RoundedIconButton(
                icon: Icons.refresh_rounded,
                onTap: () => ref.read(campusViewModelProvider.notifier).refresh(),
              ),
            ),

            // Service Content
            Expanded(
              child: switch (state) {
                null || AsyncLoading() => _buildSkeleton(context),
                AsyncError(:final error) => PixelRefreshIndicator(
                    onRefresh: () =>
                        ref.read(campusViewModelProvider.notifier).refresh(),
                    color: context.textPrimaryColor,
                    backgroundColor: context.surfaceColor,
                    child: SingleChildScrollView(
                      physics: const AlwaysScrollableScrollPhysics(
                        parent: BouncingScrollPhysics(),
                      ),
                      child: Padding(
                        padding: AppSpacing.screenPadding,
                        child: ErrorPanel(
                          failure: error is Failure
                              ? error
                              : UnexpectedFailure(error.toString()),
                          onRetry: () => ref
                              .read(campusViewModelProvider.notifier)
                              .refresh(),
                        ),
                      ),
                    ),
                  ),
                AsyncData(:final value) => switch (widget.serviceType) {
                    CampusServiceType.outings =>
                      _buildOutings(context, value.outings),
                    CampusServiceType.biometric =>
                      _buildBiometric(context, value.biometrics),
                    CampusServiceType.finance => _buildFinance(
                        context,
                        value.pendingFees,
                        value.feeReceipts,
                      ),
                    CampusServiceType.tasks =>
                      _buildAssignments(context, value.assignments),
                    CampusServiceType.faculty =>
                      _buildFaculty(context, value.facultyList),
                    CampusServiceType.mentor =>
                      _buildMentor(context, value.mentor),
                    CampusServiceType.calendar =>
                      _buildCalendar(context, value.calendarDays),
                  },
              },
            ),
          ],
        ),
      ),
      ),
    );
  }

  // ==========================================
  // 1. OUTINGS
  // ==========================================
  Widget _buildOutings(BuildContext context, List<OutingPass> passes) {
    final filtered = _outingFilter == 'All'
        ? passes
        : passes
            .where((p) => p.type.toLowerCase() == _outingFilter.toLowerCase())
            .toList();

    return PixelRefreshIndicator(
      onRefresh: () => ref.read(campusViewModelProvider.notifier).refresh(),
      color: context.textPrimaryColor,
      backgroundColor: context.surfaceColor,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(
          parent: BouncingScrollPhysics(),
        ),
        padding:
            const EdgeInsets.fromLTRB(AppSpacing.gutter, 16, AppSpacing.gutter, 28),
        children: [
          Row(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  physics: const BouncingScrollPhysics(),
                  child: Row(
                    children: [
                      RoundedFilterChip(
                        label: 'All',
                        isSelected: _outingFilter == 'All',
                        onTap: () => setState(() => _outingFilter = 'All'),
                      ),
                      const SizedBox(width: 8),
                      RoundedFilterChip(
                        label: 'General',
                        isSelected: _outingFilter == 'General',
                        onTap: () => setState(() => _outingFilter = 'General'),
                      ),
                      const SizedBox(width: 8),
                      RoundedFilterChip(
                        label: 'Weekend',
                        isSelected: _outingFilter == 'Weekend',
                        onTap: () => setState(() => _outingFilter = 'Weekend'),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 8),
              PressableScale(
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const DownloadsPage(initialTab: 1),
                    ),
                  );
                },
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                  decoration: BoxDecoration(
                    color: context.surfaceWellColor,
                    borderRadius: AppRadii.pillBorder,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.download_done_rounded,
                        size: 15,
                        color: context.colors.primary,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        'Passes',
                        style: TextStyle(
                          fontFamily: context.rowTitle.fontFamily,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: context.colors.primary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 8),
              PressableScale(
                onTap: _showApplyOutingSheet,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                  decoration: BoxDecoration(
                    color: context.colors.primaryContainer,
                    borderRadius: AppRadii.pillBorder,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.add,
                        size: 16,
                        color: context.colors.onPrimaryContainer,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        'Apply',
                        style: TextStyle(
                          fontFamily: context.rowTitle.fontFamily,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: context.colors.onPrimaryContainer,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 16),

          if (filtered.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 40),
              child: AppEmptyState(
                icon: Icons.directions_bus_outlined,
                title: 'No outing requests',
                description:
                    'You have not submitted any general or weekend outing requests.',
                actionLabel: 'Apply for Outing',
                onAction: _showApplyOutingSheet,
              ),
            )
          else
            Builder(
              builder: (_) {
                final downloadedList = switch (ref.watch(downloadsProvider)) {
                  AsyncData(:final value) => value,
                  _ => const <DownloadedItem>[],
                };
                final savedPassesById = {
                  for (final d in downloadedList)
                    if (d.category == DownloadCategory.passes) d.id: d,
                };

                return PixelGroupedList(
                  children: [
                    for (int i = 0; i < filtered.length; i++)
                      Builder(
                        builder: (_) {
                          final p = filtered[i];
                          final isApproved = p.isApproved;
                          final isRejected = p.status.toLowerCase() == 'rejected';
                          final tone = isApproved
                              ? BadgeTone.healthy
                              : (isRejected
                                  ? BadgeTone.destructive
                                  : BadgeTone.warning);
                          final canDownload = isApproved ||
                              (p.downloadUrl != null &&
                                  p.downloadUrl!.isNotEmpty);
                          final savedPass =
                              savedPassesById['pass_${p.type}_${p.id}'];
                          final isDownloading = _downloadingPassId == p.id;

                          return PixelGroupedItem(
                            index: i,
                            total: filtered.length,
                            padding: const EdgeInsets.symmetric(horizontal: 18),
                            child: FlatRow(
                              showDivider: false,
                              title: p.placeOfVisit.isNotEmpty
                                  ? p.placeOfVisit
                                  : 'Campus Local Outing',
                              subtitle:
                                  '${p.type} Outing · ${p.purposeOfVisit} · ${p.fromDate}',
                              trailing: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  StatusBadge(
                                    label: p.status,
                                    tone: tone,
                                  ),
                                  if (canDownload) ...[
                                    const SizedBox(width: 8),
                                    if (isDownloading)
                                      const PixelLoadingIndicator(size: 20)
                                    else if (savedPass != null)
                                      PressableScale(
                                        onTap: () => ref
                                            .read(downloadsServiceProvider)
                                            .openItem(context, savedPass),
                                        child: Container(
                                          padding: const EdgeInsets.all(7),
                                          decoration: BoxDecoration(
                                            color: context
                                                .statusColors.healthyContainer,
                                            shape: BoxShape.circle,
                                          ),
                                          child: Icon(
                                            Icons.file_download_done_rounded,
                                            size: 16,
                                            color: context.statusColors
                                                .onHealthyContainer,
                                          ),
                                        ),
                                      )
                                    else
                                      PressableScale(
                                        onTap: () => _downloadOutpass(p),
                                        child: Container(
                                          padding: const EdgeInsets.all(7),
                                          decoration: BoxDecoration(
                                            color: context
                                                .colors.secondaryContainer,
                                            shape: BoxShape.circle,
                                          ),
                                          child: Icon(
                                            Icons.download_rounded,
                                            size: 16,
                                            color: context
                                                .colors.onSecondaryContainer,
                                          ),
                                        ),
                                      ),
                                  ],
                                ],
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
    );
  }

  void _showApplyOutingSheet() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => _ApplyOutingBottomSheet(
        onSubmitGeneral:
            (place, purpose, fromDate, fromTime, toDate, toTime) async {
          final success =
              await ref.read(campusViewModelProvider.notifier).applyGeneralOuting(
                    place: place,
                    purpose: purpose,
                    fromDate: fromDate,
                    fromTime: fromTime,
                    toDate: toDate,
                    toTime: toTime,
                  );
          if (success && mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('General Outing Application Submitted!'),
              ),
            );
          }
        },
        onSubmitWeekend: (
          place,
          purpose,
          fromDate,
          toDate,
          contactPerson,
          contactPhone,
        ) async {
          final success =
              await ref.read(campusViewModelProvider.notifier).applyWeekendOuting(
                    place: place,
                    purpose: purpose,
                    fromDate: fromDate,
                    toDate: toDate,
                    contactPerson: contactPerson,
                    contactPhone: contactPhone,
                  );
          if (success && mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Weekend Outing Application Submitted!'),
              ),
            );
          }
        },
      ),
    );
  }

  // ==========================================
  // 2. BIOMETRIC
  // ==========================================
  Widget _buildBiometricDateBar(BuildContext context) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final yesterday = today.subtract(const Duration(days: 1));
    final isToday = _selectedBiometricDate.year == today.year &&
        _selectedBiometricDate.month == today.month &&
        _selectedBiometricDate.day == today.day;
    final isYesterday = _selectedBiometricDate.year == yesterday.year &&
        _selectedBiometricDate.month == yesterday.month &&
        _selectedBiometricDate.day == yesterday.day;

    final String dateLabel;
    if (isToday) {
      dateLabel = 'Today · ${DateFormat('dd MMM yyyy').format(_selectedBiometricDate)}';
    } else if (isYesterday) {
      dateLabel = 'Yesterday · ${DateFormat('dd MMM yyyy').format(_selectedBiometricDate)}';
    } else {
      dateLabel = DateFormat('EEE, dd MMM yyyy').format(_selectedBiometricDate);
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
      decoration: BoxDecoration(
        color: context.surfaceColor,
        borderRadius: AppRadii.cardBorder,
      ),
      child: Row(
          children: [
            // Previous day button
            IconButton(
              icon: const Icon(Icons.chevron_left_rounded),
              tooltip: 'Previous day',
              splashRadius: 20,
              onPressed: () {
                final prev = DateTime(
                  _selectedBiometricDate.year,
                  _selectedBiometricDate.month,
                  _selectedBiometricDate.day - 1,
                );
                _onSelectBiometricDate(prev);
              },
            ),

            // Date display + picker trigger
            Expanded(
              child: PressableScale(
                onTap: () async {
                  final picked = await showDatePicker(
                    context: context,
                    initialDate: _selectedBiometricDate,
                    firstDate: DateTime(2020),
                    lastDate: today,
                    builder: (context, child) {
                      return Theme(
                        data: Theme.of(context),
                        child: child!,
                      );
                    },
                  );
                  if (picked != null) {
                    await _onSelectBiometricDate(
                      DateTime(picked.year, picked.month, picked.day),
                    );
                  }
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  decoration: BoxDecoration(
                    color: context.colors.primaryContainer.withValues(alpha: 0.45),
                    borderRadius: AppRadii.pillBorder,
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.calendar_today_rounded,
                        size: 15,
                        color: context.colors.primary,
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          dateLabel,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: context.textPrimaryColor,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),

            // Next day button (disabled if today)
            IconButton(
              icon: Icon(
                Icons.chevron_right_rounded,
                color: isToday ? context.hairlineColor : context.textPrimaryColor,
              ),
              tooltip: isToday ? 'Cannot view future dates' : 'Next day',
              splashRadius: 20,
              onPressed: isToday
                  ? null
                  : () {
                      final next = DateTime(
                        _selectedBiometricDate.year,
                        _selectedBiometricDate.month,
                        _selectedBiometricDate.day + 1,
                      );
                      _onSelectBiometricDate(next);
                    },
            ),

            // "Today" shortcut pill if on a past date
            if (!isToday) ...[
              const SizedBox(width: 4),
              TextButton(
                onPressed: () => _onSelectBiometricDate(today),
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: Text(
                  'Today',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: context.colors.primary,
                  ),
                ),
              ),
            ],
          ],
      ),
    );
  }

  Widget _buildBiometric(BuildContext context, List<BiometricLog> logs) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final isToday = _selectedBiometricDate.year == today.year &&
        _selectedBiometricDate.month == today.month &&
        _selectedBiometricDate.day == today.day;

    final effectiveLogs = isToday ? logs : (_customDateLogs ?? []);
    final formattedSelectedDate =
        DateFormat('dd MMM yyyy').format(_selectedBiometricDate);

    final eyebrowText = isToday
        ? "Today's Biometric Activity"
        : '$formattedSelectedDate Biometric Activity';

    final subtitleText = _isLoadingBiometricDate
        ? 'Loading biometric logs for $formattedSelectedDate...'
        : (effectiveLogs.isNotEmpty
            ? (isToday
                ? 'Last punch at ${effectiveLogs.first.inTime}'
                : '${effectiveLogs.length} punches recorded on $formattedSelectedDate')
            : (isToday
                ? 'No punches recorded today.'
                : 'No punches recorded on $formattedSelectedDate.'));

    return PixelRefreshIndicator(
      onRefresh: () async {
        if (isToday) {
          await ref.read(campusViewModelProvider.notifier).refresh();
        } else {
          await _onSelectBiometricDate(_selectedBiometricDate, forceRefresh: true);
        }
      },
      color: context.textPrimaryColor,
      backgroundColor: context.surfaceColor,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(
          parent: BouncingScrollPhysics(),
        ),
        padding:
            const EdgeInsets.fromLTRB(AppSpacing.gutter, 16, AppSpacing.gutter, 28),
        children: [
          // Date Selector Bar
          _buildBiometricDateBar(context),

          Align(
            alignment: Alignment.centerLeft,
            child: RoundedEyebrow(eyebrowText),
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: context.colors.tertiaryContainer,
              borderRadius: AppRadii.heroBorder,
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (_isLoadingBiometricDate) ...[
                        const ShimmerSkeleton(width: 140, height: 32),
                        const SizedBox(height: 8),
                        const ShimmerSkeleton(width: 220, height: 16),
                      ] else ...[
                        Text(
                          '${effectiveLogs.length} Punches',
                          style: context.keyNumber.copyWith(
                            color: context.colors.onTertiaryContainer,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          subtitleText,
                          style: context.secondary.copyWith(
                            color: context.colors.onTertiaryContainer
                                .withValues(alpha: 0.8),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                PixelShapeBadge(
                  kind: PixelShapeKind.clover4,
                  size: 46,
                  backgroundColor: context.colors.tertiary,
                  icon: Icons.fingerprint_rounded,
                  iconSize: 22,
                  iconColor: context.colors.onTertiary,
                ),
              ],
            ),
          ),

          const SizedBox(height: 24),

          const Align(
            alignment: Alignment.centerLeft,
            child: RoundedEyebrow('PUNCH TIMELINE'),
          ),
          const SizedBox(height: 10),

          if (_isLoadingBiometricDate)
            Column(
              children: [
                const Center(
                  child: Padding(
                    padding: EdgeInsets.only(bottom: 12),
                    child: PixelLoadingIndicator(contained: true, size: 42),
                  ),
                ),
                ...List.generate(
                  3,
                  (_) => const Padding(
                    padding: EdgeInsets.symmetric(vertical: 8),
                    child: ShimmerSkeleton(width: double.infinity, height: 48),
                  ),
                ),
              ],
            )
          else if (effectiveLogs.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 36),
              child: AppEmptyState(
                icon: Icons.fingerprint_rounded,
                title: 'No biometric logs found',
                description: isToday
                    ? "Today's turnstile swipes have not been recorded yet."
                    : 'No turnstile swipes found for $formattedSelectedDate.',
              ),
            )
          else
            PixelGroupedList(
              children: [
                for (int i = 0; i < effectiveLogs.length; i++)
                  PixelGroupedItem(
                    index: i,
                    total: effectiveLogs.length,
                    padding: const EdgeInsets.symmetric(horizontal: 18),
                    child: FlatRow(
                      showDivider: false,
                      leading: Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          color: context.statusColors.healthyContainer,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          Icons.sensors_rounded,
                          size: 16,
                          color: context.statusColors.onHealthyContainer,
                        ),
                      ),
                      title: effectiveLogs[i].location.isNotEmpty
                          ? effectiveLogs[i].location
                          : 'Turnstile Sensor',
                      subtitle: 'Hostel & Gate Scanner',
                      trailing: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: context.colors.secondaryContainer,
                          borderRadius: AppRadii.pillBorder,
                        ),
                        child: Text(
                          effectiveLogs[i].inTime,
                          style: TextStyle(
                            fontFamily: context.rowTitle.fontFamily,
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: context.colors.onSecondaryContainer,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
        ],
      ),
    );
  }

  // ==========================================
  // 3. FINANCE & FEES
  // ==========================================
  Widget _buildFinance(
    BuildContext context,
    List<PendingFee> pending,
    List<FeeReceipt> receipts,
  ) {
    final double totalPending = pending.fold(0.0, (acc, p) => acc + p.amount);

    return PixelRefreshIndicator(
      onRefresh: () => ref.read(campusViewModelProvider.notifier).refresh(),
      color: context.textPrimaryColor,
      backgroundColor: context.surfaceColor,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(
          parent: BouncingScrollPhysics(),
        ),
        padding:
            const EdgeInsets.fromLTRB(AppSpacing.gutter, 16, AppSpacing.gutter, 28),
        children: [
          const Align(
            alignment: Alignment.centerLeft,
            child: RoundedEyebrow('Outstanding Dues'),
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: totalPending > 0
                  ? context.statusColors.destructiveContainer
                  : context.statusColors.healthyContainer,
              borderRadius: AppRadii.heroBorder,
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '₹${totalPending.toStringAsFixed(0)}',
                      style: context.keyNumber.copyWith(
                        color: totalPending > 0
                            ? context.statusColors.onDestructiveContainer
                            : context.statusColors.onHealthyContainer,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      totalPending > 0 ? 'Dues Pending' : 'All Cleared',
                      style: context.secondary.copyWith(
                        color: (totalPending > 0
                                ? context.statusColors.onDestructiveContainer
                                : context.statusColors.onHealthyContainer)
                            .withValues(alpha: 0.85),
                      ),
                    ),
                  ],
                ),
                PixelShapeBadge(
                  kind: PixelShapeKind.scallop8,
                  size: 46,
                  backgroundColor: totalPending > 0
                      ? context.statusColors.destructive
                      : context.statusColors.healthy,
                  icon: totalPending > 0
                      ? Icons.receipt_long_rounded
                      : Icons.verified_rounded,
                  iconSize: 22,
                  iconColor: totalPending > 0
                      ? context.colors.onError
                      : context.colors.onPrimary,
                ),
              ],
            ),
          ),

          const SizedBox(height: 24),

          if (pending.isNotEmpty) ...[
            const Align(
              alignment: Alignment.centerLeft,
              child: RoundedEyebrow('PENDING DEMANDS'),
            ),
            const SizedBox(height: 10),
            PixelGroupedList(
              children: [
                for (int i = 0; i < pending.length; i++)
                  PixelGroupedItem(
                    index: i,
                    total: pending.length,
                    padding: const EdgeInsets.symmetric(horizontal: 18),
                    child: FlatRow(
                      showDivider: false,
                      title: pending[i].feesHeads,
                      subtitle: 'Due by: ${pending[i].endDate}',
                      trailing: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: context.statusColors.destructiveContainer,
                          borderRadius: AppRadii.pillBorder,
                        ),
                        child: Text(
                          '₹${pending[i].amount.toStringAsFixed(0)}',
                          style: TextStyle(
                            fontFamily: context.rowTitle.fontFamily,
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color:
                                context.statusColors.onDestructiveContainer,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 24),
          ],

          const Align(
            alignment: Alignment.centerLeft,
            child: RoundedEyebrow('Official Payment Receipts'),
          ),
          const SizedBox(height: 10),

          if (receipts.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 24),
              child: Text(
                'No past payment receipts found.',
                style: context.meta,
              ),
            )
          else
            PixelGroupedList(
              children: [
                for (int i = 0; i < receipts.length; i++)
                  PixelGroupedItem(
                    index: i,
                    total: receipts.length,
                    padding: const EdgeInsets.symmetric(horizontal: 18),
                    child: FlatRow(
                      showDivider: false,
                      title: 'Receipt: ${receipts[i].receiptNo}',
                      subtitle: 'Paid on ${receipts[i].date}',
                      trailing: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            '₹${receipts[i].amount.toStringAsFixed(0)}',
                            style: TextStyle(
                              fontFamily: context.rowTitle.fontFamily,
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: context.textPrimaryColor,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                          const SizedBox(height: 4),
                          const StatusBadge(
                            label: 'Paid',
                            tone: BadgeTone.healthy,
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
        ],
      ),
    );
  }

  // ==========================================
  // 4. TASKS / DIGITAL ASSIGNMENTS
  // ==========================================
  Widget _buildAssignments(
    BuildContext context,
    List<AssignmentItem> assignments,
  ) {
    return PixelRefreshIndicator(
      onRefresh: () => ref.read(campusViewModelProvider.notifier).refresh(),
      color: context.textPrimaryColor,
      backgroundColor: context.surfaceColor,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(
          parent: BouncingScrollPhysics(),
        ),
        padding:
            const EdgeInsets.fromLTRB(AppSpacing.gutter, 16, AppSpacing.gutter, 28),
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const RoundedEyebrow('DIGITAL ASSIGNMENTS'),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: context.surfaceWellColor,
                  borderRadius: AppRadii.pillBorder,
                ),
                child: Text(
                  '${assignments.length} assignments',
                  style: context.meta.copyWith(
                    fontWeight: FontWeight.w600,
                    color: context.textSecondaryColor,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),

          if (assignments.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 40),
              child: AppEmptyState(
                icon: Icons.assignment_turned_in_outlined,
                title: 'No assignments uploaded',
                description:
                    'You have no pending or submitted digital assignments for this semester.',
              ),
            )
          else
            PixelGroupedList(
              children: [
                for (int i = 0; i < assignments.length; i++)
                  PixelGroupedItem(
                    index: i,
                    total: assignments.length,
                    padding: const EdgeInsets.symmetric(horizontal: 18),
                    child: FlatRow(
                      showDivider: false,
                      title: assignments[i].assignmentTitle,
                      subtitle:
                          '${assignments[i].courseCode} · Due ${assignments[i].dueDate} · ${assignments[i].maxMark.toStringAsFixed(0)} (${assignments[i].weightageMark.toStringAsFixed(0)} wgt)',
                      trailing: StatusBadge(
                        label: assignments[i].submissionStatus,
                        tone: assignments[i].isSubmitted
                            ? BadgeTone.healthy
                            : BadgeTone.warning,
                      ),
                    ),
                  ),
              ],
            ),
        ],
      ),
    );
  }

  // ==========================================
  // 5. FACULTY DIRECTORY
  // ==========================================
  Widget _buildFaculty(BuildContext context, List<FacultyMember> allFaculty) {
    final queryLower = _facultyQuery.toLowerCase();
    final schoolLower = _facultySchoolFilter.toLowerCase();
    final isAllSchools = _facultySchoolFilter == 'All';

    final filtered = (queryLower.isEmpty && isAllSchools)
        ? allFaculty
        : allFaculty.where((f) {
            final matchesSchool = isAllSchools ||
                f.school.toLowerCase().contains(schoolLower);
            if (!matchesSchool) return false;
            if (queryLower.isEmpty) return true;
            return f.name.toLowerCase().contains(queryLower) ||
                f.school.toLowerCase().contains(queryLower) ||
                f.designation.toLowerCase().contains(queryLower) ||
                f.cabin.toLowerCase().contains(queryLower);
          }).toList();

    final colors = context.colors;

    return PixelRefreshIndicator(
      onRefresh: () => ref.read(campusViewModelProvider.notifier).refresh(),
      color: colors.primary,
      backgroundColor: context.surfaceColor,
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(
          parent: BouncingScrollPhysics(),
        ),
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.gutter,
              16,
              AppSpacing.gutter,
              16,
            ),
            sliver: SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Search Field (Pixel M3 pill)
                  Container(
                    decoration: BoxDecoration(
                      color: context.surfaceColor,
                      borderRadius: AppRadii.pillBorder,
                    ),
                    padding:
                        const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
                    child: Row(
                      children: [
                        Icon(Icons.search, size: 20, color: colors.primary),
                        const SizedBox(width: 8),
                        Expanded(
                          child: TextField(
                            controller: _facultySearchController,
                            style: context.rowTitle,
                            decoration: InputDecoration(
                              hintText: 'Search faculty by name, department...',
                              hintStyle: context.secondary,
                              border: InputBorder.none,
                              isDense: true,
                              contentPadding:
                                  const EdgeInsets.symmetric(vertical: 12),
                            ),
                          ),
                        ),
                        if (_facultyQuery.isNotEmpty)
                          GestureDetector(
                            onTap: () => _facultySearchController.clear(),
                            child: Icon(
                              Icons.close,
                              size: 18,
                              color: context.iconGrayColor,
                            ),
                          ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 12),

                  // School Filter Pills
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    physics: const BouncingScrollPhysics(),
                    child: Row(
                      children: [
                        RoundedFilterChip(
                          label: 'All Schools',
                          isSelected: _facultySchoolFilter == 'All',
                          onTap: () =>
                              setState(() => _facultySchoolFilter = 'All'),
                        ),
                        const SizedBox(width: 8),
                        RoundedFilterChip(
                          label: 'SCOPE',
                          isSelected: _facultySchoolFilter == 'SCOPE',
                          onTap: () =>
                              setState(() => _facultySchoolFilter = 'SCOPE'),
                        ),
                        const SizedBox(width: 8),
                        RoundedFilterChip(
                          label: 'SENSE',
                          isSelected: _facultySchoolFilter == 'SENSE',
                          onTap: () =>
                              setState(() => _facultySchoolFilter = 'SENSE'),
                        ),
                        const SizedBox(width: 8),
                        RoundedFilterChip(
                          label: 'SAS',
                          isSelected: _facultySchoolFilter == 'SAS',
                          onTap: () =>
                              setState(() => _facultySchoolFilter = 'SAS'),
                        ),
                        const SizedBox(width: 8),
                        RoundedFilterChip(
                          label: 'VSL',
                          isSelected: _facultySchoolFilter == 'VSL',
                          onTap: () =>
                              setState(() => _facultySchoolFilter = 'VSL'),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),

          if (filtered.isEmpty)
            const SliverPadding(
              padding: EdgeInsets.symmetric(
                horizontal: AppSpacing.gutter,
                vertical: 40,
              ),
              sliver: SliverToBoxAdapter(
                child: AppEmptyState(
                  icon: Icons.person_search_outlined,
                  title: 'No faculty found',
                  description:
                      'Try adjusting your search terms or school filter.',
                ),
              ),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.gutter,
                0,
                AppSpacing.gutter,
                28,
              ),
              sliver: SliverList.builder(
                itemCount: filtered.length,
                addAutomaticKeepAlives: false,
                itemBuilder: (context, i) {
                  final f = filtered[i];
                  return Padding(
                    padding: EdgeInsets.only(
                      bottom: i < filtered.length - 1 ? 3.0 : 0.0,
                    ),
                    child: PixelGroupedItem(
                      index: i,
                      total: filtered.length,
                      padding: const EdgeInsets.symmetric(horizontal: 18),
                      child: FlatRow(
                        showDivider: false,
                        leading: Container(
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                            color: colors.secondaryContainer,
                            shape: BoxShape.circle,
                          ),
                          alignment: Alignment.center,
                          child: Icon(
                            Icons.person_outline_rounded,
                            size: 18,
                            color: colors.onSecondaryContainer,
                          ),
                        ),
                        title: f.name,
                        subtitle: f.cabin.isNotEmpty
                            ? '${f.designation} · ${f.school} · Cabin: ${f.cabin}'
                            : '${f.designation} · ${f.school}',
                        onTap: () => _showFacultyDetailSheet(context, f),
                        trailing: f.email.isNotEmpty
                            ? PressableScale(
                                onTap: () {
                                  Clipboard.setData(
                                      ClipboardData(text: f.email));
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                        content: Text('Copied ${f.email}')),
                                  );
                                },
                                child: Container(
                                  constraints:
                                      const BoxConstraints(maxWidth: 132),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: colors.secondaryContainer,
                                    borderRadius: AppRadii.pillBorder,
                                  ),
                                  child: Text(
                                    f.email,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: context.meta.copyWith(
                                      color: colors.onSecondaryContainer,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              )
                            : null,
                      ),
                    ),
                  );
                },
              ),
            ),
        ],
      ),
    );
  }

  void _showFacultyDetailSheet(BuildContext context, FacultyMember initial) {
    unawaited(Haptics.selectionClick());
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _FacultyDetailSheet(
        initial: initial,
        onFetchFromVtop: (m) =>
            ref.read(campusViewModelProvider.notifier).fetchFacultyDetails(m),
      ),
    );
  }

  // ==========================================
  // 6. MENTOR / PROCTOR
  // ==========================================
  Widget _buildMentor(BuildContext context, MentorInfo? mentor) {
    if (mentor == null) {
      return PixelRefreshIndicator(
        onRefresh: () => ref.read(campusViewModelProvider.notifier).refresh(),
        color: context.textPrimaryColor,
        backgroundColor: context.surfaceColor,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(
            parent: BouncingScrollPhysics(),
          ),
          padding: const EdgeInsets.symmetric(
            vertical: 40,
            horizontal: AppSpacing.gutter,
          ),
          children: const [
            AppEmptyState(
              icon: Icons.person_pin_outlined,
              title: 'No Proctor Assigned',
              description:
                  'Proctor details have not been allocated in VTOP yet.',
            ),
          ],
        ),
      );
    }

    return PixelRefreshIndicator(
      onRefresh: () => ref.read(campusViewModelProvider.notifier).refresh(),
      color: context.textPrimaryColor,
      backgroundColor: context.surfaceColor,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(
          parent: BouncingScrollPhysics(),
        ),
        padding:
            const EdgeInsets.fromLTRB(AppSpacing.gutter, 16, AppSpacing.gutter, 28),
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: context.colors.primaryContainer,
              borderRadius: AppRadii.heroBorder,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  mentor.name,
                  style: context.pageTitle.copyWith(
                    color: context.colors.onPrimaryContainer,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${mentor.designation} · ${mentor.school}',
                  style: context.secondary.copyWith(
                    color: context.colors.onPrimaryContainer
                        .withValues(alpha: 0.85),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Cabin: ${mentor.cabin.isNotEmpty ? mentor.cabin : "—"} · ID: ${mentor.id}',
                  style: context.meta.copyWith(
                    color: context.colors.onPrimaryContainer
                        .withValues(alpha: 0.78),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 24),

          const Align(
            alignment: Alignment.centerLeft,
            child: RoundedEyebrow('CONTACT DETAILS'),
          ),
          const SizedBox(height: 10),

          PixelGroupedList(
            children: [
              PixelGroupedItem(
                index: 0,
                total: 2,
                padding: const EdgeInsets.symmetric(horizontal: 18),
                child: FlatRow(
                  showDivider: false,
                  title: 'Official Email',
                  subtitle: mentor.email.isNotEmpty ? mentor.email : 'N/A',
                  trailing: PressableScale(
                    onTap: () {
                      if (mentor.email.isNotEmpty) {
                        Clipboard.setData(ClipboardData(text: mentor.email));
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text('Copied ${mentor.email}')),
                        );
                      }
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: context.colors.secondaryContainer,
                        borderRadius: AppRadii.pillBorder,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.copy_rounded,
                            size: 13,
                            color: context.colors.onSecondaryContainer,
                          ),
                          const SizedBox(width: 5),
                          Text(
                            'Copy Email',
                            style: TextStyle(
                              fontFamily: context.rowTitle.fontFamily,
                              fontSize: 12.5,
                              color: context.colors.onSecondaryContainer,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              PixelGroupedItem(
                index: 1,
                total: 2,
                padding: const EdgeInsets.symmetric(horizontal: 18),
                child: FlatRow(
                  showDivider: false,
                  title: 'Contact Phone',
                  subtitle: mentor.phone.isNotEmpty ? mentor.phone : 'N/A',
                  trailing: PressableScale(
                    onTap: () {
                      if (mentor.phone.isNotEmpty) {
                        Clipboard.setData(ClipboardData(text: mentor.phone));
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text('Copied ${mentor.phone}')),
                        );
                      }
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: context.colors.secondaryContainer,
                        borderRadius: AppRadii.pillBorder,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.copy_rounded,
                            size: 13,
                            color: context.colors.onSecondaryContainer,
                          ),
                          const SizedBox(width: 5),
                          Text(
                            'Copy Phone',
                            style: TextStyle(
                              fontFamily: context.rowTitle.fontFamily,
                              fontSize: 12.5,
                              color: context.colors.onSecondaryContainer,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ==========================================
  // 7. ACADEMIC CALENDAR
  // ==========================================
  DateTime? _parseCalendarDate(String dateStr) {
    if (dateStr.isEmpty) return null;
    final iso = DateTime.tryParse(dateStr);
    if (iso != null) return DateTime(iso.year, iso.month, iso.day);
    final parts = dateStr.split('-');
    if (parts.length == 3) {
      final day = int.tryParse(parts[0]);
      final year = int.tryParse(parts[2]);
      if (day != null && year != null) {
        final mStr = parts[1].toLowerCase();
        const monthMap = {
          'jan': 1, 'feb': 2, 'mar': 3, 'apr': 4, 'may': 5, 'jun': 6,
          'jul': 7, 'aug': 8, 'sep': 9, 'oct': 10, 'nov': 11, 'dec': 12,
        };
        final month = int.tryParse(parts[1]) ?? monthMap[mStr] ?? 1;
        return DateTime(year, month, day);
      }
    }
    return null;
  }

  Widget _buildMonthCalendarWidget(
    BuildContext context,
    List<AcademicCalendarDay> days,
  ) {
    final firstWeekday =
        DateTime(_calendarMonth.year, _calendarMonth.month, 1).weekday % 7;
    final daysInMonth =
        DateUtils.getDaysInMonth(_calendarMonth.year, _calendarMonth.month);
    final totalCells = firstWeekday + daysInMonth;
    final rowCount = (totalCells / 7).ceil();

    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    final Map<DateTime, List<AcademicCalendarDay>> dayEventMap = {};
    for (final d in days) {
      final parsed = _parseCalendarDate(d.date);
      if (parsed != null) {
        dayEventMap.putIfAbsent(parsed, () => []).add(d);
      }
    }

    final colors = context.colors;

    return AppCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              PressableScale(
                onTap: () {
                  HapticFeedback.selectionClick();
                  setState(() {
                    _calendarMonth = DateTime(
                      _calendarMonth.year,
                      _calendarMonth.month - 1,
                      1,
                    );
                    _selectedCalendarDate = null;
                  });
                },
                child: Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: context.surfaceWellColor,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.chevron_left_rounded,
                    size: 20,
                    color: context.textPrimaryColor,
                  ),
                ),
              ),
              Text(
                '${_monthNames[_calendarMonth.month]} ${_calendarMonth.year}',
                style: context.rowTitle.copyWith(fontWeight: FontWeight.w700),
              ),
              PressableScale(
                onTap: () {
                  HapticFeedback.selectionClick();
                  setState(() {
                    _calendarMonth = DateTime(
                      _calendarMonth.year,
                      _calendarMonth.month + 1,
                      1,
                    );
                    _selectedCalendarDate = null;
                  });
                },
                child: Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: context.surfaceWellColor,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.chevron_right_rounded,
                    size: 20,
                    color: context.textPrimaryColor,
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 12),

          Row(
            children: [
              for (final wd in const ['S', 'M', 'T', 'W', 'T', 'F', 'S'])
                Expanded(
                  child: Center(
                    child: Text(
                      wd,
                      style: context.meta.copyWith(
                        fontWeight: FontWeight.w700,
                        color: colors.primary,
                      ),
                    ),
                  ),
                ),
            ],
          ),

          const SizedBox(height: 8),

          for (int row = 0; row < rowCount; row++) ...[
            if (row > 0) const SizedBox(height: 4),
            Row(
              children: [
                for (int col = 0; col < 7; col++) ...[
                  Builder(
                    builder: (ctx) {
                      final cellIndex = row * 7 + col;
                      if (cellIndex < firstWeekday || cellIndex >= totalCells) {
                        return const Expanded(child: SizedBox(height: 36));
                      }

                      final dayNumber = cellIndex - firstWeekday + 1;
                      final cellDate = DateTime(
                        _calendarMonth.year,
                        _calendarMonth.month,
                        dayNumber,
                      );
                      final isSelected = _selectedCalendarDate != null &&
                          _selectedCalendarDate!.year == cellDate.year &&
                          _selectedCalendarDate!.month == cellDate.month &&
                          _selectedCalendarDate!.day == cellDate.day;
                      final isToday = today.year == cellDate.year &&
                          today.month == cellDate.month &&
                          today.day == cellDate.day;

                      final dayEvents = dayEventMap[cellDate] ?? const [];
                      final hasExam = dayEvents.any((e) => e.isExamDay);
                      final hasHoliday = dayEvents.any((e) => e.isHoliday);
                      final hasAcademicEvent = dayEvents.any(
                        (e) =>
                            !e.isInstructionalDay && !e.isExamDay && !e.isHoliday,
                      );
                      final hasNonInstructionalDot =
                          hasExam || hasHoliday || hasAcademicEvent;

                      return Expanded(
                        child: GestureDetector(
                          onTap: () {
                            HapticFeedback.selectionClick();
                            setState(() {
                              if (isSelected) {
                                _selectedCalendarDate = null;
                              } else {
                                _selectedCalendarDate = cellDate;
                              }
                            });
                            if (!isSelected) {
                              WidgetsBinding.instance.addPostFrameCallback((_) {
                                final key = _calendarRowKeys[cellDate];
                                final targetCtx = key?.currentContext;
                                if (targetCtx != null) {
                                  final disableAnimations =
                                      MediaQuery.maybeDisableAnimationsOf(
                                            context,
                                          ) ??
                                          false;
                                  Scrollable.ensureVisible(
                                    targetCtx,
                                    duration: disableAnimations
                                        ? Duration.zero
                                        : const Duration(milliseconds: 250),
                                    curve: Curves.easeOutCubic,
                                    alignment: 0.15,
                                  );
                                }
                              });
                            }
                          },
                          child: Container(
                            height: 40,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: isToday
                                  ? colors.primary
                                  : (isSelected
                                      ? colors.secondaryContainer
                                      : Colors.transparent),
                            ),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                SizedBox(
                                  height: 18,
                                  child: Center(
                                    child: Text(
                                      '$dayNumber',
                                      style: TextStyle(
                                        fontFamily: context.rowTitle.fontFamily,
                                        fontSize: 12.5,
                                        fontWeight: isToday || isSelected
                                            ? FontWeight.w700
                                            : FontWeight.w500,
                                        color: isToday
                                            ? colors.onPrimary
                                            : (isSelected
                                                ? colors.onSecondaryContainer
                                                : context.textPrimaryColor),
                                        fontFeatures: const [
                                          FontFeature.tabularFigures(),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 4),
                                SizedBox(
                                  height: 5,
                                  child: hasNonInstructionalDot
                                      ? Row(
                                          mainAxisAlignment:
                                              MainAxisAlignment.center,
                                          children: [
                                            if (hasExam)
                                              Container(
                                                width: 4,
                                                height: 4,
                                                margin:
                                                    const EdgeInsets.symmetric(
                                                  horizontal: 1,
                                                ),
                                                decoration: BoxDecoration(
                                                  color: isToday
                                                      ? colors.onPrimary
                                                      : Color.lerp(
                                                          colors.error,
                                                          colors.errorContainer,
                                                          0.35,
                                                        ),
                                                  shape: BoxShape.circle,
                                                ),
                                              ),
                                            if (hasHoliday)
                                              Container(
                                                width: 4,
                                                height: 4,
                                                margin:
                                                    const EdgeInsets.symmetric(
                                                  horizontal: 1,
                                                ),
                                                decoration: BoxDecoration(
                                                  color: isToday
                                                      ? colors.onPrimary
                                                      : colors.tertiary,
                                                  shape: BoxShape.circle,
                                                ),
                                              ),
                                            if (hasAcademicEvent)
                                              Container(
                                                width: 4,
                                                height: 4,
                                                margin:
                                                    const EdgeInsets.symmetric(
                                                  horizontal: 1,
                                                ),
                                                decoration: BoxDecoration(
                                                  color: isToday
                                                      ? colors.onPrimary
                                                      : colors.secondary,
                                                  shape: BoxShape.circle,
                                                ),
                                              ),
                                          ],
                                        )
                                      : const SizedBox.shrink(),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ],
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildCalendar(
    BuildContext context,
    List<AcademicCalendarDay> days,
  ) {
    if (days.isNotEmpty &&
        !days.any(
          (d) =>
              _parseCalendarDate(d.date)?.year == _calendarMonth.year &&
              _parseCalendarDate(d.date)?.month == _calendarMonth.month,
        )) {
      final parsedDates =
          days.map((d) => _parseCalendarDate(d.date)).whereType<DateTime>().toList()
            ..sort();
      if (parsedDates.isNotEmpty) {
        final now = DateTime.now();
        final closest = parsedDates.firstWhere(
          (dt) => dt.isAfter(
            DateTime(now.year, now.month, 1).subtract(const Duration(days: 1)),
          ),
          orElse: () => parsedDates.first,
        );
        _calendarMonth = DateTime(closest.year, closest.month, 1);
      }
    }

    final filtered = days.where((d) {
      if (_calendarFilter == 'Instructional') return d.isInstructionalDay;
      if (_calendarFilter == 'Holidays') return d.isHoliday;
      if (_calendarFilter == 'Exams') return d.isExamDay;
      return !d.isInstructionalDay;
    }).toList();

    final entries = _calendarFilter == 'Instructional'
        ? _groupInstructionalRanges(filtered)
        : _groupConsecutiveEvents(filtered);

    return PixelRefreshIndicator(
      onRefresh: () => ref.read(campusViewModelProvider.notifier).refresh(),
      color: context.textPrimaryColor,
      backgroundColor: context.surfaceColor,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(
          parent: BouncingScrollPhysics(),
        ),
        padding:
            const EdgeInsets.fromLTRB(AppSpacing.gutter, 16, AppSpacing.gutter, 28),
        children: [
          _buildMonthCalendarWidget(context, days),

          const SizedBox(height: 16),

          ShaderMask(
            shaderCallback: (rect) => const LinearGradient(
              begin: Alignment.centerLeft,
              end: Alignment.centerRight,
              colors: [
                Colors.white,
                Colors.white,
                Colors.transparent,
              ],
              stops: [0.0, 0.9, 1.0],
            ).createShader(rect),
            blendMode: BlendMode.dstIn,
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.only(right: 24),
              physics: const BouncingScrollPhysics(),
              child: Row(
                children: [
                  RoundedFilterChip(
                    label: 'All Events',
                    isSelected: _calendarFilter == 'All',
                    onTap: () => setState(() => _calendarFilter = 'All'),
                  ),
                  const SizedBox(width: 8),
                  RoundedFilterChip(
                    label: 'Instructional Days',
                    isSelected: _calendarFilter == 'Instructional',
                    onTap: () => setState(() => _calendarFilter = 'Instructional'),
                  ),
                  const SizedBox(width: 8),
                  RoundedFilterChip(
                    label: 'Holidays',
                    isSelected: _calendarFilter == 'Holidays',
                    onTap: () => setState(() => _calendarFilter = 'Holidays'),
                  ),
                  const SizedBox(width: 8),
                  RoundedFilterChip(
                    label: 'Examinations',
                    isSelected: _calendarFilter == 'Exams',
                    onTap: () => setState(() => _calendarFilter = 'Exams'),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 20),

          Row(
            children: [
              const RoundedEyebrow('Calendar Events'),
              const Spacer(),
              if (_selectedCalendarDate != null)
                PressableScale(
                  onTap: () => setState(() => _selectedCalendarDate = null),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 5),
                    decoration: BoxDecoration(
                      color: context.colors.secondaryContainer,
                      borderRadius: AppRadii.pillBorder,
                    ),
                    child: Text(
                      'Clear',
                      style: context.meta.copyWith(
                        color: context.colors.onSecondaryContainer,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
            ],
          ),

          const SizedBox(height: 12),

          if (entries.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 36),
              child: AppEmptyState(
                icon: Icons.event_busy_outlined,
                title: 'No calendar events',
                description:
                    'No academic calendar entries match the selected filter.',
              ),
            )
          else
            PixelGroupedList(
              children: [
                for (int i = 0; i < entries.length; i++)
                  Builder(
                    builder: (_) {
                      final entry = entries[i];
                      final colors = context.colors;
                      final dotColor = entry.isHoliday
                          ? colors.tertiary
                          : (entry.isExamDay
                              ? Color.lerp(
                                  colors.error,
                                  colors.errorContainer,
                                  0.35,
                                )!
                              : (entry.isInstructional
                                  ? colors.onSurfaceVariant
                                  : colors.secondary));
                      final tone = entry.isHoliday
                          ? BadgeTone.accent
                          : (entry.isExamDay
                              ? BadgeTone.destructive
                              : BadgeTone.neutral);

                      final dateKey = entry.date != null
                          ? DateTime(
                              entry.date!.year,
                              entry.date!.month,
                              entry.date!.day,
                            )
                          : null;
                      final rowKey = dateKey != null
                          ? (_calendarRowKeys[dateKey] ??= GlobalKey())
                          : null;
                      final isHighlighted = _selectedCalendarDate != null &&
                          dateKey != null &&
                          (entry.endDate == null
                              ? dateKey == _selectedCalendarDate
                              : !_selectedCalendarDate!.isBefore(dateKey) &&
                                  !_selectedCalendarDate!.isAfter(
                                    DateTime(
                                      entry.endDate!.year,
                                      entry.endDate!.month,
                                      entry.endDate!.day,
                                    ),
                                  ));

                      final isGroup = entry.groupedDays.length > 1;
                      final groupKey =
                          '${entry.date?.toIso8601String() ?? i}_${entry.title}';
                      final isExpanded =
                          isGroup && _expandedCalendarGroups.contains(groupKey);
                      final disableAnimations =
                          MediaQuery.maybeDisableAnimationsOf(context) ?? false;

                      final showTypeChip = entry.eventType.trim().isNotEmpty &&
                          !entry.title
                              .toLowerCase()
                              .contains(entry.eventType.trim().toLowerCase());

                      String tileTop = '—';
                      String? tileBottom;
                      if (entry.date != null) {
                        if (isGroup && entry.endDate != null) {
                          final s = entry.date!;
                          final e = entry.endDate!;
                          if (s.month == e.month) {
                            tileTop = '${s.day}-${e.day}';
                            tileBottom = DateFormat('MMM', 'en_US').format(s);
                          } else {
                            tileTop =
                                '${s.day} ${DateFormat('MMM', 'en_US').format(s)}';
                            tileBottom =
                                '${e.day} ${DateFormat('MMM', 'en_US').format(e)}';
                          }
                        } else {
                          tileTop = '${entry.date!.day}';
                          tileBottom =
                              DateFormat('EEE', 'en_US').format(entry.date!);
                        }
                      }

                      return PixelGroupedItem(
                        key: rowKey,
                        index: i,
                        total: entries.length,
                        onTap: isGroup
                            ? () {
                                HapticFeedback.selectionClick();
                                setState(() {
                                  if (isExpanded) {
                                    _expandedCalendarGroups.remove(groupKey);
                                  } else {
                                    _expandedCalendarGroups.add(groupKey);
                                  }
                                });
                              }
                            : null,
                        color: isHighlighted
                            ? colors.primaryContainer.withValues(alpha: 0.45)
                            : null,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                Container(
                                  width: isGroup ? 52 : 44,
                                  height: 44,
                                  decoration: BoxDecoration(
                                    color: isHighlighted
                                        ? colors.primary
                                        : colors.surfaceContainerHighest,
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Text(
                                        tileTop,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: Theme.of(context)
                                            .textTheme
                                            .titleSmall
                                            ?.copyWith(
                                              fontSize: isGroup ? 11.5 : 14,
                                              fontWeight: FontWeight.w700,
                                              height: 1.05,
                                              color: isHighlighted
                                                  ? colors.onPrimary
                                                  : colors.onSurface,
                                              fontFeatures: const [
                                                FontFeature.tabularFigures(),
                                              ],
                                            ),
                                      ),
                                      if (tileBottom != null)
                                        Text(
                                          tileBottom,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: Theme.of(context)
                                              .textTheme
                                              .labelSmall
                                              ?.copyWith(
                                                fontSize: 10,
                                                height: 1.05,
                                                color: isHighlighted
                                                    ? colors.onPrimary
                                                    : colors.onSurfaceVariant,
                                              ),
                                        ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 12),
                                StatusDot(color: dotColor, size: 7),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    entry.title,
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodyMedium
                                        ?.copyWith(
                                          color: colors.onSurface,
                                          fontWeight: FontWeight.w500,
                                        ),
                                  ),
                                ),
                                if (showTypeChip) ...[
                                  const SizedBox(width: 8),
                                  StatusBadge(
                                    label: entry.eventType,
                                    tone: tone,
                                  ),
                                ],
                                if (isGroup) ...[
                                  const SizedBox(width: 6),
                                  Icon(
                                    isExpanded
                                        ? Icons.expand_less_rounded
                                        : Icons.expand_more_rounded,
                                    size: 18,
                                    color: colors.onSurfaceVariant,
                                  ),
                                ],
                              ],
                            ),
                            if (isGroup)
                              AnimatedSize(
                                duration: disableAnimations
                                    ? Duration.zero
                                    : const Duration(milliseconds: 220),
                                curve: Curves.easeOutCubic,
                                child: isExpanded
                                    ? Padding(
                                        padding: const EdgeInsets.only(
                                          top: 12,
                                          left: 64,
                                        ),
                                        child: Wrap(
                                          spacing: 8,
                                          runSpacing: 8,
                                          children: [
                                            for (final d in entry.groupedDays)
                                              Container(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                  horizontal: 10,
                                                  vertical: 6,
                                                ),
                                                decoration: BoxDecoration(
                                                  color: colors
                                                      .surfaceContainerHighest,
                                                  borderRadius:
                                                      AppRadii.pillBorder,
                                                ),
                                                child: Row(
                                                  mainAxisSize:
                                                      MainAxisSize.min,
                                                  children: [
                                                    StatusDot(
                                                      color: dotColor,
                                                      size: 5,
                                                    ),
                                                    const SizedBox(width: 6),
                                                    Text(
                                                      DateFormat(
                                                        'EEE, d MMM',
                                                        'en_US',
                                                      ).format(d),
                                                      style: Theme.of(context)
                                                          .textTheme
                                                          .labelMedium
                                                          ?.copyWith(
                                                            color: colors
                                                                .onSurface,
                                                            fontWeight:
                                                                FontWeight.w600,
                                                            fontFeatures: const [
                                                              FontFeature
                                                                  .tabularFigures(),
                                                            ],
                                                          ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                          ],
                                        ),
                                      )
                                    : const SizedBox.shrink(),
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
    );
  }

  String _cleanCalendarTitle(String raw, {bool isHoliday = false}) {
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
    if (cleaned.startsWith('(') && cleaned.endsWith(')') && cleaned.length > 2) {
      cleaned = cleaned.substring(1, cleaned.length - 1).trim();
    }
    if (cleaned.isEmpty) {
      return isHoliday ? 'Holiday' : raw.trim();
    }
    return cleaned;
  }

  List<_CalendarDisplayEntry> _groupConsecutiveEvents(
    List<AcademicCalendarDay> days,
  ) {
    final parsed = days
        .map((d) => (
              day: d,
              date: _parseCalendarDate(d.date),
              title: _cleanCalendarTitle(
                d.description,
                isHoliday: d.isHoliday,
              ),
            ))
        .toList();

    final withDate = parsed.where((e) => e.date != null).toList()
      ..sort((a, b) => a.date!.compareTo(b.date!));
    final withoutDate = parsed.where((e) => e.date == null).toList();

    final List<_CalendarDisplayEntry> result = [];
    if (withDate.isNotEmpty) {
      var groupStart = withDate.first;
      var groupEnd = withDate.first;
      final List<DateTime> groupDates = [withDate.first.date!];

      void flush() {
        final displayTitle = groupDates.length > 1
            ? '${groupStart.title} · ${groupDates.length} days'
            : groupStart.title;
        result.add(
          _CalendarDisplayEntry(
            date: groupStart.date,
            endDate: groupDates.length > 1 ? groupEnd.date : null,
            groupedDays: List.of(groupDates),
            title: displayTitle,
            eventType: groupStart.day.eventType,
            isHoliday: groupStart.day.isHoliday,
            isExamDay: groupStart.day.isExamDay,
            isInstructional: groupStart.day.isInstructionalDay,
          ),
        );
      }

      for (int i = 1; i < withDate.length; i++) {
        final cur = withDate[i];
        final diff = cur.date!.difference(groupEnd.date!).inDays;
        if (diff <= 1 &&
            cur.title.toLowerCase() == groupStart.title.toLowerCase()) {
          groupEnd = cur;
          if (diff == 1) {
            groupDates.add(cur.date!);
          }
        } else {
          flush();
          groupStart = cur;
          groupEnd = cur;
          groupDates
            ..clear()
            ..add(cur.date!);
        }
      }
      flush();
    }

    for (final e in withoutDate) {
      result.add(
        _CalendarDisplayEntry(
          date: null,
          title: e.title,
          eventType: e.day.eventType,
          isHoliday: e.day.isHoliday,
          isExamDay: e.day.isExamDay,
          isInstructional: e.day.isInstructionalDay,
        ),
      );
    }

    return result;
  }

  List<_CalendarDisplayEntry> _groupInstructionalRanges(
    List<AcademicCalendarDay> days,
  ) {
    final sorted = days
        .map((d) => (day: d, date: _parseCalendarDate(d.date)))
        .where((e) => e.date != null)
        .toList()
      ..sort((a, b) => a.date!.compareTo(b.date!));

    if (sorted.isEmpty) return const [];

    final List<_CalendarDisplayEntry> grouped = [];
    DateTime rangeStart = sorted.first.date!;
    DateTime rangeEnd = sorted.first.date!;
    final List<DateTime> dates = [rangeStart];

    void flush() {
      final startStr = DateFormat('d MMM', 'en_US').format(rangeStart);
      final endStr = DateFormat('d MMM', 'en_US').format(rangeEnd);
      final label = dates.length == 1
          ? '$startStr · Working day'
          : '$startStr - $endStr · Working days (${dates.length} days)';
      grouped.add(
        _CalendarDisplayEntry(
          date: rangeStart,
          endDate: dates.length > 1 ? rangeEnd : null,
          groupedDays: List.of(dates),
          title: label,
          eventType: 'Working',
          isHoliday: false,
          isExamDay: false,
          isInstructional: true,
        ),
      );
    }

    for (int i = 1; i < sorted.length; i++) {
      final d = sorted[i].date!;
      final diff = d.difference(rangeEnd).inDays;
      if (diff <= 1) {
        rangeEnd = d;
        if (diff == 1) dates.add(d);
      } else {
        flush();
        rangeStart = d;
        rangeEnd = d;
        dates
          ..clear()
          ..add(d);
      }
    }
    flush();
    return grouped;
  }

  Widget _buildSkeleton(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.symmetric(horizontal: AppSpacing.gutter, vertical: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ShimmerSkeleton(height: 80),
          SizedBox(height: 12),
          ShimmerSkeleton(height: 56),
          SizedBox(height: 8),
          ShimmerSkeleton(height: 56),
          SizedBox(height: 8),
          ShimmerSkeleton(height: 56),
        ],
      ),
    );
  }
}

// ==========================================
// OUTING APPLICATION BOTTOM SHEET
// ==========================================
class _ApplyOutingBottomSheet extends StatefulWidget {
  final Future<void> Function(
    String place,
    String purpose,
    String fromDate,
    String fromTime,
    String toDate,
    String toTime,
  ) onSubmitGeneral;
  final Future<void> Function(
    String place,
    String purpose,
    String fromDate,
    String toDate,
    String contactPerson,
    String contactPhone,
  ) onSubmitWeekend;

  const _ApplyOutingBottomSheet({
    required this.onSubmitGeneral,
    required this.onSubmitWeekend,
  });

  @override
  State<_ApplyOutingBottomSheet> createState() =>
      _ApplyOutingBottomSheetState();
}

class _ApplyOutingBottomSheetState extends State<_ApplyOutingBottomSheet> {
  static final DateFormat _dateFormat = DateFormat('dd-MMM-yyyy');

  int _outingType = 0; // 0: General, 1: Weekend
  late DateTime _fromDate;
  late DateTime _toDate;

  final _placeController = TextEditingController();
  final _purposeController = TextEditingController();
  late final TextEditingController _fromDateController;
  final _fromTimeController = TextEditingController(text: '09:00 AM');
  late final TextEditingController _toDateController;
  final _toTimeController = TextEditingController(text: '06:00 PM');
  final _contactPersonController = TextEditingController();
  final _contactPhoneController = TextEditingController();

  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _fromDate = DateTime(now.year, now.month, now.day);
    _toDate = _fromDate;
    _fromDateController =
        TextEditingController(text: _dateFormat.format(_fromDate));
    _toDateController =
        TextEditingController(text: _dateFormat.format(_toDate));
  }

  Future<void> _pickDate({required bool isFrom}) async {
    unawaited(HapticFeedback.selectionClick());
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final firstDate = isFrom ? today : _fromDate;
    final initial = isFrom
        ? (_fromDate.isBefore(today) ? today : _fromDate)
        : (_toDate.isBefore(_fromDate) ? _fromDate : _toDate);

    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: firstDate,
      lastDate: today.add(const Duration(days: 365)),
      helpText: isFrom ? 'Select Departure Date' : 'Select Return Date',
    );
    if (picked == null || !mounted) return;

    setState(() {
      if (isFrom) {
        _fromDate = picked;
        _fromDateController.text = _dateFormat.format(_fromDate);
        if (_toDate.isBefore(_fromDate)) {
          _toDate = _fromDate;
          _toDateController.text = _dateFormat.format(_toDate);
        }
      } else {
        _toDate = picked;
        _toDateController.text = _dateFormat.format(_toDate);
      }
    });
  }

  @override
  void dispose() {
    _placeController.dispose();
    _purposeController.dispose();
    _fromDateController.dispose();
    _fromTimeController.dispose();
    _toDateController.dispose();
    _toTimeController.dispose();
    _contactPersonController.dispose();
    _contactPhoneController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final place = _placeController.text.trim();
    final purpose = _purposeController.text.trim();

    if (place.isEmpty || purpose.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter place and purpose of visit')),
      );
      return;
    }

    setState(() => _isSubmitting = true);

    try {
      if (_outingType == 0) {
        await widget.onSubmitGeneral(
          place,
          purpose,
          _fromDateController.text.trim(),
          _fromTimeController.text.trim(),
          _toDateController.text.trim(),
          _toTimeController.text.trim(),
        );
      } else {
        await widget.onSubmitWeekend(
          place,
          purpose,
          _fromDateController.text.trim(),
          _toDateController.text.trim(),
          _contactPersonController.text.trim().isNotEmpty
              ? _contactPersonController.text.trim()
              : 'Parent',
          _contactPhoneController.text.trim().isNotEmpty
              ? _contactPhoneController.text.trim()
              : '9876543210',
        );
      }
      if (mounted) Navigator.pop(context);
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return LiquidGlassSheet(
      padding: EdgeInsets.fromLTRB(
        20,
        8,
        20,
        MediaQuery.of(context).viewInsets.bottom + 20,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const RoundedEyebrow('HOSTEL OUTING'),
            const SizedBox(height: 8),
            Text(
              'Apply for Hostel Outing',
              style: context.rowTitle.copyWith(fontSize: 20),
            ),
            const SizedBox(height: 16),

            RoundedSegmentedTabs(
              labels: const ['General Outing (Day)', 'Weekend Outing'],
              selectedIndex: _outingType,
              expandItems: true,
              onChanged: (idx) => setState(() => _outingType = idx),
            ),

            const SizedBox(height: 20),

            _buildInputField(
              'Place of Visit',
              _placeController,
              'e.g. Vijayawada City Center',
            ),
            const SizedBox(height: 12),
            _buildInputField(
              'Purpose of Visit',
              _purposeController,
              'e.g. Essential work',
            ),
            const SizedBox(height: 12),

            Row(
              children: [
                Expanded(
                  child: _buildInputField(
                    'Departure Date',
                    _fromDateController,
                    'dd-MMM-yyyy',
                    readOnly: true,
                    suffixIcon: Icons.calendar_today_rounded,
                    onTap: () => _pickDate(isFrom: true),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _buildInputField(
                    'Out Time',
                    _fromTimeController,
                    'hh:mm AM/PM',
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),

            Row(
              children: [
                Expanded(
                  child: _buildInputField(
                    'Return Date',
                    _toDateController,
                    'dd-MMM-yyyy',
                    readOnly: true,
                    suffixIcon: Icons.calendar_today_rounded,
                    onTap: () => _pickDate(isFrom: false),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _buildInputField(
                    'In Time',
                    _toTimeController,
                    'hh:mm AM/PM',
                  ),
                ),
              ],
            ),

            if (_outingType == 1) ...[
              const SizedBox(height: 12),
              _buildInputField(
                'Contact Person Name',
                _contactPersonController,
                'Parent / Guardian',
              ),
              const SizedBox(height: 12),
              _buildInputField(
                'Emergency Mobile Phone',
                _contactPhoneController,
                '10-digit mobile number',
              ),
            ],

            const SizedBox(height: 24),

            PressableScale(
              onTap: _isSubmitting ? null : _submit,
              child: Container(
                width: double.infinity,
                height: 48,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: colors.primary,
                  borderRadius: AppRadii.pillBorder,
                ),
                child: _isSubmitting
                    ? PixelLoadingIndicator(
                        size: 22,
                        color: colors.onPrimary,
                      )
                    : Text(
                        'Submit ${_outingType == 0 ? 'General' : 'Weekend'} Application',
                        style: TextStyle(
                          fontFamily: context.rowTitle.fontFamily,
                          fontWeight: FontWeight.w600,
                          fontSize: 14,
                          color: colors.onPrimary,
                        ),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInputField(
    String label,
    TextEditingController controller,
    String hint, {
    bool readOnly = false,
    VoidCallback? onTap,
    IconData? suffixIcon,
  }) {
    final colors = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: context.meta,
        ),
        const SizedBox(height: 4),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: context.surfaceWellColor,
            borderRadius: AppRadii.inputBorder,
          ),
          child: TextField(
            controller: controller,
            readOnly: readOnly,
            onTap: onTap,
            style: context.rowTitle,
            decoration: InputDecoration(
              hintText: hint,
              hintStyle: context.secondary,
              border: InputBorder.none,
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(vertical: 10),
              suffixIcon: suffixIcon != null
                  ? Icon(suffixIcon, size: 17, color: colors.primary)
                  : null,
              suffixIconConstraints: const BoxConstraints(
                minWidth: 28,
                minHeight: 28,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _FacultyDetailSheet extends StatefulWidget {
  final FacultyMember initial;
  final Future<({FacultyMember? member, String? error})> Function(
    FacultyMember member,
  ) onFetchFromVtop;

  const _FacultyDetailSheet({
    required this.initial,
    required this.onFetchFromVtop,
  });

  @override
  State<_FacultyDetailSheet> createState() => _FacultyDetailSheetState();
}

class _FacultyDetailSheetState extends State<_FacultyDetailSheet> {
  late FacultyMember _member;
  bool _loading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _member = widget.initial;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _fetchDetails();
      }
    });
  }

  Future<void> _fetchDetails() async {
    if (_loading) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    final res = await widget.onFetchFromVtop(_member);
    if (!mounted) return;
    setState(() {
      _loading = false;
      if (res.member != null) {
        _member = res.member!;
      } else {
        _error = res.error;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final theme = Theme.of(context);

    return LiquidGlassSheet(
      padding: EdgeInsets.fromLTRB(
        20,
        10,
        20,
        MediaQuery.paddingOf(context).bottom + 24,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: colors.secondaryContainer,
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child: Icon(
                  Icons.person_outline_rounded,
                  size: 24,
                  color: colors.onSecondaryContainer,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _member.name,
                      style: theme.textTheme.titleLarge,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${_member.designation} · ${_member.school}',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (_loading) ...[
            const ClipRRect(
              borderRadius: AppRadii.pillBorder,
              child: LinearProgressIndicator(minHeight: 3),
            ),
            const SizedBox(height: 12),
          ],
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: context.surfaceWellColor,
              borderRadius: AppRadii.cardBorder,
            ),
            child: Column(
              children: [
                if (_member.id.isNotEmpty) ...[
                  _facultyDetailRow(
                    context,
                    icon: Icons.badge_outlined,
                    label: 'Employee ID',
                    value: _member.id,
                  ),
                  const SizedBox(height: 10),
                ],
                if (_member.department.isNotEmpty) ...[
                  _facultyDetailRow(
                    context,
                    icon: Icons.apartment_outlined,
                    label: 'Department',
                    value: _member.department,
                  ),
                  const SizedBox(height: 10),
                ],
                _facultyDetailRow(
                  context,
                  icon: Icons.meeting_room_outlined,
                  label: 'Cabin',
                  value: _member.cabin.isNotEmpty
                      ? _member.cabin
                      : (_loading ? 'Fetching from VTOP...' : 'Not listed'),
                ),
                const SizedBox(height: 10),
                _facultyDetailRow(
                  context,
                  icon: Icons.mail_outline_rounded,
                  label: 'Email',
                  value: _member.email.isNotEmpty
                      ? _member.email
                      : (_loading ? 'Fetching from VTOP...' : 'Not listed'),
                  onCopy: _member.email.isNotEmpty
                      ? () {
                          Clipboard.setData(ClipboardData(text: _member.email));
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text('Copied ${_member.email}')),
                          );
                        }
                      : null,
                ),
                const SizedBox(height: 10),
                if (_member.officeHours.isNotEmpty) ...[
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        Icons.schedule_outlined,
                        size: 18,
                        color: colors.onSurfaceVariant,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Open Hours',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: colors.onSurfaceVariant,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Table(
                              border: TableBorder.all(
                                color: colors.outlineVariant
                                    .withValues(alpha: 0.6),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              columnWidths: const {
                                0: IntrinsicColumnWidth(),
                                1: FlexColumnWidth(),
                              },
                              children: [
                                TableRow(
                                  decoration: BoxDecoration(
                                    color: colors.surfaceContainerHighest
                                        .withValues(alpha: 0.5),
                                  ),
                                  children: [
                                    Padding(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 6,
                                      ),
                                      child: Text(
                                        'Weekday',
                                        style: theme.textTheme.labelSmall
                                            ?.copyWith(
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                    Padding(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 6,
                                      ),
                                      child: Text(
                                        'Hours',
                                        style: theme.textTheme.labelSmall
                                            ?.copyWith(
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                for (final hour in _member.officeHours)
                                  TableRow(
                                    children: [
                                      Padding(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 6,
                                        ),
                                        child: Text(
                                          hour.day,
                                          style: theme.textTheme.bodySmall
                                              ?.copyWith(
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                      Padding(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 6,
                                        ),
                                        child: Text(
                                          hour.timings,
                                          style: theme.textTheme.bodySmall,
                                        ),
                                      ),
                                    ],
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ] else
                  _facultyDetailRow(
                    context,
                    icon: Icons.schedule_outlined,
                    label: 'Open Hours',
                    value: _member.openHours.isNotEmpty
                        ? _member.openHours
                        : (_loading ? 'Fetching from VTOP...' : 'Not listed'),
                  ),
              ],
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: 10),
            Text(
              _error!,
              style: theme.textTheme.bodySmall?.copyWith(color: colors.error),
            ),
          ],
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: FilledButton.tonalIcon(
              onPressed: _loading ? null : _fetchDetails,
              icon: const Icon(Icons.sync_rounded, size: 18),
              label: Text(_loading ? 'Fetching from VTOP...' : 'Refresh from VTOP'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _facultyDetailRow(
    BuildContext context, {
    required IconData icon,
    required String label,
    required String value,
    VoidCallback? onCopy,
  }) {
    final colors = context.colors;
    final theme = Theme.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 18, color: colors.onSurfaceVariant),
        const SizedBox(width: 10),
        SizedBox(
          width: 88,
          child: Text(
            label,
            style: theme.textTheme.bodySmall?.copyWith(
              color: colors.onSurfaceVariant,
            ),
          ),
        ),
        Expanded(
          child: Text(
            value,
            style: theme.textTheme.bodyMedium?.copyWith(
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
        if (onCopy != null)
          InkWell(
            onTap: onCopy,
            borderRadius: AppRadii.pillBorder,
            child: Padding(
              padding: const EdgeInsets.all(4),
              child: Icon(Icons.copy_rounded, size: 16, color: colors.primary),
            ),
          ),
      ],
    );
  }
}

class _CalendarDisplayEntry {
  final DateTime? date;
  final DateTime? endDate;
  final List<DateTime> groupedDays;
  final String title;
  final String eventType;
  final bool isHoliday;
  final bool isExamDay;
  final bool isInstructional;

  const _CalendarDisplayEntry({
    required this.date,
    this.endDate,
    this.groupedDays = const [],
    required this.title,
    required this.eventType,
    required this.isHoliday,
    required this.isExamDay,
    required this.isInstructional,
  });
}
