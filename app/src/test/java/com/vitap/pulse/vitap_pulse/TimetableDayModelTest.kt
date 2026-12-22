package com.vitap.pulse.vitap_pulse

import com.vitap.pulse.vitap_pulse.core.model.AcademicCalendarDay
import com.vitap.pulse.vitap_pulse.core.model.TimetableClass
import com.vitap.pulse.vitap_pulse.feature.timetable.BlockStatus
import com.vitap.pulse.vitap_pulse.feature.timetable.ClassBlock
import com.vitap.pulse.vitap_pulse.feature.timetable.GapBlock
import com.vitap.pulse.vitap_pulse.feature.timetable.GlanceState
import com.vitap.pulse.vitap_pulse.feature.timetable.buildDayModel
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import java.time.LocalTime

class TimetableDayModelTest {

    private fun tuesdayFixture(): List<TimetableClass> = listOf(
        TimetableClass(
            day = "Tuesday",
            startTime = "09:00",
            endTime = "09:50",
            courseName = "STS2011 - Qualitative Skills - Theory",
            courseCode = "STS2011",
            kind = "Theory",
            roomNo = "326",
            block = "CB",
        ),
        TimetableClass(
            day = "Tuesday",
            startTime = "09:50",
            endTime = "10:40",
            courseName = "MAT1010 - Probability and Statistics - Embedded Lab",
            courseCode = "MAT1010",
            kind = "Lab",
            roomNo = "121",
            block = "CB",
        ),
        TimetableClass(
            day = "Tuesday",
            startTime = "10:40",
            endTime = "11:30",
            courseName = "MAT1010 - Probability and Statistics - Embedded Lab",
            courseCode = "MAT1010",
            kind = "Lab",
            roomNo = "121",
            block = "CB",
        ),
        TimetableClass(
            day = "Tuesday",
            startTime = "14:00",
            endTime = "14:50",
            courseName = "ECE3005 - CMOS VLSI Design - Embedded Theory",
            courseCode = "ECE3005",
            kind = "Theory",
            roomNo = "220",
            block = "CB",
        ),
        TimetableClass(
            day = "Tuesday",
            startTime = "15:00",
            endTime = "15:50",
            courseName = "ECE2016 - Engineering Electromagnetics - Theory",
            courseCode = "ECE2016",
            kind = "Theory",
            roomNo = "109",
            block = "CB",
        ),
        TimetableClass(
            day = "Tuesday",
            startTime = "16:00",
            endTime = "16:50",
            courseName = "ECE2006 - Communication Systems - Theory",
            courseCode = "ECE2006",
            kind = "Theory",
            roomNo = "226",
            block = "CB",
        ),
        TimetableClass(
            day = "Tuesday",
            startTime = "18:00",
            endTime = "18:50",
            courseName = "MAT1010 - Probability and Statistics - Theory",
            courseCode = "MAT1010",
            kind = "Theory",
            roomNo = "113",
            block = "CB",
        ),
    )

    @Test
    fun mergesConsecutiveLabAndFormatsNamesAndRooms() {
        val model = buildDayModel(tuesdayFixture(), LocalTime.of(8, 0), dayName = "Tuesday")
        val classes = model.items.filterIsInstance<ClassBlock>()
        assertEquals(6, classes.size)

        val matLab = classes[1]
        assertEquals("MAT1010", matLab.code)
        assertEquals("Lab", matLab.kind)
        assertEquals(2, matLab.periodCount)
        assertEquals(listOf("10:40"), matLab.splitTimes)
        assertEquals("09:50", matLab.startTime)
        assertEquals("11:30", matLab.endTime)
        assertEquals("CB · 121", matLab.room)

        val cmos = classes[2]
        assertEquals("ECE3005", cmos.code)
        assertEquals("CMOS VLSI Design", cmos.name)
        assertEquals("Theory", cmos.kind)
        assertEquals("CB · 220", cmos.room)
    }

