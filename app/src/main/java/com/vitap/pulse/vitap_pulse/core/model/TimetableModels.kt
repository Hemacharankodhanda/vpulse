package com.vitap.pulse.vitap_pulse.core.model

import kotlinx.serialization.Serializable
import java.time.LocalTime

@Serializable
data class TimetableCourse(
    val courseCode: String = "",
    val name: String = "",
    val courseType: String = "",
    val credits: String = "",
)

@Serializable
data class TimetableClass(
    val day: String = "",
    val startTime: String = "",
    val endTime: String = "",
    val courseName: String = "",
    val slot: String = "",
    val venue: String = "",
    val roomNo: String = "",
    val block: String = "",
    val faculty: String = "",
    val courseCode: String = "",
    val courseType: String = "",
    val credits: String = "",
    val kind: String = "Theory",
) {
    val startMinutes: Int get() = parseMinutes(startTime)
    val endMinutes: Int get() = parseMinutes(endTime)

    val formattedRoom: String
        get() {
            val cleanBlock = block.replace(" ALL", "").trim()
            val cleanRoom = roomNo.trim()
            if (cleanBlock.isNotEmpty() && cleanRoom.isNotEmpty()) {
                return "$cleanBlock · $cleanRoom"
            }
            if (cleanRoom.isNotEmpty()) return cleanRoom
            if (cleanBlock.isNotEmpty()) return cleanBlock
            val raw = venue.trim()
            val idx = raw.indexOf('-')
            if (idx > 0 && idx < raw.length - 1) {
                return "${raw.substring(0, idx).trim()} · ${raw.substring(idx + 1).trim()}"
            }
            return raw
        }

    fun isOngoingAt(now: LocalTime, todayName: String): Boolean {
        if (!day.equals(todayName, ignoreCase = true)) return false
        val currentMin = now.hour * 60 + now.minute
        return currentMin in startMinutes until endMinutes
    }

    companion object {
        val dayNames = listOf(
            "Monday",
            "Tuesday",
            "Wednesday",
            "Thursday",
            "Friday",
            "Saturday",
            "Sunday",
        )

        fun parseMinutes(hhmm: String): Int {
            val parts = hhmm.trim().split(":")
            if (parts.size < 2) return 0
            val h = parts[0].toIntOrNull() ?: return 0
            val m = parts[1].take(2).toIntOrNull() ?: return 0
            return h * 60 + m
        }
    }
}
