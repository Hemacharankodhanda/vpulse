import 'package:flutter/foundation.dart';

@immutable
class OutingPass {
  final String id;
  final String type; // 'General' or 'Weekend'
  final String placeOfVisit;
  final String purposeOfVisit;
  final String fromDate;
  final String toDate;
  final String status;
  final String? roomNumber;
  final String? hostelBlock;
  final String? downloadUrl;

  const OutingPass({
    required this.id,
    required this.type,
    required this.placeOfVisit,
    required this.purposeOfVisit,
    required this.fromDate,
    required this.toDate,
    required this.status,
    this.roomNumber,
    this.hostelBlock,
    this.downloadUrl,
  });

  factory OutingPass.fromJson(Map<String, dynamic> json) {
    return OutingPass(
      id: (json['id'] ?? json['leave_id'] ?? json['booking_id'] ?? json['serial'])?.toString() ?? '',
      type: (json['type'] as String?) ?? 'General',
      placeOfVisit: (json['place_of_visit'] ?? json['placeOfVisit'])?.toString() ?? '',
      purposeOfVisit: (json['purpose_of_visit'] ?? json['purposeOfVisit'])?.toString() ?? '',
      fromDate: (json['from_date'] ?? json['fromDate'] ?? json['date'])?.toString() ?? '',
      toDate: (json['to_date'] ?? json['toDate'] ?? json['date'])?.toString() ?? '',
      status: (json['status'] as String?) ?? 'Pending',
      roomNumber: json['room_number']?.toString() ?? json['roomNumber']?.toString(),
      hostelBlock: json['hostel_block']?.toString() ?? json['hostelBlock']?.toString(),
      downloadUrl: json['download_url']?.toString() ?? json['downloadUrl']?.toString(),
    );
  }

  factory OutingPass.fromGeneralJson(Map<String, dynamic> json) {
    return OutingPass(
      id: (json['leave_id'] as String?) ?? (json['serial']?.toString() ?? ''),
      type: 'General',
      placeOfVisit: (json['place_of_visit'] as String?) ?? '',
      purposeOfVisit: (json['purpose_of_visit'] as String?) ?? '',
      fromDate: '${json['from_date']} ${json['from_time']}'.trim(),
      toDate: '${json['to_date']} ${json['to_time']}'.trim(),
      status: (json['status'] as String?) ?? 'Pending',
      downloadUrl: json['download_url']?.toString() ?? json['downloadUrl']?.toString(),
    );
  }

  factory OutingPass.fromWeekendJson(Map<String, dynamic> json) {
    return OutingPass(
      id: (json['booking_id'] as String?) ?? (json['serial']?.toString() ?? ''),
      type: 'Weekend',
      placeOfVisit: (json['place_of_visit'] as String?) ?? '',
      purposeOfVisit: (json['purpose_of_visit'] as String?) ?? '',
      fromDate: (json['date'] as String?) ?? '',
      toDate: (json['date'] as String?) ?? '',
      status: (json['status'] as String?) ?? 'Pending',
      roomNumber: json['room_number'] as String?,
      hostelBlock: json['hostel_block'] as String?,
      downloadUrl: json['download_url']?.toString() ?? json['downloadUrl']?.toString(),
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'type': type,
    'placeOfVisit': placeOfVisit,
    'purposeOfVisit': purposeOfVisit,
    'fromDate': fromDate,
    'toDate': toDate,
    'status': status,
    if (roomNumber != null) 'roomNumber': roomNumber,
    if (hostelBlock != null) 'hostelBlock': hostelBlock,
    if (downloadUrl != null) 'downloadUrl': downloadUrl,
  };

  bool get isApproved => status.toLowerCase() == 'approved';
}

@immutable
class BiometricLog {
  final String inTime;
  final String location;

  const BiometricLog({
    required this.inTime,
    required this.location,
  });

  factory BiometricLog.fromJson(Map<String, dynamic> json) {
    return BiometricLog(
      inTime: (json['in_time'] ?? json['inTime'])?.toString() ?? '',
      location: (json['location'] ?? json['loc'])?.toString() ?? '',
    );
  }

