package com.vitap.pulse.vitap_pulse.core.repository

import android.content.Context
import com.vitap.pulse.vitap_pulse.TimetableWidgetProvider
import com.vitap.pulse.vitap_pulse.core.model.*
import com.vitap.pulse.vitap_pulse.core.storage.DownloadsRepository
import com.vitap.pulse.vitap_pulse.core.storage.SecurePreferences
import com.vitap.pulse.vitap_pulse.core.vtop.VtopSessionService
import kotlinx.coroutines.async
import kotlinx.coroutines.coroutineScope
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.flow.update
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

    private val _lastCalendarSyncMs = MutableStateFlow(prefs.getLastCalendarSyncMs())
    val lastCalendarSyncMs: StateFlow<Long> = _lastCalendarSyncMs.asStateFlow()

    init {
        _selectedSemester.value?.let { sem ->
            prefs.getDashboardCache(sem.id)?.let { _dashboard.value = UiState.Data(it) }
            prefs.getCampusCache(sem.id)?.let { _campus.value = UiState.Data(it) }
        }
    }

    fun setThemeMode(mode: Int) {
        prefs.setDarkThemeMode(mode)
        _themeMode.value = mode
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
        val sems = vtop.execute(username, password) { client ->
            client.getSemesters()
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

    suspend fun selectSemester(semester: SemesterInfo) {
        prefs.saveSelectedSemester(semester)
        _selectedSemester.value = semester
        prefs.getDashboardCache(semester.id)?.let { _dashboard.value = UiState.Data(it) }
        prefs.getCampusCache(semester.id)?.let { _campus.value = UiState.Data(it) }
        refreshDashboard(force = true)
    }

    suspend fun refreshDashboard(force: Boolean = false) {
        val creds = prefs.getCredentials() ?: return
        val sem = _selectedSemester.value ?: return
        if (!force && _dashboard.value is UiState.Data) return
        if (_dashboard.value !is UiState.Data) _dashboard.value = UiState.Loading

        runCatching {
            vtop.execute(creds.first, creds.second) { client ->
                coroutineScope {
                    val profileDef = async { runCatching { client.getProfile() }.getOrDefault(StudentProfile(registrationNumber = creds.first)) }
                    val attendanceDef = async { client.getAttendance(sem.id) }
                    val timetableDef = async { client.getTimetable(sem.id) }
                    val gradesDef = async { runCatching { client.getGradeHistory() }.getOrDefault(GradeHistory()) }
                    val examsDef = async { runCatching { client.getExamSchedule(sem.id) }.getOrDefault(emptyList()) }
                    val marksDef = async { runCatching { client.getMarks(sem.id) }.getOrDefault(emptyList()) }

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
            if (_dashboard.value !is UiState.Data) {
                _dashboard.value = UiState.Error(err.message ?: "Failed to load dashboard")
            }
        }
    }

    suspend fun fetchAttendanceDetail(courseId: String, courseType: String): List<AttendanceDetailRecord> {
        val creds = prefs.getCredentials() ?: return emptyList()
        val sem = _selectedSemester.value ?: return emptyList()
        return vtop.execute(creds.first, creds.second) { client ->
            client.getAttendanceDetail(sem.id, courseId, courseType)
        }
    }

    suspend fun refreshCampus(force: Boolean = false) {
        val creds = prefs.getCredentials() ?: return
        val sem = _selectedSemester.value ?: return
        if (!force && _campus.value is UiState.Data) return
        if (_campus.value !is UiState.Data) _campus.value = UiState.Loading

        val staticFaculty = loadStaticFacultyList()
        val todayStr = LocalDate.now().format(DateTimeFormatter.ofPattern("dd/MM/yyyy"))

        runCatching {
            vtop.execute(creds.first, creds.second) { client ->
                coroutineScope {
                    val outingsDef = async { runCatching { client.getOutings() }.getOrDefault(emptyList()) }
                    val bioDef = async { runCatching { client.getBiometrics(todayStr) }.getOrDefault(emptyList()) }
                    val pendingDef = async { runCatching { client.getPendingFees() }.getOrDefault(emptyList()) }
                    val receiptsDef = async { runCatching { client.getFeeReceipts() }.getOrDefault(emptyList()) }
                    val tasksDef = async { runCatching { client.getDigitalAssignments(sem.id) }.getOrDefault(emptyList()) }
                    val calDef = async { runCatching { client.getAcademicCalendar(sem.id) }.getOrDefault(emptyList()) }
                    val profileDef = async { runCatching { client.getProfile() }.getOrNull() }

                    val mentorInfo = profileDef.await()?.mentorDetails?.let { m ->
                        MentorInfo(
                            id = m.facultyId,
                            name = m.facultyName,
                            designation = m.facultyDesignation,
                            school = m.school,
                            cabin = m.cabin,
                            email = m.facultyEmail,
                            phone = m.facultyMobileNumber,
                        )
                    }

                    CampusHubData(
                        outings = outingsDef.await(),
                        biometrics = bioDef.await(),
                        pendingFees = pendingDef.await(),
                        feeReceipts = receiptsDef.await(),
                        assignments = tasksDef.await(),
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
            if (_campus.value !is UiState.Data) {
                _campus.value = UiState.Error(err.message ?: "Failed to load campus services")
            }
        }
    }

    suspend fun fetchBiometricsForDate(date: LocalDate): List<BiometricLog> {
        val creds = prefs.getCredentials() ?: return emptyList()
        val formatted = date.format(DateTimeFormatter.ofPattern("dd/MM/yyyy"))
        return vtop.execute(creds.first, creds.second) { client ->
            client.getBiometrics(formatted)
        }
    }

    suspend fun fetchFacultyDetails(base: FacultyMember): FacultyMember {
        val creds = prefs.getCredentials() ?: return base
        return runCatching {
            vtop.execute(creds.first, creds.second) { client ->
                client.getFacultyDetails(base)
            }
        }.getOrDefault(base)
    }

    suspend fun loadCoursePageCourses() {
        val creds = prefs.getCredentials() ?: return
        val sem = _selectedSemester.value ?: return
        _coursePage.update { it.copy(isLoadingCourses = true, error = null) }
        runCatching {
            vtop.execute(creds.first, creds.second) { client ->
                client.getCoursePageCourses(sem.id)
            }
        }.onSuccess { courses ->
            _coursePage.update { it.copy(courses = courses, isLoadingCourses = false) }
        }.onFailure { err ->
            _coursePage.update { it.copy(isLoadingCourses = false, error = err.message) }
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
            vtop.execute(creds.first, creds.second) { client ->
                client.getCourseTeachers(sem.id, course.classId)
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
        }.onFailure {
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
        return vtop.execute(creds.first, creds.second) { client ->
            client.getCourseMaterials(sem.id, courseCode, courseTitle, classId, erpId)
        }
    }

    suspend fun downloadAllMaterialsForSemester(): Int {
        val creds = prefs.getCredentials() ?: return 0
        val sem = _selectedSemester.value ?: return 0
        val courses = _coursePage.value.courses.ifEmpty {
            vtop.execute(creds.first, creds.second) { it.getCoursePageCourses(sem.id) }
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
            _coursePage.update {
                it.copy(batchCompleted = idx, batchCurrentTitle = course.courseTitle)
            }
            val teachers = runCatching {
                vtop.execute(creds.first, creds.second) { it.getCourseTeachers(sem.id, course.classId) }
            }.getOrDefault(emptyList())
            val firstTeacher = teachers.firstOrNull()
            val materials = runCatching {
                vtop.execute(creds.first, creds.second) {
                    it.getCourseMaterials(
                        sem.id,
                        course.courseCode,
                        course.courseTitle,
                        firstTeacher?.classId?.ifEmpty { course.classId } ?: course.classId,
                        firstTeacher?.erpId ?: course.erpId,
                    )
                }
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

    suspend fun applyWeekendOuting(
        place: String,
        purpose: String,
        dateDdMmmYyyy: String,
        timeSlot: String,
        contactNumber: String,
    ): String {
        val creds = prefs.getCredentials() ?: error("Not signed in")
        val msg = vtop.execute(creds.first, creds.second) {
            it.applyWeekendOuting(place, purpose, dateDdMmmYyyy, timeSlot, contactNumber)
        }
        refreshCampus(force = true)
        return msg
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
        val msg = vtop.execute(creds.first, creds.second) {
            it.applyGeneralOuting(place, purpose, outDateDdMmmYyyy, outHour, outMin, inDateDdMmmYyyy, inHour, inMin)
        }
        refreshCampus(force = true)
        return msg
    }

    suspend fun downloadMaterial(item: CourseMaterialItem): DownloadedItem? {
        val creds = prefs.getCredentials() ?: return null
        val (bytes, serverName) = vtop.execute(creds.first, creds.second) { client ->
            client.downloadBinary(item.downloadUrl)
        }
        if (bytes.isEmpty()) return null
        val saved = downloads.saveFile(
            id = item.id,
            title = item.title,
            subtitle = item.topic.ifEmpty { item.date },
            courseName = "${item.courseCode} · ${item.courseTitle}",
            fileName = serverName ?: item.fileName,
            bytes = bytes,
            category = DownloadCategory.MATERIALS,
        )
        _downloadedItems.value = downloads.loadAll()
        return saved
    }

    suspend fun downloadOutpass(pass: OutingPass): DownloadedItem? {
        val url = pass.downloadUrl ?: return null
        val creds = prefs.getCredentials() ?: return null
        val (bytes, serverName) = vtop.execute(creds.first, creds.second) { client ->
            client.downloadBinary(url)
        }
        if (bytes.isEmpty()) return null
        val saved = downloads.saveFile(
            id = "pass_${pass.id}",
            title = "${pass.type} Outpass · ${pass.placeOfVisit}",
            subtitle = "${pass.fromDate} → ${pass.toDate}",
            courseName = "Outpasses",
            fileName = serverName ?: "Outpass_${pass.id}.pdf",
            bytes = bytes,
            category = DownloadCategory.PASSES,
        )
        _downloadedItems.value = downloads.loadAll()
        return saved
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

    private fun loadStaticFacultyList(): List<FacultyMember> {
        return runCatching {
            val raw = appContext.assets.open("faculty_list.json").bufferedReader().use { it.readText() }
            json.decodeFromString<List<FacultyMember>>(raw)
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
