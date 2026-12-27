package com.vitap.pulse.vitap_pulse.feature.attendance

import androidx.compose.animation.AnimatedContent
import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.animateColorAsState
import androidx.compose.animation.core.Spring
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.spring
import androidx.compose.animation.core.tween
import androidx.compose.animation.expandVertically
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.shrinkVertically
import androidx.compose.animation.togetherWith
import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.ExperimentalFoundationApi
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.lazy.itemsIndexed
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.*
import androidx.compose.material3.*
import androidx.compose.material3.pulltorefresh.PullToRefreshBox
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.res.pluralStringResource
import com.vitap.pulse.vitap_pulse.R
import com.vitap.pulse.vitap_pulse.ui.components.CourseDisplay
import com.vitap.pulse.vitap_pulse.ui.navigation.LocalNavBottomPadding
import com.vitap.pulse.vitap_pulse.ui.theme.AppTheme
import com.vitap.pulse.vitap_pulse.ui.theme.DesignStyle
import com.vitap.pulse.vitap_pulse.ui.theme.SemanticTone
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.vitap.pulse.vitap_pulse.core.model.AttendanceDetailRecord
import com.vitap.pulse.vitap_pulse.core.model.AttendanceItem
import com.vitap.pulse.vitap_pulse.core.repository.PulseRepository
import com.vitap.pulse.vitap_pulse.core.repository.UiState
import com.vitap.pulse.vitap_pulse.ui.components.*
import com.vitap.pulse.vitap_pulse.ui.theme.LocalSemanticColors
import kotlinx.coroutines.launch
import java.time.LocalDate
import java.time.YearMonth
import java.time.format.DateTimeFormatter
import java.util.Locale
import kotlin.math.abs
import kotlin.math.roundToInt

