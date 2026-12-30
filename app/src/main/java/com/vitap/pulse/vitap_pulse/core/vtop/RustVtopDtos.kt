package com.vitap.pulse.vitap_pulse.core.vtop

import com.vitap.pulse.vitap_pulse.core.model.*
import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable

@Serializable
data class RustBridgeEnvelope<T>(
    val ok: Boolean,
    val data: T? = null,
    @SerialName("error_kind") val errorKind: String? = null,
    val error: String? = null,
)

@Serializable
data class RustSemesterInfo(val id: String = "", val name: String = "")

@Serializable
data class RustSemesterData(val semesters: List<RustSemesterInfo> = emptyList())

@Serializable
data class RustAttendanceRecord(
    val serial: String = "",
    val category: String = "",
    @SerialName("course_name") val courseName: String = "",
    @SerialName("course_code") val courseCode: String = "",
    @SerialName("course_type") val courseType: String = "",
    @SerialName("faculty_detail") val facultyDetail: String = "",
    @SerialName("classes_attended") val classesAttended: String = "0",
    @SerialName("total_classes") val totalClasses: String = "0",
    @SerialName("attendance_percentage") val attendancePercentage: String = "0",
    @SerialName("debar_status") val debarStatus: String = "",
    @SerialName("course_id") val courseId: String = "",
)

@Serializable
data class RustAttendanceData(val records: List<RustAttendanceRecord> = emptyList())

@Serializable
data class RustFullAttendanceRecord(
    val serial: String = "",
    val date: String = "",
    val slot: String = "",
    @SerialName("day_time") val dayTime: String = "",
    val status: String = "",
    val remark: String = "",
)

@Serializable
data class RustFullAttendanceData(val records: List<RustFullAttendanceRecord> = emptyList())

@Serializable
data class RustTimetableSlot(
    val serial: String = "",
    val day: String = "",
    val slot: String = "",
    @SerialName("course_code") val courseCode: String = "",
    @SerialName("course_type") val courseType: String = "",
    @SerialName("room_no") val roomNo: String = "",
    val block: String = "",
    @SerialName("start_time") val startTime: String = "",
    @SerialName("end_time") val endTime: String = "",
    val name: String = "",
    val kind: String = "Theory",
    val faculty: String = "",
    val credits: String = "",
)

@Serializable
data class RustTimetableData(val slots: List<RustTimetableSlot> = emptyList())

@Serializable
data class RustProfileField(val label: String = "", val value: String = "")

@Serializable
data class RustProfileGroup(val title: String = "", val fields: List<RustProfileField> = emptyList())

@Serializable
data class RustProfileSection(val title: String = "", val groups: List<RustProfileGroup> = emptyList())

@Serializable
data class RustStudentProfile(
    val name: String = "",
    @SerialName("registration_number") val registrationNumber: String = "",
    @SerialName("vit_email") val vitEmail: String = "",
    val program: String = "",
    val school: String = "",
    val sections: List<RustProfileSection> = emptyList(),
)

@Serializable
data class RustMentorData(val details: List<RustProfileField> = emptyList())

@Serializable
data class RustMarksRecordEach(
    val serial: String = "",
    val markstitle: String = "",
    val maxmarks: String = "0",
    val weightage: String = "0",
    val status: String = "",
    val scoredmark: String = "0",
    val weightagemark: String = "0",
    val remark: String = "",
)

@Serializable
data class RustMarksRecord(
    val serial: String = "",
    val coursecode: String = "",
    val coursetitle: String = "",
    val coursetype: String = "",
    val faculity: String = "",
    val slot: String = "",
    val marks: List<RustMarksRecordEach> = emptyList(),
)

@Serializable
data class RustMarksData(val records: List<RustMarksRecord> = emptyList())

@Serializable
data class RustGradeHistoryRecord(
    @SerialName("course_code") val courseCode: String = "",
    @SerialName("course_title") val courseTitle: String = "",
    @SerialName("course_type") val courseType: String = "",
    val credits: String = "0",
    val grade: String = "",
    @SerialName("exam_month") val examMonth: String = "",
    @SerialName("course_distribution") val courseDistribution: String = "",
)

