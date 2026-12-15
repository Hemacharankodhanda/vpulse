import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import '../../../features/timetable/model/timetable_class.dart';

abstract final class OngoingClassNotificationService {
  static const int _notificationId = 7101;
  static const String _channelId = 'ongoing_class_channel';
  static const String _channelName = 'Current Class';
  static const String _channelDesc =
      'Shows live progress for your currently ongoing class.';

  static final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  static bool _initialized = false;
  static bool _permissionRequested = false;
  static Timer? _timer;
  static Map<String, List<TimetableClass>> _latestTimetable = const {};

  static bool get _isAndroid =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  static Future<void> _ensureInitialized() async {
    if (!_isAndroid || _initialized) return;
    _initialized = true;
    try {
      const androidSettings =
          AndroidInitializationSettings('@mipmap/ic_launcher');
      const initSettings = InitializationSettings(android: androidSettings);
      await _plugin.initialize(initSettings);
    } catch (_) {
      _initialized = false;
    }
  }

  static Future<void> requestPermissionIfNeeded() async {
    if (!_isAndroid || _permissionRequested) return;
    _permissionRequested = true;
    await _ensureInitialized();
    try {
      final androidImpl = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      await androidImpl?.requestNotificationsPermission();
    } catch (_) {}
  }

  static void updateTimetable(Map<String, List<TimetableClass>> timetable) {
    if (!_isAndroid) return;
    _latestTimetable = timetable;
    unawaited(_syncNow());
    _timer ??= Timer.periodic(
      const Duration(minutes: 1),
      (_) => unawaited(_syncNow()),
    );
  }

  static void dispose() {
    _timer?.cancel();
    _timer = null;
  }

  static Future<void> _syncNow() async {
    if (!_isAndroid) return;
    await _ensureInitialized();
    if (!_initialized) return;

    const weekdays = <String>[
      'MON',
      'TUE',
      'WED',
      'THU',
      'FRI',
      'SAT',
      'SUN',
    ];
    final now = DateTime.now();
    final todayKey = weekdays[now.weekday - 1];
    final todayClasses = _latestTimetable[todayKey] ?? const [];

    TimetableClass? ongoing;
    for (final c in todayClasses) {
      if (c.isOngoingAt(now, todayKey)) {
        ongoing = c;
        break;
      }
    }

    if (ongoing == null) {
      try {
        await _plugin.cancel(_notificationId);
      } catch (_) {}
      return;
    }

    await requestPermissionIfNeeded();

    final nowMin = now.hour * 60 + now.minute;
    final minsLeft = (ongoing.endMinutes - nowMin).clamp(1, 300);
    final progressPct = (ongoing.progress(now) * 100).round().clamp(0, 100);
    final room = ongoing.block.isNotEmpty && ongoing.roomNo.isNotEmpty
        ? '${ongoing.block} · ${ongoing.roomNo}'
        : ongoing.venue;

    final body = room.isNotEmpty
        ? '$room · Ends in $minsLeft min'
        : 'Ends in $minsLeft min';

    final details = NotificationDetails(
      android: AndroidNotificationDetails(
        _channelId,
        _channelName,
        channelDescription: _channelDesc,
        importance: Importance.low,
        priority: Priority.low,
        ongoing: true,
        autoCancel: false,
        onlyAlertOnce: true,
        silent: true,
        showProgress: true,
        maxProgress: 100,
        progress: progressPct,
        category: AndroidNotificationCategory.progress,
      ),
    );

    try {
      await _plugin.show(
        _notificationId,
        ongoing.courseName,
        body,
        details,
      );
    } catch (_) {}
  }
}
