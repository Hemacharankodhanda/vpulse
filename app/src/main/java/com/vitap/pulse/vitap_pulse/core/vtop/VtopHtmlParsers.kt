package com.vitap.pulse.vitap_pulse.core.vtop

import com.vitap.pulse.vitap_pulse.core.model.*
import org.jsoup.Jsoup
import org.jsoup.nodes.Element

object VtopHtmlParsers {

    private fun compact(s: String): String = s.replace(Regex("\\s+"), " ").trim()

    private fun normalizeHeader(s: String): String =
        compact(s).lowercase().replace(Regex("[^a-z0-9 ]"), " ").trim()

    fun parseSemestersHtml(html: String): List<SemesterInfo> {
        val doc = Jsoup.parse(html)
        val select = doc.select("select").firstOrNull { el ->
            val name = el.attr("name").lowercase()
            val id = el.attr("id").lowercase()
            name.contains("semestersubid") || id.contains("semestersubid") ||
                name.contains("semester") || id.contains("semester")
        } ?: doc.selectFirst("select[name=semesterSubId], select#semesterSubId, select")
            ?: return emptyList()

        val result = mutableListOf<SemesterInfo>()
        for (opt in select.select("option")) {
            val value = opt.attr("value").trim()
            if (value.isEmpty() || value.startsWith("--")) continue
            val name = compact(opt.text()).replace(Regex("\\s*-\\s*AMR$", RegexOption.IGNORE_CASE), "").trim()
            if (name.isNotEmpty()) {
                result.add(SemesterInfo(id = value, name = name))
            }
        }
        return result
    }

    fun parseAttendanceHtml(html: String): List<AttendanceItem> {
        val doc = Jsoup.parse(html)
        val items = mutableListOf<AttendanceItem>()
        val fnPattern = Regex("callStudentAttendanceDetailDisplay\\s*\\([^)]*'([^']+)'\\s*,\\s*'([^']+)'\\s*\\)")

        for (row in doc.select("tr")) {
            if (row.select("th").isNotEmpty()) continue
            val tds = row.select("td")
            if (tds.size < 9) continue
            val firstText = compact(tds[0].text()).lowercase()
            if (firstText.startsWith("s.no") || firstText.startsWith("sl")) continue

            val courseRaw = compact(tds[2].text())
            val courseParts = courseRaw.split(" - ").map { it.trim() }
            val courseCode = courseParts.getOrElse(0) { "" }
            val courseName = if (courseParts.size >= 3) {
                courseParts.subList(1, courseParts.size - 1).joinToString(" - ")
            } else {
                courseParts.getOrElse(1) { courseRaw }
            }
            val courseType = if (courseParts.size >= 3) courseParts.last() else ""

            val slotRaw = compact(tds[3].text())
            val slotParts = slotRaw.split(" - ").map { it.trim() }
            val classNumber = slotParts.getOrElse(0) { "" }
            val courseSlot = slotParts.drop(1).joinToString(" - ").ifEmpty { slotRaw }

            val faculty = compact(tds[4].text())
            val attended = compact(tds[5].text()).toIntOrNull() ?: 0
            val total = compact(tds[6].text()).toIntOrNull() ?: 0
            val pct = compact(tds[7].text()).replace("%", "").toDoubleOrNull()
                ?: if (total > 0) (attended * 100.0 / total) else 0.0
            val debarStatus = compact(tds[8].text())

            var courseId = ""
            var courseTypeCode = ""
            val onclickEl = row.selectFirst("a[onclick*=callStudentAttendanceDetailDisplay], button[onclick*=callStudentAttendanceDetailDisplay]")
            val onclickStr = onclickEl?.attr("onclick") ?: row.html()
            fnPattern.find(onclickStr)?.let { match ->
                courseId = match.groupValues[1].trim()
                courseTypeCode = match.groupValues[2].trim()
            }

            if (courseCode.isNotEmpty() || courseName.isNotEmpty()) {
                items.add(
                    AttendanceItem(
                        classNumber = classNumber,
                        courseCode = courseCode,
                        courseName = courseName,
                        courseType = courseType,
                        courseTypeCode = courseTypeCode,
                        courseSlot = courseSlot,
                        faculty = faculty,
                        attendedClasses = attended,
                        totalClasses = total,
                        attendancePercentage = pct,
                        debarStatus = debarStatus,
                        courseId = courseId,
                    ),
                )
            }
        }
        return items
    }

    fun parseAttendanceDetailHtml(html: String): List<AttendanceDetailRecord> {
        val doc = Jsoup.parse(html)
        val table = doc.selectFirst("table#StudentAttendanceDetailDataTable")
            ?: doc.select("table").getOrNull(1)
            ?: doc.selectFirst("table")
            ?: return emptyList()

        val records = mutableListOf<AttendanceDetailRecord>()
        for (row in table.select("tbody tr, tr")) {
            val tds = row.select("td")
            if (tds.size < 5) continue
            val serial = compact(tds[0].text())
            if (serial.toIntOrNull() == null) continue
            records.add(
                AttendanceDetailRecord(
                    serial = serial,
                    date = compact(tds[1].text()),
                    slot = compact(tds[2].text()),
                    dayTime = compact(tds[3].text()),
                    status = compact(tds[4].text()),
                    remark = tds.getOrNull(5)?.let { compact(it.text()) } ?: "",
                ),
            )
        }
        return records
    }

