package com.vitap.pulse.vitap_pulse.feature.academics

import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.tween
import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.itemsIndexed
import androidx.compose.foundation.pager.HorizontalPager
import androidx.compose.foundation.pager.rememberPagerState
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.ArrowBack
import androidx.compose.material.icons.rounded.Assignment
import androidx.compose.material.icons.rounded.EventNote
import androidx.compose.material.icons.rounded.ExpandMore
import androidx.compose.material.icons.rounded.LocationOn
import androidx.compose.material.icons.rounded.Refresh
import androidx.compose.material.icons.rounded.Schedule
import androidx.compose.material.icons.rounded.School
import androidx.compose.material.icons.rounded.Weekend
import androidx.compose.material3.*
import androidx.compose.material3.pulltorefresh.PullToRefreshBox
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.vitap.pulse.vitap_pulse.core.model.CourseMarks
import com.vitap.pulse.vitap_pulse.core.model.ExamScheduleGroup
import com.vitap.pulse.vitap_pulse.core.model.ExamSubject
import com.vitap.pulse.vitap_pulse.core.model.GradeHistory
import com.vitap.pulse.vitap_pulse.core.model.GradedCourse
import com.vitap.pulse.vitap_pulse.core.repository.PulseRepository
import com.vitap.pulse.vitap_pulse.core.repository.UiState
import com.vitap.pulse.vitap_pulse.feature.timetable.ThemeProgressBar
import com.vitap.pulse.vitap_pulse.ui.components.*
import com.vitap.pulse.vitap_pulse.ui.theme.AppTheme
import com.vitap.pulse.vitap_pulse.ui.theme.DesignStyle
import com.vitap.pulse.vitap_pulse.ui.theme.courseSpineColor
import kotlinx.coroutines.launch
import java.time.LocalDate
import java.time.format.DateTimeFormatter
import java.time.temporal.ChronoUnit
import java.util.Locale
import kotlin.math.roundToInt

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun AcademicsScreen(
    repo: PulseRepository,
    onBack: () -> Unit,
) {
    val theme = AppTheme.current
    val colors = theme.colors
    val dashboardState by repo.dashboard.collectAsState()
    val scope = rememberCoroutineScope()
    val pagerState = rememberPagerState(pageCount = { 3 })
    val tabs = listOf("Grades & CGPA", "Marks", "Exams")
    var isRefreshing by remember { mutableStateOf(false) }

    LaunchedEffect(Unit) {
        if (dashboardState !is UiState.Data) {
            repo.refreshDashboard()
        }
    }

    fun triggerRefresh() {
        if (isRefreshing) return
        isRefreshing = true
        scope.launch {
            try {
                repo.refreshDashboard(force = true)
            } finally {
                isRefreshing = false
            }
        }
    }

    Column(
        modifier = Modifier
            .fillMaxSize()
            .background(colors.background)
            .statusBarsPadding(),
    ) {
        ScreenHeader(
            overline = "SCHOLASTIC PERFORMANCE",
            title = "Academics",
            leading = {
                RoundedIconButton(
                    icon = Icons.AutoMirrored.Rounded.ArrowBack,
                    contentDescription = "Back",
                    onClick = onBack,
                )
            },
            action = {
                RoundedIconButton(
                    icon = Icons.Rounded.Refresh,
                    contentDescription = "Refresh",
                    onClick = ::triggerRefresh,
                )
            },
        )

        AppSegmentedControl(
            options = tabs,
            selectedIndex = pagerState.currentPage,
            onSelect = { idx -> scope.launch { pagerState.animateScrollToPage(idx) } },
            modifier = Modifier.padding(horizontal = theme.spacing.screenHorizontal),
        )

        Spacer(Modifier.height(10.dp))

        when (val state = dashboardState) {
            UiState.Loading -> SkeletonCardList(count = 5, cardHeight = 90.dp)
            is UiState.Error -> Box(Modifier.padding(horizontal = theme.spacing.screenHorizontal, vertical = 12.dp)) {
                ErrorCard(
                    message = state.message,
                    onRetry = ::triggerRefresh,
                )
            }
            is UiState.Data -> {
                val data = state.value
                val bottomInset = WindowInsets.navigationBars.asPaddingValues().calculateBottomPadding() + 20.dp
                PullToRefreshBox(
                    isRefreshing = isRefreshing,
                    onRefresh = ::triggerRefresh,
                    modifier = Modifier.fillMaxSize(),
                ) {
                    HorizontalPager(state = pagerState, modifier = Modifier.fillMaxSize()) { page ->
                        when (page) {
                            0 -> GradesTabContent(
                                gradeHistory = data.gradeHistory,
                                bottomInset = bottomInset,
                            )
                            1 -> MarksTabContent(
                                marks = data.marks,
                                bottomInset = bottomInset,
                            )
                            else -> ExamsTabContent(
                                schedule = data.examSchedule,
                                bottomInset = bottomInset,
                            )
                        }
                    }
                }
            }
        }
    }
}