@Serializable
data class RustGradeHistoryCgpa(
    @SerialName("credits_registered") val creditsRegistered: String = "0",
    @SerialName("credits_earned") val creditsEarned: String = "0",
    val cgpa: String = "0",
)

@Serializable
data class RustGradeHistoryData(
    val records: List<RustGradeHistoryRecord> = emptyList(),
    val cgpa: RustGradeHistoryCgpa = RustGradeHistoryCgpa(),
)

@Serializable
data class RustExamScheduleRecord(
    val serial: String = "",
    val slot: String = "",
    @SerialName("course_name") val courseName: String = "",
    @SerialName("course_code") val courseCode: String = "",
    @SerialName("course_type") val courseType: String = "",
    @SerialName("course_id") val courseId: String = "",
    @SerialName("exam_date") val examDate: String = "",
    @SerialName("exam_session") val examSession: String = "",
    @SerialName("reporting_time") val reportingTime: String = "",
    @SerialName("exam_time") val examTime: String = "",
    val venue: String = "",
    @SerialName("seat_location") val seatLocation: String = "",
    @SerialName("seat_no") val seatNo: String = "",
)

@Serializable
data class RustPerExamScheduleRecord(
    val records: List<RustExamScheduleRecord> = emptyList(),
    @SerialName("exam_type") val examType: String = "",
)

@Serializable
data class RustExamScheduleData(val exams: List<RustPerExamScheduleRecord> = emptyList())

@Serializable
data class RustGeneralOutingRecord(
    val serial: String = "",
    val place: String = "",
    val purpose: String = "",
    @SerialName("from_date") val fromDate: String = "",
    @SerialName("to_date") val toDate: String = "",
    val status: String = "",
    @SerialName("pass_id") val passId: String = "",
)

@Serializable
data class RustGeneralOutingData(val records: List<RustGeneralOutingRecord> = emptyList())

@Serializable
data class RustWeekendOutingRecord(
    val serial: String = "",
    @SerialName("hostel_block") val hostelBlock: String = "",
    @SerialName("room_number") val roomNumber: String = "",
    val place: String = "",
    val purpose: String = "",
    val date: String = "",
    val status: String = "",
    @SerialName("pass_id") val passId: String = "",
)

@Serializable
data class RustWeekendOutingData(val records: List<RustWeekendOutingRecord> = emptyList())

@Serializable
data class RustOutingApplyResult(val applied: Boolean = false, val message: String = "")

@Serializable
data class RustBiometricRecord(
    @SerialName("punch_time") val punchTime: String = "",
    val venue: String = "",
)

@Serializable
data class RustBiometricData(val records: List<RustBiometricRecord> = emptyList())

@Serializable
data class RustCalendarEntry(
    val date: String = "",
    val kind: String = "",
    val group: String = "",
    val note: String = "",
)

@Serializable
data class RustAcademicCalendarData(val entries: List<RustCalendarEntry> = emptyList())

@Serializable
data class RustCoursePageCourse(
    val id: String = "",
    val code: String = "",
    val title: String = "",
    @SerialName("course_type") val courseType: String = "",
)

@Serializable
data class RustCoursePageCourses(val courses: List<RustCoursePageCourse> = emptyList())

@Serializable
data class RustCoursePageClass(
    @SerialName("class_id") val classId: String = "",
    @SerialName("erp_id") val erpId: String = "",
    @SerialName("course_code") val courseCode: String = "",
    @SerialName("course_title") val courseTitle: String = "",
    @SerialName("course_type") val courseType: String = "",
    val slot: String = "",
    val faculty: String = "",
)

@Serializable
data class RustCoursePageClasses(val classes: List<RustCoursePageClass> = emptyList())

@Serializable
data class RustCourseMaterial(val label: String = "", val path: String = "")

@Serializable
data class RustCourseLecture(
    val date: String = "",
    val topic: String = "",
    val materials: List<RustCourseMaterial> = emptyList(),
)

@Serializable
data class RustCoursePageDetail(
    @SerialName("all_materials_path") val allMaterialsPath: String = "",
    @SerialName("general_materials_path") val generalMaterialsPath: String = "",
    @SerialName("syllabus_path") val syllabusPath: String = "",
    val lectures: List<RustCourseLecture> = emptyList(),
)