    @Test
    fun beforeFirstClass_at0800() {
        val model = buildDayModel(tuesdayFixture(), LocalTime.of(8, 0), dayName = "Tuesday")
        assertTrue(model.glance is GlanceState.BeforeFirstClass)
        val g = model.glance as GlanceState.BeforeFirstClass
        assertEquals("STS2011", g.next.code)
        assertEquals(3600, g.secondsUntil)
        assertNull(model.nowMarker)
    }

    @Test
    fun inClass_at0920() {
        val model = buildDayModel(tuesdayFixture(), LocalTime.of(9, 20), dayName = "Tuesday")
        assertTrue(model.glance is GlanceState.InClass)
        val g = model.glance as GlanceState.InClass
        assertEquals("STS2011", g.current.code)
        assertEquals(20 * 60, g.secondsElapsed)
        assertEquals(30 * 60, g.secondsRemaining)
        assertNotNull(model.nowMarker)
        assertEquals(0, model.nowMarker!!.itemIndex)
    }

    @Test
    fun inMergedLab_at1100() {
        val model = buildDayModel(tuesdayFixture(), LocalTime.of(11, 0), dayName = "Tuesday")
        assertTrue(model.glance is GlanceState.InClass)
        val g = model.glance as GlanceState.InClass
        assertEquals("MAT1010", g.current.code)
        assertEquals("Lab", g.current.kind)
        assertEquals(70 * 60, g.secondsElapsed)
        assertEquals(30 * 60, g.secondsRemaining)
    }

    @Test
    fun break_at1345_nextIsEce3005_remaining15m() {
        val model = buildDayModel(tuesdayFixture(), LocalTime.of(13, 45), dayName = "Tuesday")
        assertTrue(model.glance is GlanceState.Break)
        val g = model.glance as GlanceState.Break
        assertEquals("ECE3005", g.next.code)
        assertEquals(15 * 60, g.secondsRemaining)

        val gap = model.items.filterIsInstance<GapBlock>().first { !it.compressed }
        assertEquals("Free · 2h 30m", gap.label)
        assertNotNull(model.nowMarker)
        assertEquals("13:45", model.nowMarker!!.timeLabel)
    }

    @Test
    fun inClass_at1410() {
        val model = buildDayModel(tuesdayFixture(), LocalTime.of(14, 10), dayName = "Tuesday")
        assertTrue(model.glance is GlanceState.InClass)
        val g = model.glance as GlanceState.InClass
        assertEquals("ECE3005", g.current.code)
        assertEquals(BlockStatus.LIVE, g.current.status)
    }

    @Test
    fun dayFinished_at1900() {
        val model = buildDayModel(
            tuesdayFixture(),
            LocalTime.of(19, 0),
            dayName = "Tuesday",
            nextDaySummary = "Wed" to "09:00",
        )
        assertTrue(model.glance is GlanceState.DayFinished)
        val g = model.glance as GlanceState.DayFinished
        assertEquals(6, g.completedCount)
        assertEquals("Wed", g.nextDayLabel)
        assertEquals("09:00", g.nextClassTime)
        assertNull(model.nowMarker)
    }

    @Test
    fun noClassesDay() {
        val model = buildDayModel(emptyList(), LocalTime.of(10, 0), dayName = "Sunday")
        assertTrue(model.glance is GlanceState.NoClasses)
        assertTrue(model.items.isEmpty())
        assertNull(model.nowMarker)
    }

    @Test
    fun holidayDay() {
        val holiday = AcademicCalendarDay(
            date = "22-DEC-2026",
            eventType = "Holiday",
            description = "Holiday - General (Semester) - Winter Vacation",
            isHoliday = true,
        )
        val model = buildDayModel(
            tuesdayFixture(),
            LocalTime.of(10, 0),
            calendarEvents = listOf(holiday),
            dayName = "Tuesday",
        )
        assertTrue(model.glance is GlanceState.Holiday)
        assertEquals("Winter Vacation", (model.glance as GlanceState.Holiday).title)
        val classes = model.items.filterIsInstance<ClassBlock>()
        assertEquals(6, classes.size)
        assertTrue(classes.all { it.status == BlockStatus.UPCOMING })
        assertNull(model.nowMarker)
    }
}