@Composable
private fun GradesTabContent(
    gradeHistory: GradeHistory,
    bottomInset: androidx.compose.ui.unit.Dp,
) {
    val theme = AppTheme.current
    val colors = theme.colors
    var selectedGradeFilter by remember { mutableStateOf<String?>(null) }

    val gradeCounts = remember(gradeHistory.courses) {
        val order = listOf("S", "A", "B", "C", "D", "E", "P", "F", "N")
        val counts = gradeHistory.courses
            .map { it.grade.trim().uppercase() }
            .filter { it.isNotEmpty() }
            .groupingBy { it }
            .eachCount()
        counts.entries
            .sortedWith(
                compareBy<Map.Entry<String, Int>> { entry ->
                    val idx = order.indexOf(entry.key)
                    if (idx >= 0) idx else order.size
                }.thenBy { it.key },
            )
            .map { it.key to it.value }
    }

    val filteredCourses = remember(gradeHistory.courses, selectedGradeFilter) {
        if (selectedGradeFilter == null) gradeHistory.courses
        else gradeHistory.courses.filter { it.grade.trim().equals(selectedGradeFilter, ignoreCase = true) }
    }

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
        item(key = "cgpa_hero") {
            CgpaHeroCard(gradeHistory = gradeHistory)
        }

        if (gradeCounts.isNotEmpty()) {
            item(key = "grade_distribution") {
                GradeDistributionStrip(
                    gradeCounts = gradeCounts,
                    totalCourses = gradeHistory.courses.size,
                    selectedGrade = selectedGradeFilter,
                    onSelectGrade = { grade ->
                        selectedGradeFilter = if (selectedGradeFilter == grade) null else grade
                    },
                )
            }
        }

        item(key = "transcript_hdr") {
            Row(
                verticalAlignment = Alignment.CenterVertically,
                modifier = Modifier.fillMaxWidth().padding(top = 2.dp),
            ) {
                AppSectionLabel(
                    text = if (selectedGradeFilter == null) {
                        "Course Transcript · ${filteredCourses.size}"
                    } else {
                        "Grade $selectedGradeFilter · ${filteredCourses.size}"
                    },
                    modifier = Modifier.weight(1f),
                )
                if (selectedGradeFilter != null) {
                    TextButton(
                        onClick = { selectedGradeFilter = null },
                        contentPadding = PaddingValues(horizontal = 8.dp, vertical = 0.dp),
                        modifier = Modifier.height(28.dp),
                    ) {
                        Text("Show all", style = MaterialTheme.typography.labelMedium)
                    }
                }
            }
        }

        if (filteredCourses.isEmpty()) {
            item(key = "grades_empty") {
                EmptyStateCard(
                    icon = Icons.Rounded.School,
                    title = "No grade history",
                    description = "Course grades will appear once published in VTOP.",
                )
            }
        } else if (theme.style == DesignStyle.ONE_UI) {
            item(key = "grades_oneui_group") {
                AppInsetGroup {
                    filteredCourses.forEachIndexed { idx, c ->
                        GradedCourseRow(course = c, isOneUi = true)
                        if (idx < filteredCourses.lastIndex) {
                            AppInsetDivider(insetStart = 68.dp, modifier = Modifier.padding(end = 16.dp))
                        }
                    }
                }
            }
        } else {
            itemsIndexed(
                filteredCourses,
                key = { idx, c -> "${idx}_${c.courseCode}_${c.grade}_${c.examMonth}" },
            ) { idx, c ->
                val shape = if (theme.style == DesignStyle.NOTHING_OS) {
                    theme.shapes.group
                } else {
                    groupedItemShape(idx, filteredCourses.size)
                }
                Surface(
                    shape = shape,
                    color = colors.surfaceContainer,
                    border = if (theme.borders.cardWidth > 0.dp) {
                        BorderStroke(theme.borders.cardWidth, theme.borders.cardColor)
                    } else null,
                    modifier = Modifier.fillMaxWidth().animateItem(),
                ) {
                    GradedCourseRow(course = c, isOneUi = false)
                }
            }
        }
    }
}