  Map<String, dynamic> toJson() => {
    'inTime': inTime,
    'location': location,
  };
}

@immutable
class PendingFee {
  final String feesHeads;
  final double amount;
  final String endDate;
  final String status;

  const PendingFee({
    required this.feesHeads,
    required this.amount,
    required this.endDate,
    required this.status,
  });

  factory PendingFee.fromJson(Map<String, dynamic> json) {
    return PendingFee(
      feesHeads: (json['fees_heads'] ?? json['feesHeads'])?.toString() ?? '',
      amount: double.tryParse((json['amount'] ?? '0').toString()) ?? 0.0,
      endDate: (json['end_date'] ?? json['endDate'])?.toString() ?? '',
      status: (json['payment_status'] ?? json['status'])?.toString() ?? 'Pending',
    );
  }

  Map<String, dynamic> toJson() => {
    'feesHeads': feesHeads,
    'amount': amount,
    'endDate': endDate,
    'status': status,
  };
}

@immutable
class FeeReceipt {
  final String receiptNo;
  final String date;
  final double amount;
  final String status;

  const FeeReceipt({
    required this.receiptNo,
    required this.date,
    required this.amount,
    required this.status,
  });

  factory FeeReceipt.fromJson(Map<String, dynamic> json) {
    return FeeReceipt(
      receiptNo: (json['receipt_no'] ?? json['receiptNo'] ?? json['receipt_number'])?.toString() ?? '',
      date: (json['date'] as String?) ?? '',
      amount: double.tryParse((json['amount'] ?? '0').toString()) ?? 0.0,
      status: (json['payment_status'] ?? json['status'])?.toString() ?? 'Success',
    );
  }

  Map<String, dynamic> toJson() => {
    'receiptNo': receiptNo,
    'date': date,
    'amount': amount,
    'status': status,
  };
}

@immutable
class AssignmentItem {
  final String courseCode;
  final String courseTitle;
  final String assignmentTitle;
  final double maxMark;
  final double weightageMark;
  final String dueDate;
  final String submissionStatus;

  const AssignmentItem({
    required this.courseCode,
    required this.courseTitle,
    required this.assignmentTitle,
    required this.maxMark,
    required this.weightageMark,
    required this.dueDate,
    required this.submissionStatus,
  });

  factory AssignmentItem.fromJson(Map<String, dynamic> json, {String courseCode = '', String courseTitle = ''}) {
    return AssignmentItem(
      courseCode: (json['courseCode'] ?? json['course_code'])?.toString() ?? courseCode,
      courseTitle: (json['courseTitle'] ?? json['course_title'])?.toString() ?? courseTitle,
      assignmentTitle: (json['assignmentTitle'] ?? json['assignment_title'])?.toString() ?? '',
      maxMark: double.tryParse((json['maxMark'] ?? json['max_assignment_mark'] ?? '0').toString()) ?? 0.0,
      weightageMark: double.tryParse((json['weightageMark'] ?? json['assignment_weightage_mark'] ?? '0').toString()) ?? 0.0,
      dueDate: (json['dueDate'] ?? json['due_date'])?.toString() ?? '',
      submissionStatus: (json['submissionStatus'] ?? json['submission_status'])?.toString() ?? 'Pending',
    );
  }

  Map<String, dynamic> toJson() => {
    'courseCode': courseCode,
    'courseTitle': courseTitle,
    'assignmentTitle': assignmentTitle,
    'maxMark': maxMark,
    'weightageMark': weightageMark,
    'dueDate': dueDate,
    'submissionStatus': submissionStatus,
  };

  bool get isSubmitted => submissionStatus.toLowerCase() == 'submitted';
}

@immutable
class FacultyOfficeHour {
  final String day;
  final String timings;

  const FacultyOfficeHour({
    required this.day,
    required this.timings,
  });

  factory FacultyOfficeHour.fromJson(Map<String, dynamic> json) {
    return FacultyOfficeHour(
      day: (json['day'] as String?) ?? '',
      timings: (json['timings'] as String?) ?? '',
    );
  }

