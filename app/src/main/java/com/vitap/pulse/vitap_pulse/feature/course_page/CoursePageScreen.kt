package com.vitap.pulse.vitap_pulse.feature.course_page

import android.widget.Toast
import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.tween
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.lazy.itemsIndexed
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.*
import androidx.compose.material3.*
import androidx.compose.material3.pulltorefresh.PullToRefreshBox
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import com.vitap.pulse.vitap_pulse.core.model.CourseMaterialItem
import com.vitap.pulse.vitap_pulse.core.model.CoursePageCourse
import com.vitap.pulse.vitap_pulse.core.model.CourseTeacherSlot
import com.vitap.pulse.vitap_pulse.core.repository.PulseRepository
import com.vitap.pulse.vitap_pulse.ui.components.Clover4
import com.vitap.pulse.vitap_pulse.ui.components.EmptyStateCard
import com.vitap.pulse.vitap_pulse.ui.components.PixelWavyProgress
import com.vitap.pulse.vitap_pulse.ui.components.RoundedIconButton
import com.vitap.pulse.vitap_pulse.ui.components.Scallop12Shape
import com.vitap.pulse.vitap_pulse.ui.components.ScreenHeader
import com.vitap.pulse.vitap_pulse.ui.components.SkeletonCardList
import com.vitap.pulse.vitap_pulse.ui.components.SquircleIconShape
import com.vitap.pulse.vitap_pulse.ui.components.StatusChip
import com.vitap.pulse.vitap_pulse.ui.components.courseBadgeShape
import com.vitap.pulse.vitap_pulse.ui.components.groupedItemShape
import com.vitap.pulse.vitap_pulse.ui.components.heroCookie
import com.vitap.pulse.vitap_pulse.ui.components.pressableScale
import com.vitap.pulse.vitap_pulse.ui.theme.courseAccentColor
import kotlinx.coroutines.launch

