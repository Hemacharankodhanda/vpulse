package com.vitap.pulse.vitap_pulse.core.calendar

import android.Manifest
import android.content.ContentValues
import android.content.Context
import android.content.pm.PackageManager
import android.provider.CalendarContract
import androidx.core.content.ContextCompat
import com.vitap.pulse.vitap_pulse.core.model.TimetableClass
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import java.time.DayOfWeek
import java.time.LocalDate
import java.time.ZoneId
import java.time.temporal.TemporalAdjusters

object DeviceCalendarSync {

    fun hasCalendarPermission(context: Context): Boolean {
        val read = ContextCompat.checkSelfPermission(context, Manifest.permission.READ_CALENDAR)
        val write = ContextCompat.checkSelfPermission(context, Manifest.permission.WRITE_CALENDAR)
        return read == PackageManager.PERMISSION_GRANTED && write == PackageManager.PERMISSION_GRANTED
    }

    suspend fun syncTimetableToCalendar(
        context: Context,
        weeklyClasses: Map<String, List<TimetableClass>>,
        semesterName: String,
    ): Result<Int> = withContext(Dispatchers.IO) {
        runCatching {
            if (!hasCalendarPermission(context)) {
                error("Calendar permission is required to sync classes.")
            }

            val resolver = context.contentResolver
            val calendarId = findPrimaryWritableCalendarId(context)
                ?: error("No writable Google/Device calendar found on this device.")

            // Remove previously synced VIT-AP Pulse events to avoid duplicates
            resolver.delete(
                CalendarContract.Events.CONTENT_URI,
                "${CalendarContract.Events.CALENDAR_ID} = ? AND ${CalendarContract.Events.DESCRIPTION} LIKE ?",
                arrayOf(calendarId.toString(), "%[VITAP_PULSE_SYNC]%"),
            )

            val zone = ZoneId.systemDefault()
            val today = LocalDate.now()
            var inserted = 0

            val dayMap = mapOf(
                "Monday" to (DayOfWeek.MONDAY to "MO"),
                "Tuesday" to (DayOfWeek.TUESDAY to "TU"),
                "Wednesday" to (DayOfWeek.WEDNESDAY to "WE"),
                "Thursday" to (DayOfWeek.THURSDAY to "TH"),
                "Friday" to (DayOfWeek.FRIDAY to "FR"),
                "Saturday" to (DayOfWeek.SATURDAY to "SA"),
                "Sunday" to (DayOfWeek.SUNDAY to "SU"),
            )

            weeklyClasses.forEach { (dayName, classes) ->
                val (dow, rruleDay) = dayMap[dayName] ?: return@forEach
                val nextDate = today.with(TemporalAdjusters.nextOrSame(dow))

                for (cls in classes) {
                    val startMins = cls.startMinutes
                    val endMins = cls.endMinutes
                    if (endMins <= startMins) continue

                    val startMillis = nextDate
                        .atTime(startMins / 60, startMins % 60)
                        .atZone(zone)
                        .toInstant()
                        .toEpochMilli()
                    val endMillis = nextDate
                        .atTime(endMins / 60, endMins % 60)
                        .atZone(zone)
                        .toInstant()
                        .toEpochMilli()

                    val values = ContentValues().apply {
                        put(CalendarContract.Events.CALENDAR_ID, calendarId)
                        put(CalendarContract.Events.TITLE, "${cls.courseCode} · ${cls.courseName}")
                        put(CalendarContract.Events.EVENT_LOCATION, cls.formattedRoom)
                        put(
                            CalendarContract.Events.DESCRIPTION,
                            "Slot: ${cls.slot}\nFaculty: ${cls.faculty}\nSemester: $semesterName\n[VITAP_PULSE_SYNC]",
                        )
                        put(CalendarContract.Events.DTSTART, startMillis)
                        put(CalendarContract.Events.DTEND, endMillis)
                        put(CalendarContract.Events.EVENT_TIMEZONE, zone.id)
                        put(CalendarContract.Events.RRULE, "FREQ=WEEKLY;BYDAY=$rruleDay;COUNT=16")
                    }
                    if (resolver.insert(CalendarContract.Events.CONTENT_URI, values) != null) {
                        inserted++
                    }
                }
            }
            inserted
        }
    }

    private fun findPrimaryWritableCalendarId(context: Context): Long? {
        val projection = arrayOf(
            CalendarContract.Calendars._ID,
            CalendarContract.Calendars.IS_PRIMARY,
            CalendarContract.Calendars.CALENDAR_ACCESS_LEVEL,
        )
        val cursor = context.contentResolver.query(
            CalendarContract.Calendars.CONTENT_URI,
            projection,
            "${CalendarContract.Calendars.CALENDAR_ACCESS_LEVEL} >= ?",
            arrayOf(CalendarContract.Calendars.CAL_ACCESS_CONTRIBUTOR.toString()),
            "${CalendarContract.Calendars.IS_PRIMARY} DESC",
        ) ?: return null

        cursor.use {
            if (it.moveToFirst()) {
                return it.getLong(0)
            }
        }
        return null
    }
}
