import 'dart:async';
import 'package:device_calendar_plus/device_calendar_plus.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../../core/common/widgets/liquid_glass.dart';
import '../../../../core/common/widgets/pixel_loading.dart';
import '../../../../core/common/widgets/pressable_scale.dart';
import '../../../../core/common/widgets/rounded_pill.dart';
import '../../../../core/providers/core_providers.dart';
import '../../../../core/theme/radii.dart';
import '../../../../core/theme/spacing.dart';
import '../../../../core/theme/status_colors.dart';
import '../../../../core/theme/tokens.dart';
import '../../model/timetable_class.dart';
import '../../viewmodel/timetable_viewmodel.dart';

const String kPrefLastCalendarSyncMs = 'last_calendar_sync_ms';

enum CalendarSyncMode {
  directSync,
  exportIcs,
}

enum DateRangePreset {
  thisWeek,
  next30Days,
  semester,
  custom,
}

/// Google Pixel Material You Bottom Sheet for syncing timetable to Google/device calendar.
class CalendarSyncSheet extends ConsumerStatefulWidget {
  final Map<String, List<TimetableClass>> weeklyClasses;

  const CalendarSyncSheet({
    super.key,
    required this.weeklyClasses,
  });

  static Future<void> show(
    BuildContext context, {
    required Map<String, List<TimetableClass>> weeklyClasses,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => CalendarSyncSheet(weeklyClasses: weeklyClasses),
    );
  }

  @override
  ConsumerState<CalendarSyncSheet> createState() => _CalendarSyncSheetState();
}

class _CalendarSyncSheetState extends ConsumerState<CalendarSyncSheet> {
  late DateTime _rangeStart;
  late DateTime _rangeEnd;
  DateRangePreset _selectedPreset = DateRangePreset.semester;
  CalendarSyncMode _syncMode = CalendarSyncMode.directSync;

  bool _addAlarm = true;
  bool _isLoading = false;
  String? _statusMessage;
  bool _isSuccess = false;

  List<Calendar> _availableCalendars = [];
  Calendar? _selectedCalendar;

  @override
  void initState() {
    super.initState();
    _applyPreset(DateRangePreset.semester);
    unawaited(_loadCalendars());
  }

