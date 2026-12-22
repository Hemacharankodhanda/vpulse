package com.vitap.pulse.vitap_pulse.feature.timetable

import androidx.compose.runtime.Immutable
import com.vitap.pulse.vitap_pulse.core.model.AcademicCalendarDay
import com.vitap.pulse.vitap_pulse.core.model.TimetableClass
import com.vitap.pulse.vitap_pulse.ui.components.CourseDisplay
import java.time.LocalTime

enum class BlockStatus { DONE, LIVE, NEXT, UPCOMING }

sealed interface TimelineItem {
    val startMinutes: Int
    val endMinutes: Int
    val durationMinutes: Int get() = (endMinutes - startMinutes).coerceAtLeast(0)
}

@Immutable
data class ClassBlock(
    val code: String,
    val name: String,
    val kind: String,
    val room: String,
    val startTime: String,
    val endTime: String,
    override val startMinutes: Int,
    override val endMinutes: Int,
    val periodCount: Int,
    val splitTimes: List<String>,
    val status: BlockStatus,
    val faculty: String,
    val slot: String,
    val primaryPeriod: TimetableClass,
) : TimelineItem {
    val isMerged: Boolean get() = periodCount > 1

    fun accessibilitySentence(): String {
        val statusLabel = when (status) {
            BlockStatus.DONE -> "finished"
            BlockStatus.LIVE -> "in progress"
            BlockStatus.NEXT -> "up next"
            BlockStatus.UPCOMING -> "upcoming"
        }
        val roomSpoken = if (room.isNotBlank()) "room ${room.replace("·", "").replace("  ", " ").trim()}" else "room TBA"
        val mergedNote = if (isMerged) ", $periodCount consecutive periods" else ""
        return "$name, ${kind.lowercase()}$mergedNote, $startTime to $endTime, $roomSpoken, $statusLabel"
    }
}

@Immutable
data class GapBlock(
    val startTime: String,
    val endTime: String,
    override val startMinutes: Int,
    override val endMinutes: Int,
    val compressed: Boolean,
    val label: String,
) : TimelineItem

sealed interface GlanceState {
    @Immutable
    data class BeforeFirstClass(
        val next: ClassBlock,
        val secondsUntil: Int,
        val dayStartMinutes: Int,
    ) : GlanceState

    @Immutable
    data class InClass(
        val current: ClassBlock,
        val secondsElapsed: Int,
        val secondsRemaining: Int,
        val progress: Float,
    ) : GlanceState

    @Immutable
    data class Break(
        val next: ClassBlock,
        val secondsRemaining: Int,
        val progress: Float,
        val gapStartTime: String,
        val gapEndTime: String,
    ) : GlanceState

    @Immutable
    data class DayFinished(
        val completedCount: Int,
        val nextDayLabel: String?,
        val nextClassTime: String?,
    ) : GlanceState

    @Immutable
    data class NoClasses(
        val dayName: String,
        val nextDayLabel: String?,
        val nextClassTime: String?,
    ) : GlanceState

    @Immutable
    data class Holiday(
        val title: String,
        val nextDayLabel: String?,
        val nextClassTime: String?,
    ) : GlanceState
}

@Immutable
data class NowMarker(
    val itemIndex: Int,
    val fraction: Float,
    val timeLabel: String,
)

@Immutable
data class DayModel(
    val items: List<TimelineItem>,
    val glance: GlanceState,
    val nowMarker: NowMarker?,
    val classCount: Int,
    val totalPeriods: Int,
    val dayStartTime: String?,
    val dayEndTime: String?,
)

/**
 * Pure domain builder for a single day's timetable timeline, glance card state,
 * and proportional NOW marker.
 */
