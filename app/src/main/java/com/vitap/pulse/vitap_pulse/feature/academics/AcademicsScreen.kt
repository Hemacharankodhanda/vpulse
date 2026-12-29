package com.vitap.pulse.vitap_pulse.feature.academics

import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.tween
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.lazy.itemsIndexed
import androidx.compose.foundation.pager.HorizontalPager
import androidx.compose.foundation.pager.rememberPagerState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.ArrowBack
import androidx.compose.material.icons.rounded.Assignment
import androidx.compose.material.icons.rounded.EventNote
import androidx.compose.material.icons.rounded.ExpandMore
import androidx.compose.material.icons.rounded.Refresh
import androidx.compose.material.icons.rounded.School
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import com.vitap.pulse.vitap_pulse.core.repository.PulseRepository
import com.vitap.pulse.vitap_pulse.core.repository.UiState
import com.vitap.pulse.vitap_pulse.ui.components.*
import com.vitap.pulse.vitap_pulse.ui.theme.AppTheme
import com.vitap.pulse.vitap_pulse.ui.theme.DesignStyle
import kotlinx.coroutines.launch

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

    LaunchedEffect(Unit) {
        if (dashboardState !is UiState.Data) {
            repo.refreshDashboard()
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
                    icon = Icons.Rounded.ArrowBack,
                    contentDescription = "Back",
                    onClick = onBack,
                )
            },
            action = {
                RoundedIconButton(
                    icon = Icons.Rounded.Refresh,
                    contentDescription = "Refresh",
                    onClick = { scope.launch { repo.refreshDashboard(force = true) } },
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
                    onRetry = { scope.launch { repo.refreshDashboard(force = true) } },
                )
            }
            is UiState.Data -> {
                val data = state.value
                val bottomInset = WindowInsets.navigationBars.asPaddingValues().calculateBottomPadding() + 20.dp
                HorizontalPager(state = pagerState, modifier = Modifier.fillMaxSize()) { page ->
                    when (page) {
                        0 -> LazyColumn(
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
                                val isNothing = theme.style == DesignStyle.NOTHING_OS
                                val heroBg = if (isNothing || theme.style == DesignStyle.ONE_UI) colors.surfaceContainer else colors.primaryContainer
                                val heroFg = if (isNothing || theme.style == DesignStyle.ONE_UI) colors.onSurface else colors.onPrimaryContainer
                                Surface(
                                    shape = theme.shapes.card,
                                    color = heroBg,
                                    modifier = Modifier.fillMaxWidth().designCardBorder().pressableScale(),
                                ) {
                                    Row(
                                        verticalAlignment = Alignment.CenterVertically,
                                        modifier = Modifier.padding(theme.spacing.cardPadding),
                                    ) {
                                        Column(modifier = Modifier.weight(1f)) {
                                            Text(
                                                text = if (isNothing) "// CGPA" else "CUMULATIVE GPA",
                                                style = MaterialTheme.typography.labelSmall.copy(
                                                    fontFamily = theme.typography.monoFont,
                                                    letterSpacing = theme.typography.overlineTracking,
                                                ),
                                                color = if (isNothing) colors.live else heroFg.copy(alpha = 0.78f),
                                            )
                                            Spacer(Modifier.height(2.dp))
                                            Text(
                                                text = "%.2f".format(data.gradeHistory.cgpa),
                                                style = MaterialTheme.typography.displayMedium.copy(
                                                    fontFamily = theme.typography.displayFont,
                                                    fontWeight = FontWeight.ExtraBold,
                                                    fontFeatureSettings = "tnum",
                                                ),
                                                color = heroFg,
                                            )
                                        }
                                        Column(horizontalAlignment = Alignment.End) {
                                            Text(
                                                text = "CREDITS EARNED",
                                                style = MaterialTheme.typography.labelSmall.copy(fontFamily = theme.typography.monoFont),
                                                color = heroFg.copy(alpha = 0.72f),
                                            )
                                            Spacer(Modifier.height(2.dp))
                                            Text(
                                                text = "${data.gradeHistory.creditsEarned} / ${data.gradeHistory.creditsRegistered}",
                                                style = MaterialTheme.typography.titleMedium.copy(
                                                    fontFamily = theme.typography.monoFont,
                                                    fontWeight = FontWeight.SemiBold,
                                                    fontFeatureSettings = "tnum",
                                                ),
                                                color = heroFg,
                                            )
                                        }
                                    }
                                }
                            }
                            if (data.gradeHistory.courses.isEmpty()) {
                                item(key = "grades_empty") {
                                    EmptyStateCard(
                                        icon = Icons.Rounded.School,
                                        title = "No grade history",
                                        description = "Course grades will appear once published in VTOP.",
                                    )
                                }
                            } else {
                                item(key = "grades_group") {
                                    AppInsetGroup {
                                        data.gradeHistory.courses.forEachIndexed { idx, c ->
                                            val parsed = CourseDisplay.parse(c.courseTitle, c.courseCode)
                                            Row(
                                                verticalAlignment = Alignment.CenterVertically,
                                                modifier = Modifier
                                                    .fillMaxWidth()
                                                    .padding(
                                                        horizontal = theme.spacing.groupRowPaddingH,
                                                        vertical = theme.spacing.groupRowPaddingV,
                                                    ),
                                            ) {
                                                Column(modifier = Modifier.weight(1f)) {
                                                    Text(
                                                        text = parsed.name,
                                                        style = MaterialTheme.typography.titleSmall.copy(fontWeight = FontWeight.SemiBold),
                                                        color = colors.onSurface,
                                                        maxLines = 2,
                                                        overflow = TextOverflow.Ellipsis,
                                                    )
                                                    Spacer(Modifier.height(2.dp))
                                                    Text(
                                                        text = "${parsed.code} · ${c.credits} credits",
                                                        style = MaterialTheme.typography.bodySmall.copy(fontFamily = theme.typography.monoFont),
                                                        color = colors.onSurfaceVariant,
                                                    )
                                                }
                                                Spacer(Modifier.width(10.dp))
                                                StatusChip(
                                                    label = c.grade,
                                                    containerColor = colors.secondaryContainer,
                                                    contentColor = colors.onSecondaryContainer,
                                                )
                                            }
                                            if (idx < data.gradeHistory.courses.lastIndex) {
                                                AppInsetDivider(insetStart = 16.dp, modifier = Modifier.padding(end = 16.dp))
                                            }
                                        }
                                    }
                                }
                            }
                        }
                        1 -> if (data.marks.isEmpty()) {
                            Box(Modifier.padding(horizontal = theme.spacing.screenHorizontal, vertical = 16.dp)) {
                                EmptyStateCard(
                                    icon = Icons.Rounded.Assignment,
                                    title = "No internal marks yet",
                                    description = "Assessments will show once uploaded by faculty.",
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
                                items(data.marks) { cm ->
                                    val parsed = CourseDisplay.parse(cm.courseTitle, cm.courseCode, cm.courseType)
                                    var expanded by remember { mutableStateOf(false) }
                                    val totalScored = cm.assessments.sumOf { it.weightageMark }
                                    val totalMax = cm.assessments.sumOf { it.weightage }
                                    val rot by animateFloatAsState(
                                        targetValue = if (expanded) 180f else 0f,
                                        animationSpec = tween(theme.motion.duration(220)),
                                        label = "marksChevron",
                                    )
                                    Surface(
                                        shape = theme.shapes.group,
                                        color = colors.surfaceContainer,
                                        modifier = Modifier
                                            .fillMaxWidth()
                                            .designCardBorder()
                                            .pressableScale(0.99f)
                                            .clickable { expanded = !expanded },
                                    ) {
                                        Column(
                                            modifier = Modifier.padding(theme.spacing.cardPadding),
                                            verticalArrangement = Arrangement.spacedBy(8.dp),
                                        ) {
                                            Row(verticalAlignment = Alignment.CenterVertically) {
                                                Column(modifier = Modifier.weight(1f)) {
                                                    Text(
                                                        text = parsed.name,
                                                        style = MaterialTheme.typography.titleSmall.copy(fontWeight = FontWeight.SemiBold),
                                                        color = colors.onSurface,
                                                        maxLines = 2,
                                                        overflow = TextOverflow.Ellipsis,
                                                    )
                                                    Spacer(Modifier.height(2.dp))
                                                    Text(
                                                        text = "${parsed.code} · ${parsed.kindLabel}",
                                                        style = MaterialTheme.typography.bodySmall.copy(fontFamily = theme.typography.monoFont),
                                                        color = colors.onSurfaceVariant,
                                                    )
                                                }
                                                if (totalMax > 0.0) {
                                                    StatusChip(label = "${"%.1f".format(totalScored)}/${totalMax.toInt()}")
                                                }
                                                Spacer(Modifier.width(6.dp))
                                                Icon(
                                                    Icons.Rounded.ExpandMore,
                                                    contentDescription = null,
                                                    tint = colors.onSurfaceVariant,
                                                    modifier = Modifier.graphicsLayer { rotationZ = rot },
                                                )
                                            }
                                            AnimatedVisibility(visible = expanded) {
                                                Surface(
                                                    shape = RoundedCornerShape(14.dp),
                                                    color = colors.surfaceContainerHigh,
                                                    modifier = Modifier.fillMaxWidth(),
                                                ) {
                                                    Column(modifier = Modifier.padding(12.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
                                                        cm.assessments.forEach { a ->
                                                            Row(modifier = Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
                                                                Text(a.markTitle, style = MaterialTheme.typography.bodySmall, color = colors.onSurface, modifier = Modifier.weight(1f))
                                                                Text(
                                                                    text = "${a.scoredMark}/${a.maxMark} (${a.weightageMark}%)",
                                                                    style = MaterialTheme.typography.bodySmall.copy(
                                                                        fontFamily = theme.typography.monoFont,
                                                                        fontWeight = FontWeight.SemiBold,
                                                                        fontFeatureSettings = "tnum",
                                                                    ),
                                                                    color = colors.onSurface,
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
                        else -> if (data.examSchedule.isEmpty()) {
                            Box(Modifier.padding(horizontal = theme.spacing.screenHorizontal, vertical = 16.dp)) {
                                EmptyStateCard(
                                    icon = Icons.Rounded.EventNote,
                                    title = "No exam schedule",
                                    description = "Exam dates, venues, and seat numbers appear prior to assessments.",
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
                                data.examSchedule.forEachIndexed { gIdx, group ->
                                    item(key = "hdr_${gIdx}_${group.examType}") {
                                        Spacer(Modifier.height(4.dp))
                                        AppSectionLabel(text = group.examType)
                                    }
                                    item(key = "grp_${gIdx}_${group.examType}") {
                                        AppInsetGroup {
                                            group.subjects.forEachIndexed { idx, ex ->
                                                val parsed = CourseDisplay.parse(ex.courseName, ex.courseCode)
                                                Column(
                                                    modifier = Modifier
                                                        .fillMaxWidth()
                                                        .padding(
                                                            horizontal = theme.spacing.groupRowPaddingH,
                                                            vertical = theme.spacing.groupRowPaddingV,
                                                        ),
                                                    verticalArrangement = Arrangement.spacedBy(4.dp),
                                                ) {
                                                    Text(
                                                        text = parsed.name,
                                                        style = MaterialTheme.typography.titleSmall.copy(fontWeight = FontWeight.SemiBold),
                                                        color = colors.onSurface,
                                                    )
                                                    Text(
                                                        text = "${parsed.code} · ${ex.examDate} · ${ex.examTime}",
                                                        style = MaterialTheme.typography.bodySmall.copy(fontFamily = theme.typography.monoFont),
                                                        color = colors.onSurfaceVariant,
                                                    )
                                                    if (ex.venue.isNotEmpty() || ex.seatNumber.isNotEmpty()) {
                                                        Text(
                                                            text = "Venue: ${ex.venue} · Seat: ${ex.seatNumber}",
                                                            style = MaterialTheme.typography.labelMedium.copy(fontFamily = theme.typography.monoFont),
                                                            color = if (theme.style == DesignStyle.NOTHING_OS) colors.live else colors.primary,
                                                        )
                                                    }
                                                }
                                                if (idx < group.subjects.lastIndex) {
                                                    AppInsetDivider(insetStart = 16.dp, modifier = Modifier.padding(end = 16.dp))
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