@Composable
private fun CgpaHeroCard(gradeHistory: GradeHistory) {
    val theme = AppTheme.current
    val colors = theme.colors
    val style = theme.style
    val cgpaFraction = (gradeHistory.cgpa / 10.0).toFloat().coerceIn(0f, 1f)
    val creditProgress = if (gradeHistory.creditsRegistered > 0) {
        (gradeHistory.creditsEarned.toFloat() / gradeHistory.creditsRegistered.toFloat()).coerceIn(0f, 1f)
    } else 0f
    val topCount = gradeHistory.courses.count {
        val g = it.grade.trim().uppercase()
        g == "S" || g == "A"
    }

    when (style) {
        DesignStyle.MATERIAL3 -> {
            Surface(
                shape = theme.shapes.card,
                color = colors.primaryContainer,
                modifier = Modifier.fillMaxWidth().pressableScale(0.985f),
            ) {
                Column(
                    modifier = Modifier
                        .heroCookie(colors.onPrimaryContainer.copy(alpha = 0.08f))
                        .padding(20.dp),
                    verticalArrangement = Arrangement.spacedBy(14.dp),
                ) {
                    Row(verticalAlignment = Alignment.CenterVertically) {
                        Column(modifier = Modifier.weight(1f)) {
                            StatusChip(
                                label = "CUMULATIVE GPA",
                                containerColor = colors.onPrimaryContainer.copy(alpha = 0.14f),
                                contentColor = colors.onPrimaryContainer,
                            )
                            Spacer(Modifier.height(6.dp))
                            RollingNumberText(
                                text = "%.2f".format(gradeHistory.cgpa),
                                style = MaterialTheme.typography.displayMedium.copy(
                                    fontFamily = theme.typography.displayFont,
                                    fontWeight = FontWeight.ExtraBold,
                                    fontFeatureSettings = "tnum",
                                    letterSpacing = (-1).sp,
                                ),
                                color = colors.onPrimaryContainer,
                            )
                        }
                        Box(contentAlignment = Alignment.Center, modifier = Modifier.size(66.dp)) {
                            StatRing(
                                progress = cgpaFraction,
                                color = colors.primary,
                                trackColor = colors.onPrimaryContainer.copy(alpha = 0.18f),
                                size = 66.dp,
                                strokeWidth = 6.dp,
                            )
                            Column(horizontalAlignment = Alignment.CenterHorizontally) {
                                Text(
                                    text = "${gradeHistory.creditsEarned}",
                                    style = MaterialTheme.typography.titleSmall.copy(
                                        fontWeight = FontWeight.ExtraBold,
                                        fontFeatureSettings = "tnum",
                                    ),
                                    color = colors.onPrimaryContainer,
                                )
                                Text(
                                    text = "CR",
                                    style = MaterialTheme.typography.labelSmall.copy(fontSize = 9.sp),
                                    color = colors.onPrimaryContainer.copy(alpha = 0.72f),
                                )
                            }
                        }
                    }

                    ThemeProgressBar(
                        progress = cgpaFraction,
                        activeColor = colors.primary,
                        trackColor = colors.onPrimaryContainer.copy(alpha = 0.18f),
                        headColor = colors.onPrimaryContainer,
                    )

                    Row(
                        horizontalArrangement = Arrangement.spacedBy(4.dp),
                        modifier = Modifier.fillMaxWidth(),
                    ) {
                        HeroStatPill(
                            label = "Credits",
                            value = "${gradeHistory.creditsEarned}/${gradeHistory.creditsRegistered}",
                            shape = connectedHorizontalShape(0, 3),
                            bg = colors.onPrimaryContainer.copy(alpha = 0.10f),
                            fg = colors.onPrimaryContainer,
                            modifier = Modifier.weight(1f),
                        )
                        HeroStatPill(
                            label = "Courses",
                            value = "${gradeHistory.courses.size}",
                            shape = connectedHorizontalShape(1, 3),
                            bg = colors.onPrimaryContainer.copy(alpha = 0.10f),
                            fg = colors.onPrimaryContainer,
                            modifier = Modifier.weight(1f),
                        )
                        HeroStatPill(
                            label = "S + A",
                            value = "$topCount",
                            shape = connectedHorizontalShape(2, 3),
                            bg = colors.onPrimaryContainer.copy(alpha = 0.10f),
                            fg = colors.onPrimaryContainer,
                            modifier = Modifier.weight(1f),
                        )
                    }
                }
            }
        }

        DesignStyle.ONE_UI -> {
            Surface(
                shape = theme.shapes.card,
                color = colors.surfaceContainer,
                border = if (!theme.isDark) BorderStroke(0.75.dp, colors.outlineVariant.copy(alpha = 0.45f)) else null,
                modifier = Modifier.fillMaxWidth(),
            ) {
                Column(modifier = Modifier.padding(20.dp), verticalArrangement = Arrangement.spacedBy(14.dp)) {
                    Row(verticalAlignment = Alignment.CenterVertically) {
                        Box(
                            modifier = Modifier
                                .width(4.dp)
                                .height(48.dp)
                                .clip(RoundedCornerShape(50))
                                .background(colors.primary),
                        )
                        Spacer(Modifier.width(12.dp))
                        Column(modifier = Modifier.weight(1f)) {
                            Text(
                                text = "CUMULATIVE GPA",
                                style = MaterialTheme.typography.labelSmall.copy(
                                    fontWeight = FontWeight.Bold,
                                    letterSpacing = 0.7.sp,
                                ),
                                color = colors.primary,
                            )
                            RollingNumberText(
                                text = "%.2f".format(gradeHistory.cgpa),
                                style = MaterialTheme.typography.displayMedium.copy(
                                    fontFamily = theme.typography.displayFont,
                                    fontWeight = FontWeight.Bold,
                                    fontFeatureSettings = "tnum",
                                ),
                                color = colors.onSurface,
                            )
                        }
                        Column(horizontalAlignment = Alignment.End) {
                            Text(
                                text = "${(creditProgress * 100f).roundToInt()}% credits",
                                style = MaterialTheme.typography.labelMedium.copy(fontWeight = FontWeight.SemiBold),
                                color = colors.onSurfaceVariant,
                            )
                            Text(
                                text = "${gradeHistory.creditsEarned} / ${gradeHistory.creditsRegistered}",
                                style = MaterialTheme.typography.titleMedium.copy(
                                    fontWeight = FontWeight.Bold,
                                    fontFeatureSettings = "tnum",
                                ),
                                color = colors.onSurface,
                            )
                        }
                    }

                    ThemeProgressBar(
                        progress = cgpaFraction,
                        activeColor = colors.primary,
                        trackColor = colors.surfaceContainerHighest,
                    )

                    Row(
                        horizontalArrangement = Arrangement.spacedBy(8.dp),
                        modifier = Modifier.fillMaxWidth(),
                    ) {
                        HeroStatPill(
                            label = "Earned",
                            value = "${gradeHistory.creditsEarned} cr",
                            shape = RoundedCornerShape(14.dp),
                            bg = colors.surfaceContainerHigh,
                            fg = colors.onSurface,
                            modifier = Modifier.weight(1f),
                        )
                        HeroStatPill(
                            label = "Courses",
                            value = "${gradeHistory.courses.size}",
                            shape = RoundedCornerShape(14.dp),
                            bg = colors.surfaceContainerHigh,
                            fg = colors.onSurface,
                            modifier = Modifier.weight(1f),
                        )
                        HeroStatPill(
                            label = "S + A",
                            value = "$topCount",
                            shape = RoundedCornerShape(14.dp),
                            bg = colors.surfaceContainerHigh,
                            fg = colors.onSurface,
                            modifier = Modifier.weight(1f),
                        )
                    }
                }
            }
        }

        DesignStyle.NOTHING_OS -> {
            Surface(
                shape = theme.shapes.card,
                color = colors.surface,
                border = BorderStroke(1.dp, colors.outlineVariant),
                modifier = Modifier.fillMaxWidth(),
            ) {
                Column(
                    modifier = Modifier
                        .heroWatermark(colors.onSurface.copy(alpha = 0.12f))
                        .padding(18.dp),
                    verticalArrangement = Arrangement.spacedBy(12.dp),
                ) {
                    Row(verticalAlignment = Alignment.CenterVertically) {
                        Column(modifier = Modifier.weight(1f)) {
                            Row(verticalAlignment = Alignment.CenterVertically) {
                                Box(Modifier.size(7.dp).clip(CircleShape).background(colors.live))
                                Spacer(Modifier.width(6.dp))
                                Text(
                                    text = "// CGPA INDEX",
                                    style = MaterialTheme.typography.labelSmall.copy(
                                        fontFamily = theme.typography.monoFont,
                                        letterSpacing = theme.typography.overlineTracking,
                                    ),
                                    color = colors.onSurfaceVariant,
                                )
                            }
                            Spacer(Modifier.height(4.dp))
                            RollingNumberText(
                                text = "%.2f".format(gradeHistory.cgpa),
                                style = MaterialTheme.typography.displayMedium.copy(
                                    fontFamily = theme.typography.displayFont,
                                    fontWeight = FontWeight.ExtraBold,
                                    fontFeatureSettings = "tnum",
                                ),
                                color = colors.onSurface,
                            )
                        }
                        Box(contentAlignment = Alignment.Center, modifier = Modifier.size(60.dp)) {
                            StatRing(
                                progress = cgpaFraction,
                                color = colors.live,
                                trackColor = colors.surfaceContainerHighest,
                                size = 60.dp,
                                strokeWidth = 4.dp,
                            )
                            Text(
                                text = "${gradeHistory.creditsEarned}",
                                style = MaterialTheme.typography.labelLarge.copy(
                                    fontFamily = theme.typography.monoFont,
                                    fontWeight = FontWeight.Bold,
                                    fontFeatureSettings = "tnum",
                                ),
                                color = colors.onSurface,
                            )
                        }
                    }

                    ThemeProgressBar(
                        progress = cgpaFraction,
                        activeColor = colors.onSurface,
                        trackColor = colors.surfaceContainerHighest,
                        headColor = colors.live,
                        dots = 22,
                    )

                    Row(
                        horizontalArrangement = Arrangement.SpaceBetween,
                        modifier = Modifier.fillMaxWidth(),
                    ) {
                        Text(
                            text = "CR ${gradeHistory.creditsEarned}/${gradeHistory.creditsRegistered}",
                            style = MaterialTheme.typography.labelSmall.copy(fontFamily = theme.typography.monoFont),
                            color = colors.onSurfaceVariant,
                        )
                        Text(
                            text = "${gradeHistory.courses.size} COURSES · $topCount S/A",
                            style = MaterialTheme.typography.labelSmall.copy(fontFamily = theme.typography.monoFont),
                            color = colors.onSurface,
                        )
                    }
                }
            }
        }
    }
}