@Serializable
data class RustFacultyOpenHour(
    val day: String = "",
    val timings: String = "",
)

@Serializable
data class RustFacultyDetailData(
    @SerialName("emp_id") val empId: String = "",
    val name: String = "",
    val designation: String = "",
    val department: String = "",
    val school: String = "",
    val email: String = "",
    val cabin: String = "",
    val intercom: String = "",
    val mobile: String = "",
    val research: String = "",
    @SerialName("open_hours") val openHours: List<RustFacultyOpenHour> = emptyList(),
)

object RustVtopMappers {
    fun toSemesters(data: RustSemesterData): List<SemesterInfo> =
        data.semesters.map { SemesterInfo(id = it.id, name = it.name) }

    fun toAttendance(data: RustAttendanceData): List<AttendanceItem> =
        data.records.map { r ->
            val attended = r.classesAttended.trim().toIntOrNull() ?: 0
            val total = r.totalClasses.trim().toIntOrNull() ?: 0
            val pct = r.attendancePercentage.replace("%", "").trim().toDoubleOrNull()
                ?: if (total > 0) attended * 100.0 / total else 0.0
            val ct = r.courseType.trim().uppercase()
            val shortType = when {
                ct == "ELA" || ct.contains("EMBEDDED LAB") -> "ELA"
                ct == "LO" || ct.contains("LAB ONLY") || ct == "LAB" -> "LO"
                ct == "ETH" || ct.contains("EMBEDDED THEORY") -> "ETH"
                ct == "SS" || ct.contains("SOFT SKILL") -> "SS"
                else -> "TH"
            }
            AttendanceItem(
                classNumber = r.serial,
                courseCode = r.courseCode,
                courseName = r.courseName,
                courseType = r.courseType,
                courseTypeCode = shortType,
                courseSlot = r.category,
                faculty = r.facultyDetail,
                attendedClasses = attended,
                totalClasses = total,
                attendancePercentage = pct,
                debarStatus = r.debarStatus,
                courseId = r.courseId,
            )
        }

    fun toAttendanceDetails(data: RustFullAttendanceData): List<AttendanceDetailRecord> =
        data.records.map {
            AttendanceDetailRecord(
                serial = it.serial,
                date = it.date,
                slot = it.slot,
                dayTime = it.dayTime,
                status = it.status,
                remark = it.remark,
            )
        }

    fun toTimetable(data: RustTimetableData): Map<String, List<TimetableClass>> {
        val out = TimetableClass.dayNames.associateWith { mutableListOf<TimetableClass>() }
        val dayMap = mapOf(
            "MON" to "Monday",
            "TUE" to "Tuesday",
            "WED" to "Wednesday",
            "THU" to "Thursday",
            "FRI" to "Friday",
            "SAT" to "Saturday",
            "SUN" to "Sunday",
        )
        for (s in data.slots) {
            val upperDay = s.day.trim().uppercase()
            val fullDay = dayMap.entries.firstOrNull { upperDay.startsWith(it.key) }?.value ?: s.day
            out[fullDay]?.add(
                TimetableClass(
                    day = fullDay,
                    startTime = s.startTime,
                    endTime = s.endTime,
                    courseName = s.name,
                    slot = s.slot,
                    venue = listOf(s.block, s.roomNo).filter { it.isNotBlank() }.joinToString("-"),
                    roomNo = s.roomNo,
                    block = s.block,
                    faculty = s.faculty,
                    courseCode = s.courseCode,
                    courseType = s.courseType,
                    credits = s.credits,
                    kind = s.kind,
                ),
            )
        }
        out.values.forEach { it.sortBy { c -> c.startMinutes } }
        return out
    }