private data class GroupedCourse(
    val code: String,
    val title: String,
    val variants: List<CoursePageCourse>,
)

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun CoursePageScreen(
    repo: PulseRepository,
    onBack: () -> Unit,
    onOpenDownloads: () -> Unit,
) {
    val state by repo.coursePage.collectAsState()
    val themeMode by repo.themeMode.collectAsState()
    val isDark = when (themeMode) {
        1 -> true
        2 -> false
        else -> isSystemInDarkTheme()
    }
    val scope = rememberCoroutineScope()
    val expandedCodes = remember { mutableStateMapOf<String, Boolean>() }
    var selectedMaterialsArgs by remember { mutableStateOf<Triple<CoursePageCourse, CourseTeacherSlot, Boolean>?>(null) }

    LaunchedEffect(Unit) {
        if (state.courses.isEmpty() && !state.isLoadingCourses) {
            repo.loadCoursePageCourses()
        }
    }

    selectedMaterialsArgs?.let { (course, teacher, _) ->
        CourseMaterialsScreen(
            repo = repo,
            course = course,
            teacher = teacher,
            onBack = { selectedMaterialsArgs = null },
        )
        return
    }

    val grouped = remember(state.courses) {
        state.courses.groupBy { it.courseCode.trim().uppercase().ifEmpty { it.uniqueKey } }
            .map { (code, list) ->
                GroupedCourse(
                    code = list.first().courseCode.ifEmpty { code },
                    title = list.first().courseTitle,
                    variants = list,
                )
            }
    }

    Column(
        modifier = Modifier
            .fillMaxSize()
            .statusBarsPadding(),
    ) {
        ScreenHeader(
            overline = "VTOP COURSE PAGE",
            title = "Course Page",
            leading = {
                RoundedIconButton(
                    icon = Icons.Rounded.ArrowBack,
                    contentDescription = "Back",
                    onClick = onBack,
                )
            },
            action = {
                RoundedIconButton(
                    icon = Icons.Rounded.FolderCopy,
                    contentDescription = "Downloads",
                    onClick = onOpenDownloads,
                    containerColor = MaterialTheme.colorScheme.secondaryContainer,
                    contentColor = MaterialTheme.colorScheme.onSecondaryContainer,
                )
            },
        )

        if (state.isLoadingCourses) {
            SkeletonCardList(count = 6, cardHeight = 86.dp)
        } else if (grouped.isEmpty()) {
            Box(Modifier.padding(20.dp)) {
                EmptyStateCard(
                    icon = Icons.Rounded.MenuBook,
                    title = "No courses found",
                    description = "Select an active semester or refresh to load VTOP course materials.",
                )
            }
        } else {
            val semester = repo.selectedSemester.collectAsState().value
            val context = LocalContext.current
            PullToRefreshBox(
                isRefreshing = state.isLoadingCourses,
                onRefresh = { scope.launch { repo.loadCoursePageCourses() } },
                modifier = Modifier.fillMaxSize(),
            ) {
                LazyColumn(
                    contentPadding = PaddingValues(horizontal = 20.dp, vertical = 12.dp),
                    verticalArrangement = Arrangement.spacedBy(10.dp),
                    modifier = Modifier.fillMaxSize(),
                ) {
                    item(key = "batch_hero") {
                        Surface(
                            shape = RoundedCornerShape(24.dp),
                            color = MaterialTheme.colorScheme.primaryContainer,
                            modifier = Modifier.fillMaxWidth(),
                        ) {
                            Column(
                                modifier = Modifier
                                    .heroCookie(MaterialTheme.colorScheme.primary.copy(alpha = 0.12f))
                                    .padding(18.dp),
                                verticalArrangement = Arrangement.spacedBy(12.dp),
                            ) {
                                Row(verticalAlignment = Alignment.CenterVertically) {
                                    Box(
                                        contentAlignment = Alignment.Center,
                                        modifier = Modifier
                                            .size(46.dp)
                                            .clip(Scallop12Shape)
                                            .background(MaterialTheme.colorScheme.primary),
                                    ) {
                                        Icon(
                                            Icons.Rounded.AutoStories,
                                            contentDescription = null,
                                            tint = MaterialTheme.colorScheme.onPrimary,
                                        )
                                    }
                                    Spacer(Modifier.width(12.dp))
                                    Column(modifier = Modifier.weight(1f)) {
                                        Text(
                                            text = semester?.name ?: "Selected Semester",
                                            style = MaterialTheme.typography.titleMedium,
                                            color = MaterialTheme.colorScheme.onPrimaryContainer,
                                        )
                                        Text(
                                            text = "${grouped.size} courses · Download all materials offline",
                                            style = MaterialTheme.typography.bodySmall,
                                            color = MaterialTheme.colorScheme.onPrimaryContainer.copy(alpha = 0.8f),
                                        )
                                    }
                                }
                                if (state.isBatchDownloading) {
                                    val progress = if (state.batchTotal > 0) state.batchCompleted.toFloat() / state.batchTotal.toFloat() else 0f
                                    PixelWavyProgress(
                                        progress = progress,
                                        color = MaterialTheme.colorScheme.primary,
                                        trackColor = MaterialTheme.colorScheme.onPrimaryContainer.copy(alpha = 0.18f),
                                    )
                                    Text(
                                        text = "${state.batchCompleted}/${state.batchTotal} · ${state.batchCurrentTitle ?: "Downloading..."}",
                                        style = MaterialTheme.typography.labelMedium,
                                        color = MaterialTheme.colorScheme.onPrimaryContainer,
                                        maxLines = 1,
                                        overflow = TextOverflow.Ellipsis,
                                    )
                                } else {
                                    Button(
                                        onClick = {
                                            scope.launch {
                                                val count = repo.downloadAllMaterialsForSemester()
                                                Toast.makeText(
                                                    context,
                                                    if (count > 0) "Downloaded $count materials" else "No downloadable materials found",
                                                    Toast.LENGTH_SHORT,
                                                ).show()
                                            }
                                        },
                                        modifier = Modifier.fillMaxWidth(),
                                    ) {
                                        Icon(Icons.Rounded.DownloadForOffline, contentDescription = null, modifier = Modifier.size(18.dp))
                                        Spacer(Modifier.width(8.dp))
                                        Text("Download All Semester Materials")
                                    }
                                }
                            }
                        }
                    }

                    itemsIndexed(grouped, key = { _, g -> g.code }) { idx, group ->
                        val isExpanded = expandedCodes[group.code] == true
                        val accent = courseAccentColor(group.code, MaterialTheme.colorScheme, isDark)
                        val chevronRot by animateFloatAsState(
                            targetValue = if (isExpanded) 180f else 0f,
                            animationSpec = tween(220),
                            label = "courseChevron",
                        )
                        Surface(
                            shape = groupedItemShape(idx, grouped.size),
                            color = MaterialTheme.colorScheme.surfaceContainer,
                            modifier = Modifier.fillMaxWidth().animateItem().pressableScale(),
                        ) {
                        Column {
                            Row(
                                verticalAlignment = Alignment.CenterVertically,
                                modifier = Modifier
                                    .fillMaxWidth()
                                    .clickable {
                                        val next = !isExpanded
                                        expandedCodes[group.code] = next
                                        if (next) {
                                            group.variants.forEach { v ->
                                                if (!v.teachersLoaded && !v.isLoadingTeachers) {
                                                    scope.launch { repo.loadTeachersForCourse(v) }
                                                }
                                            }
                                        }
                                    }
                                    .padding(16.dp),
                            ) {
                                Box(
                                    contentAlignment = Alignment.Center,
                                    modifier = Modifier
                                        .size(44.dp)
                                        .clip(courseBadgeShape(group.code))
                                        .background(accent.copy(alpha = 0.18f)),
                                ) {
                                    Icon(
                                        Icons.Rounded.FolderOpen,
                                        contentDescription = null,
                                        tint = accent,
                                        modifier = Modifier.size(20.dp),
                                    )
                                }
                                Spacer(Modifier.width(12.dp))
                                Column(modifier = Modifier.weight(1f)) {
                                    Text(
                                        text = group.title,
                                        style = MaterialTheme.typography.titleSmall.copy(fontWeight = FontWeight.SemiBold),
                                        maxLines = 2,
                                        overflow = TextOverflow.Ellipsis,
                                    )
                                    Spacer(Modifier.height(4.dp))
                                    Row(
                                        horizontalArrangement = Arrangement.spacedBy(6.dp),
                                        verticalAlignment = Alignment.CenterVertically,
                                    ) {
                                        Text(
                                            text = group.code,
                                            style = MaterialTheme.typography.bodySmall,
                                            color = MaterialTheme.colorScheme.onSurfaceVariant,
                                        )
                                        group.variants.forEach { v ->
                                            StatusChip(label = variantLabel(v.courseType))
                                        }
                                    }
                                }
                                Icon(
                                    Icons.Rounded.ExpandMore,
                                    contentDescription = null,
                                    tint = MaterialTheme.colorScheme.onSurfaceVariant,
                                    modifier = Modifier.graphicsLayer { rotationZ = chevronRot },
                                )
                            }

                            AnimatedVisibility(visible = isExpanded) {
                                Column(
                                    modifier = Modifier
                                        .fillMaxWidth()
                                        .padding(start = 16.dp, end = 16.dp, bottom = 14.dp),
                                    verticalArrangement = Arrangement.spacedBy(8.dp),
                                ) {
                                    HorizontalDivider(color = MaterialTheme.colorScheme.outlineVariant.copy(alpha = 0.3f))
                                    group.variants.forEach { variant ->
                                        if (group.variants.size > 1) {
                                            Text(
                                                text = variantLabel(variant.courseType),
                                                style = MaterialTheme.typography.labelMedium.copy(fontWeight = FontWeight.Bold),
                                                color = MaterialTheme.colorScheme.primary,
                                            )
                                        }
                                        if (variant.isLoadingTeachers) {
                                            LinearProgressIndicator(modifier = Modifier.fillMaxWidth())
                                        } else if (variant.teachers.isEmpty()) {
                                            Text(
                                                text = "No faculty slots found.",
                                                style = MaterialTheme.typography.bodySmall,
                                                color = MaterialTheme.colorScheme.onSurfaceVariant,
                                            )
                                        } else {
                                            variant.teachers.forEach { teacher ->
                                                Surface(
                                                    onClick = {
                                                        selectedMaterialsArgs = Triple(variant, teacher, true)
                                                    },
                                                    shape = RoundedCornerShape(14.dp),
                                                    color = MaterialTheme.colorScheme.surfaceContainerHigh,
                                                    modifier = Modifier.fillMaxWidth(),
                                                ) {
                                                    Row(
                                                        verticalAlignment = Alignment.CenterVertically,
                                                        modifier = Modifier.padding(12.dp),
                                                    ) {
                                                        Box(
                                                            contentAlignment = Alignment.Center,
                                                            modifier = Modifier
                                                                .size(36.dp)
                                                                .clip(Clover4)
                                                                .background(MaterialTheme.colorScheme.primaryContainer),
                                                        ) {
                                                            Icon(
                                                                Icons.Rounded.PersonOutline,
                                                                contentDescription = null,
                                                                tint = MaterialTheme.colorScheme.onPrimaryContainer,
                                                                modifier = Modifier.size(18.dp),
                                                            )
                                                        }
                                                        Spacer(Modifier.width(10.dp))
                                                        Column(modifier = Modifier.weight(1f)) {
                                                            Text(
                                                                text = teacher.facultyName,
                                                                style = MaterialTheme.typography.bodyMedium.copy(fontWeight = FontWeight.Medium),
                                                                maxLines = 1,
                                                                overflow = TextOverflow.Ellipsis,
                                                            )
                                                            if (teacher.slot.isNotEmpty()) {
                                                                Text(
                                                                    text = "Slot ${teacher.slot}",
                                                                    style = MaterialTheme.typography.bodySmall,
                                                                    color = MaterialTheme.colorScheme.onSurfaceVariant,
                                                                )
                                                            }
                                                        }
                                                        Icon(
                                                            Icons.Rounded.ChevronRight,
                                                            contentDescription = null,
                                                            tint = MaterialTheme.colorScheme.onSurfaceVariant,
                                                        )
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
}

@Composable
private fun CourseMaterialsScreen(
    repo: PulseRepository,
    course: CoursePageCourse,
    teacher: CourseTeacherSlot,
    onBack: () -> Unit,
) {
    val scope = rememberCoroutineScope()
    val context = LocalContext.current
    var materials by remember { mutableStateOf<List<CourseMaterialItem>>(emptyList()) }
    var loading by remember { mutableStateOf(true) }
    var downloadingId by remember { mutableStateOf<String?>(null) }

    LaunchedEffect(course.courseCode, teacher.classId, teacher.erpId) {
        loading = true
        materials = runCatching {
            repo.fetchCourseMaterials(
                courseCode = course.courseCode,
                courseTitle = course.courseTitle,
                classId = teacher.classId.ifEmpty { course.classId },
                erpId = teacher.erpId,
            )
        }.getOrDefault(emptyList())
        loading = false
    }

    Column(
        modifier = Modifier
            .fillMaxSize()
            .statusBarsPadding(),
    ) {
        ScreenHeader(
            overline = "FACULTY MATERIALS",
            title = teacher.facultyName,
            leading = {
                RoundedIconButton(
                    icon = Icons.Rounded.ArrowBack,
                    contentDescription = "Back",
                    onClick = onBack,
                )
            },
        )
        if (loading) {
            Box(Modifier.fillMaxSize(), contentAlignment = Alignment.Center) {
                CircularProgressIndicator()
            }
        } else if (materials.isEmpty()) {
            Box(Modifier.padding(20.dp)) {
                EmptyStateCard(
                    icon = Icons.Rounded.Description,
                    title = "No materials uploaded",
                    description = "${course.courseCode} has no downloadable files for this slot yet.",
                )
            }
        } else {
            LazyColumn(
                contentPadding = PaddingValues(horizontal = 20.dp, vertical = 12.dp),
                verticalArrangement = Arrangement.spacedBy(10.dp),
                modifier = Modifier.fillMaxSize(),
            ) {
                items(materials, key = { it.id }) { mat ->
                    val isBusy = downloadingId == mat.id
                    Surface(
                        shape = RoundedCornerShape(18.dp),
                        color = MaterialTheme.colorScheme.surfaceContainer,
                        modifier = Modifier.fillMaxWidth(),
                    ) {
                        Row(
                            verticalAlignment = Alignment.CenterVertically,
                            modifier = Modifier.padding(14.dp),
                        ) {
                            Column(modifier = Modifier.weight(1f)) {
                                Text(
                                    text = mat.title,
                                    style = MaterialTheme.typography.titleSmall,
                                    maxLines = 2,
                                    overflow = TextOverflow.Ellipsis,
                                )
                                if (mat.topic.isNotEmpty() || mat.date.isNotEmpty()) {
                                    Text(
                                        text = listOf(mat.date, mat.topic).filter { it.isNotEmpty() }.joinToString(" · "),
                                        style = MaterialTheme.typography.bodySmall,
                                        color = MaterialTheme.colorScheme.onSurfaceVariant,
                                        maxLines = 2,
                                    )
                                }
                            }
                            Spacer(Modifier.width(10.dp))
                            FilledTonalIconButton(
                                enabled = !isBusy,
                                onClick = {
                                    downloadingId = mat.id
                                    scope.launch {
                                        val saved = runCatching { repo.downloadMaterial(mat) }.getOrNull()
                                        downloadingId = null
                                        if (saved != null) {
                                            repo.downloads.openFile(saved)
                                        } else {
                                            Toast.makeText(context, "Download failed", Toast.LENGTH_SHORT).show()
                                        }
                                    }
                                },
                            ) {
                                if (isBusy) {
                                    CircularProgressIndicator(modifier = Modifier.size(18.dp), strokeWidth = 2.dp)
                                } else {
                                    Icon(Icons.Rounded.Download, contentDescription = "Download")
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}

private fun variantLabel(courseType: String): String {
    val t = courseType.trim().uppercase()
    return when {
        t == "ELA" || t == "LO" || t.contains("LAB") -> "Lab"
        t == "ETH" || t == "TH" || t.contains("THEORY") -> "Theory"
        else -> courseType.trim().ifEmpty { "Course" }
    }
}
