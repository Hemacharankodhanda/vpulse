import 'package:flutter/foundation.dart';

@immutable
class TimetableClass {
  final String day;
  final String startTime;
  final String endTime;
  final String courseName;
  final String slot;
  final String venue;
  final String faculty;
  final String courseCode;
  final String courseType;

  const TimetableClass({
    required this.day,
    required this.startTime,
    required this.endTime,
    required this.courseName,
    required this.slot,
    required this.venue,
    required this.faculty,
    required this.courseCode,
    required this.courseType,
  });

  factory TimetableClass.fromJson(Map<String, dynamic> json, {String day = ''}) {
    return TimetableClass(
      day: day.isNotEmpty ? day : (json['day'] as String? ?? ''),
      startTime: (json['start_time'] as String?) ?? '',
      endTime: (json['end_time'] as String?) ?? '',
      courseName: (json['course_name'] as String?) ?? '',
      slot: (json['slot'] as String?) ?? '',
      venue: (json['venue'] as String?) ?? '',
      faculty: (json['faculty'] as String?) ?? '',
      courseCode: (json['course_code'] as String?) ?? '',
      courseType: (json['course_type'] as String?) ?? '',
    );
  }

  Map<String, dynamic> toJson() => {
        'day': day,
        'start_time': startTime,
        'end_time': endTime,
        'course_name': courseName,
        'slot': slot,
        'venue': venue,
        'faculty': faculty,
        'course_code': courseCode,
        'course_type': courseType,
      };

  bool get isLab => courseType.toLowerCase().contains('lab');

  /// Helper to convert "HH:mm" to minutes from midnight
  int _toMinutes(String time) {
    final parts = time.split(':');
    if (parts.length != 2) return 0;
    final h = int.tryParse(parts[0]) ?? 0;
    final m = int.tryParse(parts[1]) ?? 0;
    return h * 60 + m;
  }

  int get startMinutes => _toMinutes(startTime);
  int get endMinutes => _toMinutes(endTime);
  int get durationMinutes => endMinutes > startMinutes ? endMinutes - startMinutes : 50;

  bool isOngoingAt(DateTime time, String currentDay) {
    if (day.toLowerCase() != currentDay.toLowerCase()) return false;
    final currentMinutes = time.hour * 60 + time.minute;
    return currentMinutes >= startMinutes && currentMinutes < endMinutes;
  }

  bool isUpcomingAt(DateTime time, String currentDay) {
    if (day.toLowerCase() != currentDay.toLowerCase()) return false;
    final currentMinutes = time.hour * 60 + time.minute;
    return currentMinutes < startMinutes;
  }

  double progress(DateTime time) {
    final currentMinutes = time.hour * 60 + time.minute;
    if (currentMinutes <= startMinutes) return 0.0;
    if (currentMinutes >= endMinutes) return 1.0;
    final total = endMinutes - startMinutes;
    if (total <= 0) return 1.0;
    return (currentMinutes - startMinutes) / total;
  }
}
