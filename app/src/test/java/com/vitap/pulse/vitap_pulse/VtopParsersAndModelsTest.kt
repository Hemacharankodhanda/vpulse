package com.vitap.pulse.vitap_pulse

import com.vitap.pulse.vitap_pulse.core.model.AttendanceItem
import com.vitap.pulse.vitap_pulse.core.vtop.VtopCookies
import com.vitap.pulse.vitap_pulse.core.vtop.VtopHtmlParsers
import com.vitap.pulse.vitap_pulse.core.vtop.VtopSessionService
import com.vitap.pulse.vitap_pulse.feature.auth.buildPersistedSessionJson
import com.vitap.pulse.vitap_pulse.feature.auth.mergeVtopCookieHeaders
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class VtopParsersAndModelsTest {

    @Test
    fun vtopCookiesJar_handlesRfc6265AndWebViewMerge() {
        val jar = VtopCookies.Jar(storeFile = null)
        jar.setCookies(
            "https://vtop.vitap.ac.in/vtop/login",
            listOf("JSESSIONID=sess123; Path=/vtop; Secure; HttpOnly"),
        )
        assertEquals("JSESSIONID=sess123", jar.cookie("https://vtop.vitap.ac.in/vtop/content"))
        assertNull(jar.cookie("http://vtop.vitap.ac.in/vtop/content"))
        assertTrue(jar.mergeCookieHeader("https://vtop.vitap.ac.in/vtop", "JSESSIONID=sess123; cf_clearance=cf456"))
        val header = jar.cookie("https://vtop.vitap.ac.in/vtop/content") ?: ""
        assertTrue(header.contains("JSESSIONID=sess123"))
        assertTrue(header.contains("cf_clearance=cf456"))
        jar.clear()
        assertNull(jar.cookie("https://vtop.vitap.ac.in/vtop/content"))
    }

    @Test
    fun persistedSessionJson_mergesCookiesAndFormatsRustFields() {
        val merged = mergeVtopCookieHeaders(
            "JSESSIONID=abc123; Path=/",
            "JSESSIONID=abc123; cf_clearance=xyz999",
        )
        assertTrue(merged.contains("JSESSIONID=abc123"))
        assertTrue(merged.contains("cf_clearance=xyz999"))

        val json = buildPersistedSessionJson(
            registrationNumber = " 22bce0001 ",
            csrfToken = "tok-123",
            cookies = merged,
            nowEpochMs = 1_700_000_000_000L,
        )
        assertTrue(json.contains("\"username\":\"22BCE0001\""))
        assertTrue(json.contains("\"registration_number\":\"22BCE0001\""))
        assertTrue(json.contains("\"csrf_token\":\"tok-123\""))
        assertTrue(json.contains("\"saved_at_epoch_ms\":1700000000000"))
    }

    @Test
    fun otpInputFilter_stripsSpacesControlCharsAndValidatesLength() {
        assertEquals("-n@ENK3-%", VtopSessionService.filterOtpInput(" - n @ E N K 3 - % \n"))
        assertEquals("a".repeat(64), VtopSessionService.filterOtpInput("a".repeat(80)))
        assertFalse(VtopSessionService.isOtpCodeValid("abc"))
        assertTrue(VtopSessionService.isOtpCodeValid(" % @ K A u p F @ W 9 "))
    }

    @Test
    fun attendanceMath_computesBunkBudgetAndNeeded() {
        val safe = AttendanceItem(
            courseCode = "CSE2001",
            attendedClasses = 20,
            totalClasses = 25,
            attendancePercentage = 80.0,
        )
        assertEquals(1, safe.marginToBunk(75.0))
        assertEquals(0, safe.classesNeededToReach(75.0))
        assertEquals(20.0 / 26.0 * 100.0, safe.projectPercentage(additionalMissed = 1), 0.01)

        val danger = AttendanceItem(
            courseCode = "CSE3003",
            attendedClasses = 13,
            totalClasses = 20,
            attendancePercentage = 65.0,
        )
        assertEquals(0, danger.marginToBunk(75.0))
        assertEquals(8, danger.classesNeededToReach(75.0))
    }

    @Test
    fun parseCoursePageCoursesHtml_extractsCourses() {
        val html = """
            <select id="courseCode" name="courseCode">
              <option value="">-- Choose Course --</option>
              <option value="AP2025264000388">CSE1008 - Theory of Computation - TH</option>
              <option value="AP2025264000421">CSE4004 - Web Technologies - ELA</option>
            </select>
        """.trimIndent()
        val courses = VtopHtmlParsers.parseCoursePageCoursesHtml(html)
        assertEquals(2, courses.size)
        assertEquals("CSE1008", courses[0].courseCode)
        assertEquals("Theory of Computation", courses[0].courseTitle)
        assertEquals("TH", courses[0].courseType)
        assertEquals("ELA", courses[1].courseType)
    }

    @Test
    fun parseAttendanceHtml_extractsCourseIdAndCounts() {
        val html = """
            <table>
              <tr>
                <td>1</td><td>ALL</td>
                <td>CSE2001 - Object Oriented Programming - ETH</td>
                <td>AP2026271001 - A1+TA1</td>
                <td>Dr. Smith</td>
                <td>19</td><td>25</td><td>76</td><td>Eligible</td>
                <td><a onclick="callStudentAttendanceDetailDisplay('AP202627','12345','C_ID_1','ETH')">View</a></td>
              </tr>
            </table>
        """.trimIndent()
        val items = VtopHtmlParsers.parseAttendanceHtml(html)
        assertEquals(1, items.size)
        assertEquals("CSE2001", items[0].courseCode)
        assertEquals("C_ID_1", items[0].courseId)
        assertEquals("ETH", items[0].courseTypeCode)
        assertEquals(19, items[0].attendedClasses)
        assertEquals(25, items[0].totalClasses)
        assertTrue(items[0].isTheory)
    }
}