private enum class AttendanceTab { THEORY, LAB }
private enum class AttendanceSort(val label: String) {
    LOWEST_FIRST("Lowest first"),
    HIGHEST_FIRST("Highest first"),
    NAME_AZ("Name A–Z"),
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun AttendanceScreen(repo: PulseRepository) {
    val dashboardState by repo.dashboard.collectAsState()
    val simState by repo.attendanceSim.collectAsState()
    val theme = AppTheme.current
    val colors = theme.colors
    val scope = rememberCoroutineScope()

    var selectedTab by remember { mutableStateOf(AttendanceTab.THEORY) }
    var sortOrder by remember { mutableStateOf(AttendanceSort.LOWEST_FIRST) }
    var showSortMenu by remember { mutableStateOf(false) }
    var isRefreshing by remember { mutableStateOf(false) }
    var detailCourse by remember { mutableStateOf<AttendanceItem?>(null) }

    Column(
        modifier = Modifier
            .fillMaxSize()
            .background(colors.background)
            .statusBarsPadding(),
    ) {
        ScreenHeader(
            overline = "ACADEMIC COMPLIANCE",
            title = "Attendance",
            action = {
                RoundedIconButton(
                    icon = Icons.Rounded.Refresh,
                    contentDescription = "Refresh attendance",
                    onClick = {
                        scope.launch {
                            isRefreshing = true
                            repo.refreshDashboard(force = true)
                            isRefreshing = false
                        }
                    },
                )
            },
        )

        when (val state = dashboardState) {
            UiState.Loading -> {
                SkeletonCardList(count = 5, cardHeight = 118.dp)
            }
            is UiState.Error -> {
                Box(Modifier.padding(horizontal = theme.spacing.screenHorizontal, vertical = 12.dp)) {
                    ErrorCard(
                        message = state.message,
                        onRetry = { scope.launch { repo.refreshDashboard(force = true) } },
                    )
                }
            }
            is UiState.Data -> {
                val all = state.value.attendance
                val held = all.filter { it.totalClasses > 0 }
                val totalAttended = held.sumOf { it.attendedClasses }
                val totalConducted = held.sumOf { it.totalClasses }
                val overallPct = if (totalConducted > 0) totalAttended * 100.0 / totalConducted else 0.0
                val closest = held
                    .filter { it.attendancePercentage <= 80.0 }
                    .minByOrNull { abs(it.attendancePercentage - 75.0) }

                if (all.isNotEmpty()) {
                    AttendanceSummaryCard(
                        overallPct = overallPct,
                        courseCount = all.size,
                        closestCourse = closest,
                        modifier = Modifier.padding(horizontal = theme.spacing.screenHorizontal),
                    )
                    Spacer(Modifier.height(12.dp))
                }

                AppSegmentedControl(
                    options = listOf("Theory", "Lab"),
                    selectedIndex = if (selectedTab == AttendanceTab.THEORY) 0 else 1,
                    onSelect = { idx ->
                        selectedTab = if (idx == 0) AttendanceTab.THEORY else AttendanceTab.LAB
                    },
                    modifier = Modifier.padding(horizontal = theme.spacing.screenHorizontal),
                )

                val filtered = all
                    .filter { if (selectedTab == AttendanceTab.THEORY) it.isTheory else it.isLab }
                    .let { list ->
                        when (sortOrder) {
                            AttendanceSort.LOWEST_FIRST -> list.sortedBy { it.marginToBunk() }
                            AttendanceSort.HIGHEST_FIRST -> list.sortedByDescending { it.attendancePercentage }
                            AttendanceSort.NAME_AZ -> list.sortedBy { it.courseName.lowercase() }
                        }
                    }

                PullToRefreshBox(
                    isRefreshing = isRefreshing,
                    onRefresh = {
                        scope.launch {
                            isRefreshing = true
                            repo.refreshDashboard(force = true)
                            isRefreshing = false
                        }
                    },
                    modifier = Modifier.fillMaxSize(),
                ) {
                LazyColumn(
                    contentPadding = PaddingValues(
                        start = theme.spacing.screenHorizontal,
                        end = theme.spacing.screenHorizontal,
                        top = 10.dp,
                        bottom = LocalNavBottomPadding.current,
                    ),
                    verticalArrangement = Arrangement.spacedBy(theme.spacing.itemGap),
                    modifier = Modifier.fillMaxSize(),
                ) {
                    item(key = "header_sort") {
                        Row(
                            verticalAlignment = Alignment.CenterVertically,
                            modifier = Modifier.fillMaxWidth().padding(vertical = 2.dp),
                        ) {
                            AppSectionLabel(
                                text = if (selectedTab == AttendanceTab.THEORY) "Theory Courses" else "Laboratory Courses",
                                modifier = Modifier.weight(1f),
                            )
                            Box {
                                Surface(
                                    onClick = { showSortMenu = true },
                                    shape = theme.shapes.chip,
                                    color = colors.surfaceContainer,
                                    border = if (theme.borders.cardWidth > 0.dp) BorderStroke(theme.borders.cardWidth, theme.borders.cardColor) else null,
                                ) {
                                    Row(
                                        verticalAlignment = Alignment.CenterVertically,
                                        modifier = Modifier.padding(horizontal = 10.dp, vertical = 6.dp),
                                    ) {
                                        Icon(Icons.Rounded.Sort, contentDescription = null, modifier = Modifier.size(15.dp), tint = colors.onSurfaceVariant)
                                        Spacer(Modifier.width(5.dp))
                                        Text(
                                            text = sortOrder.label,
                                            style = MaterialTheme.typography.labelMedium.copy(
                                                fontFamily = if (theme.style == DesignStyle.NOTHING_OS) theme.typography.monoFont else theme.typography.bodyFont,
                                            ),
                                            color = colors.onSurface,
                                        )
                                    }
                                }
                                DropdownMenu(
                                    expanded = showSortMenu,
                                    onDismissRequest = { showSortMenu = false },
                                ) {
                                    AttendanceSort.entries.forEach { option ->
                                        DropdownMenuItem(
                                            text = { Text(option.label) },
                                            onClick = {
                                                sortOrder = option
                                                showSortMenu = false
                                            },
                                        )
                                    }
                                }
                            }
                        }
                    }

                    if (filtered.isEmpty()) {
                        item(key = "empty") {
                            EmptyStateCard(
                                icon = Icons.Rounded.MenuBook,
                                title = "No ${if (selectedTab == AttendanceTab.THEORY) "Theory" else "Lab"} Courses",
                                description = "No registered courses in this category for the selected semester.",
                            )
                        }
                    } else {
                        itemsIndexed(filtered, key = { idx, item -> "${idx}_${item.uniqueKey}" }) { _, item ->
                            val missOffset = simState.missOffsets[item.uniqueKey] ?: 0
                            val attendOffset = simState.attendOffsets[item.uniqueKey] ?: 0
                            CourseAttendanceCard(
                                item = item,
                                missOffset = missOffset,
                                attendOffset = attendOffset,
                                modifier = Modifier.animateItem().pressableScale(),
                                onClick = { detailCourse = item },
                                onTapPip = { targetMiss ->
                                    val next = if (missOffset == targetMiss) 0 else targetMiss
                                    repo.setMissOffset(item.uniqueKey, next)
                                },
                                onSetMissOffset = { next ->
                                    repo.setMissOffset(item.uniqueKey, next)
                                },
                                onReset = { repo.resetSimulation(item.uniqueKey) },
                            )
                        }
                    }
                }
                }
            }
        }
    }

    detailCourse?.let { course ->
        ModalBottomSheet(
            onDismissRequest = { detailCourse = null },
            shape = theme.shapes.sheet,
            containerColor = colors.surfaceContainerLow,
        ) {
            AttendanceDetailSheet(
                repo = repo,
                course = course,
                missOffset = simState.missOffsets[course.uniqueKey] ?: 0,
                attendOffset = simState.attendOffsets[course.uniqueKey] ?: 0,
            )
        }
    }
}

@Composable
private fun AttendanceSummaryCard(
    overallPct: Double,
    courseCount: Int,
    closestCourse: AttendanceItem?,
    modifier: Modifier = Modifier,
) {
    val theme = AppTheme.current
    val colors = theme.colors
    val tone = when {
        overallPct < 75.0 -> SemanticTone(colors.danger, colors.dangerContainer, colors.onDangerContainer)
        overallPct < 80.0 -> SemanticTone(colors.caution, colors.cautionContainer, colors.onCautionContainer)
        else -> SemanticTone(colors.safe, colors.safeContainer, colors.onSafeContainer)
    }

    Surface(
        modifier = modifier.fillMaxWidth().designCardBorder(),
        shape = theme.shapes.card,
        color = colors.surfaceContainer,
    ) {
        Column(
            modifier = Modifier.padding(theme.spacing.cardPadding),
            verticalArrangement = Arrangement.spacedBy(12.dp),
        ) {
            Row(verticalAlignment = Alignment.CenterVertically) {
                Box(
                    contentAlignment = Alignment.Center,
                    modifier = Modifier
                        .size(56.dp)
                        .clip(theme.shapes.badge)
                        .then(
                            if (theme.style == DesignStyle.MATERIAL3) {
                                Modifier.background(tone.container)
                            } else {
                                Modifier.border(1.8.dp, tone.color, theme.shapes.badge)
                            },
                        ),
                ) {
                    RollingNumberText(
                        text = "${overallPct.roundToInt()}%",
                        style = MaterialTheme.typography.titleMedium.copy(
                            fontFamily = theme.typography.displayFont,
                            fontWeight = FontWeight.ExtraBold,
                            fontFeatureSettings = "tnum",
                        ),
                        color = if (theme.style == DesignStyle.MATERIAL3) tone.onContainer else tone.color,
                    )
                }
                Spacer(Modifier.width(14.dp))
                Column(modifier = Modifier.weight(1f)) {
                    Row(verticalAlignment = Alignment.CenterVertically) {
                        Text(
                            text = "Overall Attendance",
                            style = MaterialTheme.typography.titleMedium.copy(fontWeight = FontWeight.SemiBold),
                            color = colors.onSurface,
                            modifier = Modifier.weight(1f),
                        )
                        StatusChip(label = pluralStringResource(R.plurals.courses_count, courseCount, courseCount))
                    }
                    Spacer(Modifier.height(3.dp))
                    Text(
                        text = if (closestCourse != null) {
                            val short = CourseDisplay.shortName(closestCourse.courseName, closestCourse.courseCode)
                            "Closest to limit: $short · ${closestCourse.attendancePercentage.roundToInt()}%"
                        } else {
                            "All courses safe"
                        },
                        style = MaterialTheme.typography.bodySmall,
                        color = colors.onSurfaceVariant,
                        maxLines = 2,
                        overflow = TextOverflow.Ellipsis,
                    )
                }
            }
            AttendanceProgressBar(
                progress = (overallPct / 100.0).toFloat().coerceIn(0f, 1f),
                color = tone.color,
                trackColor = colors.surfaceContainerHighest,
                thresholdColor = colors.onSurface,
            )
        }
    }
}

@Composable
private fun CourseAttendanceCard(
    item: AttendanceItem,
    missOffset: Int,
    attendOffset: Int,
    onClick: () -> Unit,
    onTapPip: (Int) -> Unit,
    onSetMissOffset: (Int) -> Unit,
    onReset: () -> Unit,
    modifier: Modifier = Modifier,
) {
    val theme = AppTheme.current
    val colors = theme.colors
    var whatIfExpanded by remember { mutableStateOf(false) }
    val projectedAttended = item.attendedClasses + attendOffset
    val projectedTotal = item.totalClasses + attendOffset + missOffset
    val projectedPct = item.projectPercentage(attendOffset, missOffset)
    val hasSim = missOffset > 0 || attendOffset > 0
    val hasNoClasses = projectedTotal <= 0
    val isCaution = !hasNoClasses && projectedPct >= 75.0 && projectedPct < 80.0
    val isDanger = !hasNoClasses && projectedPct < 75.0
    val tone = when {
        isDanger -> SemanticTone(colors.danger, colors.dangerContainer, colors.onDangerContainer)
        isCaution -> SemanticTone(colors.caution, colors.cautionContainer, colors.onCautionContainer)
        else -> SemanticTone(colors.safe, colors.safeContainer, colors.onSafeContainer)
    }

    val simulatedItem = item.copy(attendedClasses = projectedAttended, totalClasses = projectedTotal)
    val bunkBudget = if (hasNoClasses) 0 else simulatedItem.marginToBunk()
    val visiblePips = bunkBudget.coerceIn(0, 8)
    val overflowPips = (bunkBudget - 8).coerceAtLeast(0)
    val sliderMax = maxOf(10, item.marginToBunk() + 4)

    val badgeShape = if (hasNoClasses) CircleShape else theme.shapes.badge
    var rotationTarget by remember { mutableFloatStateOf(0f) }
    LaunchedEffect(projectedPct.roundToInt()) {
        if (!hasNoClasses && theme.style == DesignStyle.MATERIAL3 && !theme.motion.reducedMotion) {
            rotationTarget += 30f
        }
    }
    val badgeRotation by animateFloatAsState(
        targetValue = rotationTarget,
        animationSpec = spring(dampingRatio = Spring.DampingRatioMediumBouncy, stiffness = Spring.StiffnessMediumLow),
        label = "badgeSpin",
    )

    Surface(
        onClick = onClick,
        shape = theme.shapes.card,
        color = colors.surfaceContainer,
        modifier = modifier.fillMaxWidth().designCardBorder(),
    ) {
        Column(modifier = Modifier.padding(theme.spacing.cardPadding)) {
            Row(verticalAlignment = Alignment.CenterVertically) {
                Box(
                    contentAlignment = Alignment.Center,
                    modifier = Modifier
                        .size(58.dp)
                        .graphicsLayer { rotationZ = badgeRotation }
                        .clip(badgeShape)
                        .then(
                            when {
                                hasNoClasses -> Modifier.background(colors.surfaceContainerHighest)
                                theme.style == DesignStyle.MATERIAL3 -> Modifier.background(tone.container)
                                else -> Modifier.border(
                                    width = 1.8.dp,
                                    color = tone.color,
                                    shape = badgeShape,
                                )
                            },
                        ),
                ) {
                    Box(modifier = Modifier.graphicsLayer { rotationZ = -badgeRotation }) {
                        if (hasNoClasses) {
                            Icon(
                                Icons.Rounded.HourglassEmpty,
                                contentDescription = null,
                                tint = colors.onSurfaceVariant,
                                modifier = Modifier.size(20.dp),
                            )
                        } else {
                            Row(verticalAlignment = Alignment.CenterVertically) {
                                RollingNumberText(
                                    text = "${projectedPct.roundToInt()}%",
                                    style = MaterialTheme.typography.titleMedium.copy(fontWeight = FontWeight.Bold),
                                    color = if (theme.style == DesignStyle.MATERIAL3) tone.onContainer else tone.color,
                                )
                                if (theme.style == DesignStyle.NOTHING_OS && isCaution) {
                                    Spacer(Modifier.width(2.dp))
                                    Box(
                                        modifier = Modifier
                                            .size(5.dp)
                                            .clip(CircleShape)
                                            .background(colors.danger),
                                    )
                                }
                            }
                        }
                    }
                }
                Spacer(Modifier.width(14.dp))
                val parsed = CourseDisplay.parse(item.courseName, item.courseCode, item.courseType)
                Column(modifier = Modifier.weight(1f)) {
                    Text(
                        text = parsed.name,
                        style = MaterialTheme.typography.titleMedium,
                        maxLines = 2,
                        overflow = TextOverflow.Ellipsis,
                    )
                    Spacer(Modifier.height(4.dp))
                    Row(verticalAlignment = Alignment.CenterVertically) {
                        Text(
                            text = listOfNotNull(
                                parsed.code,
                                item.courseSlot.takeIf { it.isNotBlank() },
                            ).joinToString(" · "),
                            style = MaterialTheme.typography.bodySmall,
                            color = colors.onSurfaceVariant,
                            maxLines = 1,
                            overflow = TextOverflow.Ellipsis,
                            modifier = Modifier.weight(1f, fill = false),
                        )
                        if (!hasNoClasses) {
                            Spacer(Modifier.width(8.dp))
                            Text(
                                text = "$projectedAttended/$projectedTotal",
                                style = MaterialTheme.typography.bodySmall.copy(fontWeight = FontWeight.SemiBold),
                                color = colors.onSurface,
                            )
                        }
                        if (hasSim) {
                            Spacer(Modifier.width(6.dp))
                            StatusChip(
                                label = "Sim",
                                containerColor = colors.primaryContainer,
                                contentColor = colors.onPrimaryContainer,
                            )
                        }
                    }
                }
            }

            if (hasNoClasses) {
                Spacer(Modifier.height(12.dp))
                Surface(
                    shape = RoundedCornerShape(12.dp),
                    color = colors.surfaceContainerHighest,
                ) {
                    Row(
                        verticalAlignment = Alignment.CenterVertically,
                        modifier = Modifier.padding(horizontal = 12.dp, vertical = 7.dp),
                    ) {
                        Icon(Icons.Rounded.Schedule, contentDescription = null, modifier = Modifier.size(15.dp), tint = colors.onSurfaceVariant)
                        Spacer(Modifier.width(6.dp))
                        Text(
                            text = "No classes yet",
                            style = MaterialTheme.typography.labelMedium,
                            color = colors.onSurfaceVariant,
                        )
                    }
                }
            } else {
                Spacer(Modifier.height(12.dp))
                AttendanceProgressBar(
                    progress = (projectedPct / 100.0).toFloat(),
                    color = tone.color,
                    trackColor = tone.container,
                )
                Spacer(Modifier.height(10.dp))
                Row(verticalAlignment = Alignment.CenterVertically) {
                    Row(
                        verticalAlignment = Alignment.CenterVertically,
                        horizontalArrangement = Arrangement.spacedBy(5.dp),
                        modifier = Modifier.weight(1f),
                    ) {
                        if (visiblePips > 0) {
                            for (p in 1..visiblePips) {
                                val skipped = missOffset >= p
                                Box(
                                    modifier = Modifier
                                        .size(width = 14.dp, height = 8.dp)
                                        .clip(RoundedCornerShape(50))
                                        .background(if (skipped) tone.color.copy(alpha = 0.35f) else tone.color)
                                        .clickable { onTapPip(p) },
                                )
                            }
                            if (overflowPips > 0) {
                                Text(
                                    text = "+$overflowPips",
                                    style = MaterialTheme.typography.labelSmall,
                                    color = colors.onSurfaceVariant,
                                )
                            }
                            Spacer(Modifier.width(4.dp))
                            Text(
                                text = "Can skip $bunkBudget",
                                style = MaterialTheme.typography.labelMedium.copy(fontWeight = FontWeight.SemiBold),
                                color = tone.color,
                                maxLines = 1,
                                overflow = TextOverflow.Ellipsis,
                            )
                        } else if (isCaution) {
                            StatusChip(
                                label = "At the limit · 0 skips left",
                                containerColor = colors.cautionContainer,
                                contentColor = colors.onCautionContainer,
                            )
                        } else if (!isDanger) {
                            StatusChip(
                                label = "0 skips left",
                                containerColor = colors.surfaceContainerHigh,
                                contentColor = colors.onSurfaceVariant,
                            )
                        } else {
                            StatusChip(
                                label = "Attend ${simulatedItem.classesNeededToReach()} more to reach 75%",
                                containerColor = colors.dangerContainer,
                                contentColor = colors.onDangerContainer,
                            )
                        }
                    }
                    if (hasSim) {
                        TextButton(onClick = onReset) {
                            Text("Reset")
                        }
                    }
                    IconButton(
                        onClick = { whatIfExpanded = !whatIfExpanded },
                        modifier = Modifier.size(32.dp),
                    ) {
                        Icon(
                            if (whatIfExpanded) Icons.Rounded.ExpandLess else Icons.Rounded.Tune,
                            contentDescription = "What-if skip simulator",
                            tint = colors.onSurfaceVariant,
                            modifier = Modifier.size(18.dp),
                        )
                    }
                }
                AnimatedVisibility(
                    visible = whatIfExpanded,
                    enter = expandVertically() + fadeIn(),
                    exit = shrinkVertically() + fadeOut(),
                ) {
                    Column(
                        modifier = Modifier
                            .fillMaxWidth()
                            .padding(top = 8.dp),
                    ) {
                        Row(
                            verticalAlignment = Alignment.CenterVertically,
                            modifier = Modifier.fillMaxWidth(),
                        ) {
                            Text(
                                text = "Simulate skipping $missOffset ${if (missOffset == 1) "class" else "classes"}",
                                style = MaterialTheme.typography.labelMedium,
                                color = colors.onSurfaceVariant,
                                modifier = Modifier.weight(1f),
                            )
                            Text(
                                text = "${"%.1f".format(projectedPct)}%",
                                style = MaterialTheme.typography.labelMedium.copy(fontWeight = FontWeight.Bold),
                                color = tone.color,
                            )
                        }
                        Slider(
                            value = missOffset.coerceIn(0, sliderMax).toFloat(),
                            onValueChange = { onSetMissOffset(it.roundToInt()) },
                            valueRange = 0f..sliderMax.toFloat(),
                            steps = (sliderMax - 1).coerceAtLeast(0),
                        )
                    }
                }
            }
        }
    }
}

@OptIn(ExperimentalFoundationApi::class)
@Composable
private fun AttendanceDetailSheet(
    repo: PulseRepository,
    course: AttendanceItem,
    missOffset: Int,
    attendOffset: Int,
) {
    val theme = AppTheme.current
    val colors = theme.colors
    val projectedAttended = course.attendedClasses + attendOffset
    val projectedTotal = course.totalClasses + attendOffset + missOffset
    val projectedPct = course.projectPercentage(attendOffset, missOffset)
    val hasSim = missOffset > 0 || attendOffset > 0
    val tone = when {
        projectedPct < 75.0 -> SemanticTone(colors.danger, colors.dangerContainer, colors.onDangerContainer)
        projectedPct < 80.0 -> SemanticTone(colors.caution, colors.cautionContainer, colors.onCautionContainer)
        else -> SemanticTone(colors.safe, colors.safeContainer, colors.onSafeContainer)
    }
    val animatedTone by animateColorAsState(targetValue = tone.color, label = "toneAnim")

    var records by remember { mutableStateOf<List<AttendanceDetailRecord>>(emptyList()) }
    var loadingRecords by remember { mutableStateOf(true) }

    LaunchedEffect(course.courseId, course.courseCode) {
        loadingRecords = true
        val cid = course.courseId.ifBlank { course.courseCode }
        val ctype = course.courseTypeCode.ifBlank { if (course.isLab) "LO" else "ETH" }
        records = runCatching { repo.fetchAttendanceDetail(cid, ctype) }.getOrDefault(emptyList())
        loadingRecords = false
    }

    val parsedCourse = remember(course.courseName, course.courseCode, course.courseType) {
        CourseDisplay.parse(course.courseName, course.courseCode, course.courseType)
    }

    Column(
        modifier = Modifier
            .fillMaxWidth()
            .fillMaxHeight(0.86f)
            .padding(horizontal = theme.spacing.sheetHorizontal),
    ) {
        Text(
            text = parsedCourse.name,
            style = MaterialTheme.typography.titleLarge.copy(
                fontFamily = theme.typography.displayFont,
                fontWeight = FontWeight.Bold,
            ),
            color = colors.onSurface,
        )
        Spacer(Modifier.height(2.dp))
        Text(
            text = listOfNotNull(
                parsedCourse.code,
                course.courseSlot.takeIf { it.isNotBlank() }?.let { "Slot $it" },
                CourseDisplay.formatFacultySchool(course.faculty).takeIf { it.isNotBlank() },
            ).joinToString(" · "),
            style = MaterialTheme.typography.bodySmall,
            color = colors.onSurfaceVariant,
        )
        Spacer(Modifier.height(14.dp))

        if (projectedTotal <= 0) {
            Text(
                text = "No classes yet",
                style = MaterialTheme.typography.bodyMedium,
                color = colors.onSurfaceVariant,
            )
        } else {
            Row(verticalAlignment = Alignment.CenterVertically) {
                Text(
                    text = if (hasSim) {
                        "${"%.1f".format(course.attendancePercentage)}% → ${"%.1f".format(projectedPct)}%"
                    } else {
                        "${"%.1f".format(projectedPct)}%"
                    },
                    style = MaterialTheme.typography.displaySmall.copy(
                        fontFamily = theme.typography.displayFont,
                        fontWeight = FontWeight.Bold,
                        fontSize = 32.sp,
                        fontFeatureSettings = "tnum",
                    ),
                    color = animatedTone,
                )
                Spacer(Modifier.width(12.dp))
                StatRing(
                    progress = (projectedPct / 100.0).toFloat(),
                    color = animatedTone,
                    trackColor = tone.container,
                    size = 28.dp,
                    strokeWidth = 3.2.dp,
                )
                Spacer(Modifier.weight(1f))
                if (hasSim) {
                    TextButton(onClick = { repo.resetSimulation(course.uniqueKey) }) {
                        Text("Reset")
                    }
                }
            }
            Spacer(Modifier.height(12.dp))
            Row(horizontalArrangement = Arrangement.spacedBy(4.dp), modifier = Modifier.fillMaxWidth()) {
                val missed = (projectedTotal - projectedAttended).coerceAtLeast(0)
                listOf(
                    "Attended" to "$projectedAttended",
                    "Missed" to "$missed",
                    "Total" to "$projectedTotal",
                ).forEachIndexed { idx, (lbl, valStr) ->
                    Surface(
                        shape = if (theme.style == DesignStyle.NOTHING_OS) RoundedCornerShape(12.dp) else connectedHorizontalShape(idx, 3),
                        color = colors.surfaceContainerHigh,
                        border = if (theme.borders.cardWidth > 0.dp) BorderStroke(theme.borders.cardWidth, theme.borders.cardColor) else null,
                        modifier = Modifier.weight(1f),
                    ) {
                        Column(
                            horizontalAlignment = Alignment.CenterHorizontally,
                            modifier = Modifier.padding(vertical = 10.dp),
                        ) {
                            Text(
                                valStr,
                                style = MaterialTheme.typography.titleMedium.copy(
                                    fontFamily = theme.typography.monoFont,
                                    fontWeight = FontWeight.Bold,
                                    fontFeatureSettings = "tnum",
                                ),
                                color = colors.onSurface,
                            )
                            Text(lbl, style = MaterialTheme.typography.labelSmall, color = colors.onSurfaceVariant)
                        }
                    }
                }
            }
        }

        Spacer(Modifier.height(10.dp))
        Row(
            horizontalArrangement = Arrangement.spacedBy(10.dp),
            modifier = Modifier.fillMaxWidth(),
        ) {
            StepperBox(
                label = "Miss class",
                count = missOffset,
                onDec = { if (missOffset > 0) repo.setMissOffset(course.uniqueKey, missOffset - 1) },
                onInc = { repo.setMissOffset(course.uniqueKey, missOffset + 1) },
                modifier = Modifier.weight(1f),
            )
            StepperBox(
                label = "Attend class",
                count = attendOffset,
                onDec = { if (attendOffset > 0) repo.setAttendOffset(course.uniqueKey, attendOffset - 1) },
                onInc = { repo.setAttendOffset(course.uniqueKey, attendOffset + 1) },
                modifier = Modifier.weight(1f),
            )
        }

        Spacer(Modifier.height(14.dp))
        AppInsetDivider()

        if (loadingRecords) {
            SkeletonCardList(count = 4, cardHeight = 52.dp)
        } else if (records.isEmpty()) {
            Box(Modifier.fillMaxSize().padding(top = 20.dp), contentAlignment = Alignment.TopCenter) {
                EmptyStateCard(
                    icon = Icons.Rounded.EventNote,
                    title = "No register records",
                    description = "Class-by-class logs will appear once faculty posts attendance.",
                )
            }
        } else {
            var showCalendar by remember { mutableStateOf(true) }
            Spacer(Modifier.height(12.dp))
            AppSegmentedControl(
                options = listOf("Calendar", "List"),
                selectedIndex = if (showCalendar) 0 else 1,
                onSelect = { showCalendar = it == 0 },
            )
            Spacer(Modifier.height(12.dp))

            AnimatedContent(
                targetState = showCalendar,
                transitionSpec = {
                    val dur = theme.motion.duration(180)
                    fadeIn(tween(dur)).togetherWith(fadeOut(tween(dur)))
                },
                label = "registerViewMode",
                modifier = Modifier.weight(1f),
            ) { isCalendar ->
                if (isCalendar) {
                    AttendanceCalendarView(records = records)
                } else {
                    val grouped = remember(records) {
                        records.groupBy { monthHeaderFor(it.date) }
                    }
                    LazyColumn(
                        contentPadding = PaddingValues(bottom = theme.spacing.sheetBottom),
                        modifier = Modifier.fillMaxSize(),
                    ) {
                        grouped.forEach { (month, recs) ->
                            stickyHeader(key = "hdr_$month") {
                                Surface(
                                    color = colors.surfaceContainerLow,
                                    modifier = Modifier.fillMaxWidth(),
                                ) {
                                    Text(
                                        text = if (theme.style == DesignStyle.NOTHING_OS) "// ${month.uppercase()}" else month.uppercase(),
                                        style = MaterialTheme.typography.labelSmall.copy(
                                            fontFamily = theme.typography.monoFont,
                                            letterSpacing = theme.typography.overlineTracking,
                                            fontWeight = FontWeight.Bold,
                                        ),
                                        color = colors.onSurfaceVariant,
                                        modifier = Modifier.padding(vertical = 8.dp),
                                    )
                                }
                            }
                            itemsIndexed(recs) { idx, rec ->
                                val statusColor = when {
                                    rec.isPresent -> colors.safe
                                    rec.isOnDuty -> colors.caution
                                    else -> colors.danger
                                }
                                Surface(
                                    shape = if (theme.style == DesignStyle.NOTHING_OS) RoundedCornerShape(12.dp) else groupedItemShape(idx, recs.size),
                                    color = colors.surfaceContainerHigh,
                                    border = if (theme.borders.cardWidth > 0.dp) BorderStroke(theme.borders.cardWidth, theme.borders.cardColor) else null,
                                    modifier = Modifier
                                        .fillMaxWidth()
                                        .padding(bottom = if (idx < recs.lastIndex) 3.dp else 10.dp),
                                ) {
                                    Row(
                                        verticalAlignment = Alignment.CenterVertically,
                                        modifier = Modifier
                                            .fillMaxWidth()
                                            .padding(horizontal = 14.dp, vertical = 11.dp),
                                    ) {
                                        Text(
                                            text = formatRegisterDate(rec.date),
                                            style = MaterialTheme.typography.bodySmall.copy(
                                                fontFamily = theme.typography.monoFont,
                                                fontWeight = FontWeight.Medium,
                                            ),
                                            color = colors.onSurface,
                                            modifier = Modifier.width(92.dp),
                                        )
                                        Text(
                                            text = formatRegisterTime(rec.dayTime, rec.slot),
                                            style = MaterialTheme.typography.bodySmall,
                                            color = colors.onSurfaceVariant,
                                            modifier = Modifier.weight(1f),
                                        )
                                        StatusChip(
                                            label = rec.status.ifBlank { if (rec.isPresent) "Present" else "Absent" },
                                            containerColor = if (theme.style == DesignStyle.NOTHING_OS) Color.Transparent else statusColor.copy(alpha = 0.16f),
                                            contentColor = statusColor,
                                            border = if (theme.style == DesignStyle.NOTHING_OS) BorderStroke(1.dp, statusColor) else null,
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

@Composable
private fun AttendanceCalendarView(records: List<AttendanceDetailRecord>) {
    val theme = AppTheme.current
    val colors = theme.colors
    val isNothing = theme.style == DesignStyle.NOTHING_OS

    val byDate = remember(records) {
        records.mapNotNull { rec ->
            val d = parseRegisterDate(rec.date) ?: return@mapNotNull null
            d to rec
        }.groupBy({ it.first }, { it.second })
    }

    val months = remember(byDate) {
        val list = byDate.keys.map { YearMonth.from(it) }.distinct().sorted()
        if (list.isNotEmpty()) list else listOf(YearMonth.now())
    }

    var currentMonth by remember(months) { mutableStateOf(months.last()) }
    var selectedDate by remember(byDate) { mutableStateOf(byDate.keys.maxOrNull()) }

    val monthRecords = remember(byDate, currentMonth) {
        byDate.filterKeys { YearMonth.from(it) == currentMonth }.values.flatten()
    }
    val presentCount = monthRecords.count { it.isPresent }
    val absentCount = monthRecords.count { !it.isPresent && !it.isOnDuty }
    val odCount = monthRecords.count { it.isOnDuty }

    val firstOfMonth = currentMonth.atDay(1)
    val startOffset = (firstOfMonth.dayOfWeek.value - 1).coerceIn(0, 6) // Mon = 0
    val daysInMonth = currentMonth.lengthOfMonth()
    val totalCells = ((startOffset + daysInMonth + 6) / 7) * 7
    val weeks = totalCells / 7

    Column(
        modifier = Modifier
            .fillMaxSize()
            .verticalScroll(rememberScrollState())
            .padding(bottom = 28.dp),
        verticalArrangement = Arrangement.spacedBy(10.dp),
    ) {
        // Month header + stats pill
        Surface(
            shape = theme.shapes.card,
            color = if (isNothing) Color.Transparent else colors.surfaceContainerHigh,
            border = if (isNothing) BorderStroke(1.dp, colors.outlineVariant) else null,
            modifier = Modifier.fillMaxWidth(),
        ) {
            Column(modifier = Modifier.padding(14.dp), verticalArrangement = Arrangement.spacedBy(10.dp)) {
                Row(
                    verticalAlignment = Alignment.CenterVertically,
                    modifier = Modifier.fillMaxWidth(),
                ) {
                    IconButton(
                        onClick = { currentMonth = currentMonth.minusMonths(1) },
                        modifier = Modifier.size(36.dp),
                    ) {
                        Icon(Icons.Rounded.ChevronLeft, contentDescription = "Previous month", tint = colors.onSurface)
                    }
                    Column(
                        horizontalAlignment = Alignment.CenterHorizontally,
                        modifier = Modifier.weight(1f),
                    ) {
                        Text(
                            text = currentMonth.format(DateTimeFormatter.ofPattern("MMMM yyyy", Locale.US)),
                            style = MaterialTheme.typography.titleSmall.copy(
                                fontWeight = FontWeight.Bold,
                                fontFamily = theme.typography.displayFont,
                            ),
                            color = colors.onSurface,
                        )
                        if (monthRecords.isNotEmpty()) {
                            Text(
                                text = buildString {
                                    append("${presentCount}P")
                                    if (absentCount > 0) append(" · ${absentCount}A")
                                    if (odCount > 0) append(" · ${odCount}OD")
                                },
                                style = MaterialTheme.typography.labelSmall.copy(fontFamily = theme.typography.monoFont),
                                color = colors.onSurfaceVariant,
                            )
                        }
                    }
                    IconButton(
                        onClick = { currentMonth = currentMonth.plusMonths(1) },
                        modifier = Modifier.size(36.dp),
                    ) {
                        Icon(Icons.Rounded.ChevronRight, contentDescription = "Next month", tint = colors.onSurface)
                    }
                }

                // Weekday headers
                Row(modifier = Modifier.fillMaxWidth()) {
                    listOf("M", "T", "W", "T", "F", "S", "S").forEach { d ->
                        Box(
                            contentAlignment = Alignment.Center,
                            modifier = Modifier.weight(1f),
                        ) {
                            Text(
                                text = d,
                                style = MaterialTheme.typography.labelSmall.copy(
                                    fontWeight = FontWeight.Bold,
                                    fontFamily = theme.typography.monoFont,
                                ),
                                color = colors.onSurfaceVariant,
                            )
                        }
                    }
                }

                // Calendar grid
                for (w in 0 until weeks) {
                    Row(
                        horizontalArrangement = Arrangement.spacedBy(4.dp),
                        modifier = Modifier.fillMaxWidth(),
                    ) {
                        for (dow in 0 until 7) {
                            val cellIndex = w * 7 + dow
                            val dayNum = cellIndex - startOffset + 1
                            if (dayNum in 1..daysInMonth) {
                                val date = currentMonth.atDay(dayNum)
                                val dayRecs = byDate[date].orEmpty()
                                val hasRecs = dayRecs.isNotEmpty()
                                val hasAbsent = dayRecs.any { !it.isPresent && !it.isOnDuty }
                                val hasOd = dayRecs.any { it.isOnDuty }
                                val allPresent = hasRecs && dayRecs.all { it.isPresent }
                                val isSelected = date == selectedDate
                                val isToday = date == LocalDate.now()

                                val cellBg = when {
                                    !hasRecs -> Color.Transparent
                                    isNothing && hasAbsent -> colors.danger
                                    isNothing && allPresent -> colors.onSurface
                                    isNothing -> Color.Transparent
                                    hasAbsent && allPresent.not() && dayRecs.any { it.isPresent } -> colors.cautionContainer
                                    hasAbsent -> colors.dangerContainer
                                    hasOd -> colors.cautionContainer
                                    else -> colors.safeContainer
                                }
                                val cellFg = when {
                                    !hasRecs -> colors.onSurfaceVariant.copy(alpha = 0.55f)
                                    isNothing && hasAbsent -> colors.onLive
                                    isNothing && allPresent -> colors.background
                                    isNothing -> colors.onSurface
                                    hasAbsent && dayRecs.any { it.isPresent } -> colors.onCautionContainer
                                    hasAbsent -> colors.onDangerContainer
                                    hasOd -> colors.onCautionContainer
                                    else -> colors.onSafeContainer
                                }
                                val cellShape = if (isNothing) RoundedCornerShape(10.dp) else CircleShape

                                Box(
                                    contentAlignment = Alignment.Center,
                                    modifier = Modifier
                                        .weight(1f)
                                        .aspectRatio(1f)
                                        .clip(cellShape)
                                        .background(cellBg)
                                        .then(
                                            when {
                                                isSelected -> Modifier.border(
                                                    width = 2.dp,
                                                    color = if (isNothing) colors.live else colors.primary,
                                                    shape = cellShape,
                                                )
                                                isNothing && hasRecs && !hasAbsent && !allPresent -> Modifier.border(
                                                    width = 1.2.dp,
                                                    color = colors.onSurface,
                                                    shape = cellShape,
                                                )
                                                isToday -> Modifier.border(
                                                    width = 1.dp,
                                                    color = colors.outlineVariant,
                                                    shape = cellShape,
                                                )
                                                else -> Modifier
                                            },
                                        )
                                        .clickable(enabled = hasRecs) { selectedDate = date },
                                ) {
                                    Column(
                                        horizontalAlignment = Alignment.CenterHorizontally,
                                        verticalArrangement = Arrangement.Center,
                                    ) {
                                        Text(
                                            text = dayNum.toString(),
                                            style = MaterialTheme.typography.labelSmall.copy(
                                                fontWeight = if (hasRecs || isToday) FontWeight.Bold else FontWeight.Normal,
                                                fontFamily = theme.typography.monoFont,
                                                fontFeatureSettings = "tnum",
                                            ),
                                            color = cellFg,
                                            maxLines = 1,
                                        )
                                        if (dayRecs.size > 1) {
                                            Spacer(Modifier.height(1.dp))
                                            Row(horizontalArrangement = Arrangement.spacedBy(2.dp)) {
                                                dayRecs.take(3).forEach { r ->
                                                    Box(
                                                        modifier = Modifier
                                                            .size(3.dp)
                                                            .clip(CircleShape)
                                                            .background(
                                                                when {
                                                                    r.isPresent -> cellFg
                                                                    r.isOnDuty -> colors.caution
                                                                    else -> colors.danger
                                                                },
                                                            ),
                                                    )
                                                }
                                            }
                                        }
                                    }
                                }
                            } else {
                                Spacer(modifier = Modifier.weight(1f).aspectRatio(1f))
                            }
                        }
                    }
                }

                // Legend
                Row(
                    horizontalArrangement = Arrangement.spacedBy(14.dp, Alignment.CenterHorizontally),
                    verticalAlignment = Alignment.CenterVertically,
                    modifier = Modifier.fillMaxWidth().padding(top = 2.dp),
                ) {
                    CalendarLegendDot(if (isNothing) colors.onSurface else colors.safe, "Present")
                    CalendarLegendDot(colors.danger, "Absent")
                    CalendarLegendDot(if (isNothing) colors.outlineVariant else colors.caution, "OD / Mixed")
                }
            }
        }

        // Selected day's register rows
        val dayRecords = selectedDate?.let { byDate[it] }.orEmpty()
        if (selectedDate != null && dayRecords.isNotEmpty()) {
            Text(
                text = selectedDate!!.format(DateTimeFormatter.ofPattern("EEEE, d MMMM yyyy", Locale.US)).uppercase(),
                style = MaterialTheme.typography.labelSmall.copy(
                    fontWeight = FontWeight.Bold,
                    fontFamily = theme.typography.monoFont,
                    letterSpacing = theme.typography.overlineTracking,
                ),
                color = colors.onSurfaceVariant,
                modifier = Modifier.padding(top = 4.dp),
            )
            Column(verticalArrangement = Arrangement.spacedBy(2.dp)) {
                dayRecords.forEachIndexed { idx, rec ->
                    val statusColor = when {
                        rec.isPresent -> colors.safe
                        rec.isOnDuty -> colors.caution
                        else -> colors.danger
                    }
                    Surface(
                        shape = groupedItemShape(idx, dayRecords.size),
                        color = colors.surfaceContainerHigh,
                        border = if (isNothing) BorderStroke(1.dp, colors.outlineVariant) else null,
                        modifier = Modifier.fillMaxWidth(),
                    ) {
                        Row(
                            verticalAlignment = Alignment.CenterVertically,
                            modifier = Modifier
                                .fillMaxWidth()
                                .padding(horizontal = 14.dp, vertical = 10.dp),
                        ) {
                            Text(
                                text = formatRegisterTime(rec.dayTime, rec.slot),
                                style = MaterialTheme.typography.bodySmall.copy(
                                    fontWeight = FontWeight.Medium,
                                    fontFamily = theme.typography.monoFont,
                                ),
                                color = colors.onSurface,
                                modifier = Modifier.weight(1f),
                            )
                            StatusChip(
                                label = rec.status.ifBlank { if (rec.isPresent) "Present" else "Absent" },
                                containerColor = if (isNothing) Color.Transparent else statusColor.copy(alpha = 0.16f),
                                contentColor = statusColor,
                            )
                        }
                    }
                }
            }
        }
    }
}

@Composable
private fun CalendarLegendDot(color: Color, label: String) {
    val theme = AppTheme.current
    Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(5.dp)) {
        Box(modifier = Modifier.size(8.dp).clip(CircleShape).background(color))
        Text(
            text = label,
            style = MaterialTheme.typography.labelSmall.copy(fontFamily = theme.typography.monoFont),
            color = theme.colors.onSurfaceVariant,
        )
    }
}

@Composable
private fun StepperBox(
    label: String,
    count: Int,
    onDec: () -> Unit,
    onInc: () -> Unit,
    modifier: Modifier = Modifier,
) {
    val theme = AppTheme.current
    val colors = theme.colors
    val btnShape = if (theme.style == DesignStyle.NOTHING_OS) RoundedCornerShape(10.dp) else CircleShape
    Surface(
        modifier = modifier,
        shape = theme.shapes.group,
        color = colors.surfaceContainerHigh,
        border = if (theme.borders.cardWidth > 0.dp) BorderStroke(theme.borders.cardWidth, theme.borders.cardColor) else null,
    ) {
        Row(
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.SpaceBetween,
            modifier = Modifier.padding(horizontal = 10.dp, vertical = 10.dp),
        ) {
            FilledTonalIconButton(
                onClick = onDec,
                shape = btnShape,
                modifier = Modifier.size(36.dp),
            ) {
                Icon(Icons.Rounded.Remove, contentDescription = "Decrease", modifier = Modifier.size(16.dp))
            }
            Column(horizontalAlignment = Alignment.CenterHorizontally) {
                RollingNumberText(
                    text = count.toString(),
                    style = MaterialTheme.typography.titleMedium.copy(
                        fontFamily = theme.typography.monoFont,
                        fontWeight = FontWeight.Bold,
                        fontFeatureSettings = "tnum",
                    ),
                    color = colors.onSurface,
                )
                Text(text = label, style = MaterialTheme.typography.labelSmall, color = colors.onSurfaceVariant)
            }
            FilledIconButton(
                onClick = onInc,
                shape = btnShape,
                modifier = Modifier.size(36.dp),
                colors = IconButtonDefaults.filledIconButtonColors(
                    containerColor = if (theme.style == DesignStyle.NOTHING_OS) colors.onSurface else colors.primary,
                    contentColor = if (theme.style == DesignStyle.NOTHING_OS) colors.surface else colors.onPrimary,
                ),
            ) {
                Icon(Icons.Rounded.Add, contentDescription = "Increase", modifier = Modifier.size(18.dp))
            }
        }
    }
}

private fun parseRegisterDate(raw: String): LocalDate? {
    val trimmed = raw.trim()
    if (trimmed.isEmpty()) return null
    val normalized = Regex("\\b([A-Za-z]{3,})\\b").replace(trimmed) { m ->
        m.value.lowercase().replaceFirstChar { it.uppercase() }
    }
    val formats = listOf(
        "d-MMM-yyyy",
        "dd-MMM-yyyy",
        "d-MMM-yy",
        "dd-MMM-yy",
        "d MMM yyyy",
        "dd MMM yyyy",
        "dd-MM-yyyy",
        "d-M-yyyy",
        "yyyy-MM-dd",
        "dd/MM/yyyy",
        "d/M/yyyy",
    )
    for (fmt in formats) {
        runCatching {
            return LocalDate.parse(normalized, DateTimeFormatter.ofPattern(fmt, Locale.US))
        }
    }
    return null
}

private fun monthHeaderFor(raw: String): String {
    val dt = parseRegisterDate(raw) ?: return "Recent"
    return dt.format(DateTimeFormatter.ofPattern("MMMM yyyy", Locale.US))
}

private fun formatRegisterDate(raw: String): String {
    val dt = parseRegisterDate(raw) ?: return raw
    return dt.format(DateTimeFormatter.ofPattern("EEE, d MMM", Locale.US))
}

private fun formatRegisterTime(raw: String, slot: String): String {
    val trimmed = raw.trim()
    if (trimmed.isEmpty()) return if (slot.isNotEmpty()) "Slot $slot" else "-"
    val timePart = trimmed.substringAfter("/", trimmed).trim()
    val match = Regex("(\\d{1,2}:\\d{2})\\s*(?:AM|PM)?\\s*[-–to]+\\s*(\\d{1,2}:\\d{2})", RegexOption.IGNORE_CASE)
        .find(timePart)
    return if (match != null) {
        val t1 = match.groupValues[1].let { if (it.length == 4) "0$it" else it }
        val t2 = match.groupValues[2].let { if (it.length == 4) "0$it" else it }
        "$t1-$t2"
    } else {
        timePart
    }
}
