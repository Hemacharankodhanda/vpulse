package com.vitap.pulse.vitap_pulse

import androidx.compose.material3.darkColorScheme
import androidx.compose.material3.lightColorScheme
import androidx.compose.ui.graphics.Color
import com.vitap.pulse.vitap_pulse.ui.components.CourseDisplay
import com.vitap.pulse.vitap_pulse.ui.theme.AppTheme
import com.vitap.pulse.vitap_pulse.ui.theme.DesignStyle
import com.vitap.pulse.vitap_pulse.ui.theme.SemanticColors
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class DesignSystemTest {

    @Test
    fun courseDisplay_parsesCodeNameAndKind() {
        val parsed = CourseDisplay.parse("ECE2003 - Control Systems Engineering - Embedded Theory")
        assertEquals("ECE2003", parsed.code)
        assertEquals("Control Systems Engineering", parsed.name)
        assertEquals("Theory", parsed.kindLabel)
    }

    @Test
    fun courseDisplay_stripsRegIdAndSemesterNoise() {
        val parsed = CourseDisplay.parse("AP202600123 - ECE2003 - Control Systems - Embedded Lab - General (Semester)")
        assertFalse(parsed.name.contains("AP2026"))
        assertFalse(parsed.name.contains("General (Semester)"))
        assertEquals("Lab", parsed.kindLabel)
    }

    @Test
    fun courseDisplay_formatsFacultyWithMiddleDot() {
        assertEquals("Dr. Smith · SENSE", CourseDisplay.formatFacultySchool("Dr. Smith - SENSE"))
    }

    @Test
    fun appTheme_buildsDistinctTokensForAllThreeThemes() {
        val darkScheme = darkColorScheme()
        val lightScheme = lightColorScheme()
        val semDark = SemanticColors.fromColorScheme(darkScheme, isDark = true)
        val semLight = SemanticColors.fromColorScheme(lightScheme, isDark = false)

        val m3 = AppTheme.build(DesignStyle.MATERIAL3, true, darkScheme, semDark, reducedMotion = false)
        val oneUi = AppTheme.build(DesignStyle.ONE_UI, true, darkScheme, semDark, reducedMotion = false)
        val nothing = AppTheme.build(DesignStyle.NOTHING_OS, false, lightScheme, semLight, reducedMotion = true)

        assertFalse(m3.nav.isDocked)
        assertTrue(oneUi.nav.isDocked)
        assertFalse(nothing.nav.isDocked)
        assertTrue(nothing.nav.showRedDot)
        assertEquals(Color(0xFFD71921), nothing.colors.danger)
        assertTrue(nothing.motion.reducedMotion)
        assertEquals(0, nothing.motion.duration(220))
        assertEquals(220, m3.motion.duration(220))
        assertEquals(m3.spacing.screenHorizontal, oneUi.spacing.screenHorizontal)
        assertEquals(oneUi.spacing.screenHorizontal, nothing.spacing.screenHorizontal)
    }
}
