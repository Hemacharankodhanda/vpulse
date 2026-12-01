import 'package:flutter/foundation.dart';

@immutable
class MarkAssessment {
  final String serialNumber;
  final String markTitle;
  final double maxMark;
  final double weightage;
  final String status;
  final double scoredMark;
  final double weightageMark;
  final String remark;

  const MarkAssessment({
    required this.serialNumber,
    required this.markTitle,
    required this.maxMark,
    required this.weightage,
    required this.status,
    required this.scoredMark,
    required this.weightageMark,
    required this.remark,
  });

  factory MarkAssessment.fromJson(Map<String, dynamic> json) {
    return MarkAssessment(
      serialNumber: (json['serial_number'] as String?) ?? '',
      markTitle: (json['mark_title'] as String?) ?? '',
      maxMark: double.tryParse(json['max_mark']?.toString() ?? '0') ?? 0.0,
      weightage: double.tryParse(json['weightage']?.toString() ?? '0') ?? 0.0,
      status: (json['status'] as String?) ?? 'Present',
      scoredMark: double.tryParse(json['scored_mark']?.toString() ?? '0') ?? 0.0,
      weightageMark: double.tryParse(json['weightage_mark']?.toString() ?? '0') ?? 0.0,
      remark: (json['remark'] as String?) ?? '-',
    );
  }

  Map<String, dynamic> toJson() => {
        'serial_number': serialNumber,
        'mark_title': markTitle,
        'max_mark': maxMark,
        'weightage': weightage,
        'status': status,
        'scored_mark': scoredMark,
        'weightage_mark': weightageMark,
        'remark': remark,
      };

  double get percentage => maxMark > 0 ? (scoredMark / maxMark * 100) : 0.0;
}

@immutable
class CourseMarks {
  final String serialNumber;
  final String courseCode;
  final String courseTitle;
  final String courseType;
  final String faculty;
  final String slot;
  final List<MarkAssessment> assessments;

  const CourseMarks({
    required this.serialNumber,
    required this.courseCode,
    required this.courseTitle,
    required this.courseType,
    required this.faculty,
    required this.slot,
    required this.assessments,
  });

  factory CourseMarks.fromJson(Map<String, dynamic> json) {
    final list = json['details'] as List<dynamic>? ?? [];
    return CourseMarks(
      serialNumber: (json['serial_number'] as String?) ?? '',
      courseCode: (json['course_code'] as String?) ?? '',
      courseTitle: (json['course_title'] as String?) ?? '',
      courseType: (json['course_type'] as String?) ?? '',
      faculty: (json['faculty'] as String?) ?? '',
      slot: (json['slot'] as String?) ?? '',
      assessments: list.map((e) => MarkAssessment.fromJson(e as Map<String, dynamic>)).toList(),
    );
  }

  Map<String, dynamic> toJson() => {
        'serial_number': serialNumber,
        'course_code': courseCode,
        'course_title': courseTitle,
        'course_type': courseType,
        'faculty': faculty,
        'slot': slot,
        'details': assessments.map((e) => e.toJson()).toList(),
      };

  double get totalScoredWeightage =>
      assessments.fold(0.0, (sum, a) => sum + a.weightageMark);

  double get totalMaxWeightage =>
      assessments.fold(0.0, (sum, a) => sum + a.weightage);

  bool get isProject {
    final type = courseType.toLowerCase();
    final title = courseTitle.toLowerCase();
    final slotUpper = slot.toUpperCase();
    return type.contains('project') ||
        type.contains('epj') ||
        type == 'pj' ||
        title.contains('project') ||
        slotUpper.startsWith('P');
  }

  bool get isLab {
    if (isProject) return false;
    final type = courseType.toLowerCase();
    final slotUpper = slot.toUpperCase();
    return type.contains('lab') ||
        type == 'lo' ||
        type == 'ela' ||
        slotUpper.startsWith('L');
  }

  bool get isTheory {
    return !isProject && !isLab;
  }

  String get categoryName {
    if (isProject) return 'Project';
    if (isLab) return 'Lab';
    return 'Theory';
  }
}