  void _applyPreset(DateRangePreset preset) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    setState(() {
      _selectedPreset = preset;
      switch (preset) {
        case DateRangePreset.thisWeek:
          final monday = today.subtract(Duration(days: today.weekday - 1));
          _rangeStart = monday;
          _rangeEnd = monday.add(const Duration(days: 6));
          break;
        case DateRangePreset.next30Days:
          _rangeStart = today;
          _rangeEnd = today.add(const Duration(days: 30));
          break;
        case DateRangePreset.semester:
          _rangeStart = today;
          if (today.month >= 6 && today.month <= 11) {
            _rangeEnd = DateTime(today.year, 11, 30);
          } else {
            final targetYear = today.month == 12 ? today.year + 1 : today.year;
            _rangeEnd = DateTime(targetYear, 5, 31);
          }
          if (_rangeEnd.isBefore(_rangeStart)) {
            _rangeEnd = _rangeStart.add(const Duration(days: 120));
          }
          break;
        case DateRangePreset.custom:
          break;
      }
    });
  }

  Future<void> _pickCustomRange() async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    final picked = await showDateRangePicker(
      context: context,
      firstDate: today.subtract(const Duration(days: 30)),
      lastDate: today.add(const Duration(days: 365)),
      initialDateRange: DateTimeRange(start: _rangeStart, end: _rangeEnd),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context),
          child: child!,
        );
      },
    );

    if (picked != null) {
      setState(() {
        _selectedPreset = DateRangePreset.custom;
        _rangeStart = picked.start;
        _rangeEnd = picked.end;
      });
    }
  }

  Future<void> _loadCalendars() async {
    final service = ref.read(timetableCalendarServiceProvider);
    final calendars = await service.getWritableCalendars();
    if (mounted) {
      setState(() {
        _availableCalendars = calendars;
        if (calendars.isNotEmpty) {
          _selectedCalendar = calendars.firstWhere(
            (c) =>
                (c.accountType?.toLowerCase().contains('google') ?? false) ||
                (c.accountName?.toLowerCase().contains('@gmail.com') ?? false) ||
                c.isPrimary,
            orElse: () => calendars.first,
          );
        }
      });
    }
  }

  Future<void> _executeSync() async {
    await HapticFeedback.mediumImpact();
    setState(() {
      _isLoading = true;
      _statusMessage = null;
      _isSuccess = false;
    });

    final service = ref.read(timetableCalendarServiceProvider);

    try {
      if (_syncMode == CalendarSyncMode.directSync) {
        final count = await service.syncToDeviceCalendar(
          weeklyClasses: widget.weeklyClasses,
          rangeStart: _rangeStart,
          rangeEnd: _rangeEnd,
          calendarId: _selectedCalendar?.id,
          addAlarm: _addAlarm,
        );

        if (mounted) {
          try {
            await ref
                .read(sharedPreferencesProvider)
                .setInt(kPrefLastCalendarSyncMs, DateTime.now().millisecondsSinceEpoch);
          } catch (_) {}
          setState(() {
            _isLoading = false;
            _isSuccess = true;
            final targetName = _selectedCalendar?.name ?? 'Google Calendar';
            _statusMessage =
                'Synced $count class series to "$targetName" until ${DateFormat('dd MMM yyyy').format(_rangeEnd)}.';
          });
        }
      } else {
        await service.exportAndShareIcs(
          weeklyClasses: widget.weeklyClasses,
          rangeStart: _rangeStart,
          rangeEnd: _rangeEnd,
          addAlarm: _addAlarm,
        );

        if (mounted) {
          setState(() {
            _isLoading = false;
            _isSuccess = true;
            _statusMessage = 'Exported .ics calendar successfully!';
          });
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _isSuccess = false;
          _statusMessage = 'Sync error: $e';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final dateFormat = DateFormat('dd MMM yyyy');
    final totalDays = _rangeEnd.difference(_rangeStart).inDays + 1;
    final colors = context.colors;
    final status = context.statusColors;

    int totalWeeklySlots = 0;
    for (final list in widget.weeklyClasses.values) {
      totalWeeklySlots += list.where((c) => c.startTime.isNotEmpty).length;
    }

    return LiquidGlassSheet(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.gutter,
        8,
        AppSpacing.gutter,
        MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: SingleChildScrollView(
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
                    const RoundedEyebrow('GOOGLE CALENDAR SYNC'),
                    const SizedBox(height: 6),
                    Text(
                      'Sync Timetable',
                      style: context.pageTitle.copyWith(fontSize: 22),
                    ),
                  ],
                ),
                RoundedIconButton(
                  icon: Icons.close_rounded,
                  onTap: () => Navigator.of(context).pop(),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              'Add your daily class schedule directly to Google Calendar or device calendar.',
              style: context.secondary,
            ),
            const SizedBox(height: 20),

            const RoundedEyebrow('TIME PERIOD'),
            const SizedBox(height: 10),

            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              child: Row(
                children: [
                  _buildPresetPill('This Week', DateRangePreset.thisWeek),
                  const SizedBox(width: 8),
                  _buildPresetPill('Next 30 Days', DateRangePreset.next30Days),
                  const SizedBox(width: 8),
                  _buildPresetPill('Semester', DateRangePreset.semester),
                  const SizedBox(width: 8),
                  _buildPresetPill(
                    'Custom Range...',
                    DateRangePreset.custom,
                    onTap: _pickCustomRange,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),

            PressableScale(
              onTap: _pickCustomRange,
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: context.surfaceWellColor,
                  borderRadius: AppRadii.cardBorder,
                ),
                child: Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: colors.primaryContainer,
                        borderRadius: AppRadii.innerBorder,
                      ),
                      child: Icon(
                        Icons.date_range_rounded,
                        size: 20,
                        color: colors.onPrimaryContainer,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${dateFormat.format(_rangeStart)} – ${dateFormat.format(_rangeEnd)}',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: context.textPrimaryColor,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '$totalDays days · $totalWeeklySlots weekly classes scheduled',
                            style: context.meta,
                          ),
                        ],
                      ),
                    ),
                    Icon(
                      Icons.edit_calendar_outlined,
                      size: 18,
                      color: colors.primary,
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 20),

            const RoundedEyebrow('DESTINATION'),
            const SizedBox(height: 10),

            Row(
              children: [
                Expanded(
                  child: _buildModeCard(
                    title: 'Google / Device',
                    subtitle: 'Direct in-app sync',
                    icon: Icons.sync_rounded,
                    mode: CalendarSyncMode.directSync,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _buildModeCard(
                    title: 'Export .ics',
                    subtitle: 'Universal file import',
                    icon: Icons.share_rounded,
                    mode: CalendarSyncMode.exportIcs,
                  ),
                ),
              ],
            ),

            if (_syncMode == CalendarSyncMode.directSync &&
                _availableCalendars.isNotEmpty) ...[
              const SizedBox(height: 12),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                decoration: BoxDecoration(
                  color: context.surfaceWellColor,
                  borderRadius: AppRadii.cardBorder,
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.calendar_month_outlined,
                      size: 18,
                      color: colors.primary,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: DropdownButtonHideUnderline(
                        child: DropdownButton<Calendar>(
                          isExpanded: true,
                          value: _selectedCalendar,
                          dropdownColor: context.surfaceColor,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                            color: context.textPrimaryColor,
                          ),
                          items: _availableCalendars.map((cal) {
                            final subtitle = cal.accountName != null
                                ? ' (${cal.accountName})'
                                : '';
                            return DropdownMenuItem<Calendar>(
                              value: cal,
                              child: Text(
                                '${cal.name}$subtitle',
                                overflow: TextOverflow.ellipsis,
                              ),
                            );
                          }).toList(),
                          onChanged: (cal) {
                            if (cal != null) {
                              setState(() => _selectedCalendar = cal);
                            }
                          },
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],

            const SizedBox(height: 12),

            PressableScale(
              onTap: () => setState(() => _addAlarm = !_addAlarm),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                decoration: BoxDecoration(
                  color: context.surfaceWellColor,
                  borderRadius: AppRadii.cardBorder,
                ),
                child: Row(
                  children: [
                    Icon(
                      _addAlarm
                          ? Icons.notifications_active_rounded
                          : Icons.notifications_off_outlined,
                      size: 18,
                      color: _addAlarm
                          ? colors.primary
                          : context.textSecondaryColor,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        '10-minute class reminder',
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w500,
                          color: context.textPrimaryColor,
                        ),
                      ),
                    ),
                    Switch(
                      value: _addAlarm,
                      onChanged: (val) => setState(() => _addAlarm = val),
                    ),
                  ],
                ),
              ),
            ),

            if (_statusMessage != null) ...[
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: _isSuccess
                      ? status.healthyContainer
                      : status.destructiveContainer,
                  borderRadius: AppRadii.cardBorder,
                ),
                child: Row(
                  children: [
                    Icon(
                      _isSuccess
                          ? Icons.check_circle_rounded
                          : Icons.info_outline_rounded,
                      size: 18,
                      color: _isSuccess
                          ? status.onHealthyContainer
                          : status.onDestructiveContainer,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        _statusMessage!,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: _isSuccess
                              ? status.onHealthyContainer
                              : status.onDestructiveContainer,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],

            const SizedBox(height: 20),

            PressableScale(
              onTap: _isLoading ? null : _executeSync,
              child: Container(
                width: double.infinity,
                height: 50,
                decoration: BoxDecoration(
                  color: colors.primary,
                  borderRadius: AppRadii.pillBorder,
                ),
                child: Center(
                  child: _isLoading
                      ? PixelLoadingIndicator(
                          size: 22,
                          color: colors.onPrimary,
                        )
                      : Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              _syncMode == CalendarSyncMode.directSync
                                  ? Icons.calendar_today_rounded
                                  : Icons.share_rounded,
                              size: 18,
                              color: colors.onPrimary,
                            ),
                            const SizedBox(width: 8),
                            Flexible(
                              child: Text(
                                _syncMode == CalendarSyncMode.directSync
                                    ? 'Sync to Google Calendar'
                                    : 'Export & Open Calendar',
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  color: colors.onPrimary,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPresetPill(
    String label,
    DateRangePreset preset, {
    VoidCallback? onTap,
  }) {
    final isSelected = _selectedPreset == preset;
    return RoundedFilterChip(
      label: label,
      isSelected: isSelected,
      onTap: () {
        if (onTap != null) {
          onTap();
        } else {
          _applyPreset(preset);
        }
      },
    );
  }

  Widget _buildModeCard({
    required String title,
    required String subtitle,
    required IconData icon,
    required CalendarSyncMode mode,
  }) {
    final isSelected = _syncMode == mode;
    final colors = context.colors;

    return PressableScale(
      onTap: () => setState(() => _syncMode = mode),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color:
              isSelected ? colors.primaryContainer : context.surfaceWellColor,
          borderRadius: AppRadii.cardBorder,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Icon(
                  icon,
                  size: 20,
                  color: isSelected
                      ? colors.onPrimaryContainer
                      : context.textSecondaryColor,
                ),
                if (isSelected)
                  Icon(
                    Icons.check_circle_rounded,
                    size: 17,
                    color: colors.primary,
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              title,
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
                color: isSelected
                    ? colors.onPrimaryContainer
                    : context.textPrimaryColor,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              subtitle,
              style: context.meta.copyWith(
                color: isSelected
                    ? colors.onPrimaryContainer.withValues(alpha: 0.8)
                    : context.textMetaColor,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