    private data class RegEntry(
        val code: String,
        var name: String,
        var theoryCredits: String = "",
        var labCredits: String = "",
        var projectCredits: String = "",
        var theoryFaculty: String? = null,
        var labFaculty: String? = null,
        var projectFaculty: String? = null,
    )

    private data class Timing(val serial: Int, val startTime: String, var endTime: String = "")

    private data class RawSlot(
        val serial: Int,
        val day: String,
        val slot: String,
        val courseCode: String,
        val courseType: String,
        val roomNo: String,
        val block: String,
        val name: String,
        val faculty: String,
        val credits: String,
        val isLab: Boolean,
        var startTime: String = "",
        var endTime: String = "",
    )

    fun parseTimetableHtml(html: String): Map<String, List<TimetableClass>> {
        val weeklyTimetable = TimetableClass.dayNames.associateWith { mutableListOf<TimetableClass>() }
        if (html.contains("This menu is not available at present") || html.contains("Session Expired")) {
            return weeklyTimetable
        }

        val doc = Jsoup.parse(html)
        val tables = doc.select("table")

        fun classifyKind(typeStr: String): String {
            val lower = typeStr.lowercase()
            if (lower.contains("lab") || lower == "ela" || lower == "lo") return "Lab"
            if (lower.contains("project") || lower == "pjt") return "Project"
            return "Theory"
        }

        fun shortTypeCode(typeStr: String): String {
            val lower = typeStr.lowercase()
            if (lower.contains("embedded theory")) return "ETH"
            if (lower.contains("embedded lab")) return "ELA"
            if (lower.contains("theory only")) return "TH"
            if (lower.contains("lab only")) return "LO"
            if (lower.contains("project")) return "PJT"
            if (lower.contains("soft skill")) return "SS"
            return "UNK"
        }

        val regByCode = mutableMapOf<String, RegEntry>()
        val facultyByClassNbr = mutableMapOf<String, String>()
        val courseToClassNbr = mutableMapOf<String, String>()

        for (table in tables) {
            if (table.id() == "timeTableStyle") continue
            var courseCol = 2
            var creditsCol = 3
            var classIdCol = 6
            var facultyCol = 8

            for (row in table.select("tr")) {
                val ths = row.select("th")
                if (ths.size >= 5) {
                    val headers = ths.map { normalizeHeader(it.text()) }
                    val foundCourse = headers.indexOfFirst { it == "course" || it.startsWith("course ") }
                    val foundFaculty = headers.indexOfFirst { it.contains("faculty") }
                    if (foundCourse != -1 && foundFaculty != -1) {
                        courseCol = foundCourse
                        facultyCol = foundFaculty
                        headers.indexOfFirst { it.contains("l t p j c") || it.contains("credit") }
                            .takeIf { it != -1 }?.let { creditsCol = it }
                        headers.indexOfFirst { it.contains("class id") || it.contains("class nbr") }
                            .takeIf { it != -1 }?.let { classIdCol = it }
                    }
                    continue
                }

                val cells = row.select("td")
                if (cells.size <= courseCol || cells.size <= facultyCol) continue
                val courseText = compact(cells[courseCol].text())
                val dashIdx = courseText.indexOf('-')
                if (dashIdx <= 0) continue

                val code = courseText.substring(0, dashIdx).trim().uppercase()
                val rest = courseText.substring(dashIdx + 1).trim()
                if (code.isEmpty() || rest.isEmpty()) continue

                val parenIdx = rest.lastIndexOf('(')
                val name = (if (parenIdx != -1) rest.substring(0, parenIdx) else rest).trim()
                val typeStr = (if (parenIdx != -1) rest.substring(parenIdx + 1).replace(")", "") else "").trim()
                val kind = classifyKind(typeStr)
                val typeCode = shortTypeCode(typeStr)
                val courseKey = "${code}_$typeCode"

                var credits = ""
                if (creditsCol < cells.size) {
                    val ps = cells[creditsCol].select("p")
                    credits = if (ps.isNotEmpty()) {
                        compact(ps.last()!!.text())
                    } else {
                        compact(cells[creditsCol].text()).split(" ").lastOrNull { it.isNotEmpty() } ?: ""
                    }
                }

                var classNbr = ""
                if (classIdCol < cells.size) {
                    classNbr = cells[classIdCol].text().replace(Regex("\\s+"), "").trim()
                    if (classNbr.isNotEmpty()) courseToClassNbr[courseKey] = classNbr
                }

                var facultyName = ""
                val rawFaculty = compact(cells[facultyCol].text())
                if (rawFaculty.isNotEmpty() && rawFaculty != "-" && !rawFaculty.equals("project", ignoreCase = true)) {
                    facultyName = rawFaculty.split(" - ").first().trim()
                    if (facultyName.isNotEmpty() && classNbr.isNotEmpty()) {
                        facultyByClassNbr[classNbr] = facultyName
                    }
                }

                val entry = regByCode.getOrPut(code) { RegEntry(code = code, name = name.ifEmpty { code }) }
                if (entry.name == entry.code && name.isNotEmpty()) entry.name = name
                when (kind) {
                    "Lab" -> {
                        if (credits.isNotEmpty()) entry.labCredits = credits
                        if (facultyName.isNotEmpty() && entry.labFaculty == null) entry.labFaculty = facultyName
                    }
                    "Project" -> {
                        if (credits.isNotEmpty()) entry.projectCredits = credits
                        if (facultyName.isNotEmpty() && entry.projectFaculty == null) entry.projectFaculty = facultyName
                    }
                    else -> {
                        if (credits.isNotEmpty()) entry.theoryCredits = credits
                        if (facultyName.isNotEmpty() && entry.theoryFaculty == null) entry.theoryFaculty = facultyName
                    }
                }
            }
        }

        val matrixContainer: Element = doc.selectFirst("#timeTableStyle")
            ?: doc.select("tbody").firstOrNull { it.html().contains("THEORY") && it.html().contains("LAB") }
            ?: tables.firstOrNull { it.html().contains("THEORY") && it.html().contains("LAB") }
            ?: doc.body()

        val theoryTimings = mutableListOf<Timing>()
        val labTimings = mutableListOf<Timing>()
        val rawSlots = mutableListOf<RawSlot>()

        val weekdayPrefixes = listOf("MONDAY", "TUESDAY", "WEDNESDAY", "THURSDAY", "FRIDAY", "SATURDAY", "SUNDAY")
        fun isWeekday(text: String): Boolean {
            val upper = text.uppercase()
            return upper.length >= 3 && weekdayPrefixes.any { it.startsWith(upper) }
        }

        fun kindLabel(text: String): String? = when (text.uppercase()) {
            "THEORY" -> "Theory"
            "LAB" -> "Lab"
            else -> null
        }

        fun normalizeDayKey(raw: String): String {
            val upper = raw.uppercase().replace(Regex("\\s+"), "")
            return when {
                upper.startsWith("MON") -> "Monday"
                upper.startsWith("TUE") -> "Tuesday"
                upper.startsWith("WED") -> "Wednesday"
                upper.startsWith("THU") -> "Thursday"
                upper.startsWith("FRI") -> "Friday"
                upper.startsWith("SAT") -> "Saturday"
                upper.startsWith("SUN") -> "Sunday"
                else -> raw
            }
        }

        var rowIndex = 0
        var currentDay = ""
        var headerKind: String? = null
        var labelledDays = false

        for (row in matrixContainer.select("tr")) {
            val allCells = row.select("td")
            if (allCells.size <= 6) continue

            val lead = compact(allCells[0].text())
            val second = allCells.getOrNull(1)?.let { compact(it.text()) } ?: ""

            var rowAction: String? = null
            var hasLead = false
            var isLabelled = false

            val leadKind = kindLabel(lead)
            if (leadKind != null) {
                isLabelled = true
                when {
                    second.equals("START", ignoreCase = true) -> {
                        rowAction = "starts_$leadKind"
                        hasLead = true
                    }
                    second.equals("END", ignoreCase = true) -> {
                        rowAction = "ends_$leadKind"
                        hasLead = true
                    }
                    isWeekday(currentDay) -> {
                        rowAction = "classes_$leadKind"
                        hasLead = false
                    }
                    else -> isLabelled = false
                }
            } else if (lead.equals("END", ignoreCase = true) && headerKind != null) {
                isLabelled = true
                rowAction = "ends_$headerKind"
                hasLead = false
            } else if (isWeekday(lead)) {
                val secKind = kindLabel(second)
                if (secKind != null) {
                    isLabelled = true
                    rowAction = "classes_$secKind"
                    hasLead = true
                } else if (labelledDays) {
                    isLabelled = true
                    rowAction = "classes_Theory"
                    hasLead = true
                }
            }

            if (!isLabelled && (labelledDays || (rowIndex < 4 && headerKind != null))) continue
            if (!isLabelled) {
                val leadsPair = rowIndex % 2 == 0
                hasLead = leadsPair
                rowAction = when (rowIndex) {
                    0 -> "starts_Theory"
                    1 -> "ends_Theory"
                    2 -> "starts_Lab"
                    3 -> "ends_Lab"
                    else -> if (leadsPair) "classes_Theory" else "classes_Lab"
                }
            }

            val cells = if (hasLead) allCells.drop(1) else allCells
            when (rowAction) {
                "starts_Theory", "starts_Lab" -> {
                    val isLab = rowAction == "starts_Lab"
                    if (isLabelled) headerKind = if (isLab) "Lab" else "Theory"
                    val target = if (isLab) labTimings else theoryTimings
                    target.clear()
                    cells.forEachIndexed { idx, cell ->
                        target.add(Timing(serial = idx, startTime = compact(cell.text())))
                    }
                }
                "ends_Theory", "ends_Lab" -> {
                    val target = if (rowAction == "ends_Lab") labTimings else theoryTimings
                    cells.forEachIndexed { idx, cell ->
                        if (idx < target.size) target[idx].endTime = compact(cell.text())
                    }
                }
                "classes_Theory", "classes_Lab" -> {
                    if (isLabelled) labelledDays = true
                    if (hasLead) currentDay = normalizeDayKey(lead)
                    val isLab = rowAction == "classes_Lab"

                    for (idx in 1 until cells.size) {
                        val cellText = compact(cells[idx].text())
                        if (cellText.length <= 5) continue
                        val parts = cellText.split("-").map { it.trim() }.filter { it.isNotEmpty() }
                        if (parts.size <= 2) continue

                        val slotName = parts[0]
                        val courseCode = parts[1].uppercase()
                        val courseType = parts[2]
                        val roomNo = parts.getOrElse(3) { "" }
                        val block = if (parts.size > 4) parts.drop(4).joinToString(" ") else ""

                        val reg = regByCode[courseCode]
                        val lookupKind = if (isLab) "Lab" else classifyKind(courseType)
                        val courseName = reg?.name ?: courseCode
                        val classNbr = courseToClassNbr["${courseCode}_$courseType"] ?: ""

                        var faculty = when {
                            reg == null -> ""
                            lookupKind == "Lab" -> reg.labFaculty ?: reg.theoryFaculty ?: ""
                            lookupKind == "Project" -> reg.projectFaculty ?: reg.theoryFaculty ?: ""
                            else -> reg.theoryFaculty ?: reg.labFaculty ?: ""
                        }
                        if (faculty.isEmpty() && classNbr.isNotEmpty()) {
                            faculty = facultyByClassNbr[classNbr] ?: ""
                        }

                        rawSlots.add(
                            RawSlot(
                                serial = idx,
                                day = currentDay,
                                slot = slotName,
                                courseCode = courseCode,
                                courseType = courseType,
                                roomNo = roomNo,
                                block = block,
                                name = courseName,
                                faculty = faculty,
                                credits = when (lookupKind) {
                                    "Lab" -> reg?.labCredits ?: ""
                                    "Project" -> reg?.projectCredits ?: ""
                                    else -> reg?.theoryCredits ?: ""
                                },
                                isLab = isLab,
                            ),
                        )
                    }
                }
            }
            rowIndex++
        }

        for (slot in rawSlots) {
            val timings = if (slot.isLab) labTimings else theoryTimings
            timings.firstOrNull { it.serial == slot.serial }?.let { t ->
                slot.startTime = t.startTime
                slot.endTime = t.endTime
            }
        }

        // Merge consecutive slots of the same course on the same day
        val grouped = linkedMapOf<String, MutableList<RawSlot>>()
        for (slot in rawSlots) {
            grouped.getOrPut("${slot.day}_${slot.courseCode}_${slot.courseType}") { mutableListOf() }.add(slot)
        }

        for (slots in grouped.values) {
            slots.sortBy { it.serial }
            var current = slots.first()
            var mergedSlot = current.slot
            var mergedEnd = current.endTime
            for (i in 1 until slots.size) {
                val next = slots[i]
                if (next.serial == current.serial + 1 && next.roomNo == current.roomNo) {
                    mergedSlot = "$mergedSlot+${next.slot}"
                    if (next.endTime.isNotEmpty()) mergedEnd = next.endTime
                    current = next
                } else {
                    weeklyTimetable[current.day]?.add(
                        TimetableClass(
                            day = current.day,
                            startTime = current.startTime,
                            endTime = mergedEnd,
                            courseName = current.name,
                            slot = mergedSlot,
                            venue = listOf(current.block, current.roomNo).filter { it.isNotEmpty() }.joinToString("-"),
                            roomNo = current.roomNo,
                            block = current.block,
                            faculty = current.faculty,
                            courseCode = current.courseCode,
                            courseType = current.courseType,
                            credits = current.credits,
                            kind = if (current.isLab) "Lab" else "Theory",
                        ),
                    )
                    current = next
                    mergedSlot = next.slot
                    mergedEnd = next.endTime
                }
            }
            weeklyTimetable[current.day]?.add(
                TimetableClass(
                    day = current.day,
                    startTime = current.startTime,
                    endTime = mergedEnd,
                    courseName = current.name,
                    slot = mergedSlot,
                    venue = listOf(current.block, current.roomNo).filter { it.isNotEmpty() }.joinToString("-"),
                    roomNo = current.roomNo,
                    block = current.block,
                    faculty = current.faculty,
                    courseCode = current.courseCode,
                    courseType = current.courseType,
                    credits = current.credits,
                    kind = if (current.isLab) "Lab" else "Theory",
                ),
            )
        }

        weeklyTimetable.values.forEach { list ->
            list.sortBy { it.startMinutes }
        }
        return weeklyTimetable
    }