@immutable
class GradedCourse {
  final String courseCode;
  final String courseTitle;
  final String courseType;
  final int credits;
  final String grade;
  final String examMonth;
  final String courseDistribution;

  const GradedCourse({
    required this.courseCode,
    required this.courseTitle,
    required this.courseType,
    required this.credits,
    required this.grade,
    required this.examMonth,
    required this.courseDistribution,
  });

  factory GradedCourse.fromJson(Map<String, dynamic> json) {
    return GradedCourse(
      courseCode: (json['course_code'] as String?) ?? '',
      courseTitle: (json['course_title'] as String?) ?? '',
      courseType: (json['course_type'] as String?) ?? '',
      credits: (double.tryParse(json['credits']?.toString() ?? '0') ?? 0).round(),
      grade: (json['grade'] as String?) ?? '',
      examMonth: (json['exam_month'] as String?) ?? '',
      courseDistribution: (json['course_distribution'] as String?) ?? '',
    );
  }

  double get gradePoint {
    switch (grade.trim().toUpperCase()) {
      case 'S':
        return 10.0;
      case 'A':
      case 'A+':
        return 9.0;
      case 'B':
      case 'B+':
        return 8.0;
      case 'C':
      case 'C+':
        return 7.0;
      case 'D':
        return 6.0;
      case 'E':
        return 5.0;
      case 'F':
      case 'N':
      case 'RA':
        return 0.0;
      default:
        return -1.0;
    }
  }

  bool get isPassed {
    final g = grade.trim().toUpperCase();
    return g != 'F' && g != 'N' && g != 'RA' && g != 'W' && g != '-';
  }

  Map<String, dynamic> toJson() => {
        'course_code': courseCode,
        'course_title': courseTitle,
        'course_type': courseType,
        'credits': credits,
        'grade': grade,
        'exam_month': examMonth,
        'course_distribution': courseDistribution,
      };
}

@immutable
class GradeHistory {
  final int creditsRegistered;
  final int creditsEarned;
  final double cgpa;
  final List<GradedCourse> courses;

  const GradeHistory({
    required this.creditsRegistered,
    required this.creditsEarned,
    required this.cgpa,
    required this.courses,
  });

  /// Effective CGPA: returns portal cgpa if > 0.0, else calculates weighted GPA from courses
  double get effectiveCgpa {
    if (cgpa > 0.0) return cgpa;
    if (courses.isEmpty) return 0.0;
    double weightedPoints = 0.0;
    int gradedCredits = 0;
    for (final c in courses) {
      final pts = c.gradePoint;
      if (pts >= 0.0) {
        weightedPoints += pts * c.credits;
        gradedCredits += c.credits;
      }
    }
    if (gradedCredits == 0) return 0.0;
    return double.parse((weightedPoints / gradedCredits).toStringAsFixed(2));
  }

  /// Calculates semester GPA for a given exam month
  double semesterGpa(String examMonth) {
    final semCourses = courses.where((c) => c.examMonth.trim().toLowerCase() == examMonth.trim().toLowerCase());
    double weightedPoints = 0.0;
    int gradedCredits = 0;
    for (final c in semCourses) {
      final pts = c.gradePoint;
      if (pts >= 0.0) {
        weightedPoints += pts * c.credits;
        gradedCredits += c.credits;
      }
    }
    if (gradedCredits == 0) return 0.0;
    return double.parse((weightedPoints / gradedCredits).toStringAsFixed(2));
  }

  /// Unique sorted exam months across all graded courses
  List<String> get examMonths {
    final list = courses.map((c) => c.examMonth).where((m) => m.isNotEmpty).toSet().toList();
    list.sort();
    return list;
  }

  factory GradeHistory.fromJson(Map<String, dynamic> json) {
    final list = json['courses'] as List<dynamic>? ?? [];
    return GradeHistory(
      creditsRegistered: (double.tryParse(json['credits_registered']?.toString() ?? '0') ?? 0).round(),
      creditsEarned: (double.tryParse(json['credits_earned']?.toString() ?? '0') ?? 0).round(),
      cgpa: double.tryParse(json['cgpa']?.toString() ?? '0.0') ?? 0.0,
      courses: list.map((e) => GradedCourse.fromJson(e as Map<String, dynamic>)).toList(),
    );
  }

