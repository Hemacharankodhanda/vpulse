import 'package:flutter/foundation.dart';
import '../../../core/models/student_profile.dart';
import '../../academics/model/academic_models.dart';
import '../../attendance/model/attendance_item.dart';
import '../../timetable/model/timetable_class.dart';

@immutable
class DashboardData {
  final StudentProfile profile;
  final List<AttendanceItem> attendance;
  final Map<String, List<TimetableClass>> timetable;
  final GradeHistory gradeHistory;
  final List<ExamScheduleGroup> examSchedule;
  final List<CourseMarks> marks;

  const DashboardData({
    required this.profile,
    required this.attendance,
    required this.timetable,
    required this.gradeHistory,
    required this.examSchedule,
    required this.marks,
  });

  List<TimetableClass> getTodayClasses(DateTime now) {
    const days = [
      'Monday',
      'Tuesday',
      'Wednesday',
      'Thursday',
      'Friday',
      'Saturday',
      'Sunday'
    ];
    final dayName = days[now.weekday - 1];
    final classes = timetable[dayName] ?? [];
    final sorted = List<TimetableClass>.from(classes)
      ..sort((a, b) => a.startMinutes.compareTo(b.startMinutes));
    return sorted;
  }

  TimetableClass? getOngoingClass(DateTime now) {
    const days = [
      'Monday',
      'Tuesday',
      'Wednesday',
      'Thursday',
      'Friday',
      'Saturday',
      'Sunday'
    ];
    final dayName = days[now.weekday - 1];
    final today = getTodayClasses(now);
    for (final c in today) {
      if (c.isOngoingAt(now, dayName)) return c;
    }
    return null;
  }

  TimetableClass? getNextUpcomingClass(DateTime now) {
    const days = [
      'Monday',
      'Tuesday',
      'Wednesday',
      'Thursday',
      'Friday',
      'Saturday',
      'Sunday'
    ];
    final dayName = days[now.weekday - 1];
    final today = getTodayClasses(now);
    for (final c in today) {
      if (c.isUpcomingAt(now, dayName)) return c;
    }
    return null;
  }

  double get overallAttendancePercentage {
    if (attendance.isEmpty) return 0.0;
    int attended = 0;
    int total = 0;
    for (final a in attendance) {
      attended += a.attendedClasses;
      total += a.totalClasses;
    }
    return total > 0 ? (attended / total * 100.0) : 0.0;
  }

  List<AttendanceItem> get atRiskCourses =>
      attendance.where((a) => a.attendancePercentage < 75.0).toList();

  List<AttendanceItem> get safeCourses =>
      attendance.where((a) => a.attendancePercentage >= 80.0).toList();
}