    fun toProfile(p: RustStudentProfile, mentor: RustMentorData?): StudentProfile {
        val allFields = p.sections.flatMap { it.groups }.flatMap { it.fields }
            .associate { it.label.uppercase() to it.value }
        val mFields = mentor?.details?.associate { it.label.uppercase() to it.value }.orEmpty()
        val mentorDetails = if (mFields.isNotEmpty()) {
            MentorDetails(
                facultyId = mFields["FACULTY ID"] ?: "",
                facultyName = mFields["FACULTY NAME"] ?: "",
                facultyDesignation = mFields["FACULTY DESIGNATION"] ?: "",
                school = mFields["SCHOOL"] ?: "",
                cabin = mFields["CABIN"] ?: "",
                facultyDepartment = mFields["FACULTY DEPARTMENT"] ?: "",
                facultyEmail = mFields["FACULTY EMAIL"] ?: "",
                facultyIntercom = mFields["FACULTY INTERCOM"] ?: "",
                facultyMobileNumber = mFields["FACULTY MOBILE NUMBER"] ?: "",
            )
        } else {
            null
        }
        return StudentProfile(
            applicationNumber = allFields["APPLICATION NUMBER"] ?: "",
            registrationNumber = p.registrationNumber,
            studentName = p.name,
            dob = allFields["DATE OF BIRTH"] ?: "",
            gender = allFields["GENDER"] ?: "",
            bloodGroup = allFields["BLOOD GROUP"] ?: "",
            email = p.vitEmail,
            mentorDetails = mentorDetails,
        )
    }

    fun toMarks(data: RustMarksData): List<CourseMarks> =
        data.records.map { r ->
            CourseMarks(
                serialNumber = r.serial,
                courseCode = r.coursecode,
                courseTitle = r.coursetitle,
                courseType = r.coursetype,
                faculty = r.faculity,
                slot = r.slot,
                assessments = r.marks.map { m ->
                    MarkAssessment(
                        serialNumber = m.serial,
                        markTitle = m.markstitle,
                        maxMark = m.maxmarks.toDoubleOrNull() ?: 0.0,
                        weightage = m.weightage.toDoubleOrNull() ?: 0.0,
                        status = m.status,
                        scoredMark = m.scoredmark.toDoubleOrNull() ?: 0.0,
                        weightageMark = m.weightagemark.toDoubleOrNull() ?: 0.0,
                        remark = m.remark,
                    )
                },
            )
        }

    fun toGradeHistory(data: RustGradeHistoryData): GradeHistory =
        GradeHistory(
            creditsRegistered = data.cgpa.creditsRegistered.toDoubleOrNull()?.toInt() ?: 0,
            creditsEarned = data.cgpa.creditsEarned.toDoubleOrNull()?.toInt() ?: 0,
            cgpa = data.cgpa.cgpa.toDoubleOrNull() ?: 0.0,
            courses = data.records.map { r ->
                GradedCourse(
                    courseCode = r.courseCode,
                    courseTitle = r.courseTitle,
                    courseType = r.courseType,
                    credits = r.credits.toDoubleOrNull()?.toInt() ?: 0,
                    grade = r.grade,
                    examMonth = r.examMonth,
                    courseDistribution = r.courseDistribution,
                )
            },
        )

    fun toExamSchedule(data: RustExamScheduleData): List<ExamScheduleGroup> =
        data.exams.map { g ->
            ExamScheduleGroup(
                examType = g.examType,
                subjects = g.records.map { s ->
                    ExamSubject(
                        serialNumber = s.serial,
                        courseCode = s.courseCode,
                        courseName = s.courseName,
                        courseType = s.courseType,
                        courseId = s.courseId,
                        slot = s.slot,
                        examDate = s.examDate,
                        examSession = s.examSession,
                        reportingTime = s.reportingTime,
                        examTime = s.examTime,
                        venue = s.venue,
                        seatLocation = s.seatLocation,
                        seatNumber = s.seatNo,
                    )
                },
            )
        }

    fun toOutings(gen: RustGeneralOutingData, wk: RustWeekendOutingData): List<OutingPass> {
        val g = gen.records.map {
            OutingPass(
                id = it.passId.ifEmpty { it.serial },
                type = "General",
                placeOfVisit = it.place,
                purposeOfVisit = it.purpose,
                fromDate = it.fromDate,
                toDate = it.toDate,
                status = it.status,
                downloadUrl = it.passId.takeIf { id -> id.isNotBlank() }?.let { id -> "general:$id" },
            )
        }
        val w = wk.records.map {
            OutingPass(
                id = it.passId.ifEmpty { it.serial },
                type = "Weekend",
                placeOfVisit = it.place,
                purposeOfVisit = it.purpose,
                fromDate = it.date,
                toDate = it.date,
                status = it.status,
                roomNumber = it.roomNumber,
                hostelBlock = it.hostelBlock,
                downloadUrl = it.passId.takeIf { id -> id.isNotBlank() }?.let { id -> "weekend:$id" },
            )
        }
        return g + w
    }