@Composable
private fun HeroStatPill(
    label: String,
    value: String,
    shape: androidx.compose.ui.graphics.Shape,
    bg: Color,
    fg: Color,
    modifier: Modifier = Modifier,
) {
    val theme = AppTheme.current
    Column(
        modifier = modifier
            .clip(shape)
            .background(bg)
            .padding(horizontal = 12.dp, vertical = 9.dp),
    ) {
        Text(
            text = value,
            style = MaterialTheme.typography.titleSmall.copy(
                fontFamily = theme.typography.monoFont,
                fontWeight = FontWeight.Bold,
                fontFeatureSettings = "tnum",
            ),
            color = fg,
            maxLines = 1,
        )
        Text(
            text = label,
            style = MaterialTheme.typography.labelSmall,
            color = fg.copy(alpha = 0.72f),
            maxLines = 1,
        )
    }
}

@Composable
private fun GradeDistributionStrip(
    gradeCounts: List<Pair<String, Int>>,
    totalCourses: Int,
    selectedGrade: String?,
    onSelectGrade: (String) -> Unit,
) {
    val theme = AppTheme.current
    val colors = theme.colors
    val isNothing = theme.style == DesignStyle.NOTHING_OS

    Surface(
        shape = theme.shapes.group,
        color = colors.surfaceContainer,
        modifier = Modifier.fillMaxWidth().designCardBorder(),
    ) {
        Column(
            modifier = Modifier.padding(theme.spacing.cardPadding),
            verticalArrangement = Arrangement.spacedBy(10.dp),
        ) {
            Row(verticalAlignment = Alignment.CenterVertically) {
                Text(
                    text = if (isNothing) "// DISTRIBUTION" else "Grade Breakdown",
                    style = MaterialTheme.typography.labelMedium.copy(
                        fontFamily = if (isNothing) theme.typography.monoFont else theme.typography.bodyFont,
                        fontWeight = FontWeight.SemiBold,
                    ),
                    color = colors.onSurfaceVariant,
                    modifier = Modifier.weight(1f),
                )
                Text(
                    text = "Tap to filter",
                    style = MaterialTheme.typography.labelSmall,
                    color = colors.onSurfaceVariant.copy(alpha = 0.7f),
                )
            }

            if (totalCourses > 0) {
                Row(
                    horizontalArrangement = Arrangement.spacedBy(3.dp),
                    modifier = Modifier
                        .fillMaxWidth()
                        .height(9.dp)
                        .clip(RoundedCornerShape(50)),
                ) {
                    gradeCounts.forEach { (grade, count) ->
                        val weight = count.toFloat().coerceAtLeast(0.5f)
                        val (_, pillColor) = gradeBadgePalette(grade)
                        Box(
                            modifier = Modifier
                                .weight(weight)
                                .fillMaxHeight()
                                .clip(RoundedCornerShape(3.dp))
                                .background(pillColor),
                        )
                    }
                }
            }

            Row(
                horizontalArrangement = Arrangement.spacedBy(6.dp),
                modifier = Modifier.horizontalScroll(rememberScrollState()),
            ) {
                gradeCounts.forEach { (grade, count) ->
                    val selected = selectedGrade == grade
                    val (bg, fg) = gradeBadgePalette(grade)
                    Surface(
                        onClick = { onSelectGrade(grade) },
                        shape = theme.shapes.chip,
                        color = if (selected) fg else bg,
                        border = if (isNothing) {
                            BorderStroke(1.dp, if (selected) fg else colors.outlineVariant)
                        } else null,
                    ) {
                        Text(
                            text = "$grade · $count",
                            style = MaterialTheme.typography.labelMedium.copy(
                                fontFamily = theme.typography.monoFont,
                                fontWeight = FontWeight.Bold,
                            ),
                            color = if (selected) {
                                if (isNothing) colors.surface else colors.surface
                            } else fg,
                            modifier = Modifier.padding(horizontal = 11.dp, vertical = 6.dp),
                        )
                    }
                }
            }
        }
    }
}

@Composable
private fun GradedCourseRow(
    course: GradedCourse,
    isOneUi: Boolean,
) {
    val theme = AppTheme.current
    val colors = theme.colors
    val parsed = CourseDisplay.parse(course.courseTitle, course.courseCode, course.courseType)
    val gradeText = course.grade.trim().ifBlank { "—" }
    val (badgeBg, badgeFg) = gradeBadgePalette(gradeText)
    val badgeShape = when (theme.style) {
        DesignStyle.MATERIAL3 -> courseBadgeShape(parsed.code)
        DesignStyle.ONE_UI -> CircleShape
        DesignStyle.NOTHING_OS -> RoundedCornerShape(10.dp)
    }

    Row(
        verticalAlignment = Alignment.CenterVertically,
        modifier = Modifier
            .fillMaxWidth()
            .padding(
                horizontal = if (isOneUi) theme.spacing.groupRowPaddingH else theme.spacing.cardPadding,
                vertical = if (isOneUi) 13.dp else 14.dp,
            ),
    ) {
        Box(
            contentAlignment = Alignment.Center,
            modifier = Modifier
                .size(44.dp)
                .clip(badgeShape)
                .background(badgeBg)
                .then(
                    if (theme.style == DesignStyle.NOTHING_OS) {
                        Modifier.border(1.dp, badgeFg.copy(alpha = 0.7f), badgeShape)
                    } else Modifier,
                ),
        ) {
            Text(
                text = gradeText,
                style = MaterialTheme.typography.titleMedium.copy(
                    fontFamily = if (theme.style == DesignStyle.NOTHING_OS) theme.typography.monoFont else theme.typography.displayFont,
                    fontWeight = FontWeight.ExtraBold,
                ),
                color = badgeFg,
            )
        }
        Spacer(Modifier.width(12.dp))
        Column(modifier = Modifier.weight(1f)) {
            Text(
                text = parsed.name,
                style = MaterialTheme.typography.titleSmall.copy(fontWeight = FontWeight.SemiBold),
                color = colors.onSurface,
                maxLines = 2,
                overflow = TextOverflow.Ellipsis,
            )
            Spacer(Modifier.height(3.dp))
            val metaParts = buildList {
                add(parsed.code)
                if (course.examMonth.isNotBlank()) add(course.examMonth)
                if (course.courseDistribution.isNotBlank()) add(course.courseDistribution)
            }
            Text(
                text = metaParts.joinToString(" · "),
                style = MaterialTheme.typography.bodySmall.copy(fontFamily = theme.typography.monoFont),
                color = colors.onSurfaceVariant,
                maxLines = 1,
                overflow = TextOverflow.Ellipsis,
            )
        }
        Spacer(Modifier.width(8.dp))
        StatusChip(
            label = "${course.credits} cr",
            containerColor = colors.chipSurface,
            contentColor = colors.onSurfaceVariant,
        )
    }
}

