package com.vitap.pulse.vitap_pulse.core.model

import kotlinx.serialization.Serializable

@Serializable
data class MarkAssessment(
    val serialNumber: String = "",
    val markTitle: String = "",
    val maxMark: Double = 0.0,
    val weightage: Double = 0.0,
    val status: String = "",
    val scoredMark: Double = 0.0,
    val weightageMark: Double = 0.0,
    val remark: String = "",
)

@Serializable
data class CourseMarks(
    val serialNumber: String = "",
    val courseCode: String = "",
    val courseTitle: String = "",
    val courseType: String = "",
    val faculty: String = "",
    val slot: String = "",
    val assessments: List<MarkAssessment> = emptyList(),
)

@Serializable
data class GradedCourse(
    val courseCode: String = "",
    val courseTitle: String = "",
    val courseType: String = "",
    val credits: Int = 0,
    val grade: String = "",
    val examMonth: String = "",
    val courseDistribution: String = "",
)

@Serializable
data class GradeHistory(
    val creditsRegistered: Int = 0,
    val creditsEarned: Int = 0,
    val cgpa: Double = 0.0,
    val courses: List<GradedCourse> = emptyList(),
)

@Serializable
data class ExamSubject(
    val serialNumber: String = "",
    val courseCode: String = "",
    val courseName: String = "",
    val courseType: String = "",
    val courseId: String = "",
    val slot: String = "",
    val examDate: String = "",
    val examSession: String = "",
    val reportingTime: String = "",
    val examTime: String = "",
    val venue: String = "",
    val seatLocation: String = "",
    val seatNumber: String = "",
)

@Serializable
data class ExamScheduleGroup(
    val examType: String = "",
    val subjects: List<ExamSubject> = emptyList(),
)
