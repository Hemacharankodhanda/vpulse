import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:home_widget/home_widget.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:workmanager/workmanager.dart';
import '../../../features/timetable/model/timetable_class.dart';

const String _kTimetableSnapshotKey = 'native_widget_timetable_v1';
const String _kPeriodicTaskName = 'vitap_pulse_widget_refresh';
const String _kAndroidProviderName = 'TimetableWidgetProvider';

@pragma('vm:entry-point')
void timetableWidgetWorkmanagerCallback() {
  Workmanager().executeTask((task, inputData) async {
    await TimetableWidgetService.refreshFromPrefs();
    return true;
  });
}

abstract final class TimetableWidgetService {
  static bool _workmanagerInitialized = false;

  static bool get _isAndroid =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  static Future<void> initBackgroundRefresh() async {
    if (!_isAndroid || _workmanagerInitialized) return;
    _workmanagerInitialized = true;
    try {
      await Workmanager().initialize(timetableWidgetWorkmanagerCallback);
      await Workmanager().registerPeriodicTask(
        _kPeriodicTaskName,
        _kPeriodicTaskName,
        frequency: const Duration(minutes: 15),
        existingWorkPolicy: ExistingPeriodicWorkPolicy.keep,
      );
    } catch (_) {
      // Safe no-op in headless/test environments.
    }
  }

  static Future<void> syncTimetable(
    Map<String, List<TimetableClass>> timetable,
  ) async {
    if (!_isAndroid) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final encoded = jsonEncode({
        for (final entry in timetable.entries)
          entry.key: entry.value.map((c) => c.toJson()).toList(),
      });
      await prefs.setString(_kTimetableSnapshotKey, encoded);
      await _pushWidgetData(timetable, DateTime.now());
    } catch (_) {
      // Safe no-op if platform channels are unavailable.
    }
  }

  static Future<void> refreshFromPrefs() async {
    if (!_isAndroid) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_kTimetableSnapshotKey);
      if (raw == null || raw.isEmpty) return;
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      final timetable = <String, List<TimetableClass>>{
        for (final entry in decoded.entries)
          entry.key: (entry.value as List<dynamic>)
              .map(
                (item) => TimetableClass.fromJson(
                  item as Map<String, dynamic>,
                  day: entry.key,
                ),
              )
              .toList(),
      };
      await _pushWidgetData(timetable, DateTime.now());
    } catch (_) {}
  }

  static Future<void> _pushWidgetData(
    Map<String, List<TimetableClass>> timetable,
    DateTime now,
  ) async {
    final summary = _computeSummary(timetable, now);
    await HomeWidget.saveWidgetData<String>('widget_status', summary.status);
    await HomeWidget.saveWidgetData<String>('widget_course', summary.course);
    await HomeWidget.saveWidgetData<String>('widget_room', summary.room);
    await HomeWidget.saveWidgetData<String>('widget_time', summary.time);
    await HomeWidget.updateWidget(androidName: _kAndroidProviderName);
  }

  static _WidgetSummary _computeSummary(
    Map<String, List<TimetableClass>> timetable,
    DateTime now,
  ) {
    const weekdays = <String>[
      'MON',
      'TUE',
      'WED',
      'THU',
      'FRI',
      'SAT',
      'SUN',
    ];
    final todayKey = weekdays[now.weekday - 1];
    final todayClasses = _sortedClasses(timetable[todayKey] ?? const []);
    final nowMinutes = now.hour * 60 + now.minute;

    for (final c in todayClasses) {
      if (c.isOngoingAt(now, todayKey)) {
        final left = (c.endMinutes - nowMinutes).clamp(1, 300);
        return _WidgetSummary(
          status: 'IN CLASS',
          course: c.courseName,
          room: _formatRoom(c),
          time: '${c.startTime} - ${c.endTime} · Ends in $left min',
        );
      }
    }

    for (final c in todayClasses) {
      final startMin = c.startMinutes;
      if (startMin > nowMinutes) {
        final diff = startMin - nowMinutes;
        final countdown = diff >= 60
            ? 'In ${diff ~/ 60}h ${diff % 60}m'
            : 'In $diff min';
        return _WidgetSummary(
          status: 'UP NEXT',
          course: c.courseName,
          room: _formatRoom(c),
          time: '${c.startTime} · $countdown',
        );
      }
    }

    for (int offset = 1; offset <= 7; offset++) {
      final nextDate = now.add(Duration(days: offset));
      final key = weekdays[nextDate.weekday - 1];
      final list = _sortedClasses(timetable[key] ?? const []);
      if (list.isNotEmpty) {
        final first = list.first;
        final dayLabel = offset == 1 ? 'Tomorrow' : _titleCase(key);
        return _WidgetSummary(
          status: 'NEXT CLASS',
          course: first.courseName,
          room: _formatRoom(first),
          time: '$dayLabel · ${first.startTime}',
        );
      }
    }

    return const _WidgetSummary(
      status: 'TIMETABLE',
      course: 'No upcoming classes',
      room: '',
      time: 'Enjoy your break',
    );
  }

  static List<TimetableClass> _sortedClasses(List<TimetableClass> source) {
    final copy = List<TimetableClass>.from(source);
    copy.sort((a, b) => a.startMinutes.compareTo(b.startMinutes));
    return copy;
  }

  static String _formatRoom(TimetableClass c) {
    if (c.block.isNotEmpty && c.roomNo.isNotEmpty) {
      return '${c.block} · ${c.roomNo}';
    }
    return c.venue;
  }

  static String _titleCase(String dayKey) {
    if (dayKey.isEmpty) return dayKey;
    return dayKey[0].toUpperCase() + dayKey.substring(1).toLowerCase();
  }
}

class _WidgetSummary {
  final String status;
  final String course;
  final String room;
  final String time;

  const _WidgetSummary({
    required this.status,
    required this.course,
    required this.room,
    required this.time,
  });
}