@Composable
private fun gradeBadgePalette(grade: String): Pair<Color, Color> {
    val theme = AppTheme.current
    val colors = theme.colors
    val g = grade.trim().uppercase()
    if (theme.style == DesignStyle.NOTHING_OS) {
        return when (g) {
            "S" -> colors.onSurface to colors.surface
            "F", "N", "W" -> colors.dangerContainer to colors.danger
            else -> colors.surfaceContainerHigh to colors.onSurface
        }
    }
    return when (g) {
        "S" -> colors.safeContainer to colors.safe
        "A" -> colors.primaryContainer to colors.primary
        "B", "C" -> colors.secondaryContainer to colors.onSecondaryContainer
        "D", "E", "P" -> colors.cautionContainer to colors.caution
        "F", "N", "W" -> colors.dangerContainer to colors.danger
        else -> colors.surfaceContainerHigh to colors.onSurfaceVariant
    }
}

@Composable
private fun MarksTabContent(
    marks: List<CourseMarks>,
    bottomInset: androidx.compose.ui.unit.Dp,
) {
    val theme = AppTheme.current
    val colors = theme.colors

    if (marks.isEmpty()) {
        Box(Modifier.padding(horizontal = theme.spacing.screenHorizontal, vertical = 16.dp)) {
            EmptyStateCard(
                icon = Icons.Rounded.Assignment,
                title = "No internal marks yet",
                description = "Assessments will show once uploaded by faculty.",
            )
        }
        return
    }

    val totals = remember(marks) {
        val ratios = marks.mapNotNull { cm ->
            val maxW = cm.assessments.sumOf { it.weightage }
            val gotW = cm.assessments.sumOf { it.weightageMark }
            if (maxW > 0.0) (gotW / maxW * 100.0) else null
        }
        val avg = if (ratios.isNotEmpty()) ratios.average() else 0.0
        val best = ratios.maxOrNull() ?: 0.0
        val evaluatedCount = marks.sumOf { cm -> cm.assessments.count { it.maxMark > 0.0 } }
        Triple(avg, best, evaluatedCount)
    }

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
        item(key = "marks_summary_bento") {
            val isNothing = theme.style == DesignStyle.NOTHING_OS
            Row(
                horizontalArrangement = Arrangement.spacedBy(if (theme.style == DesignStyle.ONE_UI) 8.dp else 4.dp),
                modifier = Modifier.fillMaxWidth(),
            ) {
                MarksSummaryMetricTile(
                    label = "Average",
                    value = "${totals.first.roundToInt()}%",
                    shape = if (isNothing) theme.shapes.group else connectedHorizontalShape(0, 3),
                    highlight = true,
                    modifier = Modifier.weight(1f),
                )
                MarksSummaryMetricTile(
                    label = "Peak",
                    value = "${totals.second.roundToInt()}%",
                    shape = if (isNothing) theme.shapes.group else connectedHorizontalShape(1, 3),
                    highlight = false,
                    modifier = Modifier.weight(1f),
                )
                MarksSummaryMetricTile(
                    label = "Evaluated",
                    value = "${totals.third}",
                    shape = if (isNothing) theme.shapes.group else connectedHorizontalShape(2, 3),
                    highlight = false,
                    modifier = Modifier.weight(1f),
                )
            }
        }

        itemsIndexed(marks, key = { idx, cm -> "${idx}_${cm.courseCode}_${cm.courseType}_${cm.slot}" }) { idx, cm ->
            CourseMarksCard(
                cm = cm,
                index = idx,
                total = marks.size,
                modifier = Modifier.animateItem(),
            )
        }
    }
}

@Composable
private fun MarksSummaryMetricTile(
    label: String,
    value: String,
    shape: androidx.compose.ui.graphics.Shape,
    highlight: Boolean,
    modifier: Modifier = Modifier,
) {
    val theme = AppTheme.current
    val colors = theme.colors
    val isNothing = theme.style == DesignStyle.NOTHING_OS
    val bg = when {
        isNothing -> colors.surfaceContainer
        highlight && theme.style == DesignStyle.MATERIAL3 -> colors.primaryContainer
        else -> colors.surfaceContainer
    }
    val fg = when {
        isNothing -> colors.onSurface
        highlight && theme.style == DesignStyle.MATERIAL3 -> colors.onPrimaryContainer
        highlight -> colors.primary
        else -> colors.onSurface
    }
    Surface(
        shape = shape,
        color = bg,
        border = if (theme.borders.cardWidth > 0.dp) {
            BorderStroke(theme.borders.cardWidth, if (highlight && isNothing) colors.live else theme.borders.cardColor)
        } else null,
        modifier = modifier,
    ) {
        Column(modifier = Modifier.padding(horizontal = 12.dp, vertical = 12.dp)) {
            Text(
                text = value,
                style = MaterialTheme.typography.titleLarge.copy(
                    fontFamily = theme.typography.monoFont,
                    fontWeight = FontWeight.ExtraBold,
                    fontFeatureSettings = "tnum",
                ),
                color = fg,
                maxLines = 1,
            )
            Text(
                text = if (isNothing) label.uppercase() else label,
                style = MaterialTheme.typography.labelSmall.copy(
                    fontFamily = if (isNothing) theme.typography.monoFont else theme.typography.bodyFont,
                ),
                color = fg.copy(alpha = 0.72f),
                maxLines = 1,
            )
        }
    }
}