    fun parseProfileHtml(html: String, registrationNumber: String): StudentProfile {
        val doc = Jsoup.parse(html)
        val map = mutableMapOf<String, String>()
        for (row in doc.select("tr")) {
            val tds = row.select("td")
            if (tds.size >= 2) {
                val key = compact(tds[0].text()).uppercase()
                val value = compact(tds[1].text())
                if (key.isNotEmpty() && value.isNotEmpty()) map[key] = value
            }
        }

        val mentorMap = mutableMapOf<String, String>()
        for (section in doc.select(".accordion-item, tr")) {
            val text = section.text().uppercase()
            if (text.contains("FACULTY NAME") || text.contains("FACULTY ID")) {
                for (row in section.select("tr")) {
                    val tds = row.select("td")
                    if (tds.size >= 2) {
                        mentorMap[compact(tds[0].text()).uppercase()] = compact(tds[1].text())
                    }
                }
            }
        }

        val mentor = if (mentorMap.isNotEmpty()) {
            MentorDetails(
                facultyId = mentorMap["FACULTY ID"] ?: "",
                facultyName = mentorMap["FACULTY NAME"] ?: "",
                facultyDesignation = mentorMap["FACULTY DESIGNATION"] ?: "",
                school = mentorMap["SCHOOL"] ?: "",
                cabin = mentorMap["CABIN"] ?: "",
                facultyDepartment = mentorMap["FACULTY DEPARTMENT"] ?: "",
                facultyEmail = mentorMap["FACULTY EMAIL"] ?: "",
                facultyIntercom = mentorMap["FACULTY INTERCOM"] ?: "",
                facultyMobileNumber = mentorMap["FACULTY MOBILE NUMBER"] ?: "",
            )
        } else {
            null
        }

        return StudentProfile(
            applicationNumber = map["APPLICATION NUMBER"] ?: "",
            registrationNumber = registrationNumber,
            studentName = map["STUDENT NAME"] ?: "",
            dob = map["DATE OF BIRTH"] ?: "",
            gender = map["GENDER"] ?: "",
            bloodGroup = map["BLOOD GROUP"] ?: "",
            email = map["EMAIL"] ?: "",
            mentorDetails = mentor,
        )
    }

