import 'dart:io';
import 'package:device_calendar_plus/device_calendar_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import '../model/timetable_class.dart';

/// Service for synchronizing weekly timetable classes with:
/// 1. Native device calendar (Google Calendar / Apple Calendar) via `device_calendar_plus`.
/// 2. Universal RFC 5545 `.ics` (iCalendar) file export and sharing via `share_plus`.
class TimetableCalendarService {
  final DeviceCalendar _deviceCalendar;

  TimetableCalendarService({DeviceCalendar? deviceCalendar})
      : _deviceCalendar = deviceCalendar ?? DeviceCalendar.instance;

  /// Check whether the app currently holds permission to write to device calendars.
  Future<bool> hasCalendarPermission() async {
    try {
      final status = await _deviceCalendar.hasPermissions();
      return status == CalendarPermissionStatus.granted ||
          status == CalendarPermissionStatus.writeOnly;
    } catch (_) {
      return false;
    }
  }

  /// Requests calendar access from the operating system.
  Future<bool> requestCalendarPermission() async {
    try {
      final status = await _deviceCalendar.requestPermissions(
        level: CalendarAccessLevel.full,
      );
      return status == CalendarPermissionStatus.granted ||
          status == CalendarPermissionStatus.writeOnly;
    } catch (_) {
      return false;
    }
  }

  /// Lists all writable calendars on the device (e.g. Google Calendar accounts, local calendars).
  Future<List<Calendar>> getWritableCalendars() async {
    try {
      final hasPerm = await hasCalendarPermission();
      if (!hasPerm) {
        final granted = await requestCalendarPermission();
        if (!granted) return [];
      }
      final calendars = await _deviceCalendar.listCalendars();
      return calendars.where((c) => !c.readOnly).toList();
    } catch (e) {
      debugPrint('Failed to list device calendars: $e');
      return [];
    }
  }

  /// Syncs weekly classes to a device calendar (Google Calendar) for the specified date range.
  ///
  /// Returns the number of class series successfully added.
  Future<int> syncToDeviceCalendar({
    required Map<String, List<TimetableClass>> weeklyClasses,
    required DateTime rangeStart,
    required DateTime rangeEnd,
    String? calendarId,
    bool addAlarm = true,
  }) async {
    int syncedCount = 0;
    final isMultiWeek = rangeEnd.difference(rangeStart).inDays >= 7;

    for (final entry in weeklyClasses.entries) {
      final dayName = entry.key;
      final classes = entry.value;
      final weekday = dayNameToWeekday(dayName);
      if (weekday == null) continue;

      for (final classItem in classes) {
        if (classItem.startTime.isEmpty) continue;

        final firstOccurrence = getFirstOccurrence(
          targetWeekday: weekday,
          rangeStart: rangeStart,
          rangeEnd: rangeEnd,
          timeStr: classItem.startTime,
        );

        if (firstOccurrence == null) continue;

        final classEnd = getClassEndTime(firstOccurrence, classItem.endTime);

        try {
          await _deviceCalendar.createEvent(
            calendarId: calendarId,
            title: '${classItem.courseName} (${classItem.courseCode})',
            description:
                'Slot: ${classItem.slot}\nFaculty: ${classItem.faculty}\nType: ${classItem.courseType}',
            location: classItem.venue.isNotEmpty ? classItem.venue : 'VIT-AP Campus',
            startDate: firstOccurrence,
            endDate: classEnd,
            reminders: addAlarm ? [const Duration(minutes: 10)] : null,
            recurrenceRule: isMultiWeek
                ? WeeklyRecurrence(
                    interval: 1,
                    end: UntilEnd(
                      DateTime(
                        rangeEnd.year,
                        rangeEnd.month,
                        rangeEnd.day,
                        23,
                        59,
                        59,
                      ).toUtc(),
                    ),
                  )
                : null,
          );
          syncedCount++;
        } catch (e) {
          debugPrint('Failed to create event for ${classItem.courseCode}: $e');
        }
      }
    }

    return syncedCount;
  }

