package com.vitap.pulse.vitap_pulse.ui.components

/**
 * Pure UI formatting helper for VTOP course titles, types, and faculty strings.
 * Does NOT modify data models or parsing.
 */
data class CourseDisplayInfo(
    val code: String,
    val name: String,
    val kindLabel: String,
)

object CourseDisplay {
    private val regIdRegex = Regex("""\bAP\d{4,}[A-Z0-9]*\b""", RegexOption.IGNORE_CASE)
    private val semesterNoiseRegex = Regex("""\s*-?\s*General\s*\(Semester\)\s*""", RegexOption.IGNORE_CASE)

    fun parse(
        rawTitle: String,
        fallbackCode: String = "",
        rawType: String = "",
    ): CourseDisplayInfo {
        val cleaned = rawTitle
            .replace(semesterNoiseRegex, " ")
            .replace(regIdRegex, "")
            .trim()
            .trim('-', '·', ' ')

        val parts = cleaned.split(" - ").map { it.trim() }.filter { it.isNotEmpty() }
        val parsedCode: String
        val parsedName: String
        val suffix: String

        when {
            parts.size >= 3 -> {
                parsedCode = parts[0]
                parsedName = parts.subList(1, parts.size - 1).joinToString(" - ")
                suffix = parts.last()
            }
            parts.size == 2 && parts[0].matches(Regex("""[A-Z]{2,4}\d{3,4}[A-Z]?""")) -> {
                parsedCode = parts[0]
                parsedName = parts[1]
                suffix = rawType
            }
            parts.size == 2 -> {
                parsedCode = fallbackCode
                parsedName = parts[0]
                suffix = parts[1]
            }
            else -> {
                parsedCode = fallbackCode
                parsedName = cleaned.ifBlank { rawTitle.trim() }
                suffix = rawType
            }
        }

        val kind = deriveKind(suffix.ifBlank { rawType })
        return CourseDisplayInfo(
            code = parsedCode.ifBlank { fallbackCode }.uppercase(),
            name = parsedName,
            kindLabel = kind,
        )
    }

    fun deriveKind(rawType: String): String {
        val u = rawType.trim().uppercase()
        return when {
            u.contains("LAB") || u == "ELA" || u == "LO" -> "Lab"
            u.contains("PROJECT") || u == "PRJ" -> "Project"
            u.contains("SOFT") || u == "SS" -> "Soft Skill"
            else -> "Theory"
        }
    }

    fun shortName(rawTitle: String, fallbackCode: String = ""): String {
        val name = parse(rawTitle, fallbackCode).name
        val words = name.split(" ").filter { it.isNotBlank() }
        return if (words.size <= 3) name else words.take(2).joinToString(" ")
    }

    fun formatFacultySchool(raw: String): String {
        val cleaned = raw
            .replace(regIdRegex, "")
            .replace(semesterNoiseRegex, " ")
            .trim()
        return cleaned
            .split(" - ")
            .map { it.trim() }
            .filter { it.isNotEmpty() }
            .joinToString(" · ")
    }

    fun formatMetaLine(slot: String, room: String): String {
        return listOf(slot.trim(), room.trim())
            .filter { it.isNotBlank() }
            .joinToString(" · ")
    }
}
