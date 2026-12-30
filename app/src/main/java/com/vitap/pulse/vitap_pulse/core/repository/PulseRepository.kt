package com.vitap.pulse.vitap_pulse.core.repository

import android.content.Context
import com.vitap.pulse.vitap_pulse.TimetableWidgetProvider
import com.vitap.pulse.vitap_pulse.core.model.*
import com.vitap.pulse.vitap_pulse.core.storage.DownloadsRepository
import com.vitap.pulse.vitap_pulse.core.storage.SecurePreferences
import com.vitap.pulse.vitap_pulse.core.vtop.*
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.async
import kotlinx.coroutines.coroutineScope
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.flow.update
import kotlinx.coroutines.withContext
import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.Json
import java.time.LocalDate
import java.time.LocalTime
import java.time.format.DateTimeFormatter

sealed interface UiState<out T> {
    data object Loading : UiState<Nothing>
    data class Data<T>(val value: T) : UiState<T>
    data class Error(val message: String) : UiState<Nothing>
}

data class AttendanceSimState(
    val missOffsets: Map<String, Int> = emptyMap(),
    val attendOffsets: Map<String, Int> = emptyMap(),
)

data class CoursePageState(
    val courses: List<CoursePageCourse> = emptyList(),
    val isLoadingCourses: Boolean = false,
    val isBatchDownloading: Boolean = false,
    val batchCompleted: Int = 0,
    val batchTotal: Int = 0,
    val batchCurrentTitle: String? = null,
    val error: String? = null,
)