    fun parseGradeHistoryHtml(html: String): GradeHistory {
        val doc = Jsoup.parse(html)
        var creditsRegistered = 0
        var creditsEarned = 0
        var cgpa = 0.0

        val summaryTable = doc.select("table.table.table-hover.table-bordered, table")
            .firstOrNull { it.text().contains("CGPA") || it.text().contains("Credits Earned") }

        summaryTable?.select("tr")?.forEach { row ->
            val cells = row.select("td, th").map { compact(it.text()) }
            for (i in cells.indices) {
                val cell = cells[i].lowercase()
                val next = cells.getOrNull(i + 1) ?: continue
                when {
                    cell.contains("credits registered") -> next.toIntOrNull()?.let { creditsRegistered = it }
                    cell.contains("credits earned") -> next.toIntOrNull()?.let { creditsEarned = it }
                    cell == "cgpa" || cell.contains("cgpa") -> next.toDoubleOrNull()?.let { cgpa = it }
                }
            }
            if (cells.size >= 3 && cells[0].toIntOrNull() != null && cells.last().toDoubleOrNull() != null) {
                creditsRegistered = cells[0].toIntOrNull() ?: creditsRegistered
                creditsEarned = cells[1].toIntOrNull() ?: creditsEarned
                cgpa = cells.last().toDoubleOrNull() ?: cgpa
            }
        }

        val courses = mutableListOf<GradedCourse>()
        val courseTable = doc.select("table.customTable")
            .firstOrNull { it.text().contains("Course Code") || it.text().contains("Effective Grades") }

        courseTable?.select("tr.tableContent")?.forEach { row ->
            if (row.attr("style").contains("display: none", ignoreCase = true) ||
                row.id().contains("detailsView", ignoreCase = true)
            ) return@forEach
            val tds = row.select("td")
            if (tds.size >= 9) {
                courses.add(
                    GradedCourse(
                        courseCode = compact(tds[1].text()),
                        courseTitle = compact(tds[2].text()),
                        courseType = compact(tds[3].text()),
                        credits = compact(tds[4].text()).toDoubleOrNull()?.toInt() ?: 0,
                        grade = compact(tds[5].text()),
                        examMonth = compact(tds[6].text()),
                        courseDistribution = compact(tds[8].text()),
                    ),
                )
            }
        }

        return GradeHistory(
            creditsRegistered = creditsRegistered,
            creditsEarned = creditsEarned,
            cgpa = cgpa,
            courses = courses,
        )
    }