@Composable
private fun CourseMarksCard(
    cm: CourseMarks,
    index: Int,
    total: Int,
    modifier: Modifier = Modifier,
) {
    val theme = AppTheme.current
    val colors = theme.colors
    val parsed = CourseDisplay.parse(cm.courseTitle, cm.courseCode, cm.courseType)
    var expanded by remember { mutableStateOf(index == 0) }
    val totalScored = cm.assessments.sumOf { it.weightageMark }
    val totalMax = cm.assessments.sumOf { it.weightage }
    val progress = if (totalMax > 0.0) (totalScored / totalMax).toFloat().coerceIn(0f, 1f) else 0f
    val pct = (progress * 100f).roundToInt()
    val rot by animateFloatAsState(
        targetValue = if (expanded) 180f else 0f,
        animationSpec = tween(theme.motion.duration(220)),
        label = "marksChevron",
    )
    val accent = when {
        totalMax <= 0.0 -> colors.onSurfaceVariant
        pct >= 75 -> colors.safe
        pct >= 50 -> colors.primary
        else -> colors.caution
    }
    val cardShape = if (theme.style == DesignStyle.MATERIAL3) {
        groupedItemShape(index, total)
    } else {
        theme.shapes.group
    }

    Surface(
        shape = cardShape,
        color = colors.surfaceContainer,
        modifier = modifier
            .fillMaxWidth()
            .designCardBorder()
            .pressableScale(0.99f)
            .clickable { expanded = !expanded },
    ) {
        Column(
            modifier = Modifier.padding(theme.spacing.cardPadding),
            verticalArrangement = Arrangement.spacedBy(10.dp),
        ) {
            Row(verticalAlignment = Alignment.CenterVertically) {
                Box(contentAlignment = Alignment.Center, modifier = Modifier.size(48.dp)) {
                    StatRing(
                        progress = progress,
                        color = if (theme.style == DesignStyle.NOTHING_OS) colors.onSurface else accent,
                        trackColor = colors.surfaceContainerHighest,
                        size = 48.dp,
                        strokeWidth = 4.dp,
                    )
                    Text(
                        text = if (totalMax > 0.0) "$pct%" else "—",
                        style = MaterialTheme.typography.labelSmall.copy(
                            fontFamily = theme.typography.monoFont,
                            fontWeight = FontWeight.Bold,
                            fontSize = 11.sp,
                        ),
                        color = colors.onSurface,
                    )
                }
                Spacer(Modifier.width(12.dp))
                Column(modifier = Modifier.weight(1f)) {
                    Text(
                        text = parsed.name,
                        style = MaterialTheme.typography.titleSmall.copy(fontWeight = FontWeight.SemiBold),
                        color = colors.onSurface,
                        maxLines = 2,
                        overflow = TextOverflow.Ellipsis,
                    )
                    Spacer(Modifier.height(2.dp))
                    val meta = listOf(parsed.code, parsed.kindLabel, cm.slot)
                        .filter { it.isNotBlank() }
                        .joinToString(" · ")
                    Text(
                        text = meta,
                        style = MaterialTheme.typography.bodySmall.copy(fontFamily = theme.typography.monoFont),
                        color = colors.onSurfaceVariant,
                        maxLines = 1,
                        overflow = TextOverflow.Ellipsis,
                    )
                }
                if (totalMax > 0.0) {
                    Spacer(Modifier.width(8.dp))
                    StatusChip(
                        label = "${"%.1f".format(totalScored)}/${totalMax.toInt()}",
                        containerColor = colors.secondaryContainer,
                        contentColor = colors.onSecondaryContainer,
                    )
                }
                Spacer(Modifier.width(4.dp))
                Icon(
                    Icons.Rounded.ExpandMore,
                    contentDescription = if (expanded) "Collapse" else "Expand",
                    tint = colors.onSurfaceVariant,
                    modifier = Modifier.graphicsLayer { rotationZ = rot },
                )
            }

            if (totalMax > 0.0) {
                ThemeProgressBar(
                    progress = progress,
                    activeColor = if (theme.style == DesignStyle.NOTHING_OS) colors.onSurface else accent,
                    trackColor = colors.surfaceContainerHighest,
                    headColor = if (theme.style == DesignStyle.NOTHING_OS) colors.live else accent,
                    height = 6.dp,
                )
            }

            AnimatedVisibility(visible = expanded && cm.assessments.isNotEmpty()) {
                Surface(
                    shape = RoundedCornerShape(16.dp),
                    color = colors.surfaceContainerHigh,
                    modifier = Modifier.fillMaxWidth(),
                ) {
                    Column(modifier = Modifier.padding(12.dp), verticalArrangement = Arrangement.spacedBy(10.dp)) {
                        cm.assessments.forEachIndexed { aIdx, a ->
                            val rawFrac = if (a.maxMark > 0.0) (a.scoredMark / a.maxMark).toFloat().coerceIn(0f, 1f) else 0f
                            val isAbsent = a.status.contains("abs", ignoreCase = true)
                            Column(verticalArrangement = Arrangement.spacedBy(5.dp)) {
                                Row(
                                    modifier = Modifier.fillMaxWidth(),
                                    verticalAlignment = Alignment.CenterVertically,
                                ) {
                                    Box(
                                        modifier = Modifier
                                            .size(6.dp)
                                            .clip(CircleShape)
                                            .background(if (isAbsent) colors.danger else colors.safe),
                                    )
                                    Spacer(Modifier.width(8.dp))
                                    Text(
                                        text = a.markTitle,
                                        style = MaterialTheme.typography.bodySmall.copy(fontWeight = FontWeight.Medium),
                                        color = colors.onSurface,
                                        maxLines = 1,
                                        overflow = TextOverflow.Ellipsis,
                                        modifier = Modifier.weight(1f),
                                    )
                                    Spacer(Modifier.width(8.dp))
                                    Text(
                                        text = "${formatMarkNum(a.scoredMark)}/${formatMarkNum(a.maxMark)} · ${"%.1f".format(a.weightageMark)}/${formatMarkNum(a.weightage)}%",
                                        style = MaterialTheme.typography.bodySmall.copy(
                                            fontFamily = theme.typography.monoFont,
                                            fontWeight = FontWeight.SemiBold,
                                            fontFeatureSettings = "tnum",
                                        ),
                                        color = if (isAbsent) colors.danger else colors.onSurface,
                                    )
                                }
                                Box(
                                    modifier = Modifier
                                        .fillMaxWidth()
                                        .height(4.dp)
                                        .clip(RoundedCornerShape(50))
                                        .background(colors.surfaceContainerHighest),
                                ) {
                                    Box(
                                        modifier = Modifier
                                            .fillMaxWidth(rawFrac)
                                            .fillMaxHeight()
                                            .clip(RoundedCornerShape(50))
                                            .background(if (theme.style == DesignStyle.NOTHING_OS) colors.onSurface else colors.primary),
                                    )
                                }
                            }
                            if (aIdx < cm.assessments.lastIndex) {
                                AppInsetDivider(insetStart = 14.dp)
                            }
                        }
                    }
                }
            }
        }
    }
}