fun buildDayModel(
    periods: List<TimetableClass>,
    now: LocalTime,
    calendarEvents: List<AcademicCalendarDay> = emptyList(),
    dayName: String = "",
    isToday: Boolean = true,
    nextDaySummary: Pair<String, String>? = null,
): DayModel {
    val holidayEvent = calendarEvents.firstOrNull { it.isHoliday }
    val isHoliday = holidayEvent != null
    val timeLabel = "${now.hour.toString().padStart(2, '0')}:${now.minute.toString().padStart(2, '0')}"
    val holidayTitle = holidayEvent?.let { ev ->
        ev.description
            .ifBlank { ev.eventType }
            .replace(Regex("""^Holiday\s*-\s*General\s*\(Semester\)\s*-\s*""", RegexOption.IGNORE_CASE), "")
            .replace(Regex("""^Holiday\s*-\s*""", RegexOption.IGNORE_CASE), "")
            .trim()
            .ifBlank { "Holiday" }
    }

    if (periods.isEmpty()) {
        return DayModel(
            items = emptyList(),
            glance = if (isHoliday && holidayTitle != null) {
                GlanceState.Holiday(
                    title = holidayTitle,
                    nextDayLabel = nextDaySummary?.first,
                    nextClassTime = nextDaySummary?.second,
                )
            } else {
                GlanceState.NoClasses(
                    dayName = dayName,
                    nextDayLabel = nextDaySummary?.first,
                    nextClassTime = nextDaySummary?.second,
                )
            },
            nowMarker = null,
            classCount = 0,
            totalPeriods = 0,
            dayStartTime = null,
            dayEndTime = null,
        )
    }

    val sorted = periods.sortedBy { it.startMinutes }
    val nowSec = now.hour * 3600 + now.minute * 60 + now.second
    val nowMin = now.hour * 60 + now.minute

    // Step 1: Merge consecutive periods of the same course & kind with gap <= 10 min.
    data class MutableBlock(
        val primary: TimetableClass,
        val code: String,
        val name: String,
        val kind: String,
        val room: String,
        val startTime: String,
        var endTime: String,
        val startMinutes: Int,
        var endMinutes: Int,
        var periodCount: Int,
        val splitTimes: MutableList<String>,
    )

    val merged = mutableListOf<MutableBlock>()
    for (p in sorted) {
        val parsed = CourseDisplay.parse(p.courseName, p.courseCode, p.courseType)
        val kind = if (p.kind.isNotBlank()) CourseDisplay.deriveKind(p.kind) else parsed.kindLabel
        val room = normalizeRoomFormat(p)
        val last = merged.lastOrNull()
        val gap = if (last != null) p.startMinutes - last.endMinutes else Int.MAX_VALUE
        val canMerge = last != null &&
            last.code.equals(parsed.code, ignoreCase = true) &&
            last.kind.equals(kind, ignoreCase = true) &&
            gap in 0..10

        if (canMerge && last != null) {
            last.splitTimes.add(p.startTime)
            last.endTime = p.endTime
            last.endMinutes = maxOf(last.endMinutes, p.endMinutes)
            last.periodCount += 1
        } else {
            merged.add(
                MutableBlock(
                    primary = p,
                    code = parsed.code,
                    name = parsed.name,
                    kind = kind,
                    room = room,
                    startTime = p.startTime,
                    endTime = p.endTime,
                    startMinutes = p.startMinutes,
                    endMinutes = p.endMinutes,
                    periodCount = 1,
                    splitTimes = mutableListOf(),
                ),
            )
        }
    }

    // Step 2: Determine status per block when viewing a regular (non-holiday) today.
    var nextIndex = -1
    if (isToday && !isHoliday) {
        for (i in merged.indices) {
            val b = merged[i]
            val isLive = nowMin in b.startMinutes until b.endMinutes
            if (!isLive && nowMin < b.startMinutes) {
                nextIndex = i
                break
            }
        }
    }

    val blocks = merged.mapIndexed { idx, b ->
        val status = when {
            !isToday || isHoliday -> BlockStatus.UPCOMING
            nowMin in b.startMinutes until b.endMinutes -> BlockStatus.LIVE
            nowMin >= b.endMinutes -> BlockStatus.DONE
            idx == nextIndex -> BlockStatus.NEXT
            else -> BlockStatus.UPCOMING
        }
        ClassBlock(
            code = b.code,
            name = b.name,
            kind = b.kind,
            room = b.room,
            startTime = b.startTime,
            endTime = b.endTime,
            startMinutes = b.startMinutes,
            endMinutes = b.endMinutes,
            periodCount = b.periodCount,
            splitTimes = b.splitTimes.toList(),
            status = status,
            faculty = CourseDisplay.formatFacultySchool(b.primary.faculty),
            slot = b.primary.slot,
            primaryPeriod = b.primary,
        )
    }

    // Step 3: Interleave GapBlocks between ClassBlocks.
    val items = mutableListOf<TimelineItem>()
    for (i in blocks.indices) {
        items.add(blocks[i])
        val next = blocks.getOrNull(i + 1)
        if (next != null) {
            val gapMins = next.startMinutes - blocks[i].endMinutes
            if (gapMins > 0) {
                items.add(
                    GapBlock(
                        startTime = blocks[i].endTime,
                        endTime = next.startTime,
                        startMinutes = blocks[i].endMinutes,
                        endMinutes = next.startMinutes,
                        compressed = gapMins < 15,
                        label = "Free · ${formatGapDuration(gapMins)}",
                    ),
                )
            }
        }
    }

    // Step 4: Compute NowMarker (hidden on holidays and non-today tabs).
    val nowMarker = if (isToday && !isHoliday) {
        val liveIdx = items.indexOfFirst { it is ClassBlock && nowMin in it.startMinutes until it.endMinutes }
        val gapIdx = if (liveIdx == -1) {
            items.indexOfFirst { it is GapBlock && nowMin in it.startMinutes until it.endMinutes }
        } else -1
        val targetIdx = if (liveIdx != -1) liveIdx else gapIdx
        if (targetIdx != -1) {
            val item = items[targetIdx]
            val spanSec = ((item.endMinutes - item.startMinutes) * 60).coerceAtLeast(1).toFloat()
            val frac = ((nowSec - item.startMinutes * 60) / spanSec).coerceIn(0f, 1f)
            NowMarker(itemIndex = targetIdx, fraction = frac, timeLabel = timeLabel)
        } else null
    } else null

    // Step 5: Compute GlanceState.
    val liveBlock = blocks.firstOrNull { it.status == BlockStatus.LIVE }
    val nextBlock = blocks.firstOrNull { it.status == BlockStatus.NEXT }
    val doneCount = blocks.count { it.status == BlockStatus.DONE }
    val glance = when {
        isHoliday && holidayTitle != null -> GlanceState.Holiday(
            title = holidayTitle,
            nextDayLabel = nextDaySummary?.first,
            nextClassTime = nextDaySummary?.second,
        )
        !isToday -> GlanceState.BeforeFirstClass(
            next = blocks.first(),
            secondsUntil = 0,
            dayStartMinutes = blocks.first().startMinutes,
        )
        liveBlock != null -> {
            val totalSec = ((liveBlock.endMinutes - liveBlock.startMinutes) * 60).coerceAtLeast(1)
            val elapsed = (nowSec - liveBlock.startMinutes * 60).coerceIn(0, totalSec)
            val remaining = (liveBlock.endMinutes * 60 - nowSec).coerceAtLeast(0)
            GlanceState.InClass(
                current = liveBlock,
                secondsElapsed = elapsed,
                secondsRemaining = remaining,
                progress = elapsed.toFloat() / totalSec.toFloat(),
            )
        }
        nextBlock != null && doneCount > 0 -> {
            val prev = blocks.lastOrNull { it.endMinutes <= nextBlock.startMinutes }
            val gapStartMin = prev?.endMinutes ?: nextBlock.startMinutes
            val gapStartLabel = prev?.endTime ?: nextBlock.startTime
            val totalGapSec = ((nextBlock.startMinutes - gapStartMin) * 60).coerceAtLeast(1)
            val remaining = (nextBlock.startMinutes * 60 - nowSec).coerceAtLeast(0)
            val progress = (remaining.toFloat() / totalGapSec.toFloat()).coerceIn(0f, 1f)
            GlanceState.Break(
                next = nextBlock,
                secondsRemaining = remaining,
                progress = progress,
                gapStartTime = gapStartLabel,
                gapEndTime = nextBlock.startTime,
            )
        }
        nextBlock != null -> {
            val until = (nextBlock.startMinutes * 60 - nowSec).coerceAtLeast(0)
            GlanceState.BeforeFirstClass(
                next = nextBlock,
                secondsUntil = until,
                dayStartMinutes = nextBlock.startMinutes,
            )
        }
        else -> GlanceState.DayFinished(
            completedCount = doneCount,
            nextDayLabel = nextDaySummary?.first,
            nextClassTime = nextDaySummary?.second,
        )
    }

    return DayModel(
        items = items,
        glance = glance,
        nowMarker = nowMarker,
        classCount = blocks.size,
        totalPeriods = periods.size,
        dayStartTime = blocks.first().startTime,
        dayEndTime = blocks.last().endTime,
    )
}

fun normalizeRoomFormat(cls: TimetableClass): String {
    val raw = cls.formattedRoom.ifBlank { cls.venue }.trim()
    if (raw.isEmpty()) return ""
    // Convert "CB326" or "CB-326" or "CB 326" -> "CB · 326"
    val normalized = raw.replace("·", "-").replace(Regex("""\s+"""), "")
    val match = Regex("""^([A-Za-z]+)-?(\d+[A-Za-z]?)$""").matchEntire(normalized)
    return if (match != null) {
        "${match.groupValues[1].uppercase()} · ${match.groupValues[2].uppercase()}"
    } else {
        raw.replace(Regex("""\s*[-·]\s*"""), " · ")
    }
}

fun formatGapDuration(mins: Int): String {
    val h = mins / 60
    val m = mins % 60
    return when {
        h > 0 && m > 0 -> "${h}h ${m}m"
        h > 0 -> "${h}h"
        else -> "${m}m"
    }
}