    fun toBiometrics(data: RustBiometricData): List<BiometricLog> =
        data.records.map { BiometricLog(inTime = it.punchTime, location = it.venue) }

    fun toCalendar(data: RustAcademicCalendarData): List<AcademicCalendarDay> =
        data.entries.map { e ->
            val lower = "${e.kind} ${e.note}".lowercase()
            val isHoliday = lower.contains("holiday") || lower.contains("vacation") || lower.contains("no instructional")
            val isExam = lower.contains("exam") || lower.contains("cat") || lower.contains("fat")
            val isInstr = !isHoliday && !isExam && lower.contains("instructional")
            AcademicCalendarDay(
                date = e.date,
                dayName = "",
                eventType = e.kind,
                description = e.note.ifBlank { e.kind },
                isHoliday = isHoliday,
                isInstructionalDay = isInstr,
                isExamDay = isExam,
            )
        }

    fun toCoursePageCourses(data: RustCoursePageCourses): List<CoursePageCourse> =
        data.courses.map {
            CoursePageCourse(
                courseCode = it.code,
                courseTitle = it.title,
                courseType = it.courseType,
                classId = it.id,
            )
        }

    fun toCourseTeachers(data: RustCoursePageClasses): List<CourseTeacherSlot> =
        data.classes.map {
            CourseTeacherSlot(
                classId = it.classId,
                erpId = it.erpId,
                facultyName = it.faculty,
                slot = it.slot,
                courseType = it.courseType,
            )
        }

    fun toCourseMaterials(
        detail: RustCoursePageDetail,
        courseCode: String,
        courseTitle: String,
    ): List<CourseMaterialItem> {
        val out = mutableListOf<CourseMaterialItem>()
        if (detail.syllabusPath.isNotBlank()) {
            out.add(
                CourseMaterialItem(
                    id = "${courseCode}_syllabus",
                    courseCode = courseCode,
                    courseTitle = courseTitle,
                    title = "Course Syllabus",
                    downloadUrl = detail.syllabusPath,
                    fileName = "${courseCode}_Syllabus.pdf",
                ),
            )
        }
        if (detail.generalMaterialsPath.isNotBlank()) {
            out.add(
                CourseMaterialItem(
                    id = "${courseCode}_general",
                    courseCode = courseCode,
                    courseTitle = courseTitle,
                    title = "General Reference Material",
                    downloadUrl = detail.generalMaterialsPath,
                    fileName = "${courseCode}_General.pdf",
                ),
            )
        }
        for (lec in detail.lectures) {
            for (mat in lec.materials) {
                out.add(
                    CourseMaterialItem(
                        id = "${courseCode}_${out.size}",
                        courseCode = courseCode,
                        courseTitle = courseTitle,
                        title = mat.label.ifBlank { lec.topic.ifBlank { "Lecture Material" } },
                        topic = lec.topic,
                        date = lec.date,
                        downloadUrl = mat.path,
                        fileName = "${courseCode}_${mat.label.replace(Regex("[^A-Za-z0-9._-]"), "_")}.pdf",
                    ),
                )
            }
        }
        return out
    }

    fun toFacultyMember(base: FacultyMember, detail: RustFacultyDetailData): FacultyMember {
        val hours = detail.openHours
            .map { FacultyOfficeHour(day = it.day, timings = it.timings) }
            .ifEmpty { base.officeHours }
        val hoursText = hours.joinToString("; ") { "${it.day}: ${it.timings}" }
            .ifBlank { base.openHours }
        return base.copy(
            name = detail.name.ifBlank { base.name },
            designation = detail.designation.ifBlank { base.designation },
            school = detail.school.ifBlank { base.school },
            cabin = detail.cabin.ifBlank { base.cabin },
            email = detail.email.ifBlank { base.email },
            department = detail.department.ifBlank { base.department },
            openHours = hoursText,
            officeHours = hours,
        )
    }
}