@Composable
private fun ExamsTabContent(
    schedule: List<ExamScheduleGroup>,
    bottomInset: androidx.compose.ui.unit.Dp,
) {
    val theme = AppTheme.current
    val colors = theme.colors

    if (schedule.isEmpty()) {
        Box(Modifier.padding(horizontal = theme.spacing.screenHorizontal, vertical = 16.dp)) {
            EmptyStateCard(
                icon = Icons.Rounded.EventNote,
                title = "No exam schedule",
                description = "Exam dates, venues, and seat numbers appear prior to assessments.",
            )
        }
        return
    }

    val nextExam = remember(schedule) {
        val today = LocalDate.now()
        schedule.flatMap { group ->
            group.subjects.mapNotNull { sub ->
                parseExamDate(sub.examDate)?.takeIf { !it.isBefore(today) }?.let { dt ->
                    Triple(dt, group.examType, sub)
                }
            }
        }.minByOrNull { it.first }
    }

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
        nextExam?.let { (dt, type, sub) ->
            item(key = "next_exam_hero") {
                val days = ChronoUnit.DAYS.between(LocalDate.now(), dt).toInt()
                val whenBadge = when (days) {
                    0 -> "TODAY"
                    1 -> "TOMORROW"
                    else -> "IN $days DAYS"
                }
                val parsed = CourseDisplay.parse(sub.courseName, sub.courseCode, sub.courseType)
                val isNothing = theme.style == DesignStyle.NOTHING_OS
                val bg = if (theme.style == DesignStyle.MATERIAL3) colors.primaryContainer else colors.surfaceContainer
                val fg = if (theme.style == DesignStyle.MATERIAL3) colors.onPrimaryContainer else colors.onSurface

                Surface(
                    shape = theme.shapes.card,
                    color = bg,
                    border = if (isNothing) BorderStroke(1.dp, colors.live) else null,
                    modifier = Modifier.fillMaxWidth().designCardBorder(),
                ) {
                    Column(
                        modifier = Modifier
                            .then(if (theme.style == DesignStyle.MATERIAL3) Modifier.heroCookie(fg.copy(alpha = 0.08f)) else Modifier)
                            .padding(18.dp),
                        verticalArrangement = Arrangement.spacedBy(8.dp),
                    ) {
                        Row(verticalAlignment = Alignment.CenterVertically) {
                            StatusChip(
                                label = "NEXT · $type",
                                containerColor = if (isNothing) colors.live.copy(alpha = 0.16f) else fg.copy(alpha = 0.14f),
                                contentColor = if (isNothing) colors.live else fg,
                            )
                            Spacer(Modifier.weight(1f))
                            StatusChip(
                                label = whenBadge,
                                containerColor = if (days <= 1) colors.dangerContainer else colors.secondaryContainer,
                                contentColor = if (days <= 1) colors.onDangerContainer else colors.onSecondaryContainer,
                            )
                        }
                        Text(
                            text = parsed.name,
                            style = MaterialTheme.typography.titleMedium.copy(
                                fontFamily = theme.typography.displayFont,
                                fontWeight = FontWeight.Bold,
                            ),
                            color = fg,
                            maxLines = 2,
                            overflow = TextOverflow.Ellipsis,
                        )
                        val info = listOf(sub.examDate, sub.examTime, sub.venue, sub.seatNumber.takeIf { it.isNotBlank() }?.let { "Seat $it" })
                            .filterNotNull()
                            .filter { it.isNotBlank() }
                            .joinToString(" · ")
                        Text(
                            text = info,
                            style = MaterialTheme.typography.bodySmall.copy(fontFamily = theme.typography.monoFont),
                            color = fg.copy(alpha = 0.8f),
                        )
                    }
                }
            }
        }

        schedule.forEachIndexed { gIdx, group ->
            item(key = "hdr_${gIdx}_${group.examType}") {
                Row(
                    verticalAlignment = Alignment.CenterVertically,
                    modifier = Modifier.fillMaxWidth().padding(top = 4.dp),
                ) {
                    AppSectionLabel(text = group.examType, modifier = Modifier.weight(1f))
                    StatusChip(label = "${group.subjects.size} papers")
                }
            }
            itemsIndexed(
                group.subjects,
                key = { sIdx, ex -> "${gIdx}_${sIdx}_${ex.courseCode}_${ex.examDate}_${ex.slot}" },
            ) { sIdx, ex ->
                val cardShape = if (theme.style == DesignStyle.ONE_UI || theme.style == DesignStyle.NOTHING_OS) {
                    theme.shapes.group
                } else {
                    groupedItemShape(sIdx, group.subjects.size)
                }
                ExamPaperCard(subject = ex, shape = cardShape)
            }
        }
    }
}

