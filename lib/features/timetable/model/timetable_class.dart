import 'package:flutter/foundation.dart';

@immutable
class TimetableCourse {
  final String courseCode;
  final String name;
  final String courseType;
  final String credits;

  const TimetableCourse({
    required this.courseCode,
    required this.name,
    required this.courseType,
    this.credits = '',
  });

  factory TimetableCourse.fromJson(Map<String, dynamic> json) {
    return TimetableCourse(
      courseCode: (json['course_code'] as String?) ?? '',
      name: (json['name'] as String?) ?? '',
      courseType: (json['course_type'] as String?) ?? '',
      credits: (json['credits'] as String?) ?? '',
    );
  }

  Map<String, dynamic> toJson() => {
        'course_code': courseCode,
        'name': name,
        'course_type': courseType,
        'credits': credits,
      };
}

@immutable
class TimetableClass {
  final String day;
  final String startTime;
  final String endTime;
  final String courseName;
  final String slot;
  final String venue;
  final String roomNo;
  final String block;
  final String faculty;
  final String courseCode;
  final String courseType;
  final String credits;
  final String kind;

  const TimetableClass({
    required this.day,
    required this.startTime,
    required this.endTime,
    required this.courseName,
    required this.slot,
    required this.venue,
    this.roomNo = '',
    this.block = '',
    required this.faculty,
    required this.courseCode,
    required this.courseType,
    this.credits = '',
    this.kind = 'Theory',
  });

  factory TimetableClass.fromJson(Map<String, dynamic> json, {String day = ''}) {
    final type = (json['course_type'] as String?) ?? '';
    final parsedKind = (json['kind'] as String?) ??
        (type.toLowerCase().contains('lab') ||
                type.toUpperCase() == 'ELA' ||
                type.toUpperCase() == 'LO'
            ? 'Lab'
            : 'Theory');
    return TimetableClass(
      day: day.isNotEmpty ? day : (json['day'] as String? ?? ''),
      startTime: (json['start_time'] as String?) ?? '',
      endTime: (json['end_time'] as String?) ?? '',
      courseName: (json['course_name'] as String?) ??
          (json['name'] as String?) ??
          '',
      slot: (json['slot'] as String?) ?? '',
      venue: (json['venue'] as String?) ?? '',
      roomNo: (json['room_no'] as String?) ?? '',
      block: (json['block'] as String?) ?? '',
      faculty: (json['faculty'] as String?) ?? '',
      courseCode: (json['course_code'] as String?) ?? '',
      courseType: type,
      credits: (json['credits'] as String?) ?? '',
      kind: parsedKind,
    );
  }

  Map<String, dynamic> toJson() => {
        'day': day,
        'start_time': startTime,
        'end_time': endTime,
        'course_name': courseName,
        'slot': slot,
        'venue': venue,
        if (roomNo.isNotEmpty) 'room_no': roomNo,
        if (block.isNotEmpty) 'block': block,
        'faculty': faculty,
        'course_code': courseCode,
        'course_type': courseType,
        if (credits.isNotEmpty) 'credits': credits,
        'kind': kind,
      };

  bool get isLab =>
      kind.toLowerCase() == 'lab' ||
      courseType.toLowerCase().contains('lab') ||
      courseType.toUpperCase() == 'ELA' ||
      courseType.toUpperCase() == 'LO';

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