    fun parseMarksHtml(html: String): List<CourseMarks> {
        val doc = Jsoup.parse(html)
        val result = mutableListOf<CourseMarks>()
        var currentCourse: CourseMarks? = null
        var currentAssessments = mutableListOf<MarkAssessment>()

        for (row in doc.select("tr.tableContent, tr.tableContent-level1")) {
            if (row.hasClass("tableContent")) {
                val tds = row.select("td")
                if (tds.size >= 8 && compact(tds[0].text()).toIntOrNull() != null) {
                    currentCourse?.let { result.add(it.copy(assessments = currentAssessments.toList())) }
                    currentAssessments = mutableListOf()
                    currentCourse = CourseMarks(
                        serialNumber = compact(tds[0].text()),
                        courseCode = compact(tds[2].text()),
                        courseTitle = compact(tds[3].text()),
                        courseType = compact(tds[4].text()),
                        faculty = compact(tds[6].text()),
                        slot = compact(tds[7].text()),
                    )
                }
            } else if (row.hasClass("tableContent-level1")) {
                val tds = row.select("td")
                if (tds.size >= 7 && compact(tds[0].text()).toIntOrNull() != null) {
                    currentAssessments.add(
                        MarkAssessment(
                            serialNumber = compact(tds[0].text()),
                            markTitle = compact(tds[1].text()),
                            maxMark = compact(tds[2].text()).toDoubleOrNull() ?: 0.0,
                            weightage = compact(tds[3].text()).toDoubleOrNull() ?: 0.0,
                            status = compact(tds[4].text()),
                            scoredMark = compact(tds[5].text()).toDoubleOrNull() ?: 0.0,
                            weightageMark = compact(tds[6].text()).toDoubleOrNull() ?: 0.0,
                            remark = tds.getOrNull(7)?.let { compact(it.text()) } ?: "",
                        ),
                    )
                }
            }
        }
        currentCourse?.let { result.add(it.copy(assessments = currentAssessments.toList())) }
        return result
    }

