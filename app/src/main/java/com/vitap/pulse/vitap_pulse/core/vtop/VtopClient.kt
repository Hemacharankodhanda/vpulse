package com.vitap.pulse.vitap_pulse.core.vtop

import android.content.Context
import com.vitap.pulse.vitap_pulse.core.model.*
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import okhttp3.*
import okhttp3.MediaType.Companion.toMediaType
import okhttp3.RequestBody.Companion.toRequestBody
import org.jsoup.Jsoup
import java.security.SecureRandom
import java.security.cert.X509Certificate
import java.time.ZoneOffset
import java.time.ZonedDateTime
import java.time.format.DateTimeFormatter
import java.util.concurrent.ConcurrentHashMap
import java.util.concurrent.TimeUnit
import javax.net.ssl.SSLContext
import javax.net.ssl.TrustManager
import javax.net.ssl.X509TrustManager

class VtopClient(
    private val appContext: Context,
    val username: String,
    private val password: String,
    val userAgent: String = DEFAULT_USER_AGENT,
) {
    private val cookieStore = ConcurrentHashMap<String, String>()

    @Volatile
    var csrfToken: String? = null
        private set

    @Volatile
    var authorizedId: String = username.trim().uppercase()
        private set

    @Volatile
    var isAuthenticated: Boolean = false
        private set

    @Volatile
    private var lastResponseUrl: String? = null

    private val client: OkHttpClient = buildHttpClient()

    private fun buildHttpClient(): OkHttpClient {
        val trustManager = object : X509TrustManager {
            override fun checkClientTrusted(chain: Array<out X509Certificate>?, authType: String?) = Unit
            override fun checkServerTrusted(chain: Array<out X509Certificate>?, authType: String?) = Unit
            override fun getAcceptedIssuers(): Array<X509Certificate> = emptyArray()
        }
        val sslContext = SSLContext.getInstance("TLS").apply {
            init(null, arrayOf<TrustManager>(trustManager), SecureRandom())
        }

        val cookieJar = object : CookieJar {
            override fun saveFromResponse(url: HttpUrl, cookies: List<Cookie>) {
                for (c in cookies) {
                    if (c.name.isNotEmpty()) cookieStore[c.name] = c.value
                }
            }

            override fun loadForRequest(url: HttpUrl): List<Cookie> {
                return cookieStore.entries.map { (k, v) ->
                    Cookie.Builder()
                        .name(k)
                        .value(v)
                        .domain(url.host)
                        .path("/")
                        .build()
                }
            }
        }

        return OkHttpClient.Builder()
            .sslSocketFactory(sslContext.socketFactory, trustManager)
            .hostnameVerifier { hostname, _ -> hostname.contains("vitap.ac.in") }
            .cookieJar(cookieJar)
            .followRedirects(true)
            .followSslRedirects(true)
            .connectTimeout(25, TimeUnit.SECONDS)
            .readTimeout(35, TimeUnit.SECONDS)
            .writeTimeout(25, TimeUnit.SECONDS)
            .build()
    }

    private fun Request.Builder.applyVtopHeaders(referer: String?): Request.Builder {
        header("User-Agent", userAgent)
        header("Accept", "text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8")
        header("Accept-Language", "en-US,en;q=0.9")
        header("Upgrade-Insecure-Requests", "1")
        header("Sec-Fetch-Dest", "document")
        header("Sec-Fetch-Mode", "navigate")
        header("Sec-Fetch-Site", "same-origin")
        header("Sec-Fetch-User", "?1")
        header("Priority", "u=0, i")
        if (!referer.isNullOrBlank()) header("Referer", referer)
        return this
    }

    private suspend fun get(pathOrUrl: String, referer: String? = "$BASE_URL/vtop/open/page"): String =
        withContext(Dispatchers.IO) {
            val url = if (pathOrUrl.startsWith("http")) pathOrUrl else "$BASE_URL$pathOrUrl"
            val req = Request.Builder().url(url).get().applyVtopHeaders(referer).build()
            client.newCall(req).execute().use { resp ->
                lastResponseUrl = resp.request.url.toString()
                val body = resp.body?.string().orEmpty()
                extractCsrfFromHtml(body)
                body
            }
        }

    private suspend fun postForm(
        pathOrUrl: String,
        fields: Map<String, String>,
        referer: String? = "$BASE_URL/vtop/content",
    ): String = withContext(Dispatchers.IO) {
        val url = if (pathOrUrl.startsWith("http")) pathOrUrl else "$BASE_URL$pathOrUrl"
        val form = FormBody.Builder().apply {
            for ((k, v) in fields) add(k, v)
        }.build()
        val req = Request.Builder().url(url).post(form).applyVtopHeaders(referer).build()
        client.newCall(req).execute().use { resp ->
            lastResponseUrl = resp.request.url.toString()
            val body = resp.body?.string().orEmpty()
            extractCsrfFromHtml(body)
            body
        }
    }

    private suspend fun postMultipart(
        pathOrUrl: String,
        fields: Map<String, String>,
        referer: String? = "$BASE_URL/vtop/openPage",
    ): String = withContext(Dispatchers.IO) {
        val url = if (pathOrUrl.startsWith("http")) pathOrUrl else "$BASE_URL$pathOrUrl"
        val body = MultipartBody.Builder().setType(MultipartBody.FORM).apply {
            for ((k, v) in fields) addFormDataPart(k, v)
        }.build()
        val req = Request.Builder().url(url).post(body).applyVtopHeaders(referer).build()
        client.newCall(req).execute().use { resp ->
            lastResponseUrl = resp.request.url.toString()
            val respBody = resp.body?.string().orEmpty()
            extractCsrfFromHtml(respBody)
            respBody
        }
    }

    private fun extractCsrfFromHtml(html: String) {
        if (html.isEmpty()) return
        try {
            val doc = Jsoup.parse(html)
            doc.selectFirst("input[name=_csrf]")?.attr("value")?.trim()?.takeIf { it.isNotEmpty() }
                ?.let { csrfToken = it }
            doc.selectFirst("input[name=authorizedIDX]")?.attr("value")?.trim()?.uppercase()
                ?.takeIf { it.isNotEmpty() }
                ?.let { authorizedId = it }
        } catch (_: Exception) {
        }
        if (csrfToken == null) {
            Regex("""name=["']_csrf["'][^>]*value=["']([^"']+)["']""", RegexOption.IGNORE_CASE)
                .find(html)?.groupValues?.getOrNull(1)?.trim()?.takeIf { it.isNotEmpty() }
                ?.let { csrfToken = it }
        }
    }

    private fun isOtpRequired(html: String): Boolean {
        return try {
            val doc = Jsoup.parse(html)
            doc.selectFirst("form#securityOtpForm") != null || doc.selectFirst("input#securityOtpCode") != null
        } catch (_: Exception) {
            false
        }
    }

    private fun looksExpired(html: String): Boolean {
        if (lastResponseUrl?.contains("/login") == true) return true
        val lower = html.lowercase()
        return lower.contains("session expired") ||
            lower.contains("session has expired") ||
            lower.contains("session timed out") ||
            lower.contains("not authorized") ||
            lower.contains("session timeout") ||
            lower.contains("id=\"vtoploginform\"") ||
            lower.contains("name=\"captchastr\"")
    }

    private fun throwIfSessionExpired(html: String) {
        if (looksExpired(html)) {
            isAuthenticated = false
            throw VtopSessionExpiredException()
        }
    }

    fun reset() {
        cookieStore.clear()
        csrfToken = null
        authorizedId = username.trim().uppercase()
        lastResponseUrl = null
        isAuthenticated = false
    }

    suspend fun adoptRustSession(cookieHeader: String, username: String) {
        reset()
        authorizedId = username.trim().uppercase()
        cookieHeader.split(";").forEach { part ->
            val idx = part.indexOf('=')
            if (idx > 0) {
                val k = part.substring(0, idx).trim()
                val v = part.substring(idx + 1).trim()
                if (k.isNotEmpty()) cookieStore[k] = v
            }
        }
        val html = get("/vtop/content")
        throwIfSessionExpired(html)
        isAuthenticated = true
    }

    suspend fun login() {
        val solver = VtopCaptchaSolver.getOrInit(appContext)
        reset()

        val captchaRegex = Regex("""data:image/[^;]+;base64,([A-Za-z0-9+/=\s]+)""")
        for (attempt in 0 until 8) {
            get("/vtop/open/page")
            val preloginHtml = postForm(
                "/vtop/prelogin/setup",
                mapOf("_csrf" to (csrfToken ?: ""), "flag" to "VTOP"),
                referer = "$BASE_URL/vtop/open/page",
            )
            var base64Captcha = captchaRegex.find(preloginHtml)?.groupValues?.getOrNull(1)
            if (base64Captcha.isNullOrBlank()) {
                val capHtml = get("/vtop/get/new/captcha", referer = "$BASE_URL/vtop/login")
                base64Captcha = captchaRegex.find(capHtml)?.groupValues?.getOrNull(1)
            }
            if (base64Captcha.isNullOrBlank()) continue

            val solved = solver.solveFromBase64(base64Captcha)
            val loginHtml = postForm(
                "/vtop/login",
                mapOf(
                    "_csrf" to (csrfToken ?: ""),
                    "username" to username.trim().uppercase(),
                    "password" to password,
                    "captchaStr" to solved,
                ),
                referer = "$BASE_URL/vtop/login",
            )

            if (isOtpRequired(loginHtml)) {
                throw VtopLoginOtpRequiredException()
            }

            val doc = Jsoup.parse(loginHtml)
            val errorText = doc.selectFirst("span.text-danger.text-center[role=alert], .text-danger")
                ?.text()?.trim().orEmpty()
            if (errorText.contains("Invalid User", ignoreCase = true) ||
                errorText.contains("Invalid Password", ignoreCase = true) ||
                errorText.contains("Locked", ignoreCase = true)
            ) {
                throw VtopInvalidCredentialsException(errorText)
            }
            if (errorText.contains("Captcha", ignoreCase = true)) {
                continue
            }

            if (!looksExpired(loginHtml)) {
                get("/vtop/content", referer = "$BASE_URL/vtop/login")
                isAuthenticated = true
                return
            }
        }
        throw VtopAuthenticationException("Unable to solve VTOP CAPTCHA after multiple attempts.")
    }

    suspend fun verifyLoginOtp(otpCode: String) {
        val resp = postMultipart(
            "/vtop/validateSecurityOtp",
            mapOf("_csrf" to (csrfToken ?: ""), "otpCode" to otpCode.trim()),
            referer = "$BASE_URL/vtop/login",
        )
        val upper = resp.uppercase()
        if (upper.contains("\"INVALID\"")) {
            throw VtopAuthenticationException("Invalid OTP code.")
        }
        if (upper.contains("\"EXPIRED\"")) {
            throw VtopAuthenticationException("OTP has expired. Please resend.")
        }
        val redirectMatch = Regex(""""redirectUrl"\s*:\s*"([^"]+)"""").find(resp)
        val redirectPath = redirectMatch?.groupValues?.getOrNull(1) ?: "/vtop/content"
        get(redirectPath, referer = "$BASE_URL/vtop/login")
        isAuthenticated = true
    }

    suspend fun resendLoginOtp() {
        postMultipart(
            "/vtop/resendSecurityOtp",
            mapOf("_csrf" to (csrfToken ?: "")),
            referer = "$BASE_URL/vtop/login",
        )
    }

    private fun gmtTimestamp(): String =
        DateTimeFormatter.RFC_1123_DATE_TIME.format(ZonedDateTime.now(ZoneOffset.UTC))

    suspend fun getSemesters(): List<SemesterInfo> {
        val endpoints = listOf(
            "/vtop/academics/common/StudentTimeTable",
            "/vtop/academics/common/StudentAttendance",
            "/vtop/examinations/StudentMarkView",
            "/vtop/examinations/StudExamSchedule",
            "/vtop/examinations/examGradeView/StudentGradeHistory",
        )
        for (ep in endpoints) {
            val html = postForm(
                ep,
                mapOf(
                    "verifyMenu" to "true",
                    "authorizedID" to authorizedId,
                    "_csrf" to (csrfToken ?: ""),
                    "nocache" to System.currentTimeMillis().toString(),
                ),
            )
            throwIfSessionExpired(html)
            val parsed = VtopHtmlParsers.parseSemestersHtml(html)
            if (parsed.isNotEmpty()) return parsed
        }
        return emptyList()
    }

    suspend fun getAttendance(semesterId: String): List<AttendanceItem> {
        val html = postForm(
            "/vtop/processViewStudentAttendance",
            mapOf(
                "_csrf" to (csrfToken ?: ""),
                "semesterSubId" to semesterId,
                "authorizedID" to authorizedId,
            ),
        )
        throwIfSessionExpired(html)
        return VtopHtmlParsers.parseAttendanceHtml(html)
    }

    suspend fun getAttendanceDetail(
        semesterId: String,
        courseId: String,
        courseType: String,
    ): List<AttendanceDetailRecord> {
        val html = postForm(
            "/vtop/processViewAttendanceDetail",
            mapOf(
                "_csrf" to (csrfToken ?: ""),
                "semesterSubId" to semesterId,
                "registerNumber" to authorizedId,
                "courseId" to courseId,
                "courseType" to courseType,
                "authorizedID" to authorizedId,
                "x" to gmtTimestamp(),
            ),
        )
        throwIfSessionExpired(html)
        return VtopHtmlParsers.parseAttendanceDetailHtml(html)
    }

    suspend fun getTimetable(semesterId: String): Map<String, List<TimetableClass>> {
        val html = postForm(
            "/vtop/processViewTimeTable",
            mapOf(
                "_csrf" to (csrfToken ?: ""),
                "semesterSubId" to semesterId,
                "authorizedID" to authorizedId,
            ),
        )
        throwIfSessionExpired(html)
        return VtopHtmlParsers.parseTimetableHtml(html)
    }

    suspend fun getProfile(): StudentProfile {
        val html = postForm(
            "/vtop/studentsRecord/StudentProfileAllView",
            mapOf(
                "_csrf" to (csrfToken ?: ""),
                "authorizedID" to authorizedId,
                "nocache" to "@(new Date().getTime())",
            ),
        )
        throwIfSessionExpired(html)
        return VtopHtmlParsers.parseProfileHtml(html, authorizedId)
    }

    suspend fun getGradeHistory(): GradeHistory {
        val html = postForm(
            "/vtop/examinations/examGradeView/StudentGradeHistory",
            mapOf(
                "verifyMenu" to "true",
                "_csrf" to (csrfToken ?: ""),
                "authorizedID" to authorizedId,
                "nocache" to "@(new Date().getTime())",
            ),
        )
        throwIfSessionExpired(html)
        return VtopHtmlParsers.parseGradeHistoryHtml(html)
    }

    suspend fun getMarks(semesterId: String): List<CourseMarks> {
        val html = postMultipart(
            "/vtop/examinations/doStudentMarkView",
            mapOf(
                "authorizedID" to authorizedId,
                "semesterSubId" to semesterId,
                "_csrf" to (csrfToken ?: ""),
            ),
        )
        throwIfSessionExpired(html)
        return VtopHtmlParsers.parseMarksHtml(html)
    }

    suspend fun getExamSchedule(semesterId: String): List<ExamScheduleGroup> {
        val html = postMultipart(
            "/vtop/examinations/doSearchExamScheduleForStudent",
            mapOf(
                "authorizedID" to authorizedId,
                "semesterSubId" to semesterId,
                "_csrf" to (csrfToken ?: ""),
            ),
        )
        throwIfSessionExpired(html)
        return VtopHtmlParsers.parseExamScheduleHtml(html)
    }

    suspend fun getCoursePageCourses(semesterId: String): List<CoursePageCourse> {
        postForm(
            "/vtop/academics/common/StudentCoursePage",
            mapOf(
                "verifyMenu" to "true",
                "authorizedID" to authorizedId,
                "_csrf" to (csrfToken ?: ""),
                "nocache" to "@(new Date().getTime())",
            ),
        )
        val html = postForm(
            "/vtop/getCourseForCoursePage",
            mapOf(
                "_csrf" to (csrfToken ?: ""),
                "paramReturnId" to "getCourseForCoursePage",
                "semSubId" to semesterId,
                "authorizedID" to authorizedId,
                "x" to gmtTimestamp(),
            ),
        )
        throwIfSessionExpired(html)
        return VtopHtmlParsers.parseCoursePageCoursesHtml(html)
    }

    suspend fun getCourseTeachers(semesterId: String, classId: String): List<CourseTeacherSlot> {
        val html = postForm(
            "/vtop/getSlotIdForCoursePage",
            mapOf(
                "_csrf" to (csrfToken ?: ""),
                "classId" to classId,
                "praType" to "source",
                "paramReturnId" to "getSlotIdForCoursePage",
                "semSubId" to semesterId,
                "authorizedID" to authorizedId,
                "x" to gmtTimestamp(),
            ),
        )
        throwIfSessionExpired(html)
        return VtopHtmlParsers.parseCourseTeachersHtml(html)
    }

    suspend fun getCourseMaterials(
        semesterId: String,
        courseCode: String,
        courseTitle: String,
        classId: String,
        erpId: String = "",
    ): List<CourseMaterialItem> {
        val fields = mutableMapOf(
            "_csrf" to (csrfToken ?: ""),
            "semSubId" to semesterId,
            "authorizedID" to authorizedId,
            "x" to gmtTimestamp(),
        )
        if (erpId.isNotBlank()) fields["erpId"] = erpId
        if (classId.isNotBlank()) fields["classId"] = classId
        val html = postForm("/vtop/processViewStudentCourseDetail", fields)
        throwIfSessionExpired(html)
        return VtopHtmlParsers.parseCourseMaterialsHtml(html, courseCode, courseTitle)
    }

    suspend fun downloadBinary(pathOrUrl: String): Pair<ByteArray, String?> =
        withContext(Dispatchers.IO) {
            val url = if (pathOrUrl.startsWith("http")) {
                pathOrUrl
            } else {
                val sep = if (pathOrUrl.contains("?")) "&" else "?"
                "$BASE_URL$pathOrUrl${sep}authorizedID=$authorizedId&_csrf=${csrfToken ?: ""}"
            }
            val req = Request.Builder().url(url).get().applyVtopHeaders("$BASE_URL/vtop/content").build()
            client.newCall(req).execute().use { resp ->
                val disposition = resp.header("Content-Disposition")
                val filename = disposition?.let {
                    Regex("""filename="?([^";]+)"?""", RegexOption.IGNORE_CASE).find(it)?.groupValues?.getOrNull(1)
                }
                val bytes = resp.body?.bytes() ?: ByteArray(0)
                bytes to filename
            }
        }

    suspend fun getBiometrics(fromDateDdMmYyyy: String): List<BiometricLog> {
        val html = postForm(
            "/vtop/getStudBioHistory",
            mapOf(
                "_csrf" to (csrfToken ?: ""),
                "fromDate" to fromDateDdMmYyyy,
                "authorizedID" to authorizedId,
                "x" to gmtTimestamp(),
            ),
        )
        throwIfSessionExpired(html)
        return VtopHtmlParsers.parseBiometricsHtml(html)
    }

    suspend fun getOutings(): List<OutingPass> {
        val generalHtml = postForm(
            "/vtop/hostel/StudentGeneralOuting",
            mapOf(
                "_csrf" to (csrfToken ?: ""),
                "authorizedID" to authorizedId,
                "x" to gmtTimestamp(),
            ),
        )
        throwIfSessionExpired(generalHtml)
        val weekendHtml = postForm(
            "/vtop/hostel/StudentWeekendOuting",
            mapOf(
                "verifyMenu" to "true",
                "_csrf" to (csrfToken ?: ""),
                "authorizedID" to authorizedId,
                "nocache" to System.currentTimeMillis().toString(),
            ),
        )
        return VtopHtmlParsers.parseGeneralOutingsHtml(generalHtml) +
            VtopHtmlParsers.parseWeekendOutingsHtml(weekendHtml)
    }

    suspend fun applyWeekendOuting(
        place: String,
        purpose: String,
        dateDdMmmYyyy: String,
        timeSlot: String,
        contactNumber: String,
    ): String {
        val formHtml = postForm(
            "/vtop/hostel/StudentWeekendOuting",
            mapOf(
                "verifyMenu" to "true",
                "_csrf" to (csrfToken ?: ""),
                "authorizedID" to authorizedId,
                "nocache" to System.currentTimeMillis().toString(),
            ),
        )
        throwIfSessionExpired(formHtml)
        val doc = Jsoup.parse(formHtml)
        val fields = linkedMapOf(
            "BookingId" to (doc.selectFirst("input[name=BookingId]")?.attr("value") ?: ""),
            "regNo" to authorizedId,
            "name" to (doc.selectFirst("input[name=name]")?.attr("value") ?: ""),
            "gender" to (doc.selectFirst("input[name=gender]")?.attr("value") ?: ""),
            "hostelBlock" to (doc.selectFirst("input[name=hostelBlock]")?.attr("value") ?: ""),
            "roomNo" to (doc.selectFirst("input[name=roomNo]")?.attr("value") ?: ""),
            "parentContactNumber" to (doc.selectFirst("input[name=parentContactNumber]")?.attr("value") ?: ""),
            "outPlace" to place.trim(),
            "purposeOfVisit" to purpose.trim(),
            "outingDate" to dateDdMmmYyyy,
            "outTime" to timeSlot,
            "contactNumber" to contactNumber.trim(),
            "_csrf" to (csrfToken ?: ""),
            "x" to gmtTimestamp(),
        )
        val resp = postForm("/vtop/hostel/saveOutingForm", fields)
        throwIfSessionExpired(resp)
        return Jsoup.parse(resp).selectFirst(".alert, .text-success, .text-danger")?.text()?.trim()
            ?: "Weekend outing request submitted."
    }

    suspend fun applyGeneralOuting(
        place: String,
        purpose: String,
        outDateDdMmmYyyy: String,
        outHour: String,
        outMin: String,
        inDateDdMmmYyyy: String,
        inHour: String,
        inMin: String,
    ): String {
        val formHtml = postForm(
            "/vtop/hostel/StudentGeneralOuting",
            mapOf(
                "_csrf" to (csrfToken ?: ""),
                "authorizedID" to authorizedId,
                "x" to gmtTimestamp(),
            ),
        )
        throwIfSessionExpired(formHtml)
        val doc = Jsoup.parse(formHtml)
        val fields = linkedMapOf(
            "LeaveId" to (doc.selectFirst("input[name=LeaveId]")?.attr("value") ?: ""),
            "regNo" to authorizedId,
            "name" to (doc.selectFirst("input[name=name]")?.attr("value") ?: ""),
            "gender" to (doc.selectFirst("input[name=gender]")?.attr("value") ?: ""),
            "hostelBlock" to (doc.selectFirst("input[name=hostelBlock]")?.attr("value") ?: ""),
            "roomNo" to (doc.selectFirst("input[name=roomNo]")?.attr("value") ?: ""),
            "parentContactNumber" to (doc.selectFirst("input[name=parentContactNumber]")?.attr("value") ?: ""),
            "outPlace" to place.trim(),
            "purposeOfVisit" to purpose.trim(),
            "outDate" to outDateDdMmmYyyy,
            "outTimeHr" to outHour,
            "outTimeMin" to outMin,
            "inDate" to inDateDdMmmYyyy,
            "inTimeHr" to inHour,
            "inTimeMin" to inMin,
            "_csrf" to (csrfToken ?: ""),
            "x" to gmtTimestamp(),
        )
        val resp = postForm("/vtop/hostel/saveGeneralOutingForm", fields)
        throwIfSessionExpired(resp)
        return Jsoup.parse(resp).selectFirst(".alert, .text-success, .text-danger")?.text()?.trim()
            ?: "General outing request submitted."
    }

    suspend fun getPendingFees(): List<PendingFee> {
        val html = postForm(
            "/vtop/finance/Payments",
            mapOf(
                "verifyMenu" to "true",
                "_csrf" to (csrfToken ?: ""),
                "authorizedID" to authorizedId,
                "nocache" to System.currentTimeMillis().toString(),
            ),
        )
        throwIfSessionExpired(html)
        return VtopHtmlParsers.parsePendingPaymentsHtml(html)
    }

    suspend fun getFeeReceipts(): List<FeeReceipt> {
        val html = postForm(
            "/vtop/p2p/getReceiptsApplno",
            mapOf(
                "verifyMenu" to "true",
                "_csrf" to (csrfToken ?: ""),
                "authorizedID" to authorizedId,
                "nocache" to System.currentTimeMillis().toString(),
            ),
        )
        throwIfSessionExpired(html)
        return VtopHtmlParsers.parsePaymentReceiptsHtml(html)
    }

    suspend fun getDigitalAssignments(semesterId: String): List<AssignmentItem> {
        val html = postForm(
            "/vtop/examinations/doDigitalAssignment",
            mapOf(
                "authorizedID" to authorizedId,
                "semesterSubId" to semesterId,
                "_csrf" to (csrfToken ?: ""),
            ),
        )
        throwIfSessionExpired(html)
        return VtopHtmlParsers.parseDigitalAssignmentsHtml(html)
    }

    suspend fun getAcademicCalendar(semesterId: String): List<AcademicCalendarDay> {
        val monthsHtml = postForm(
            "/vtop/getListForSemester",
            mapOf(
                "_csrf" to (csrfToken ?: ""),
                "authorizedID" to authorizedId,
                "x" to gmtTimestamp(),
                "paramReturnId" to "getListForSemester",
                "semSubId" to semesterId,
                "classGroupId" to "COMB",
            ),
        )
        throwIfSessionExpired(monthsHtml)
        val monthRefs = VtopHtmlParsers.parseCalendarMonthRefsHtml(monthsHtml)
        val allDays = mutableListOf<AcademicCalendarDay>()
        for (calDate in monthRefs) {
            val monthHtml = postForm(
                "/vtop/processViewCalendar",
                mapOf(
                    "_csrf" to (csrfToken ?: ""),
                    "authorizedID" to authorizedId,
                    "x" to gmtTimestamp(),
                    "calDate" to calDate,
                    "semSubId" to semesterId,
                    "classGroupId" to "COMB",
                ),
            )
            allDays.addAll(VtopHtmlParsers.parseCalendarMonthHtml(monthHtml))
        }
        return allDays
    }

    suspend fun getFacultyDetails(base: FacultyMember): FacultyMember {
        val attempts = listOf(
            "/vtop/hrms/EmployeeSearch1ForStudent" to mapOf(
                "_csrf" to (csrfToken ?: ""),
                "empId" to base.id,
                "authorizedID" to authorizedId,
                "x" to gmtTimestamp(),
            ),
            "/vtop/hrms/getEmployeeDetails" to mapOf(
                "_csrf" to (csrfToken ?: ""),
                "authorizedID" to authorizedId,
                "empId" to base.id,
                "x" to gmtTimestamp(),
            ),
        )
        for ((ep, fields) in attempts) {
            val html = runCatching { postForm(ep, fields) }.getOrNull() ?: continue
            if (!looksExpired(html)) {
                val parsed = VtopHtmlParsers.parseFacultyDetailsHtml(html, base)
                if (parsed != base) return parsed
            }
        }
        return base
    }

    companion object {
        const val BASE_URL = "https://vtop.vitap.ac.in"
        const val DEFAULT_USER_AGENT =
            "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36"
    }
}