class PulseRepository(
    private val appContext: Context,
    val prefs: SecurePreferences,
    val vtop: VtopSessionService,
    val downloads: DownloadsRepository,
) {
    private val json = Json { ignoreUnknownKeys = true }

    private val _isLoggedIn = MutableStateFlow(prefs.getCredentials() != null)
    val isLoggedIn: StateFlow<Boolean> = _isLoggedIn.asStateFlow()

    private val _semesters = MutableStateFlow(prefs.getSemesters())
    val semesters: StateFlow<List<SemesterInfo>> = _semesters.asStateFlow()

    private val _selectedSemester = MutableStateFlow(prefs.getSelectedSemester())
    val selectedSemester: StateFlow<SemesterInfo?> = _selectedSemester.asStateFlow()

    private val _dashboard = MutableStateFlow<UiState<DashboardData>>(UiState.Loading)
    val dashboard: StateFlow<UiState<DashboardData>> = _dashboard.asStateFlow()

    private val _campus = MutableStateFlow<UiState<CampusHubData>>(UiState.Loading)
    val campus: StateFlow<UiState<CampusHubData>> = _campus.asStateFlow()

    private val _coursePage = MutableStateFlow(CoursePageState())
    val coursePage: StateFlow<CoursePageState> = _coursePage.asStateFlow()

    private val _downloadedItems = MutableStateFlow<List<DownloadedItem>>(emptyList())
    val downloadedItems: StateFlow<List<DownloadedItem>> = _downloadedItems.asStateFlow()

    private val _attendanceSim = MutableStateFlow(AttendanceSimState())
    val attendanceSim: StateFlow<AttendanceSimState> = _attendanceSim.asStateFlow()

    private val _themeMode = MutableStateFlow(prefs.getDarkThemeMode())
    val themeMode: StateFlow<Int> = _themeMode.asStateFlow()

    private val _designStyle = MutableStateFlow(prefs.getDesignStyle())
    val designStyle: StateFlow<Int> = _designStyle.asStateFlow()

    private val _colorPalette = MutableStateFlow(prefs.getColorPalette())
    val colorPalette: StateFlow<Int> = _colorPalette.asStateFlow()

    private val _lastCalendarSyncMs = MutableStateFlow(prefs.getLastCalendarSyncMs())
    val lastCalendarSyncMs: StateFlow<Long> = _lastCalendarSyncMs.asStateFlow()

    init {
        _selectedSemester.value?.let { sem ->
            prefs.getDashboardCache(sem.id)?.let { _dashboard.value = UiState.Data(it) }
            prefs.getCampusCache(sem.id)?.let { cached ->
                val withFaculty = if (cached.facultyList.none { it.name.isNotBlank() }) {
                    cached.copy(facultyList = loadStaticFacultyList())
                } else cached
                _campus.value = UiState.Data(withFaculty)
            }
        }
    }

    fun setThemeMode(mode: Int) {
        prefs.setDarkThemeMode(mode)
        _themeMode.value = mode
    }

    fun setDesignStyle(style: Int) {
        prefs.setDesignStyle(style)
        _designStyle.value = style
    }

    fun setColorPalette(palette: Int) {
        prefs.setColorPalette(palette)
        _colorPalette.value = palette
    }

    fun markCalendarSynced() {
        val now = System.currentTimeMillis()
        prefs.setLastCalendarSyncMs(now)
        _lastCalendarSyncMs.value = now
    }

    fun setMissOffset(courseKey: String, offset: Int) {
        _attendanceSim.update { cur ->
            val next = cur.missOffsets.toMutableMap()
            if (offset <= 0) next.remove(courseKey) else next[courseKey] = offset
            cur.copy(missOffsets = next)
        }
    }

    fun setAttendOffset(courseKey: String, offset: Int) {
        _attendanceSim.update { cur ->
            val next = cur.attendOffsets.toMutableMap()
            if (offset <= 0) next.remove(courseKey) else next[courseKey] = offset
            cur.copy(attendOffsets = next)
        }
    }

    fun resetSimulation(courseKey: String) {
        _attendanceSim.update { cur ->
            cur.copy(
                missOffsets = cur.missOffsets - courseKey,
                attendOffsets = cur.attendOffsets - courseKey,
            )
        }
    }

    suspend fun loginAndBootstrap(username: String, password: String): List<SemesterInfo> {
        prefs.clearVtopSession()
        vtop.reset()
        val sems = vtop.executeRust(username, password) {
            RustVtopMappers.toSemesters(vtop.fetchRustPage<RustSemesterData>("semesters"))
        }
        prefs.saveCredentials(username, password)
        _isLoggedIn.value = true
        if (sems.isNotEmpty()) {
            prefs.saveSemesters(sems)
            _semesters.value = sems
            if (_selectedSemester.value == null) {
                selectSemester(sems.first())
            }
        }
        return sems
    }

    suspend fun loginWithBrowserSession(
        usernameHint: String,
        passwordHint: String,
        resolvedRegNo: String,
        sessionJson: String,
    ): List<SemesterInfo> {
        val finalUser = resolvedRegNo.trim().uppercase().ifBlank { usernameHint.trim().uppercase() }
        val finalPass = passwordHint.ifBlank { "browser-session" }
        prefs.clearVtopSession()
        vtop.reset()
        vtop.adoptBrowserSession(finalUser, finalPass, sessionJson)
        val sems = vtop.executeRust(finalUser, finalPass) {
            RustVtopMappers.toSemesters(vtop.fetchRustPage<RustSemesterData>("semesters"))
        }
        prefs.saveCredentials(finalUser, finalPass)
        _isLoggedIn.value = true
        if (sems.isNotEmpty()) {
            prefs.saveSemesters(sems)
            _semesters.value = sems
            if (_selectedSemester.value == null) {
                selectSemester(sems.first())
            }
        }
        return sems
    }

    suspend fun selectSemester(semester: SemesterInfo) {
        prefs.saveSelectedSemester(semester)
        _selectedSemester.value = semester
        _coursePage.value = CoursePageState()
        _dashboard.value = prefs.getDashboardCache(semester.id)?.let { UiState.Data(it) } ?: UiState.Loading
        _campus.value = prefs.getCampusCache(semester.id)?.let { cached ->
            val withFaculty = if (cached.facultyList.none { it.name.isNotBlank() }) {
                cached.copy(facultyList = loadStaticFacultyList())
            } else cached
            UiState.Data(withFaculty)
        } ?: UiState.Loading
        refreshDashboard(force = true)
    }

    suspend fun refreshDashboard(force: Boolean = false) {
        val creds = prefs.getCredentials() ?: return
        val sem = _selectedSemester.value ?: return
        if (!force && _dashboard.value is UiState.Data) return
        if (_dashboard.value !is UiState.Data) _dashboard.value = UiState.Loading

        runCatching {
            vtop.executeRust(creds.first, creds.second) {
                coroutineScope {
                    val profileDef = async {
                        catchPageOrDefault(StudentProfile(registrationNumber = creds.first)) {
                            val p = vtop.fetchRustPage<RustStudentProfile>("profile")
                            val m = catchPageOrDefault(null) { vtop.fetchRustPage<RustMentorData>("mentor") }
                            RustVtopMappers.toProfile(p, m)
                        }
                    }
                    val attendanceDef = async {
                        RustVtopMappers.toAttendance(vtop.fetchRustPage<RustAttendanceData>("attendance", sem.id))
                    }
                    val timetableDef = async {
                        RustVtopMappers.toTimetable(vtop.fetchRustPage<RustTimetableData>("timetable", sem.id))
                    }
                    val gradesDef = async {
                        catchPageOrDefault(GradeHistory()) {
                            RustVtopMappers.toGradeHistory(vtop.fetchRustPage<RustGradeHistoryData>("grade_history"))
                        }
                    }
                    val examsDef = async {
                        catchPageOrDefault(emptyList()) {
                            RustVtopMappers.toExamSchedule(vtop.fetchRustPage<RustExamScheduleData>("exam_schedule", sem.id))
                        }
                    }
                    val marksDef = async {
                        catchPageOrDefault(emptyList()) {
                            RustVtopMappers.toMarks(vtop.fetchRustPage<RustMarksData>("marks", sem.id))
                        }
                    }

                    DashboardData(
                        profile = profileDef.await(),
                        attendance = attendanceDef.await(),
                        timetable = timetableDef.await(),
                        gradeHistory = gradesDef.await(),
                        examSchedule = examsDef.await(),
                        marks = marksDef.await(),
                    )
                }
            }
        }.onSuccess { data ->
            prefs.saveDashboardCache(sem.id, data)
            _dashboard.value = UiState.Data(data)
            updateTimetableWidget(data.timetable)
        }.onFailure { err ->
            if (err is CancellationException) throw err
            if (_dashboard.value !is UiState.Data) {
                _dashboard.value = UiState.Error(err.message ?: "Failed to load dashboard")
            }
        }
    }

    suspend fun fetchAttendanceDetail(courseId: String, courseType: String): List<AttendanceDetailRecord> {
        val creds = prefs.getCredentials() ?: return emptyList()
        val sem = _selectedSemester.value ?: return emptyList()
        return vtop.executeRust(creds.first, creds.second) {
            RustVtopMappers.toAttendanceDetails(
                vtop.fetchRustPage<RustFullAttendanceData>("attendance_detail", sem.id, courseId, courseType),
            )
        }
    }

    suspend fun refreshCampus(force: Boolean = false) {
        val creds = prefs.getCredentials()
        val sem = _selectedSemester.value
        if (creds == null || sem == null) {
            if (_campus.value !is UiState.Data) {
                _campus.value = UiState.Data(CampusHubData(facultyList = loadStaticFacultyList()))
            }
            return
        }
        if (!force && _campus.value is UiState.Data) return
        if (_campus.value !is UiState.Data) _campus.value = UiState.Loading

        val staticFaculty = loadStaticFacultyList()
        val todayStr = LocalDate.now().format(DateTimeFormatter.ofPattern("dd/MM/yyyy"))

        runCatching {
            vtop.executeRust(creds.first, creds.second) {
                coroutineScope {
                    val genOutingDef = async { catchPageOrDefault(RustGeneralOutingData()) { vtop.fetchRustPage<RustGeneralOutingData>("general_outing") } }
                    val wkOutingDef = async { catchPageOrDefault(RustWeekendOutingData()) { vtop.fetchRustPage<RustWeekendOutingData>("weekend_outing") } }
                    val bioDef = async { catchPageOrDefault(emptyList()) { RustVtopMappers.toBiometrics(vtop.fetchRustPage<RustBiometricData>("biometrics", arg1 = todayStr)) } }
                    val calDef = async { catchPageOrDefault(emptyList()) { RustVtopMappers.toCalendar(vtop.fetchRustPage<RustAcademicCalendarData>("calendar", sem.id)) } }
                    val mentorDef = async { catchPageOrDefault(null) { vtop.fetchRustPage<RustMentorData>("mentor") } }

                    // Finance & Digital Assignments fallback (OkHttp-only; never abort Rust fetches if OkHttp fails)
                    val extrasDef = async<Triple<List<PendingFee>, List<FeeReceipt>, List<AssignmentItem>>> {
                        try {
                            vtop.executeKotlinFallback(creds.first, creds.second) { c ->
                                Triple(
                                    runCatching { c.getPendingFees() }.getOrDefault(emptyList()),
                                    runCatching { c.getFeeReceipts() }.getOrDefault(emptyList()),
                                    runCatching { c.getDigitalAssignments(sem.id) }.getOrDefault(emptyList()),
                                )
                            }
                        } catch (e: CancellationException) {
                            throw e
                        } catch (_: Throwable) {
                            Triple(emptyList(), emptyList(), emptyList())
                        }
                    }

                    val mMap = mentorDef.await()?.details?.associate { it.label.uppercase() to it.value }.orEmpty()
                    val mentorInfo = if (mMap.isNotEmpty()) {
                        MentorInfo(
                            id = mMap["FACULTY ID"] ?: "",
                            name = mMap["FACULTY NAME"] ?: "",
                            designation = mMap["FACULTY DESIGNATION"] ?: "",
                            school = mMap["SCHOOL"] ?: "",
                            cabin = mMap["CABIN"] ?: "",
                            email = mMap["FACULTY EMAIL"] ?: "",
                            phone = mMap["FACULTY MOBILE NUMBER"] ?: "",
                        )
                    } else null

                    val (pending, receipts, assignments) = extrasDef.await()
                    CampusHubData(
                        outings = RustVtopMappers.toOutings(genOutingDef.await(), wkOutingDef.await()),
                        biometrics = bioDef.await(),
                        pendingFees = pending,
                        feeReceipts = receipts,
                        assignments = assignments,
                        facultyList = staticFaculty,
                        mentor = mentorInfo,
                        calendarDays = calDef.await(),
                    )
                }
            }
        }.onSuccess { data ->
            prefs.saveCampusCache(sem.id, data)
            _campus.value = UiState.Data(data)
        }.onFailure { err ->
            if (err is CancellationException) throw err
            if (_campus.value !is UiState.Data) {
                _campus.value = UiState.Error(err.message ?: "Failed to load campus services")
            }
        }
    }

    private inline fun <T> catchPageOrDefault(fallback: T, block: () -> T): T = try {
        block()
    } catch (e: CancellationException) {
        throw e
    } catch (e: VtopSessionExpiredException) {
        throw e
    } catch (_: Throwable) {
        fallback
    }

    suspend fun fetchBiometricsForDate(date: LocalDate): List<BiometricLog> {
        val creds = prefs.getCredentials() ?: return emptyList()
        val formatted = date.format(DateTimeFormatter.ofPattern("dd/MM/yyyy"))
        return vtop.executeRust(creds.first, creds.second) {
            RustVtopMappers.toBiometrics(vtop.fetchRustPage<RustBiometricData>("biometrics", arg1 = formatted))
        }
    }

    suspend fun fetchFacultyDetails(base: FacultyMember): FacultyMember {
        val creds = prefs.getCredentials() ?: return base
        return runCatching {
            vtop.executeRust(creds.first, creds.second) {
                val rustDetail = runCatching {
                    vtop.fetchRustPage<RustFacultyDetailData>("faculty_detail", arg1 = base.id)
                }.getOrNull()
                if (rustDetail != null && (rustDetail.name.isNotBlank() || rustDetail.cabin.isNotBlank() || rustDetail.email.isNotBlank() || rustDetail.openHours.isNotEmpty())) {
                    RustVtopMappers.toFacultyMember(base, rustDetail)
                } else {
                    vtop.executeKotlinFallback(creds.first, creds.second) { client ->
                        client.getFacultyDetails(base)
                    }
                }
            }
        }.getOrDefault(base)
    }

    suspend fun loadCoursePageCourses() {
        val creds = prefs.getCredentials() ?: return
        val sem = _selectedSemester.value ?: return
        _coursePage.update { it.copy(isLoadingCourses = true, error = null) }
        runCatching {
            vtop.executeRust(creds.first, creds.second) {
                RustVtopMappers.toCoursePageCourses(vtop.fetchRustPage<RustCoursePageCourses>("course_page_courses", sem.id))
            }
        }.onSuccess { courses ->
            _coursePage.update { it.copy(courses = courses, isLoadingCourses = false, error = null) }
        }.onFailure { err ->
            if (err is CancellationException) throw err
            _coursePage.update { it.copy(isLoadingCourses = false, error = err.message ?: "Failed to load courses") }
        }
    }

    suspend fun loadTeachersForCourse(course: CoursePageCourse) {
        val creds = prefs.getCredentials() ?: return
        val sem = _selectedSemester.value ?: return
        _coursePage.update { state ->
            state.copy(
                courses = state.courses.map {
                    if (it.uniqueKey == course.uniqueKey) it.copy(isLoadingTeachers = true) else it
                },
            )
        }
        runCatching {
            vtop.executeRust(creds.first, creds.second) {
                RustVtopMappers.toCourseTeachers(
                    vtop.fetchRustPage<RustCoursePageClasses>("course_page_classes", sem.id, course.classId),
                )
            }
        }.onSuccess { teachers ->
            _coursePage.update { state ->
                state.copy(
                    courses = state.courses.map {
                        if (it.uniqueKey == course.uniqueKey) {
                            it.copy(teachers = teachers, teachersLoaded = true, isLoadingTeachers = false)
                        } else {
                            it
                        }
                    },
                )
            }
        }.onFailure { err ->
            if (err is CancellationException) throw err
            _coursePage.update { state ->
                state.copy(
                    courses = state.courses.map {
                        if (it.uniqueKey == course.uniqueKey) it.copy(isLoadingTeachers = false) else it
                    },
                )
            }
        }
    }

    suspend fun fetchCourseMaterials(
        courseCode: String,
        courseTitle: String,
        classId: String,
        erpId: String,
    ): List<CourseMaterialItem> {
        val creds = prefs.getCredentials() ?: return emptyList()
        val sem = _selectedSemester.value ?: return emptyList()
        return vtop.executeRust(creds.first, creds.second) {
            val detail = vtop.fetchRustPage<RustCoursePageDetail>("course_page_detail", sem.id, erpId, classId)
            RustVtopMappers.toCourseMaterials(detail, courseCode, courseTitle)
        }
    }

    suspend fun downloadAllMaterialsForSemester(): Int {
        val creds = prefs.getCredentials() ?: return 0
        val sem = _selectedSemester.value ?: return 0
        val courses = _coursePage.value.courses.ifEmpty {
            vtop.executeRust(creds.first, creds.second) {
                RustVtopMappers.toCoursePageCourses(vtop.fetchRustPage<RustCoursePageCourses>("course_page_courses", sem.id))
            }
        }
        if (courses.isEmpty()) return 0

        _coursePage.update {
            it.copy(
                courses = courses,
                isBatchDownloading = true,
                batchCompleted = 0,
                batchTotal = courses.size,
                batchCurrentTitle = "Fetching course materials...",
            )
        }

        var downloadedCount = 0
        courses.forEachIndexed { idx, course ->
            _coursePage.update { it.copy(batchCompleted = idx, batchCurrentTitle = course.courseTitle) }
            val teachers = runCatching {
                vtop.executeRust(creds.first, creds.second) {
                    RustVtopMappers.toCourseTeachers(
                        vtop.fetchRustPage<RustCoursePageClasses>("course_page_classes", sem.id, course.classId),
                    )
                }
            }.getOrDefault(emptyList())
            val firstTeacher = teachers.firstOrNull()
            val materials = runCatching {
                fetchCourseMaterials(
                    course.courseCode,
                    course.courseTitle,
                    firstTeacher?.classId?.ifEmpty { course.classId } ?: course.classId,
                    firstTeacher?.erpId ?: course.erpId,
                )
            }.getOrDefault(emptyList())

            for (mat in materials) {
                if (runCatching { downloadMaterial(mat) }.getOrNull() != null) {
                    downloadedCount++
                }
            }
        }

        _coursePage.update {
            it.copy(isBatchDownloading = false, batchCompleted = courses.size, batchCurrentTitle = null)
        }
        return downloadedCount
    }

    suspend fun downloadMaterial(item: CourseMaterialItem): DownloadedItem? {
        val creds = prefs.getCredentials() ?: return null
        val bytes = vtop.executeRust(creds.first, creds.second) {
            withContext(Dispatchers.IO) {
                RustVtopBridge.nativeDownloadCourseFile(item.downloadUrl)
            }
        }
        if (bytes.isEmpty()) return null
        val saved = downloads.saveFile(
            id = item.id,
            title = item.title,
            subtitle = item.topic.ifEmpty { item.date },
            courseName = "${item.courseCode} · ${item.courseTitle}",
            fileName = item.fileName,
            bytes = bytes,
            category = DownloadCategory.MATERIALS,
        )
        _downloadedItems.value = downloads.loadAll()
        return saved
    }

    suspend fun downloadOutpass(pass: OutingPass): DownloadedItem? {
        val url = pass.downloadUrl ?: return null
        val creds = prefs.getCredentials() ?: return null
        val parts = url.split(":")
        val kind = parts.getOrElse(0) { "general" }
        val passId = parts.getOrElse(1) { pass.id }
        val bytes = vtop.executeRust(creds.first, creds.second) {
            withContext(Dispatchers.IO) {
                RustVtopBridge.nativeDownloadOutingPass(kind, passId)
            }
        }
        if (bytes.isEmpty()) return null
        val saved = downloads.saveFile(
            id = "pass_${pass.id}",
            title = "${pass.type} Outpass · ${pass.placeOfVisit}",
            subtitle = "${pass.fromDate} → ${pass.toDate}",
            courseName = "Outpasses",
            fileName = "Outpass_${pass.id}.pdf",
            bytes = bytes,
            category = DownloadCategory.PASSES,
        )
        _downloadedItems.value = downloads.loadAll()
        return saved
    }

    suspend fun applyWeekendOuting(
        place: String,
        purpose: String,
        dateDdMmmYyyy: String,
        timeSlot: String,
        contactNumber: String,
    ): String {
        val creds = prefs.getCredentials() ?: error("Not signed in")
        val res = vtop.executeRust(creds.first, creds.second) {
            val raw = withContext(Dispatchers.IO) {
                RustVtopBridge.nativeApplyWeekendOuting(place, purpose, dateDdMmmYyyy, timeSlot, contactNumber)
            }
            RustVtopBridge.decodeOrThrow<RustOutingApplyResult>(raw)
        }
        refreshCampus(force = true)
        return res.message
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
        val creds = prefs.getCredentials() ?: error("Not signed in")
        val res = vtop.executeRust(creds.first, creds.second) {
            val raw = withContext(Dispatchers.IO) {
                RustVtopBridge.nativeApplyGeneralOuting(
                    place,
                    purpose,
                    outDateDdMmmYyyy,
                    (outHour.toIntOrNull() ?: 9).toByte(),
                    (outMin.toIntOrNull() ?: 0).toByte(),
                    inDateDdMmmYyyy,
                    (inHour.toIntOrNull() ?: 18).toByte(),
                    (inMin.toIntOrNull() ?: 0).toByte(),
                )
            }
            RustVtopBridge.decodeOrThrow<RustOutingApplyResult>(raw)
        }
        refreshCampus(force = true)
        return res.message
    }

    suspend fun refreshDownloads() {
        _downloadedItems.value = downloads.loadAll()
    }

    suspend fun deleteDownload(id: String) {
        _downloadedItems.value = downloads.deleteItem(id)
    }

    fun signOut() {
        vtop.reset()
        prefs.clearAll()
        _isLoggedIn.value = false
        _semesters.value = emptyList()
        _selectedSemester.value = null
        _dashboard.value = UiState.Loading
        _campus.value = UiState.Loading
        _coursePage.value = CoursePageState()
    }

    fun getStaticFaculty(): List<FacultyMember> = loadStaticFacultyList()

    @Serializable
    private data class StaticFacultyAsset(
        @SerialName("emp_id") val empId: String = "",
        @SerialName("faculty_name") val facultyName: String = "",
        val designation: String = "",
        @SerialName("school_or_centre") val schoolOrCentre: String = "",
        val cabin: String = "",
        val email: String = "",
    )

    private fun loadStaticFacultyList(): List<FacultyMember> {
        return runCatching {
            val raw = appContext.assets.open("faculty_list.json").bufferedReader().use { it.readText() }
            json.decodeFromString<List<StaticFacultyAsset>>(raw).map {
                FacultyMember(
                    id = it.empId,
                    name = it.facultyName,
                    designation = it.designation,
                    school = it.schoolOrCentre,
                    cabin = it.cabin,
                    email = it.email,
                )
            }
        }.getOrDefault(emptyList())
    }

    private fun updateTimetableWidget(weekly: Map<String, List<TimetableClass>>) {
        val todayName = TimetableClass.dayNames[(LocalDate.now().dayOfWeek.value - 1).coerceIn(0, 6)]
        val now = LocalTime.now()
        val nowMin = now.hour * 60 + now.minute
        val todayClasses = (weekly[todayName] ?: emptyList()).sortedBy { it.startMinutes }

        val ongoing = todayClasses.firstOrNull { it.isOngoingAt(now, todayName) }
        val next = todayClasses.firstOrNull { it.startMinutes > nowMin }

        when {
            ongoing != null -> TimetableWidgetProvider.saveAndUpdate(
                context = appContext,
                status = "ONGOING",
                course = ongoing.courseName,
                room = ongoing.formattedRoom,
                time = "${ongoing.startTime} – ${ongoing.endTime}",
            )
            next != null -> TimetableWidgetProvider.saveAndUpdate(
                context = appContext,
                status = "NEXT CLASS",
                course = next.courseName,
                room = next.formattedRoom,
                time = "${next.startTime} – ${next.endTime}",
            )
            else -> TimetableWidgetProvider.saveAndUpdate(
                context = appContext,
                status = "DONE TODAY",
                course = "No more classes today",
                room = "",
                time = "VIT-AP Pulse",
            )
        }
    }
}