  Map<String, dynamic> toJson() => {
    'day': day,
    'timings': timings,
  };
}

@immutable
class FacultyMember {
  final String id;
  final String name;
  final String designation;
  final String department;
  final String school;
  final String cabin;
  final String email;
  final String openHours;
  final List<FacultyOfficeHour> officeHours;

  const FacultyMember({
    required this.id,
    required this.name,
    required this.designation,
    this.department = '',
    required this.school,
    required this.cabin,
    required this.email,
    required this.openHours,
    this.officeHours = const [],
  });

  factory FacultyMember.fromJson(Map<String, dynamic> json) {
    final rawHours = json['officeHours'];
    final parsedHours = rawHours is List
        ? rawHours
            .whereType<Map<String, dynamic>>()
            .map(FacultyOfficeHour.fromJson)
            .toList()
        : const <FacultyOfficeHour>[];

    return FacultyMember(
      id: (json['emp_id'] ?? json['id'])?.toString() ?? '',
      name: (json['faculty_name'] ?? json['name'])?.toString() ?? '',
      designation: (json['designation'] as String?) ?? '',
      department: (json['department'] as String?) ?? '',
      school: (json['school'] ?? json['school_or_centre'])?.toString() ?? '',
      cabin: (json['cabin'] as String?) ?? '',
      email: (json['email'] as String?) ?? '',
      openHours: (json['open_hours'] ?? json['openHours'])?.toString() ?? '',
      officeHours: parsedHours,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'designation': designation,
    'department': department,
    'school': school,
    'cabin': cabin,
    'email': email,
    'openHours': openHours,
    'officeHours': officeHours.map((h) => h.toJson()).toList(),
  };
}

@immutable
class MentorInfo {
  final String id;
  final String name;
  final String designation;
  final String school;
  final String cabin;
  final String email;
  final String phone;

  const MentorInfo({
    required this.id,
    required this.name,
    required this.designation,
    required this.school,
    required this.cabin,
    required this.email,
    required this.phone,
  });

  factory MentorInfo.fromJson(Map<String, dynamic> json) {
    return MentorInfo(
      id: (json['faculty_id'] ?? json['id'])?.toString() ?? '',
      name: (json['faculty_name'] ?? json['name'])?.toString() ?? '',
      designation: (json['faculty_designation'] ?? json['designation'])?.toString() ?? '',
      school: (json['faculty_school'] ?? json['school'])?.toString() ?? '',
      cabin: (json['faculty_cabin'] ?? json['cabin'])?.toString() ?? '',
      email: (json['faculty_email'] ?? json['email'])?.toString() ?? '',
      phone: (json['faculty_mobile_number'] ?? json['phone'])?.toString() ?? '',
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'designation': designation,
    'school': school,
    'cabin': cabin,
    'email': email,
    'phone': phone,
  };
}

@immutable
class AcademicCalendarDay {
  final String date;
  final String dayName;
  final String eventType;
  final String description;
  final bool isHoliday;
  final bool isInstructionalDay;
  final bool isExamDay;

  const AcademicCalendarDay({
    required this.date,
    required this.dayName,
    required this.eventType,
    required this.description,
    this.isHoliday = false,
    this.isInstructionalDay = false,
    this.isExamDay = false,
  });

  factory AcademicCalendarDay.fromJson(Map<String, dynamic> json) {
    final type = (json['event_type'] ?? json['eventType'])?.toString() ?? '';
    final desc = (json['description'] as String?) ?? '';
    return AcademicCalendarDay(
      date: (json['date'] as String?) ?? '',
      dayName: (json['day_name'] ?? json['dayName'])?.toString() ?? '',
      eventType: type,
      description: desc,
      isHoliday: (json['is_holiday'] ?? json['isHoliday']) as bool? ?? desc.toLowerCase().contains('holiday'),
      isInstructionalDay: (json['is_instructional'] ?? json['isInstructionalDay']) as bool? ?? desc.toLowerCase().contains('instructional'),
      isExamDay: (json['is_exam'] ?? json['isExamDay']) as bool? ??
          (desc.toLowerCase().contains('cat') ||
              desc.toLowerCase().contains('fat') ||
              desc.toLowerCase().contains('exam')),
    );
  }