  /// Builds the full iCalendar file content string.
  String buildIcsString({
    required Map<String, List<TimetableClass>> weeklyClasses,
    required DateTime rangeStart,
    required DateTime rangeEnd,
    bool addAlarm = true,
  }) {
    final buffer = StringBuffer();
    final isMultiWeek = rangeEnd.difference(rangeStart).inDays >= 7;
    final nowUtc = _formatIcsUtc(DateTime.now());

    buffer.writeln('BEGIN:VCALENDAR');
    buffer.writeln('VERSION:2.0');
    buffer.writeln('PRODID:-//VIT-AP Pulse//Timetable Schedule//EN');
    buffer.writeln('CALSCALE:GREGORIAN');
    buffer.writeln('METHOD:PUBLISH');
    buffer.writeln('X-WR-CALNAME:VIT-AP Timetable');
    buffer.writeln('X-WR-TIMEZONE:Asia/Kolkata');

    for (final entry in weeklyClasses.entries) {
      final dayName = entry.key;
      final classes = entry.value;
      final weekday = dayNameToWeekday(dayName);
      if (weekday == null) continue;

      for (final classItem in classes) {
        if (classItem.startTime.isEmpty) continue;

        final firstOccurrence = getFirstOccurrence(
          targetWeekday: weekday,
          rangeStart: rangeStart,
          rangeEnd: rangeEnd,
          timeStr: classItem.startTime,
        );

        if (firstOccurrence == null) continue;

        final classEnd = getClassEndTime(firstOccurrence, classItem.endTime);
        final uid =
            'pulse-${classItem.courseCode}-${classItem.slot}-${firstOccurrence.millisecondsSinceEpoch}@vitappulse.internal';

        buffer.writeln('BEGIN:VEVENT');
        buffer.writeln('UID:$uid');
        buffer.writeln('DTSTAMP:$nowUtc');
        buffer.writeln('DTSTART:${_formatIcsUtc(firstOccurrence)}');
        buffer.writeln('DTEND:${_formatIcsUtc(classEnd)}');

        if (isMultiWeek) {
          final untilUtc = _formatIcsUtc(
            DateTime(rangeEnd.year, rangeEnd.month, rangeEnd.day, 23, 59, 59),
          );
          buffer.writeln('RRULE:FREQ=WEEKLY;UNTIL=$untilUtc');
        }

        buffer.writeln('SUMMARY:${_escapeIcs(classItem.courseName)} (${_escapeIcs(classItem.courseCode)})');
        if (classItem.venue.isNotEmpty) {
          buffer.writeln('LOCATION:${_escapeIcs(classItem.venue)}');
        }
        buffer.writeln(
          'DESCRIPTION:Slot: ${_escapeIcs(classItem.slot)}\\nFaculty: ${_escapeIcs(classItem.faculty)}\\nType: ${_escapeIcs(classItem.courseType)}',
        );
        buffer.writeln('STATUS:CONFIRMED');

        if (addAlarm) {
          buffer.writeln('BEGIN:VALARM');
          buffer.writeln('TRIGGER:-PT10M');
          buffer.writeln('ACTION:DISPLAY');
          buffer.writeln('DESCRIPTION:Class in 10 minutes');
          buffer.writeln('END:VALARM');
        }

        buffer.writeln('END:VEVENT');
      }
    }

    buffer.writeln('END:VCALENDAR');
    return buffer.toString();
  }

  /// Exports the timetable as an `.ics` file and opens the system Share sheet.
  ///
  /// This lets the student open the file directly in Google Calendar, Apple Calendar,
  /// or save to Files / Drive without requiring device calendar permissions.
  Future<void> exportAndShareIcs({
    required Map<String, List<TimetableClass>> weeklyClasses,
    required DateTime rangeStart,
    required DateTime rangeEnd,
    bool addAlarm = true,
  }) async {
    final icsContent = buildIcsString(
      weeklyClasses: weeklyClasses,
      rangeStart: rangeStart,
      rangeEnd: rangeEnd,
      addAlarm: addAlarm,
    );

    final tempDir = await getTemporaryDirectory();
    final file = File('${tempDir.path}/vitap_timetable.ics');
    await file.writeAsString(icsContent);

    await SharePlus.instance.share(
      ShareParams(
        files: [
          XFile(
            file.path,
            mimeType: 'text/calendar',
            name: 'vitap_timetable.ics',
          ),
        ],
        subject: 'VIT-AP Timetable Calendar',
        text: 'VIT-AP Timetable schedule for Google Calendar / Apple Calendar',
      ),
    );
  }

  // --- Utility Helpers ---

  static int? dayNameToWeekday(String dayName) {
    switch (dayName.trim().toLowerCase()) {
      case 'monday':
        return DateTime.monday;
      case 'tuesday':
        return DateTime.tuesday;
      case 'wednesday':
        return DateTime.wednesday;
      case 'thursday':
        return DateTime.thursday;
      case 'friday':
        return DateTime.friday;
      case 'saturday':
        return DateTime.saturday;
      case 'sunday':
        return DateTime.sunday;
      default:
        return null;
    }
  }

  static DateTime? getFirstOccurrence({
    required int targetWeekday,
    required DateTime rangeStart,
    required DateTime rangeEnd,
    required String timeStr,
  }) {
    int diff = (targetWeekday - rangeStart.weekday) % 7;
    if (diff < 0) diff += 7;
    final firstDate = rangeStart.add(Duration(days: diff));
    if (firstDate.isAfter(rangeEnd)) return null;

    final parts = timeStr.split(':');
    final hour = parts.isNotEmpty ? int.tryParse(parts[0]) ?? 0 : 0;
    final minute = parts.length > 1 ? int.tryParse(parts[1]) ?? 0 : 0;

    return DateTime(firstDate.year, firstDate.month, firstDate.day, hour, minute);
  }

  static DateTime getClassEndTime(DateTime start, String endTimeStr) {
    final parts = endTimeStr.split(':');
    final hour = parts.isNotEmpty ? int.tryParse(parts[0]) ?? start.hour : start.hour;
    final minute = parts.length > 1 ? int.tryParse(parts[1]) ?? start.minute : start.minute;
    final end = DateTime(start.year, start.month, start.day, hour, minute);
    if (end.isBefore(start) || end.isAtSameMomentAs(start)) {
      return start.add(const Duration(minutes: 50));
    }
    return end;
  }

  static String _formatIcsUtc(DateTime dt) {
    final utc = dt.toUtc();
    final year = utc.year.toString().padLeft(4, '0');
    final month = utc.month.toString().padLeft(2, '0');
    final day = utc.day.toString().padLeft(2, '0');
    final hour = utc.hour.toString().padLeft(2, '0');
    final minute = utc.minute.toString().padLeft(2, '0');
    final second = utc.second.toString().padLeft(2, '0');
    return '$year$month${day}T$hour$minute${second}Z';
  }

  static String _escapeIcs(String text) {
    return text
        .replaceAll(r'\', r'\\')
        .replaceAll(';', r'\;')
        .replaceAll(',', r'\,')
        .replaceAll('\n', r'\n');
  }
}
