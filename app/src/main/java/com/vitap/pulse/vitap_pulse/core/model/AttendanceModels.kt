package com.vitap.pulse.vitap_pulse.core.model

import kotlinx.serialization.Serializable
import kotlin.math.ceil
import kotlin.math.floor

@Serializable
data class AttendanceItem(
    val classNumber: String = "",
    val courseCode: String = "",
    val courseName: String = "",
    val courseType: String = "",
    val courseTypeCode: String = "",
    val courseSlot: String = "",
    val faculty: String = "",
    val attendedClasses: Int = 0,
    val totalClasses: Int = 0,
    val attendancePercentage: Double = 0.0,
    val debarStatus: String = "",
    val courseId: String = "",
) {
    val isLab: Boolean
        get() {
            val t = courseType.trim().uppercase()
            val c = courseTypeCode.trim().uppercase()
            return c == "ELA" || c == "LO" || t == "ELA" || t == "LO" ||
                t.contains("EMBEDDED LAB") || t.contains("LAB ONLY") || t == "LAB"
        }

    val isTheory: Boolean get() = !isLab

    val uniqueKey: String
        get() = "${courseId.ifBlank { courseCode }}_${courseTypeCode}_${courseSlot}_$classNumber"

    fun marginToBunk(target: Double = 75.0): Int {
        if (totalClasses <= 0) return 0
        val targetFrac = target / 100.0
        val maxTotal = attendedClasses / targetFrac
        val bunkable = floor(maxTotal - totalClasses).toInt()
        return bunkable.coerceAtLeast(0)
    }

    fun classesNeededToReach(target: Double = 75.0): Int {
        if (totalClasses <= 0) return 0
        val pct = (attendedClasses.toDouble() / totalClasses.toDouble()) * 100.0
        if (pct >= target) return 0
        val targetFrac = target / 100.0
        val numerator = targetFrac * totalClasses - attendedClasses
        val denominator = 1.0 - targetFrac
        if (denominator <= 0) return 0
        return ceil(numerator / denominator).toInt().coerceAtLeast(0)
    }

    fun projectPercentage(additionalAttended: Int = 0, additionalMissed: Int = 0): Double {
        val newTotal = totalClasses + additionalAttended + additionalMissed
        if (newTotal <= 0) return 0.0
        val newAttended = attendedClasses + additionalAttended
        return (newAttended.toDouble() / newTotal.toDouble()) * 100.0
    }
}

@Serializable
data class AttendanceDetailRecord(
    val serial: String = "",
    val date: String = "",
    val slot: String = "",
    val dayTime: String = "",
    val status: String = "",
    val remark: String = "",
) {
    val isPresent: Boolean
        get() = status.trim().uppercase().let {
            it == "PRESENT" || it == "P" || it.contains("PRESENT")
        }

    val isOnDuty: Boolean
        get() = status.trim().uppercase().let {
            it == "ON DUTY" || it == "OD" || it.contains("DUTY")
        }

    val isAbsent: Boolean
        get() = !isPresent && !isOnDuty && status.trim().isNotEmpty()
}