    fun parseExamScheduleHtml(html: String): List<ExamScheduleGroup> {
        val doc = Jsoup.parse(html)
        val groups = linkedMapOf<String, MutableList<ExamSubject>>()
        var currentExamType = "Exam Schedule"

        val rows = doc.select("tr").drop(2)
        for (row in rows) {
            val tds = row.select("td")
            if (tds.isEmpty()) continue
            if (tds.size < 3) {
                val label = compact(tds.first()!!.text())
                if (label.isNotEmpty()) currentExamType = label
                continue
            }
            if (tds.size >= 11 && compact(tds[0].text()).toIntOrNull() != null) {
                val subject = ExamSubject(
                    serialNumber = compact(tds[0].text()),
                    courseCode = compact(tds[1].text()),
                    courseName = compact(tds[2].text()),
                    courseType = compact(tds[3].text()),
                    courseId = compact(tds[4].text()),
                    slot = compact(tds[5].text()),
                    examDate = compact(tds[6].text()),
                    examSession = compact(tds[7].text()),
                    reportingTime = compact(tds[8].text()),
                    examTime = compact(tds[9].text()),
                    venue = compact(tds[10].text()),
                    seatLocation = tds.getOrNull(11)?.let { compact(it.text()) } ?: "",
                    seatNumber = tds.getOrNull(12)?.let { compact(it.text()) } ?: "",
                )
                groups.getOrPut(currentExamType) { mutableListOf() }.add(subject)
            }
        }
        return groups.map { (type, subjects) -> ExamScheduleGroup(examType = type, subjects = subjects) }
    }

    fun parseCoursePageCoursesHtml(html: String): List<CoursePageCourse> {
        val doc = Jsoup.parse(html)
        val options = doc.select("select#courseCode option, select[name=courseCode] option, select option")
        val courses = mutableListOf<CoursePageCourse>()
        for (opt in options) {
            val value = opt.attr("value").trim()
            val text = compact(opt.text())
            if (value.isEmpty() || text.startsWith("--")) continue
            val parts = text.split(" - ").map { it.trim() }
            val code = parts.getOrElse(0) { "" }
            val type = if (parts.size >= 3) parts.last() else "Theory"
            val title = if (parts.size >= 3) {
                parts.subList(1, parts.size - 1).joinToString(" - ")
            } else {
                parts.getOrElse(1) { text }
            }
            if (code.isNotEmpty()) {
                courses.add(
                    CoursePageCourse(
                        courseCode = code,
                        courseTitle = title,
                        courseType = type,
                        classId = value,
                    ),
                )
            }
        }
        return courses
    }

    fun parseCourseTeachersHtml(html: String): List<CourseTeacherSlot> {
        val doc = Jsoup.parse(html)
        val teachers = mutableListOf<CourseTeacherSlot>()
        val fnPattern = Regex("processViewStudentCourseDetail\\s*\\(\\s*'[^']*'\\s*,\\s*'([^']*)'\\s*,\\s*'([^']*)'\\s*\\)")

        for (table in doc.select("table")) {
            var slotCol = -1
            var facultyCol = -1
            var classIdCol = -1
            var typeCol = -1

            for (row in table.select("tr")) {
                val ths = row.select("th")
                if (ths.isNotEmpty()) {
                    val headers = ths.map { normalizeHeader(it.text()) }
                    slotCol = headers.indexOfFirst { it.contains("slot") }
                    facultyCol = headers.indexOfFirst { it.contains("faculty") }
                    classIdCol = headers.indexOfFirst { it.contains("class id") }
                    typeCol = headers.indexOfFirst { it.contains("course type") }
                    continue
                }
                val tds = row.select("td")
                if (tds.isEmpty()) continue
                val faculty = if (facultyCol in tds.indices) compact(tds[facultyCol].text()) else ""
                val slot = if (slotCol in tds.indices) compact(tds[slotCol].text()) else ""
                val cType = if (typeCol in tds.indices) compact(tds[typeCol].text()) else ""
                var classId = if (classIdCol in tds.indices) compact(tds[classIdCol].text()) else ""
                var erpId = ""

                val btn = row.selectFirst("button[onclick], a[onclick], a[data-classid], button[data-classid]")
                btn?.let {
                    if (classId.isEmpty()) classId = it.attr("data-classid").trim()
                    val onclick = it.attr("onclick")
                    fnPattern.find(onclick)?.let { m ->
                        erpId = m.groupValues[1].trim()
                        if (classId.isEmpty()) classId = m.groupValues[2].trim()
                    }
                }
                if (faculty.isNotEmpty() && (classId.isNotEmpty() || erpId.isNotEmpty())) {
                    val cleanFaculty = faculty.replace(Regex("^\\d+\\s*-\\s*"), "").trim()
                    teachers.add(
                        CourseTeacherSlot(
                            classId = classId,
                            erpId = erpId,
                            facultyName = cleanFaculty,
                            slot = slot,
                            courseType = cType,
                        ),
                    )
                }
            }
        }
        return teachers
    }