  Map<String, dynamic> toJson() => {
        'credits_registered': creditsRegistered,
        'credits_earned': creditsEarned,
        'cgpa': cgpa,
        'courses': courses.map((e) => e.toJson()).toList(),
      };
}

@immutable
class ExamSubject {
  final String serialNumber;
  final String courseCode;
  final String courseName;
  final String courseType;
  final String courseId;
  final String slot;
  final String examDate;
  final String examSession;
  final String reportingTime;
  final String examTime;
  final String venue;
  final String seatLocation;
  final String seatNumber;

  const ExamSubject({
    required this.serialNumber,
    required this.courseCode,
    required this.courseName,
    required this.courseType,
    required this.courseId,
    required this.slot,
    required this.examDate,
    required this.examSession,
    required this.reportingTime,
    required this.examTime,
    required this.venue,
    required this.seatLocation,
    required this.seatNumber,
  });

  factory ExamSubject.fromJson(Map<String, dynamic> json) {
    return ExamSubject(
      serialNumber: (json['serial_number'] as String?) ?? '',
      courseCode: (json['course_code'] as String?) ?? '',
      courseName: (json['course_name'] as String?) ?? '',
      courseType: (json['course_type'] as String?) ?? '',
      courseId: (json['course_id'] as String?) ?? '',
      slot: (json['slot'] as String?) ?? '',
      examDate: (json['exam_date'] as String?) ?? '',
      examSession: (json['exam_session'] as String?) ?? '',
      reportingTime: (json['reporting_time'] as String?) ?? '',
      examTime: (json['exam_time'] as String?) ?? '',
      venue: (json['venue'] as String?) ?? '',
      seatLocation: (json['seat_location'] as String?) ?? '',
      seatNumber: (json['seat_number'] as String?) ?? '',
    );
  }

  Map<String, dynamic> toJson() => {
        'serial_number': serialNumber,
        'course_code': courseCode,
        'course_name': courseName,
        'course_type': courseType,
        'course_id': courseId,
        'slot': slot,
        'exam_date': examDate,
        'exam_session': examSession,
        'reporting_time': reportingTime,
        'exam_time': examTime,
        'venue': venue,
        'seat_location': seatLocation,
        'seat_number': seatNumber,
      };

  /// Formats the seat number and RxCx seat location together.
  /// Example: "Seat 12 · R1C1" or "Seat 12" or "Seat R1C1".
  String get seatDisplay {
    final num = seatNumber.trim();
    final loc = seatLocation.trim();
    final hasNum = num.isNotEmpty && num != '-';
    final hasLoc = loc.isNotEmpty && loc != '-';

    if (hasNum && hasLoc) {
      return 'Seat $num · $loc';
    } else if (hasNum) {
      return 'Seat $num';
    } else if (hasLoc) {
      return 'Seat $loc';
    }
    return 'Seat —';
  }

  /// Parses RxCx into human-readable Row and Column if applicable.
  /// Example: "R1C1" -> "Row 1, Column 1".
  String get seatLocationDescription {
    final clean = seatLocation.trim();
    final match = RegExp(r'^R(\d+)C(\d+)$', caseSensitive: false).firstMatch(clean);
    if (match != null) {
      return 'Row ${match.group(1)}, Column ${match.group(2)}';
    }
    return clean;
  }
}

@immutable
class ExamScheduleGroup {
  final String examType;
  final List<ExamSubject> subjects;

  const ExamScheduleGroup({
    required this.examType,
    required this.subjects,
  });

  factory ExamScheduleGroup.fromJson(Map<String, dynamic> json) {
    final list = json['subjects'] as List<dynamic>? ?? [];
    return ExamScheduleGroup(
      examType: (json['exam_type'] as String?) ?? '',
      subjects: list.map((e) => ExamSubject.fromJson(e as Map<String, dynamic>)).toList(),
    );
  }

  Map<String, dynamic> toJson() => {
        'exam_type': examType,
        'subjects': subjects.map((e) => e.toJson()).toList(),
      };
}