@Composable
private fun ExamPaperCard(
    subject: ExamSubject,
    shape: androidx.compose.ui.graphics.Shape,
) {
    val theme = AppTheme.current
    val colors = theme.colors
    val parsed = CourseDisplay.parse(subject.courseName, subject.courseCode, subject.courseType)
    val parsedDate = remember(subject.examDate) { parseExamDate(subject.examDate) }
    val spine = theme.courseSpineColor(parsed.code)

    Surface(
        shape = shape,
        color = colors.surfaceContainer,
        border = if (theme.borders.cardWidth > 0.dp) {
            BorderStroke(theme.borders.cardWidth, theme.borders.cardColor)
        } else null,
        modifier = Modifier.fillMaxWidth(),
    ) {
        Column(
            modifier = Modifier.padding(theme.spacing.cardPadding),
            verticalArrangement = Arrangement.spacedBy(10.dp),
        ) {
            Row(verticalAlignment = Alignment.CenterVertically) {
                Box(
                    contentAlignment = Alignment.Center,
                    modifier = Modifier
                        .size(width = 50.dp, height = 50.dp)
                        .clip(RoundedCornerShape(14.dp))
                        .background(
                            if (theme.style == DesignStyle.NOTHING_OS) colors.surfaceContainerHigh
                            else spine.copy(alpha = 0.16f),
                        ),
                ) {
                    if (parsedDate != null) {
                        Column(horizontalAlignment = Alignment.CenterHorizontally) {
                            Text(
                                text = parsedDate.dayOfMonth.toString(),
                                style = MaterialTheme.typography.titleMedium.copy(
                                    fontFamily = theme.typography.monoFont,
                                    fontWeight = FontWeight.ExtraBold,
                                    fontFeatureSettings = "tnum",
                                ),
                                color = if (theme.style == DesignStyle.NOTHING_OS) colors.onSurface else spine,
                            )
                            Text(
                                text = parsedDate.format(DateTimeFormatter.ofPattern("MMM", Locale.US)).uppercase(),
                                style = MaterialTheme.typography.labelSmall.copy(
                                    fontSize = 9.5.sp,
                                    fontWeight = FontWeight.SemiBold,
                                ),
                                color = colors.onSurfaceVariant,
                            )
                        }
                    } else {
                        Icon(
                            Icons.Rounded.EventNote,
                            contentDescription = null,
                            tint = colors.onSurfaceVariant,
                            modifier = Modifier.size(20.dp),
                        )
                    }
                }
                Spacer(Modifier.width(12.dp))
                Column(modifier = Modifier.weight(1f)) {
                    Text(
                        text = parsed.name,
                        style = MaterialTheme.typography.titleSmall.copy(fontWeight = FontWeight.SemiBold),
                        color = colors.onSurface,
                        maxLines = 2,
                        overflow = TextOverflow.Ellipsis,
                    )
                    Spacer(Modifier.height(3.dp))
                    val line = listOf(parsed.code, subject.slot, subject.examSession)
                        .filter { it.isNotBlank() }
                        .joinToString(" · ")
                    Text(
                        text = line,
                        style = MaterialTheme.typography.bodySmall.copy(fontFamily = theme.typography.monoFont),
                        color = colors.onSurfaceVariant,
                        maxLines = 1,
                        overflow = TextOverflow.Ellipsis,
                    )
                }
            }

            Row(
                horizontalArrangement = Arrangement.spacedBy(6.dp),
                verticalAlignment = Alignment.CenterVertically,
                modifier = Modifier.horizontalScroll(rememberScrollState()),
            ) {
                if (subject.examTime.isNotBlank() || subject.reportingTime.isNotBlank()) {
                    ExamMetaBadge(
                        icon = Icons.Rounded.Schedule,
                        text = subject.examTime.ifBlank { "Report ${subject.reportingTime}" },
                    )
                }
                if (subject.venue.isNotBlank()) {
                    ExamMetaBadge(
                        icon = Icons.Rounded.LocationOn,
                        text = subject.venue,
                    )
                }
                if (subject.seatNumber.isNotBlank() || subject.seatLocation.isNotBlank()) {
                    val seatLabel = listOf(subject.seatLocation, subject.seatNumber)
                        .filter { it.isNotBlank() }
                        .joinToString(" · ")
                    ExamMetaBadge(
                        icon = Icons.Rounded.Weekend,
                        text = "Seat $seatLabel",
                        emphasized = true,
                    )
                }
            }
        }
    }
}

@Composable
private fun ExamMetaBadge(
    icon: androidx.compose.ui.graphics.vector.ImageVector,
    text: String,
    emphasized: Boolean = false,
) {
    val theme = AppTheme.current
    val colors = theme.colors
    val isNothing = theme.style == DesignStyle.NOTHING_OS
    Surface(
        shape = RoundedCornerShape(10.dp),
        color = when {
            emphasized && isNothing -> colors.live.copy(alpha = 0.16f)
            emphasized -> colors.primaryContainer
            else -> colors.surfaceContainerHigh
        },
    ) {
        Row(
            verticalAlignment = Alignment.CenterVertically,
            modifier = Modifier.padding(horizontal = 9.dp, vertical = 5.dp),
        ) {
            Icon(
                imageVector = icon,
                contentDescription = null,
                tint = when {
                    emphasized && isNothing -> colors.live
                    emphasized -> colors.onPrimaryContainer
                    else -> colors.onSurfaceVariant
                },
                modifier = Modifier.size(13.dp),
            )
            Spacer(Modifier.width(5.dp))
            Text(
                text = text,
                style = MaterialTheme.typography.labelMedium.copy(
                    fontFamily = theme.typography.monoFont,
                    fontWeight = if (emphasized) FontWeight.Bold else FontWeight.Medium,
                ),
                color = when {
                    emphasized && isNothing -> colors.live
                    emphasized -> colors.onPrimaryContainer
                    else -> colors.onSurface
                },
                maxLines = 1,
            )
        }
    }
}

private fun formatMarkNum(v: Double): String =
    if (v % 1.0 == 0.0) v.toInt().toString() else "%.1f".format(v)

private fun parseExamDate(raw: String): LocalDate? {
    val trimmed = raw.trim()
    if (trimmed.isEmpty()) return null
    val normalized = Regex("\\b([A-Za-z]{3,})\\b").replace(trimmed) { m ->
        m.value.lowercase().replaceFirstChar { it.uppercase() }
    }
    for (fmt in listOf("dd-MMM-yyyy", "d-MMM-yyyy", "dd-MMM-yy", "d-MMM-yy", "yyyy-MM-dd", "dd/MM/yyyy")) {
        runCatching {
            return LocalDate.parse(normalized, DateTimeFormatter.ofPattern(fmt, Locale.US))
        }
    }
    return null
}