    fun parseCourseMaterialsHtml(
        html: String,
        courseCode: String,
        courseTitle: String,
    ): List<CourseMaterialItem> {
        val doc = Jsoup.parse(html)
        val materials = mutableListOf<CourseMaterialItem>()
        val downloadPattern = Regex("vtopDownload\\s*\\(\\s*'([^']+)'\\s*\\)")

        fun resolveUrl(el: Element): String {
            val href = el.attr("href").trim()
            if (href.isNotEmpty() && !href.startsWith("javascript:", ignoreCase = true)) {
                return if (href.startsWith("/")) href else "/vtop/$href"
            }
            val dataUrl = el.attr("data-url").trim()
            if (dataUrl.isNotEmpty()) {
                return if (dataUrl.startsWith("/")) dataUrl else "/vtop/$dataUrl"
            }
            val onclick = el.attr("onclick").ifEmpty { href }
            downloadPattern.find(onclick)?.let { m ->
                val path = m.groupValues[1].trim().removePrefix("/")
                return "/vtop/$path"
            }
            return ""
        }

        // Top-level Download All / Course Syllabus links
        doc.select("a[href*=vtopDownload], a[onclick*=vtopDownload], button[onclick*=vtopDownload]").forEach { el ->
            if (el.closest("table") != null) return@forEach
            val url = resolveUrl(el)
            val title = compact(el.text()).ifEmpty { "Material" }
            if (url.isNotEmpty()) {
                materials.add(
                    CourseMaterialItem(
                        id = "${courseCode}_${materials.size}",
                        courseCode = courseCode,
                        courseTitle = courseTitle,
                        title = title,
                        downloadUrl = url,
                        fileName = "${courseCode}_${title.replace(Regex("[^A-Za-z0-9._-]"), "_")}.pdf",
                    ),
                )
            }
        }

        for (row in doc.select("table tr")) {
            val tds = row.select("td")
            if (tds.size < 4) continue
            val dateText = tds.getOrNull(1)?.select("span")?.firstOrNull()?.let { compact(it.text()) }
                ?: tds.getOrNull(1)?.let { compact(it.text()) }
                ?: ""
            val topic = tds.getOrNull(3)?.let { compact(it.text()) } ?: ""

            val links = row.select("a[href], a[data-url], a[onclick], button[onclick], button[data-url]")
            for (link in links) {
                val url = resolveUrl(link)
                if (url.isEmpty()) continue
                val title = compact(link.text()).ifEmpty { topic.ifEmpty { "Reference Material" } }
                materials.add(
                    CourseMaterialItem(
                        id = "${courseCode}_${materials.size}",
                        courseCode = courseCode,
                        courseTitle = courseTitle,
                        title = title,
                        topic = topic,
                        date = dateText,
                        downloadUrl = url,
                        fileName = "${courseCode}_${title.replace(Regex("[^A-Za-z0-9._-]"), "_")}.pdf",
                    ),
                )
            }
        }
        return materials
    }

    fun parseBiometricsHtml(html: String): List<BiometricLog> {
        val doc = Jsoup.parse(html)
        val logs = mutableListOf<BiometricLog>()
        for (row in doc.select("tr").drop(1)) {
            val tds = row.select("td")
            if (tds.size >= 4) {
                val inTime = compact(tds[2].text())
                val location = compact(tds[3].text())
                if (inTime.isNotEmpty() || location.isNotEmpty()) {
                    logs.add(BiometricLog(inTime = inTime, location = location))
                }
            }
        }
        return logs
    }

    fun parseGeneralOutingsHtml(html: String): List<OutingPass> {
        val doc = Jsoup.parse(html)
        val table = doc.selectFirst("table#BookingRequests") ?: doc.selectFirst("table.table, table") ?: return emptyList()
        val list = mutableListOf<OutingPass>()
        for (row in table.select("tr")) {
            val tds = row.select("td")
            if (tds.size < 10) continue
            val id = compact(tds[0].text())
            if (id.isEmpty() || id.lowercase().contains("sl")) continue
            val link = tds.getOrNull(10)?.selectFirst("a[data-url], a[href]")
            val url = link?.attr("data-url")?.ifEmpty { link.attr("href") }
            list.add(
                OutingPass(
                    id = id,
                    type = "General",
                    placeOfVisit = compact(tds[2].text()),
                    purposeOfVisit = compact(tds[3].text()),
                    fromDate = compact(tds[4].text()),
                    toDate = compact(tds[5].text()),
                    status = compact(tds[9].text()),
                    downloadUrl = url?.takeIf { it.isNotBlank() && !it.startsWith("javascript:") },
                ),
            )
        }
        return list
    }

    fun parseWeekendOutingsHtml(html: String): List<OutingPass> {
        val doc = Jsoup.parse(html)
        val table = doc.selectFirst("table#BookingRequests") ?: doc.selectFirst("table.table, table") ?: return emptyList()
        val list = mutableListOf<OutingPass>()
        for (row in table.select("tr")) {
            val tds = row.select("td")
            if (tds.size < 10) continue
            val id = compact(tds[0].text())
            if (id.isEmpty() || id.lowercase().contains("sl")) continue
            val link = row.selectFirst("a[data-leave-url], a[data-url], a[href]")
            val url = link?.attr("data-leave-url")?.ifEmpty { link.attr("data-url").ifEmpty { link.attr("href") } }
            list.add(
                OutingPass(
                    id = id,
                    type = "Weekend",
                    placeOfVisit = compact(tds[2].text()),
                    purposeOfVisit = compact(tds[3].text()),
                    fromDate = compact(tds[4].text()),
                    toDate = compact(tds[5].text()),
                    status = compact(tds[9].text()),
                    downloadUrl = url?.takeIf { it.isNotBlank() && !it.startsWith("javascript:") },
                ),
            )
        }
        return list
    }

    fun parsePendingPaymentsHtml(html: String): List<PendingFee> {
        val doc = Jsoup.parse(html)
        val table = doc.selectFirst("table.table.table-bordered") ?: doc.selectFirst("table") ?: return emptyList()
        val result = mutableListOf<PendingFee>()
        for (row in table.select("tr")) {
            val tds = row.select("td")
            if (tds.size < 4) continue
            val head = compact(tds[1].text())
            val endDate = compact(tds[2].text())
            val amount = compact(tds.last()!!.text()).replace(",", "").toDoubleOrNull() ?: 0.0
            if (head.isNotEmpty() && amount > 0) {
                result.add(PendingFee(feesHeads = head, amount = amount, endDate = endDate, status = "Pending"))
            }
        }
        return result
    }

