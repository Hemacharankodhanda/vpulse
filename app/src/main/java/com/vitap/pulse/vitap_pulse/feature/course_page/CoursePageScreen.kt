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
import com.vitap.pulse.vitap_pulse.ui.components.AppInsetDivider
import com.vitap.pulse.vitap_pulse.ui.components.AttendanceProgressBar
import com.vitap.pulse.vitap_pulse.ui.components.EmptyStateCard
import com.vitap.pulse.vitap_pulse.ui.components.ErrorCard
import com.vitap.pulse.vitap_pulse.ui.components.RoundedIconButton
import com.vitap.pulse.vitap_pulse.ui.components.ScreenHeader
import com.vitap.pulse.vitap_pulse.ui.components.SkeletonCardList
import com.vitap.pulse.vitap_pulse.ui.components.StatusChip
import com.vitap.pulse.vitap_pulse.ui.components.designCardBorder
import com.vitap.pulse.vitap_pulse.ui.components.groupedItemShape
import com.vitap.pulse.vitap_pulse.ui.components.pressableScale
import com.vitap.pulse.vitap_pulse.ui.theme.AppTheme
import com.vitap.pulse.vitap_pulse.ui.theme.DesignStyle
import com.vitap.pulse.vitap_pulse.ui.theme.courseSpineColor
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
    val theme = AppTheme.current
    val colors = theme.colors
    val state by repo.coursePage.collectAsState()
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
            .background(colors.background)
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
                Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    RoundedIconButton(
                        icon = Icons.Rounded.Refresh,
                        contentDescription = "Refresh courses",
                        onClick = { scope.launch { repo.loadCoursePageCourses() } },
                    )
                    RoundedIconButton(
                        icon = Icons.Rounded.FolderCopy,
                        contentDescription = "Downloads",
                        onClick = onOpenDownloads,
                        containerColor = colors.secondaryContainer,
                        contentColor = colors.onSecondaryContainer,
                    )
                }
            },
        )

        val semester = repo.selectedSemester.collectAsState().value
        val context = LocalContext.current
        val bottomInset = WindowInsets.navigationBars.asPaddingValues().calculateBottomPadding() + 20.dp

        if (state.isLoadingCourses && grouped.isEmpty()) {
            SkeletonCardList(count = 6, cardHeight = 86.dp)
        } else if (state.error != null && grouped.isEmpty()) {
            Box(Modifier.padding(horizontal = theme.spacing.screenHorizontal, vertical = 16.dp)) {
                ErrorCard(
                    message = state.error ?: "Unable to load courses from VTOP.",
                    onRetry = { scope.launch { repo.loadCoursePageCourses() } },
                )
            }
        } else if (grouped.isEmpty()) {
            PullToRefreshBox(
                isRefreshing = state.isLoadingCourses,
                onRefresh = { scope.launch { repo.loadCoursePageCourses() } },
                modifier = Modifier.fillMaxSize(),
            ) {
                Box(Modifier.padding(horizontal = theme.spacing.screenHorizontal, vertical = 16.dp)) {
                    EmptyStateCard(
                        icon = Icons.Rounded.MenuBook,
                        title = "No courses found",
                        description = "Pull down or tap Refresh to load VTOP course materials.",
                    )
                }
            }
        } else {
            PullToRefreshBox(
                isRefreshing = state.isLoadingCourses,
                onRefresh = { scope.launch { repo.loadCoursePageCourses() } },
                modifier = Modifier.fillMaxSize(),
            ) {
                LazyColumn(
                    contentPadding = PaddingValues(
                        start = theme.spacing.screenHorizontal,
                        end = theme.spacing.screenHorizontal,
                        top = 6.dp,
                        bottom = bottomInset,
                    ),
                    verticalArrangement = Arrangement.spacedBy(theme.spacing.itemGap),
                    modifier = Modifier.fillMaxSize(),
                ) {
                    item(key = "batch_hero") {
                        val isNothing = theme.style == DesignStyle.NOTHING_OS
                        val heroBg = if (isNothing || theme.style == DesignStyle.ONE_UI) colors.surfaceContainer else colors.primaryContainer
                        val heroFg = if (isNothing || theme.style == DesignStyle.ONE_UI) colors.onSurface else colors.onPrimaryContainer
                        Surface(
                            shape = theme.shapes.card,
                            color = heroBg,
                            modifier = Modifier.fillMaxWidth().designCardBorder(),
                        ) {
                            Column(
                                modifier = Modifier.padding(theme.spacing.cardPadding),
                                verticalArrangement = Arrangement.spacedBy(12.dp),
                            ) {
                                Row(verticalAlignment = Alignment.CenterVertically) {
                                    Box(
                                        contentAlignment = Alignment.Center,
                                        modifier = Modifier
                                            .size(44.dp)
                                            .clip(theme.shapes.iconContainer)
                                            .background(if (isNothing) colors.surfaceContainerHigh else colors.primary),
                                    ) {
                                        Icon(
                                            Icons.Rounded.AutoStories,
                                            contentDescription = null,
                                            tint = if (isNothing) colors.onSurface else colors.onPrimary,
                                            modifier = Modifier.size(21.dp),
                                        )
                                    }
                                    Spacer(Modifier.width(12.dp))
                                    Column(modifier = Modifier.weight(1f)) {
                                        Text(
                                            text = semester?.name ?: "Selected Semester",
                                            style = MaterialTheme.typography.titleMedium.copy(fontWeight = FontWeight.SemiBold),
                                            color = heroFg,
                                        )
                                        Text(
                                            text = "${grouped.size} courses · Download all offline",
                                            style = MaterialTheme.typography.bodySmall,
                                            color = heroFg.copy(alpha = 0.78f),
                                        )
                                    }
                                }
                                if (state.isBatchDownloading) {
                                    val progress = if (state.batchTotal > 0) state.batchCompleted.toFloat() / state.batchTotal.toFloat() else 0f
                                    AttendanceProgressBar(
                                        progress = progress,
                                        color = if (isNothing) colors.onSurface else colors.primary,
                                        trackColor = heroFg.copy(alpha = 0.18f),
                                        threshold = 1.0f,
                                        thresholdColor = androidx.compose.ui.graphics.Color.Transparent,
                                    )
                                    Text(
                                        text = "${state.batchCompleted}/${state.batchTotal} · ${state.batchCurrentTitle ?: "Downloading..."}",
                                        style = MaterialTheme.typography.labelMedium.copy(fontFamily = theme.typography.monoFont),
                                        color = heroFg,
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
                                        shape = theme.shapes.button,
                                        colors = ButtonDefaults.buttonColors(
                                            containerColor = if (isNothing) colors.onSurface else colors.primary,
                                            contentColor = if (isNothing) colors.surface else colors.onPrimary,
                                        ),
                                        modifier = Modifier.fillMaxWidth().height(46.dp),
                                    ) {
                                        Icon(Icons.Rounded.DownloadForOffline, contentDescription = null, modifier = Modifier.size(18.dp))
                                        Spacer(Modifier.width(8.dp))
                                        Text("Download All Semester Materials", fontWeight = FontWeight.SemiBold)
                                    }
                                }
                            }
                        }
                    }

                    itemsIndexed(grouped, key = { _, g -> g.code }) { idx, group ->
                        val isExpanded = expandedCodes[group.code] == true
                        val accent = theme.courseSpineColor(group.code)
                        val chevronRot by animateFloatAsState(
                            targetValue = if (isExpanded) 180f else 0f,
                            animationSpec = tween(theme.motion.duration(220)),
                            label = "courseChevron",
                        )
                        val itemShape = if (theme.style == DesignStyle.NOTHING_OS) {
                            theme.shapes.group
                        } else {
                            groupedItemShape(idx, grouped.size)
                        }
                        Surface(
                            shape = itemShape,
                            color = colors.surfaceContainer,
                            modifier = Modifier.fillMaxWidth().designCardBorder().animateItem().pressableScale(),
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
                                    .padding(theme.spacing.cardPadding),
                            ) {
                                Box(
                                    contentAlignment = Alignment.Center,
                                    modifier = Modifier
                                        .size(42.dp)
                                        .clip(theme.shapes.iconContainer)
                                        .background(accent.copy(alpha = 0.16f)),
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
                                        color = colors.onSurface,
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
                                            style = MaterialTheme.typography.bodySmall.copy(fontFamily = theme.typography.monoFont),
                                            color = colors.onSurfaceVariant,
                                        )
                                        group.variants.forEach { v ->
                                            StatusChip(label = variantLabel(v.courseType))
                                        }
                                    }
                                }
                                Icon(
                                    Icons.Rounded.ExpandMore,
                                    contentDescription = null,
                                    tint = colors.onSurfaceVariant,
                                    modifier = Modifier.graphicsLayer { rotationZ = chevronRot },
                                )
                            }

                            AnimatedVisibility(visible = isExpanded) {
                                Column(
                                    modifier = Modifier
                                        .fillMaxWidth()
                                        .padding(start = theme.spacing.cardPadding, end = theme.spacing.cardPadding, bottom = 14.dp),
                                    verticalArrangement = Arrangement.spacedBy(8.dp),
                                ) {
                                    AppInsetDivider()
                                    group.variants.forEach { variant ->
                                        if (group.variants.size > 1) {
                                            Text(
                                                text = variantLabel(variant.courseType),
                                                style = MaterialTheme.typography.labelMedium.copy(fontWeight = FontWeight.Bold),
                                                color = colors.primary,
                                            )
                                        }
                                        if (variant.isLoadingTeachers) {
                                            LinearProgressIndicator(modifier = Modifier.fillMaxWidth())
                                        } else if (variant.teachers.isEmpty()) {
                                            Text(
                                                text = "No faculty slots found.",
                                                style = MaterialTheme.typography.bodySmall,
                                                color = colors.onSurfaceVariant,
                                            )
                                        } else {
                                            variant.teachers.forEach { teacher ->
                                                Surface(
                                                    onClick = {
                                                        selectedMaterialsArgs = Triple(variant, teacher, true)
                                                    },
                                                    shape = RoundedCornerShape(14.dp),
                                                    color = colors.surfaceContainerHigh,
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
                                                                .clip(theme.shapes.iconContainer)
                                                                .background(colors.primaryContainer),
                                                        ) {
                                                            Icon(
                                                                Icons.Rounded.PersonOutline,
                                                                contentDescription = null,
                                                                tint = colors.onPrimaryContainer,
                                                                modifier = Modifier.size(18.dp),
                                                            )
                                                        }
                                                        Spacer(Modifier.width(10.dp))
                                                        Column(modifier = Modifier.weight(1f)) {
                                                            Text(
                                                                text = teacher.facultyName,
                                                                style = MaterialTheme.typography.bodyMedium.copy(fontWeight = FontWeight.Medium),
                                                                color = colors.onSurface,
                                                                maxLines = 1,
                                                                overflow = TextOverflow.Ellipsis,
                                                            )
                                                            if (teacher.slot.isNotEmpty()) {
                                                                Text(
                                                                    text = "Slot ${teacher.slot}",
                                                                    style = MaterialTheme.typography.bodySmall.copy(fontFamily = theme.typography.monoFont),
                                                                    color = colors.onSurfaceVariant,
                                                                )
                                                            }
                                                        }
                                                        Icon(
                                                            Icons.Rounded.ChevronRight,
                                                            contentDescription = null,
                                                            tint = colors.onSurfaceVariant,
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
    val theme = AppTheme.current
    val colors = theme.colors
    val scope = rememberCoroutineScope()
    val context = LocalContext.current
    var materials by remember { mutableStateOf<List<CourseMaterialItem>>(emptyList()) }
    var loading by remember { mutableStateOf(true) }
    var errorMsg by remember { mutableStateOf<String?>(null) }
    var downloadingId by remember { mutableStateOf<String?>(null) }
    var reloadNonce by remember { mutableIntStateOf(0) }

    LaunchedEffect(course.courseCode, teacher.classId, teacher.erpId, reloadNonce) {
        loading = true
        errorMsg = null
        runCatching {
            repo.fetchCourseMaterials(
                courseCode = course.courseCode,
                courseTitle = course.courseTitle,
                classId = teacher.classId.ifEmpty { course.classId },
                erpId = teacher.erpId,
            )
        }.onSuccess {
            materials = it
        }.onFailure { err ->
            if (err is kotlinx.coroutines.CancellationException) throw err
            errorMsg = err.message ?: "Failed to load materials"
        }
        loading = false
    }

    Column(
        modifier = Modifier
            .fillMaxSize()
            .background(colors.background)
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
            action = {
                RoundedIconButton(
                    icon = Icons.Rounded.Refresh,
                    contentDescription = "Refresh materials",
                    onClick = { reloadNonce++ },
                )
            },
        )
        val bottomInset = WindowInsets.navigationBars.asPaddingValues().calculateBottomPadding() + 20.dp
        if (loading) {
            SkeletonCardList(count = 5, cardHeight = 72.dp)
        } else if (errorMsg != null) {
            Box(Modifier.padding(horizontal = theme.spacing.screenHorizontal, vertical = 16.dp)) {
                ErrorCard(
                    message = errorMsg!!,
                    onRetry = { reloadNonce++ },
                )
            }
        } else if (materials.isEmpty()) {
            Box(Modifier.padding(horizontal = theme.spacing.screenHorizontal, vertical = 16.dp)) {
                EmptyStateCard(
                    icon = Icons.Rounded.Description,
                    title = "No materials uploaded",
                    description = "${course.courseCode} has no downloadable files for this slot yet.",
                )
            }
        } else {
            LazyColumn(
                contentPadding = PaddingValues(
                    start = theme.spacing.screenHorizontal,
                    end = theme.spacing.screenHorizontal,
                    top = 6.dp,
                    bottom = bottomInset,
                ),
                verticalArrangement = Arrangement.spacedBy(theme.spacing.itemGap),
                modifier = Modifier.fillMaxSize(),
            ) {
                items(materials, key = { it.id }) { mat ->
                    val isBusy = downloadingId == mat.id
                    Surface(
                        shape = theme.shapes.group,
                        color = colors.surfaceContainer,
                        modifier = Modifier.fillMaxWidth().designCardBorder(),
                    ) {
                        Row(
                            verticalAlignment = Alignment.CenterVertically,
                            modifier = Modifier.padding(14.dp),
                        ) {
                            Column(modifier = Modifier.weight(1f)) {
                                Text(
                                    text = mat.title,
                                    style = MaterialTheme.typography.titleSmall.copy(fontWeight = FontWeight.SemiBold),
                                    color = colors.onSurface,
                                    maxLines = 2,
                                    overflow = TextOverflow.Ellipsis,
                                )
                                if (mat.topic.isNotEmpty() || mat.date.isNotEmpty()) {
                                    Text(
                                        text = listOf(mat.date, mat.topic).filter { it.isNotEmpty() }.joinToString(" · "),
                                        style = MaterialTheme.typography.bodySmall,
                                        color = colors.onSurfaceVariant,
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
