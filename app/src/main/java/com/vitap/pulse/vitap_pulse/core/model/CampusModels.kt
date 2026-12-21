package com.vitap.pulse.vitap_pulse.core.model

import kotlinx.serialization.Serializable

@Serializable
data class OutingPass(
    val id: String = "",
    val type: String = "",
    val placeOfVisit: String = "",
    val purposeOfVisit: String = "",
    val fromDate: String = "",
    val toDate: String = "",
    val status: String = "",
    val roomNumber: String? = null,
    val hostelBlock: String? = null,
    val downloadUrl: String? = null,
)

@Serializable
data class BiometricLog(
    val inTime: String = "",
    val location: String = "",
)

@Serializable
data class PendingFee(
    val feesHeads: String = "",
    val amount: Double = 0.0,
    val endDate: String = "",
    val status: String = "",
)

@Serializable
data class FeeReceipt(
    val receiptNo: String = "",
    val date: String = "",
    val amount: Double = 0.0,
    val status: String = "",
)

@Serializable
data class AssignmentItem(
    val courseCode: String = "",
    val courseTitle: String = "",
    val assignmentTitle: String = "",
    val maxMark: Double = 0.0,
    val weightageMark: Double = 0.0,
    val dueDate: String = "",
    val submissionStatus: String = "",
) {
    val isSubmitted: Boolean
        get() = submissionStatus.trim().lowercase().let {
            it.contains("submitted") || it.contains("uploaded") || it == "yes"
        }
}

@Serializable
data class FacultyOfficeHour(
    val day: String = "",
    val timings: String = "",
)

@Serializable
data class FacultyMember(
    val id: String = "",
    val name: String = "",
    val designation: String = "",
    val department: String = "",
    val school: String = "",
    val cabin: String = "",
    val email: String = "",
    val openHours: String = "",
    val officeHours: List<FacultyOfficeHour> = emptyList(),
)

@Serializable
data class MentorInfo(
    val id: String = "",
    val name: String = "",
    val designation: String = "",
    val school: String = "",
    val cabin: String = "",
    val email: String = "",
    val phone: String = "",
)

@Serializable
data class AcademicCalendarDay(
    val date: String = "",
    val dayName: String = "",
    val eventType: String = "",
    val description: String = "",
    val isHoliday: Boolean = false,
    val isInstructionalDay: Boolean = false,
    val isExamDay: Boolean = false,
)

@Serializable
data class CampusHubData(
    val outings: List<OutingPass> = emptyList(),
    val biometrics: List<BiometricLog> = emptyList(),
    val pendingFees: List<PendingFee> = emptyList(),
    val feeReceipts: List<FeeReceipt> = emptyList(),
    val assignments: List<AssignmentItem> = emptyList(),
    val facultyList: List<FacultyMember> = emptyList(),
    val mentor: MentorInfo? = null,
    val calendarDays: List<AcademicCalendarDay> = emptyList(),
)
