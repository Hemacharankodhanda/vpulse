import 'package:flutter/foundation.dart';

@immutable
class MentorDetails {
  final String facultyId;
  final String facultyName;
  final String facultyDesignation;
  final String school;
  final String cabin;
  final String facultyDepartment;
  final String facultyEmail;
  final String facultyIntercom;
  final String facultyMobileNumber;

  const MentorDetails({
    required this.facultyId,
    required this.facultyName,
    required this.facultyDesignation,
    required this.school,
    required this.cabin,
    required this.facultyDepartment,
    required this.facultyEmail,
    required this.facultyIntercom,
    required this.facultyMobileNumber,
  });

  factory MentorDetails.fromJson(Map<String, dynamic> json) {
    return MentorDetails(
      facultyId: (json['faculty_id'] as String?) ?? '',
      facultyName: (json['faculty_name'] as String?) ?? '',
      facultyDesignation: (json['faculty_designation'] as String?) ?? '',
      school: (json['school'] as String?) ?? '',
      cabin: (json['cabin'] as String?) ?? '',
      facultyDepartment: (json['faculty_department'] as String?) ?? '',
      facultyEmail: (json['faculty_email'] as String?) ?? '',
      facultyIntercom: (json['faculty_intercom'] as String?) ?? '',
      facultyMobileNumber: (json['faculty_mobile_number'] as String?) ?? '',
    );
  }

  Map<String, dynamic> toJson() => {
        'faculty_id': facultyId,
        'faculty_name': facultyName,
        'faculty_designation': facultyDesignation,
        'school': school,
        'cabin': cabin,
        'faculty_department': facultyDepartment,
        'faculty_email': facultyEmail,
        'faculty_intercom': facultyIntercom,
        'faculty_mobile_number': facultyMobileNumber,
      };
}

@immutable
class StudentProfile {
  final String applicationNumber;
  final String registrationNumber;
  final String studentName;
  final String dob;
  final String gender;
  final String bloodGroup;
  final String email;
  final MentorDetails? mentorDetails;

  const StudentProfile({
    required this.applicationNumber,
    required this.registrationNumber,
    required this.studentName,
    required this.dob,
    required this.gender,
    required this.bloodGroup,
    required this.email,
    this.mentorDetails,
  });

  factory StudentProfile.fromJson(Map<String, dynamic> json) {
    final mentorMap = json['mentor_details'] as Map<String, dynamic>?;
    return StudentProfile(
      applicationNumber: (json['application_number'] as String?) ?? '',
      registrationNumber: (json['registration_number'] as String?) ?? '',
      studentName: (json['student_name'] as String?) ?? '',
      dob: (json['dob'] as String?) ?? '',
      gender: (json['gender'] as String?) ?? '',
      bloodGroup: (json['blood_group'] as String?) ?? '',
      email: (json['email'] as String?) ?? '',
      mentorDetails: mentorMap != null ? MentorDetails.fromJson(mentorMap) : null,
    );
  }

  Map<String, dynamic> toJson() => {
        'application_number': applicationNumber,
        'registration_number': registrationNumber,
        'student_name': studentName,
        'dob': dob,
        'gender': gender,
        'blood_group': bloodGroup,
        'email': email,
        if (mentorDetails != null) 'mentor_details': mentorDetails!.toJson(),
      };
}
