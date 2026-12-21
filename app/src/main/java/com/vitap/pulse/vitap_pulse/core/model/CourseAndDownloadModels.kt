package com.vitap.pulse.vitap_pulse.core.model

import kotlinx.serialization.Serializable

@Serializable
data class CourseTeacherSlot(
    val classId: String = "",
    val erpId: String = "",
    val facultyName: String = "",
    val slot: String = "",
    val courseType: String = "",
)

@Serializable
data class CourseMaterialItem(
    val id: String = "",
    val courseCode: String = "",
    val courseTitle: String = "",
    val title: String = "",
    val topic: String = "",
    val date: String = "",
    val downloadUrl: String = "",
    val fileName: String = "",
)

@Serializable
data class CoursePageCourse(
    val courseCode: String = "",
    val courseTitle: String = "",
    val courseType: String = "Theory",
    val faculty: String = "",
    val slot: String = "",
    val classId: String = "",
    val erpId: String = "",
    val teachers: List<CourseTeacherSlot> = emptyList(),
    val teachersLoaded: Boolean = false,
    val isLoadingTeachers: Boolean = false,
    val selectedTeacher: CourseTeacherSlot? = null,
    val materials: List<CourseMaterialItem> = emptyList(),
    val materialsLoaded: Boolean = false,
    val isLoading: Boolean = false,
) {
    val uniqueKey: String
        get() = "${courseCode}_${courseType}_$classId"
}

enum class DownloadCategory {
    MATERIALS,
    PASSES,
}

@Serializable
data class DownloadedItem(
    val id: String = "",
    val title: String = "",
    val subtitle: String = "",
    val courseName: String = "",
    val fileName: String = "",
    val filePath: String = "",
    val category: DownloadCategory = DownloadCategory.MATERIALS,
    val sizeBytes: Long = 0L,
    val downloadedAtEpochMs: Long = 0L,
)
