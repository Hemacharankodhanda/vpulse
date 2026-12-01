import 'package:flutter/foundation.dart';

@immutable
class AttendanceItem {
  final String classNumber;
  final String courseCode;
  final String courseName;
  final String courseType;
  final String courseTypeCode;
  final String courseSlot;
  final String faculty;
  final int attendedClasses;
  final int totalClasses;
  final double attendancePercentage;
  final String debarStatus;
  final String courseId;

  const AttendanceItem({
    required this.classNumber,
    required this.courseCode,
    required this.courseName,
    required this.courseType,
    required this.courseTypeCode,
    required this.courseSlot,
    required this.faculty,
    required this.attendedClasses,
    required this.totalClasses,
    required this.attendancePercentage,
    required this.debarStatus,
    required this.courseId,
  });

  factory AttendanceItem.fromJson(Map<String, dynamic> json) {
    final attended = int.tryParse(json['attended_classes']?.toString() ?? '0') ?? 0;
    final total = int.tryParse(json['total_classes']?.toString() ?? '0') ?? 0;
    final pct = double.tryParse(json['attendance_percentage']?.toString() ?? '0') ??
        (total > 0 ? (attended / total * 100) : 0.0);

    return AttendanceItem(
      classNumber: (json['class_number'] as String?) ?? '',
      courseCode: (json['course_code'] as String?) ?? '',
      courseName: (json['course_name'] as String?) ?? '',
      courseType: (json['course_type'] as String?) ?? '',
      courseTypeCode: (json['course_type_code'] as String?) ?? '',
      courseSlot: (json['course_slot'] as String?) ?? '',
      faculty: (json['faculty'] as String?) ?? '',
      attendedClasses: attended,
      totalClasses: total,
      attendancePercentage: pct,
      debarStatus: (json['debar_status'] as String?) ?? 'Not Debarred',
      courseId: (json['course_id'] as String?) ?? '',
    );
  }

  Map<String, dynamic> toJson() => {
        'class_number': classNumber,
        'course_code': courseCode,
        'course_name': courseName,
        'course_type': courseType,
        'course_type_code': courseTypeCode,
        'course_slot': courseSlot,
        'faculty': faculty,
        'attended_classes': attendedClasses.toString(),
        'total_classes': totalClasses.toString(),
        'attendance_percentage': attendancePercentage.toStringAsFixed(0),
        'debar_status': debarStatus,
        'course_id': courseId,
      };

  bool get isLab {
    final type = courseType.toLowerCase();
    final code = courseTypeCode.toLowerCase();
    final slot = courseSlot.toUpperCase();
    return type.contains('lab') || code == 'lo' || code == 'ela' || slot.startsWith('L');
  }

  bool get isTheory {
    final type = courseType.toLowerCase();
    final code = courseTypeCode.toLowerCase();
    return type.contains('theory') || code == 'th' || code == 'eth' || (!isLab);
  }

  /// Calculates how many classes the student can skip while staying at or above target (default 75%).
  int marginToBunk({double target = 75.0}) {
    if (totalClasses == 0) return 0;
    final targetFrac = target / 100.0;
    final maxTotal = attendedClasses / targetFrac;
    final bunkable = (maxTotal - totalClasses).floor();
    return bunkable > 0 ? bunkable : 0;
  }

  /// Calculates how many consecutive classes the student must attend to reach target (default 75%).
  int classesNeededToReach({double target = 75.0}) {
    if (totalClasses == 0) return 0;
    final targetFrac = target / 100.0;
    if (attendancePercentage >= target) return 0;
    final numerator = targetFrac * totalClasses - attendedClasses;
    final denominator = 1.0 - targetFrac;
    if (denominator <= 0) return 0;
    return (numerator / denominator).ceil();
  }

  /// Interactive 120 FPS projection simulation.
  double projectPercentage({int additionalAttended = 0, int additionalMissed = 0}) {
    final newAttended = attendedClasses + additionalAttended;
    final newTotal = totalClasses + additionalAttended + additionalMissed;
    if (newTotal == 0) return 100.0;
    return (newAttended / newTotal) * 100.0;
  }
}

@immutable
class AttendanceDetailRecord {
  final String serial;
  final String date;
  final String slot;
  final String dayTime;
  final String status;
  final String remark;

  const AttendanceDetailRecord({
    required this.serial,
    required this.date,
    required this.slot,
    required this.dayTime,
    required this.status,
    required this.remark,
  });

  factory AttendanceDetailRecord.fromJson(Map<String, dynamic> json) {
    return AttendanceDetailRecord(
      serial: (json['serial'] as String?) ?? '',
      date: (json['date'] as String?) ?? '',
      slot: (json['slot'] as String?) ?? '',
      dayTime: (json['day_time'] as String?) ?? '',
      status: (json['status'] as String?) ?? '',
      remark: (json['remark'] as String?) ?? '',
    );
  }

  bool get isPresent => status.toLowerCase() == 'present';
  bool get isAbsent => status.toLowerCase() == 'absent';
  bool get isOnDuty => remark.toLowerCase().contains('duty');
}
