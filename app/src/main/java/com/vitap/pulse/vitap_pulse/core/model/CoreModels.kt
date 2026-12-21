package com.vitap.pulse.vitap_pulse.core.model

import kotlinx.serialization.Serializable

@Serializable
data class MentorDetails(
    val facultyId: String = "",
    val facultyName: String = "",
    val facultyDesignation: String = "",
    val school: String = "",
    val cabin: String = "",
    val facultyDepartment: String = "",
    val facultyEmail: String = "",
    val facultyIntercom: String = "",
    val facultyMobileNumber: String = "",
)

@Serializable
data class StudentProfile(
    val applicationNumber: String = "",
    val registrationNumber: String = "",
    val studentName: String = "",
    val dob: String = "",
    val gender: String = "",
    val bloodGroup: String = "",
    val email: String = "",
    val mentorDetails: MentorDetails? = null,
)

@Serializable
data class SemesterInfo(
    val id: String,
    val name: String,
)

@Serializable
data class UserSession(
    val registrationNumber: String,
    val cookie: String = "",
    val csrfToken: String = "",
    val userAgent: String = "",
)

@Serializable
data class DashboardData(
    val profile: StudentProfile = StudentProfile(),
    val attendance: List<AttendanceItem> = emptyList(),
    val timetable: Map<String, List<TimetableClass>> = emptyMap(),
    val gradeHistory: GradeHistory = GradeHistory(),
    val examSchedule: List<ExamScheduleGroup> = emptyList(),
    val marks: List<CourseMarks> = emptyList(),
)