  Map<String, dynamic> toJson() => {
    'date': date,
    'dayName': dayName,
    'eventType': eventType,
    'description': description,
    'isHoliday': isHoliday,
    'isInstructionalDay': isInstructionalDay,
    'isExamDay': isExamDay,
  };
}

@immutable
class CampusHubData {
  final List<OutingPass> outings;
  final List<BiometricLog> biometrics;
  final List<PendingFee> pendingFees;
  final List<FeeReceipt> feeReceipts;
  final List<AssignmentItem> assignments;
  final List<FacultyMember> facultyList;
  final MentorInfo? mentor;
  final List<AcademicCalendarDay> calendarDays;

  const CampusHubData({
    required this.outings,
    required this.biometrics,
    required this.pendingFees,
    required this.feeReceipts,
    required this.assignments,
    required this.facultyList,
    this.mentor,
    required this.calendarDays,
  });

  factory CampusHubData.fromJson(Map<String, dynamic> json) {
    return CampusHubData(
      outings: ((json['outings'] as List<dynamic>?) ?? [])
          .map((e) => OutingPass.fromJson(e as Map<String, dynamic>))
          .toList(),
      biometrics: ((json['biometrics'] as List<dynamic>?) ?? [])
          .map((e) => BiometricLog.fromJson(e as Map<String, dynamic>))
          .toList(),
      pendingFees: ((json['pendingFees'] as List<dynamic>?) ?? [])
          .map((e) => PendingFee.fromJson(e as Map<String, dynamic>))
          .toList(),
      feeReceipts: ((json['feeReceipts'] as List<dynamic>?) ?? [])
          .map((e) => FeeReceipt.fromJson(e as Map<String, dynamic>))
          .toList(),
      assignments: ((json['assignments'] as List<dynamic>?) ?? [])
          .map((e) => AssignmentItem.fromJson(e as Map<String, dynamic>))
          .toList(),
      facultyList: ((json['facultyList'] as List<dynamic>?) ?? [])
          .map((e) => FacultyMember.fromJson(e as Map<String, dynamic>))
          .toList(),
      mentor: json['mentor'] != null
          ? MentorInfo.fromJson(json['mentor'] as Map<String, dynamic>)
          : null,
      calendarDays: ((json['calendarDays'] as List<dynamic>?) ?? [])
          .map((e) => AcademicCalendarDay.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }

  Map<String, dynamic> toJson() => {
    'outings': outings.map((e) => e.toJson()).toList(),
    'biometrics': biometrics.map((e) => e.toJson()).toList(),
    'pendingFees': pendingFees.map((e) => e.toJson()).toList(),
    'feeReceipts': feeReceipts.map((e) => e.toJson()).toList(),
    'assignments': assignments.map((e) => e.toJson()).toList(),
    'facultyList': facultyList.map((e) => e.toJson()).toList(),
    'mentor': mentor?.toJson(),
    'calendarDays': calendarDays.map((e) => e.toJson()).toList(),
  };

  CampusHubData copyWith({
    List<OutingPass>? outings,
    List<BiometricLog>? biometrics,
    List<PendingFee>? pendingFees,
    List<FeeReceipt>? feeReceipts,
    List<AssignmentItem>? assignments,
    List<FacultyMember>? facultyList,
    MentorInfo? mentor,
    bool clearMentor = false,
    List<AcademicCalendarDay>? calendarDays,
  }) {
    return CampusHubData(
      outings: outings ?? this.outings,
      biometrics: biometrics ?? this.biometrics,
      pendingFees: pendingFees ?? this.pendingFees,
      feeReceipts: feeReceipts ?? this.feeReceipts,
      assignments: assignments ?? this.assignments,
      facultyList: facultyList ?? this.facultyList,
      mentor: clearMentor ? null : (mentor ?? this.mentor),
      calendarDays: calendarDays ?? this.calendarDays,
    );
  }
}