    fun parsePaymentReceiptsHtml(html: String): List<FeeReceipt> {
        val doc = Jsoup.parse(html)
        val table = doc.selectFirst("table.table.table-bordered") ?: doc.selectFirst("table") ?: return emptyList()
        val result = mutableListOf<FeeReceipt>()
        for (row in table.select("tr")) {
            val tds = row.select("td")
            if (tds.size < 3) continue
            val receiptNo = compact(tds[0].text())
            val date = compact(tds[1].text())
            val amount = compact(tds[2].text()).replace(",", "").toDoubleOrNull() ?: 0.0
            if (receiptNo.isNotEmpty() && receiptNo.any { it.isDigit() }) {
                result.add(FeeReceipt(receiptNo = receiptNo, date = date, amount = amount, status = "Paid"))
            }
        }
        return result
    }

    fun parseDigitalAssignmentsHtml(html: String): List<AssignmentItem> {
        val doc = Jsoup.parse(html)
        val result = mutableListOf<AssignmentItem>()
        for (row in doc.select("table tr")) {
            val tds = row.select("td")
            if (tds.size < 6) continue
            val code = compact(tds[2].text())
            val title = compact(tds[3].text())
            if (code.isNotEmpty() && !code.lowercase().contains("course")) {
                result.add(
                    AssignmentItem(
                        courseCode = code,
                        courseTitle = title,
                        assignmentTitle = compact(tds.getOrNull(4)?.text() ?: "Digital Assignment"),
                        dueDate = compact(tds.getOrNull(5)?.text() ?: ""),
                        submissionStatus = compact(tds.last()?.text() ?: ""),
                    ),
                )
            }
        }
        return result
    }

    fun parseCalendarMonthRefsHtml(html: String): List<String> {
        val doc = Jsoup.parse(html)
        val refs = linkedSetOf<String>()
        val fnPattern = Regex("processViewCalendar\\s*\\(\\s*'([^']+)'\\s*\\)")
        for (el in doc.select("a, button, option")) {
            val onclick = el.attr("onclick")
            fnPattern.find(onclick)?.let { refs.add(it.groupValues[1].trim()) }
            val value = el.attr("value").trim()
            if (value.matches(Regex("\\d{2}-[A-Za-z]{3}-\\d{4}"))) {
                refs.add(value)
            }
        }
        return refs.toList()
    }

    fun parseCalendarMonthHtml(html: String): List<AcademicCalendarDay> {
        val doc = Jsoup.parse(html)
        val table = doc.selectFirst("table.calendar-table") ?: doc.selectFirst("table") ?: return emptyList()
        val days = mutableListOf<AcademicCalendarDay>()
        for (row in table.select("tr")) {
            for (cell in row.select("td")) {
                val spans = cell.select("span").map { compact(it.text()) }.filter { it.isNotEmpty() }
                if (spans.isEmpty()) continue
                val date = spans.firstOrNull { it.matches(Regex("\\d{1,2}-[A-Za-z]{3}-\\d{4}|\\d{4}-\\d{2}-\\d{2}")) }
                    ?: continue
                val desc = spans.drop(1).joinToString(" - ").ifEmpty { compact(cell.text()) }
                val lower = desc.lowercase()
                val isHoliday = lower.contains("holiday") || lower.contains("vacation") || lower.contains("no instructional")
                val isExam = lower.contains("exam") || lower.contains("cat") || lower.contains("fat")
                val isInstr = !isHoliday && !isExam && lower.contains("instructional")
                days.add(
                    AcademicCalendarDay(
                        date = date,
                        dayName = "",
                        eventType = when {
                            isHoliday -> "Holiday"
                            isExam -> "Exam"
                            isInstr -> "Instructional"
                            else -> "Event"
                        },
                        description = desc,
                        isHoliday = isHoliday,
                        isInstructionalDay = isInstr,
                        isExamDay = isExam,
                    ),
                )
            }
        }
        return days
    }

    fun parseFacultyDetailsHtml(html: String, base: FacultyMember): FacultyMember {
        val doc = Jsoup.parse(html)
        val tables = doc.select("table.table.table-bordered, table")
        if (tables.isEmpty()) return base

        val kv = mutableMapOf<String, String>()
        for (row in tables[0].select("tr")) {
            val cells = row.select("td, th").map { compact(it.text()) }
            if (cells.size >= 2) {
                kv[cells[0].uppercase()] = cells[1]
            }
        }

        val hours = mutableListOf<FacultyOfficeHour>()
        if (tables.size >= 2) {
            for (row in tables[1].select("tr")) {
                val cells = row.select("td").map { compact(it.text()) }
                if (cells.size >= 2 && cells[0].isNotEmpty()) {
                    hours.add(FacultyOfficeHour(day = cells[0], timings = cells[1]))
                }
            }
        }

        return base.copy(
            name = kv["NAME"] ?: kv["FACULTY NAME"] ?: base.name,
            designation = kv["DESIGNATION"] ?: base.designation,
            department = kv["DEPARTMENT"] ?: base.department,
            school = kv["SCHOOL"] ?: base.school,
            cabin = kv["CABIN"] ?: kv["CABIN NUMBER"] ?: base.cabin,
            email = kv["E-MAIL"] ?: kv["EMAIL"] ?: base.email,
            officeHours = hours.ifEmpty { base.officeHours },
        )
    }
}
