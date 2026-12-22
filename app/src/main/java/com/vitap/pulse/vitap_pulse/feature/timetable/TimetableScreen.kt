package com.vitap.pulse.vitap_pulse.feature.timetable

import android.widget.Toast
import androidx.compose.animation.AnimatedContent
import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.animateColorAsState
import androidx.compose.animation.core.FastOutSlowInEasing
import androidx.compose.animation.core.RepeatMode
import androidx.compose.animation.core.animateFloat
import androidx.compose.animation.core.infiniteRepeatable
import androidx.compose.animation.core.rememberInfiniteTransition
import androidx.compose.animation.core.tween
import androidx.compose.animation.expandVertically
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.scaleIn
import androidx.compose.animation.scaleOut
import androidx.compose.animation.shrinkVertically
import androidx.compose.animation.togetherWith
import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.lazy.itemsIndexed
import androidx.compose.foundation.pager.HorizontalPager
import androidx.compose.foundation.pager.rememberPagerState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.*
import androidx.compose.material3.*
import androidx.compose.material3.pulltorefresh.PullToRefreshBox
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.PathEffect
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.lerp
import androidx.compose.ui.hapticfeedback.HapticFeedbackType
import androidx.compose.ui.platform.LocalClipboardManager
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalHapticFeedback
import androidx.compose.ui.text.AnnotatedString
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.vitap.pulse.vitap_pulse.core.model.AttendanceItem
import com.vitap.pulse.vitap_pulse.core.model.TimetableClass
import com.vitap.pulse.vitap_pulse.core.repository.PulseRepository
import com.vitap.pulse.vitap_pulse.core.repository.UiState
import com.vitap.pulse.vitap_pulse.ui.components.*
import com.vitap.pulse.vitap_pulse.ui.theme.AppTheme
import com.vitap.pulse.vitap_pulse.ui.theme.DesignStyle
import com.vitap.pulse.vitap_pulse.ui.theme.LocalSemanticColors
import com.vitap.pulse.vitap_pulse.ui.theme.courseAccentColor
import com.vitap.pulse.vitap_pulse.ui.navigation.LocalNavBottomPadding
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch
import java.time.LocalDate
import java.time.LocalTime

private enum class NodeState { DONE, NOW, NEXT, LATER }

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun TimetableScreen(
    repo: PulseRepository,
    onOpenProfile: () -> Unit,
    onOpenCoursePage: () -> Unit,
) {
    val dashboardState by repo.dashboard.collectAsState()
    val themeMode by repo.themeMode.collectAsState()
    val isDark = when (themeMode) {
        1 -> true
        2 -> false
        else -> isSystemInDarkTheme()
    }
    val scope = rememberCoroutineScope()
    val haptics = LocalHapticFeedback.current
    val todayIndex = remember { (LocalDate.now().dayOfWeek.value - 1).coerceIn(0, 6) }
    val pagerState = rememberPagerState(initialPage = todayIndex, pageCount = { 7 })

    var nowMinute by remember { mutableStateOf(LocalTime.now()) }
    LaunchedEffect(Unit) {
        while (true) {
            nowMinute = LocalTime.now()
            delay(30_000L)
        }
    }

    var isRefreshing by remember { mutableStateOf(false) }
    var showSearchSheet by remember { mutableStateOf(false) }
    var selectedClassForSheet by remember { mutableStateOf<Pair<TimetableClass, AttendanceItem?>?>(null) }

    Column(
        modifier = Modifier
            .fillMaxSize()
            .statusBarsPadding(),
    ) {
        ScreenHeader(
            overline = "ACADEMIC SCHEDULE",
            title = "Timetable",
            action = {
                Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    RoundedIconButton(
                        icon = Icons.Rounded.Search,
                        contentDescription = "Search timetable",
                        onClick = { showSearchSheet = true },
                    )
                    RoundedIconButton(
                        icon = Icons.Rounded.Refresh,
                        contentDescription = "Refresh timetable",
                        onClick = {
                            scope.launch {
                                isRefreshing = true
                                repo.refreshDashboard(force = true)
                                isRefreshing = false
                            }
                        },
                    )
                    Surface(
                        onClick = onOpenProfile,
                        shape = Clover4,
                        color = MaterialTheme.colorScheme.secondaryContainer,
                        contentColor = MaterialTheme.colorScheme.onSecondaryContainer,
                        modifier = Modifier
                            .size(40.dp)
                            .pressableScale(0.92f),
                    ) {
                        Box(contentAlignment = Alignment.Center) {
                            Icon(
                                Icons.Rounded.Person,
                                contentDescription = "Profile",
                                modifier = Modifier.size(20.dp),
                            )
                        }
                    }
                }
            },
        )

        when (val state = dashboardState) {
            UiState.Loading -> {
                SkeletonCardList(count = 5, cardHeight = 92.dp)
            }
            is UiState.Error -> {
                Box(Modifier.padding(20.dp)) {
                    ErrorCard(
                        message = state.message,
                        onRetry = { scope.launch { repo.refreshDashboard(force = true) } },
                    )
                }
            }
            is UiState.Data -> {
                val weekly = state.value.timetable
                val attendance = state.value.attendance
                val selectedDayIndex = pagerState.currentPage
                val selectedDayName = TimetableClass.dayNames[selectedDayIndex]
                val selectedClasses = (weekly[selectedDayName] ?: emptyList()).sortedBy { it.startMinutes }

                DayStrip(
                    selectedDayIndex = selectedDayIndex,
                    todayIndex = todayIndex,
                    weeklyClasses = weekly,
                    onSelectDay = { idx ->
                        haptics.performHapticFeedback(HapticFeedbackType.TextHandleMove)
                        scope.launch { pagerState.animateScrollToPage(idx) }
                    },
                )

                Spacer(Modifier.height(8.dp))

                DayRibbonScrubber(
                    classes = selectedClasses,
                    isToday = selectedDayIndex == todayIndex,
                    now = nowMinute,
                    isDark = isDark,
                )

                Spacer(Modifier.height(6.dp))

                Row(
                    verticalAlignment = Alignment.CenterVertically,
                    modifier = Modifier
                        .fillMaxWidth()
                        .padding(horizontal = 20.dp),
                ) {
                    Text(
                        text = selectedDayName.uppercase(),
                        style = MaterialTheme.typography.labelMedium.copy(
                            letterSpacing = 1.1.sp,
                            fontWeight = FontWeight.Bold,
                        ),
                        color = MaterialTheme.colorScheme.onSurfaceVariant,
                    )
                    Spacer(Modifier.width(8.dp))
                    AnimatedVisibility(
                        visible = selectedDayIndex != todayIndex,
                        enter = fadeIn(tween(180)) + scaleIn(tween(180), initialScale = 0.85f),
                        exit = fadeOut(tween(140)) + scaleOut(tween(140), targetScale = 0.85f),
                    ) {
                        Surface(
                            onClick = {
                                haptics.performHapticFeedback(HapticFeedbackType.TextHandleMove)
                                scope.launch { pagerState.animateScrollToPage(todayIndex) }
                            },
                            shape = RoundedCornerShape(50),
                            color = MaterialTheme.colorScheme.primaryContainer,
                            contentColor = MaterialTheme.colorScheme.onPrimaryContainer,
                        ) {
                            Row(
                                verticalAlignment = Alignment.CenterVertically,
                                modifier = Modifier.padding(horizontal = 10.dp, vertical = 4.dp),
                            ) {
                                Icon(Icons.Rounded.Undo, contentDescription = null, modifier = Modifier.size(13.dp))
                                Spacer(Modifier.width(4.dp))
                                Text("Today", style = MaterialTheme.typography.labelSmall.copy(fontWeight = FontWeight.Bold))
                            }
                        }
                    }
                    Spacer(Modifier.weight(1f))
                    if (selectedClasses.isNotEmpty()) {
                        StatusChip(
                            label = "${selectedClasses.size} ${if (selectedClasses.size == 1) "class" else "classes"} · ${selectedClasses.first().startTime}–${selectedClasses.last().endTime}",
                        )
                    }
                }

                Spacer(Modifier.height(8.dp))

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
                    HorizontalPager(
                        state = pagerState,
                        modifier = Modifier.fillMaxSize(),
                    ) { pageIdx ->
                        val dayName = TimetableClass.dayNames[pageIdx]
                        val dayClasses = (weekly[dayName] ?: emptyList()).sortedBy { it.startMinutes }
                        val mergedClasses = remember(dayClasses) { mergeConsecutiveClasses(dayClasses) }
                        val isTodayTab = pageIdx == todayIndex
                        val nowMin = nowMinute.hour * 60 + nowMinute.minute
                        val heroTarget = remember(dayClasses, nowMin, isTodayTab) {
                            if (!isTodayTab) null
                            else dayClasses.firstOrNull { it.isOngoingAt(nowMinute, dayName) }
                                ?: dayClasses.firstOrNull { nowMin < it.startMinutes }
                        }

                        LazyColumn(
                            contentPadding = PaddingValues(
                                start = 16.dp,
                                end = 20.dp,
                                top = 4.dp,
                                bottom = LocalNavBottomPadding.current,
                            ),
                            verticalArrangement = Arrangement.spacedBy(0.dp),
                            modifier = Modifier.fillMaxSize(),
                        ) {
                            if (isTodayTab) {
                                item(key = "hero") {
                                    Box(modifier = Modifier.padding(start = 4.dp, bottom = 6.dp)) {
                                        TimetableHeroCard(
                                            todayClasses = dayClasses,
                                            weeklyClasses = weekly,
                                            onTapTarget = { target ->
                                                selectedClassForSheet = target to matchAttendance(target, attendance)
                                            },
                                        )
                                    }
                                }
                            }

                            if (mergedClasses.isEmpty()) {
                                item(key = "empty") {
                                    Box(modifier = Modifier.padding(start = 4.dp)) {
                                        EmptyStateCard(
                                            icon = Icons.Rounded.EventAvailable,
                                            title = "No classes on $dayName",
                                            description = "Enjoy your free day or review upcoming coursework.",
                                        )
                                    }
                                }
                            } else {
                                var nextClassIdx = -1
                                if (isTodayTab) {
                                    for (i in mergedClasses.indices) {
                                        val c = mergedClasses[i]
                                        if (!(nowMin in c.primary.startMinutes until c.endMinutes) && nowMin < c.primary.startMinutes) {
                                            nextClassIdx = i
                                            break
                                        }
                                    }
                                }
                                itemsIndexed(
                                    items = mergedClasses,
                                    key = { idx, slot -> "${dayName}_${slot.primary.courseCode}_${slot.primary.slot}_$idx" },
                                ) { idx, merged ->
                                    val item = merged.primary
                                    val isOngoing = isTodayTab && nowMin in item.startMinutes until merged.endMinutes
                                    val isPast = (pageIdx < todayIndex) ||
                                        (isTodayTab && nowMin >= merged.endMinutes && !isOngoing)
                                    val isUpNext = idx == nextClassIdx
                                    val isInHero = heroTarget != null &&
                                        heroTarget.courseCode == item.courseCode &&
                                        heroTarget.startMinutes in item.startMinutes until merged.endMinutes
                                    val nodeState = when {
                                        isOngoing -> NodeState.NOW
                                        isPast -> NodeState.DONE
                                        isUpNext -> NodeState.NEXT
                                        else -> NodeState.LATER
                                    }

                                    val liveProgress = if (isOngoing) {
                                        val span = (merged.endMinutes - item.startMinutes).coerceAtLeast(1).toFloat()
                                        ((nowMin - item.startMinutes) / span).coerceIn(0f, 1f)
                                    } else 0f

                                    val nextMerged = mergedClasses.getOrNull(idx + 1)
                                    val gapMins = if (nextMerged != null) nextMerged.primary.startMinutes - merged.endMinutes else 0
                                    val showGap = gapMins >= 15
                                    val isInGapNow = isTodayTab && showGap && nowMin in merged.endMinutes until nextMerged!!.primary.startMinutes

                                    Row(
                                        verticalAlignment = Alignment.CenterVertically,
                                        modifier = Modifier
                                            .fillMaxWidth()
                                            .padding(vertical = 3.dp)
                                            .animateItem(),
                                    ) {
                                        TimelineNodeRail(
                                            state = nodeState,
                                            showTopLine = idx > 0,
                                            showBottomLine = idx < mergedClasses.lastIndex,
                                        )
                                        Spacer(Modifier.width(6.dp))
                                        TimetableClassCard(
                                            item = item,
                                            endTimeOverride = merged.endTime,
                                            periodCount = merged.periodCount,
                                            isInHero = isInHero,
                                            isOngoing = isOngoing,
                                            isUpNext = isUpNext,
                                            isPast = isPast,
                                            liveProgress = liveProgress,
                                            isDark = isDark,
                                            modifier = Modifier
                                                .weight(1f)
                                                .pressableScale(0.98f),
                                            onClick = {
                                                selectedClassForSheet = item to matchAttendance(item, attendance)
                                            },
                                        )
                                    }

                                    if (showGap && !isInGapNow && nextMerged != null) {
                                        DashedBreakRow(
                                            label = "Free until ${nextMerged.primary.startTime} · ${formatDurationMins(gapMins)}",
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

    if (showSearchSheet && dashboardState is UiState.Data) {
        val data = (dashboardState as UiState.Data).value
        ModalBottomSheet(onDismissRequest = { showSearchSheet = false }) {
            var query by remember { mutableStateOf("") }
            val allClasses = remember(data.timetable) {
                data.timetable.values.flatten().sortedBy { it.startMinutes }
            }
            val matches = remember(allClasses, query) {
                if (query.isBlank()) allClasses.take(25)
                else allClasses.filter {
                    it.courseName.contains(query, true) ||
                        it.courseCode.contains(query, true) ||
                        it.faculty.contains(query, true) ||
                        it.formattedRoom.contains(query, true) ||
                        it.slot.contains(query, true)
                }
            }
            Column(
                modifier = Modifier
                    .fillMaxWidth()
                    .fillMaxHeight(0.75f)
                    .padding(horizontal = 20.dp),
            ) {
                OutlinedTextField(
                    value = query,
                    onValueChange = { query = it },
                    placeholder = { Text("Search course, faculty, slot, room...") },
                    leadingIcon = { Icon(Icons.Rounded.Search, contentDescription = null) },
                    singleLine = true,
                    shape = RoundedCornerShape(16.dp),
                    modifier = Modifier.fillMaxWidth(),
                )
                Spacer(Modifier.height(12.dp))
                LazyColumn(
                    verticalArrangement = Arrangement.spacedBy(8.dp),
                    contentPadding = PaddingValues(bottom = 24.dp),
                ) {
                    items(matches) { cls ->
                        Surface(
                            onClick = {
                                showSearchSheet = false
                                selectedClassForSheet = cls to matchAttendance(cls, data.attendance)
                            },
                            shape = RoundedCornerShape(16.dp),
                            color = MaterialTheme.colorScheme.surfaceContainer,
                            modifier = Modifier.fillMaxWidth().pressableScale(),
                        ) {
                            Row(
                                verticalAlignment = Alignment.CenterVertically,
                                modifier = Modifier.padding(14.dp),
                            ) {
                                Column(modifier = Modifier.weight(1f)) {
                                    Text("${cls.day} · ${cls.startTime}–${cls.endTime}", style = MaterialTheme.typography.labelSmall, color = MaterialTheme.colorScheme.primary)
                                    Text(cls.courseName, style = MaterialTheme.typography.titleSmall, maxLines = 1, overflow = TextOverflow.Ellipsis)
                                    Text("${cls.courseCode} · ${cls.faculty}", style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant, maxLines = 1)
                                }
                                if (cls.formattedRoom.isNotEmpty()) {
                                    Spacer(Modifier.width(8.dp))
                                    StatusChip(label = cls.formattedRoom)
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    selectedClassForSheet?.let { (cls, att) ->
        ModalBottomSheet(onDismissRequest = { selectedClassForSheet = null }) {
            ClassDetailSheetContent(
                cls = cls,
                attendance = att,
                onSimulateSkip = { courseKey ->
                    val cur = repo.attendanceSim.value.missOffsets[courseKey] ?: 0
                    repo.setMissOffset(courseKey, cur + 1)
                    selectedClassForSheet = null
                },
                onOpenCoursePage = {
                    selectedClassForSheet = null
                    onOpenCoursePage()
                },
            )
        }
    }
}

@Composable
private fun TimelineNodeRail(
    state: NodeState,
    showTopLine: Boolean,
    showBottomLine: Boolean,
) {
    val theme = AppTheme.current
    val colors = theme.colors
    val reducedMotion = theme.motion.reducedMotion
    val pulseProgress = if (state == NodeState.NOW && !reducedMotion) {
        val pulseTransition = rememberInfiniteTransition(label = "nodePulse")
        pulseTransition.animateFloat(
            initialValue = 0f,
            targetValue = 1f,
            animationSpec = infiniteRepeatable(
                animation = tween(durationMillis = 1400, easing = FastOutSlowInEasing),
                repeatMode = RepeatMode.Restart,
            ),
            label = "pulse",
        ).value
    } else 0f

    val activeNodeColor = if (theme.style == DesignStyle.NOTHING_OS) colors.live else colors.primary

    Box(
        contentAlignment = Alignment.Center,
        modifier = Modifier
            .width(24.dp)
            .height(84.dp),
    ) {
        Canvas(modifier = Modifier.fillMaxSize()) {
            val cx = size.width / 2f
            val cy = size.height / 2f
            val lineDoneColor = if (theme.style == DesignStyle.NOTHING_OS) colors.onSurface else colors.primary
            val lineLaterColor = colors.outlineVariant.copy(alpha = 0.5f)
            val overlap = 4.dp.toPx()

            if (showTopLine) {
                drawLine(
                    color = if (state == NodeState.DONE || state == NodeState.NOW) lineDoneColor else lineLaterColor,
                    start = Offset(cx, -overlap),
                    end = Offset(cx, cy - 8.dp.toPx()),
                    strokeWidth = 2.dp.toPx(),
                    cap = StrokeCap.Round,
                )
            }
            if (showBottomLine) {
                drawLine(
                    color = if (state == NodeState.DONE) lineDoneColor else lineLaterColor,
                    start = Offset(cx, cy + 8.dp.toPx()),
                    end = Offset(cx, size.height + overlap),
                    strokeWidth = 2.dp.toPx(),
                    cap = StrokeCap.Round,
                )
            }

            when (state) {
                NodeState.DONE -> {
                    drawCircle(color = lineDoneColor, radius = 5.5.dp.toPx(), center = Offset(cx, cy))
                }
                NodeState.NOW -> {
                    if (!reducedMotion) {
                        val rippleRadius = (7.dp + 7.dp * pulseProgress).toPx()
                        drawCircle(
                            color = activeNodeColor.copy(alpha = (1f - pulseProgress) * 0.45f),
                            radius = rippleRadius,
                            center = Offset(cx, cy),
                        )
                    }
                    drawCircle(color = activeNodeColor, radius = 6.5.dp.toPx(), center = Offset(cx, cy))
                    drawCircle(color = colors.onLive, radius = 2.2.dp.toPx(), center = Offset(cx, cy))
                }
                NodeState.NEXT -> {
                    drawCircle(color = colors.surface, radius = 5.5.dp.toPx(), center = Offset(cx, cy))
                    drawCircle(
                        color = activeNodeColor,
                        radius = 5.5.dp.toPx(),
                        center = Offset(cx, cy),
                        style = androidx.compose.ui.graphics.drawscope.Stroke(width = 2.6.dp.toPx()),
                    )
                }
                NodeState.LATER -> {
                    drawCircle(color = colors.surface, radius = 4.5.dp.toPx(), center = Offset(cx, cy))
                    drawCircle(
                        color = colors.outlineVariant,
                        radius = 4.5.dp.toPx(),
                        center = Offset(cx, cy),
                        style = androidx.compose.ui.graphics.drawscope.Stroke(width = 1.6.dp.toPx()),
                    )
                }
            }
        }
    }
}

@Composable
private fun DashedBreakRow(label: String) {
    val colors = MaterialTheme.colorScheme
    Row(
        verticalAlignment = Alignment.CenterVertically,
        modifier = Modifier
            .fillMaxWidth()
            .padding(vertical = 2.dp),
    ) {
        Canvas(
            modifier = Modifier
                .width(24.dp)
                .height(26.dp),
        ) {
            drawLine(
                color = colors.outlineVariant.copy(alpha = 0.6f),
                start = Offset(size.width / 2f, 0f),
                end = Offset(size.width / 2f, size.height),
                strokeWidth = 2.dp.toPx(),
                pathEffect = PathEffect.dashPathEffect(floatArrayOf(6f, 6f)),
            )
        }
        Spacer(Modifier.width(6.dp))
        Surface(
            shape = RoundedCornerShape(50),
            color = colors.surfaceContainerHigh,
        ) {
            Row(
                verticalAlignment = Alignment.CenterVertically,
                modifier = Modifier.padding(horizontal = 10.dp, vertical = 4.dp),
            ) {
                Icon(Icons.Rounded.Coffee, contentDescription = null, modifier = Modifier.size(13.dp), tint = colors.primary)
                Spacer(Modifier.width(6.dp))
                Text(
                    text = label,
                    style = MaterialTheme.typography.labelSmall.copy(fontWeight = FontWeight.Medium),
                    color = colors.onSurfaceVariant,
                )
            }
        }
    }
}

@Composable
private fun DayStrip(
    selectedDayIndex: Int,
    todayIndex: Int,
    weeklyClasses: Map<String, List<TimetableClass>>,
    onSelectDay: (Int) -> Unit,
) {
    val colors = MaterialTheme.colorScheme
    val today = LocalDate.now()
    val startOfWeek = today.minusDays(todayIndex.toLong())

    Surface(
        shape = RoundedCornerShape(24.dp),
        color = colors.surfaceContainer,
        modifier = Modifier
            .fillMaxWidth()
            .padding(horizontal = 20.dp),
    ) {
        Row(
            modifier = Modifier
                .fillMaxWidth()
                .padding(horizontal = 8.dp, vertical = 10.dp),
        ) {
            for (i in 0 until 7) {
                val dayName = TimetableClass.dayNames[i]
                val count = (weeklyClasses[dayName] ?: emptyList()).size
                val dots = when {
                    count <= 0 -> 0
                    count <= 2 -> 1
                    count <= 4 -> 2
                    else -> 3
                }
                val date = startOfWeek.plusDays(i.toLong())
                val isSelected = i == selectedDayIndex
                val isToday = i == todayIndex
                val theme = AppTheme.current
                val pillTarget = when {
                    isSelected && theme.style == DesignStyle.NOTHING_OS -> theme.colors.onSurface
                    isSelected -> colors.primaryContainer
                    else -> Color.Transparent
                }
                val selectedTextColor = if (theme.style == DesignStyle.NOTHING_OS) theme.colors.background else colors.onPrimaryContainer
                val pillColor by animateColorAsState(
                    targetValue = pillTarget,
                    animationSpec = tween(200),
                    label = "dayPillBg",
                )

                Column(
                    horizontalAlignment = Alignment.CenterHorizontally,
                    modifier = Modifier
                        .weight(1f)
                        .clip(RoundedCornerShape(18.dp))
                        .background(pillColor)
                        .then(
                            if (isToday && !isSelected) {
                                Modifier.border(
                                    1.2.dp,
                                    if (theme.style == DesignStyle.NOTHING_OS) theme.colors.outlineVariant else colors.primary.copy(alpha = 0.65f),
                                    RoundedCornerShape(18.dp),
                                )
                            } else Modifier,
                        )
                        .pressableScale(0.92f)
                        .clickable { onSelectDay(i) }
                        .padding(vertical = 8.dp),
                ) {
                    Text(
                        text = dayName.take(3),
                        style = MaterialTheme.typography.labelSmall,
                        color = if (isSelected) selectedTextColor else colors.onSurfaceVariant,
                    )
                    Spacer(Modifier.height(2.dp))
                    Text(
                        text = date.dayOfMonth.toString(),
                        style = MaterialTheme.typography.titleSmall.copy(fontWeight = FontWeight.Bold),
                        color = if (isSelected) selectedTextColor else colors.onSurface,
                    )
                    Spacer(Modifier.height(4.dp))
                    Row(
                        horizontalArrangement = Arrangement.spacedBy(2.dp),
                        modifier = Modifier.height(5.dp),
                    ) {
                        repeat(dots) {
                            Box(
                                modifier = Modifier
                                    .size(if (theme.style == DesignStyle.NOTHING_OS) 3.dp else 4.dp)
                                    .clip(CircleShape)
                                    .background(
                                        when {
                                            isSelected -> selectedTextColor
                                            theme.style == DesignStyle.NOTHING_OS -> theme.colors.onSurface.copy(alpha = 0.7f)
                                            else -> colors.primary
                                        },
                                    ),
                            )
                        }
                    }
                }
            }
        }
    }
}

@Composable
private fun DayRibbonScrubber(
    classes: List<TimetableClass>,
    isToday: Boolean,
    now: LocalTime,
    isDark: Boolean,
) {
    if (classes.isEmpty()) return
    val colors = MaterialTheme.colorScheme
    val startMin = classes.minOf { it.startMinutes }.coerceAtMost(8 * 60)
    val endMin = classes.maxOf { it.endMinutes }.coerceAtLeast(18 * 60)
    val span = (endMin - startMin).coerceAtLeast(60).toFloat()
    val nowMin = now.hour * 60 + now.minute

    Row(
        verticalAlignment = Alignment.CenterVertically,
        modifier = Modifier
            .fillMaxWidth()
            .padding(horizontal = 20.dp),
    ) {
        Text(
            text = classes.first().startTime,
            style = MaterialTheme.typography.labelSmall,
            color = colors.onSurfaceVariant,
        )
        Spacer(Modifier.width(10.dp))
        Canvas(
            modifier = Modifier
                .weight(1f)
                .height(14.dp),
        ) {
            val y = size.height / 2f
            drawLine(
                color = colors.surfaceContainerHighest,
                start = Offset(0f, y),
                end = Offset(size.width, y),
                strokeWidth = 5.dp.toPx(),
                cap = StrokeCap.Round,
            )
            for (c in classes) {
                val x1 = ((c.startMinutes - startMin) / span).coerceIn(0f, 1f) * size.width
                val x2 = ((c.endMinutes - startMin) / span).coerceIn(0f, 1f) * size.width
                drawLine(
                    color = courseAccentColor(c.courseCode, colors, isDark),
                    start = Offset(x1, y),
                    end = Offset(x2.coerceAtLeast(x1 + 4f), y),
                    strokeWidth = 6.dp.toPx(),
                    cap = StrokeCap.Round,
                )
            }
            if (isToday && nowMin in startMin..endMin) {
                val nx = ((nowMin - startMin) / span).coerceIn(0f, 1f) * size.width
                drawLine(
                    color = colors.onSurface,
                    start = Offset(nx, 1.dp.toPx()),
                    end = Offset(nx, size.height - 1.dp.toPx()),
                    strokeWidth = 2.8.dp.toPx(),
                    cap = StrokeCap.Round,
                )
            }
        }
        Spacer(Modifier.width(10.dp))
        Text(
            text = classes.last().endTime,
            style = MaterialTheme.typography.labelSmall,
            color = colors.onSurfaceVariant,
        )
    }
}

@Composable
private fun TimetableHeroCard(
    todayClasses: List<TimetableClass>,
    weeklyClasses: Map<String, List<TimetableClass>>,
    onTapTarget: (TimetableClass) -> Unit,
) {
    var now by remember { mutableStateOf(LocalTime.now()) }
    LaunchedEffect(Unit) {
        while (true) {
            now = LocalTime.now()
            delay(1000L)
        }
    }
    val colors = MaterialTheme.colorScheme
    val nowSec = now.hour * 3600 + now.minute * 60 + now.second
    val nowMin = now.hour * 60 + now.minute
    val todayName = TimetableClass.dayNames[(LocalDate.now().dayOfWeek.value - 1).coerceIn(0, 6)]

    var ongoing: TimetableClass? = null
    var nextClass: TimetableClass? = null
    var lastCompleted: TimetableClass? = null
    var completedCount = 0

    for (c in todayClasses) {
        if (c.isOngoingAt(now, todayName)) {
            ongoing = c
        } else if (nowMin >= c.endMinutes) {
            completedCount++
            lastCompleted = c
        } else if (nextClass == null && nowMin < c.startMinutes) {
            nextClass = c
        }
    }

    val heroStateKey = when {
        ongoing != null -> "live_${ongoing.courseCode}_${ongoing.startMinutes}"
        nextClass != null && completedCount > 0 -> "break_${nextClass.courseCode}_${nextClass.startMinutes}"
        nextClass != null -> "before_${nextClass.courseCode}_${nextClass.startMinutes}"
        else -> "done_${completedCount}"
    }

    AnimatedContent(
        targetState = heroStateKey,
        transitionSpec = {
            (fadeIn(tween(240)) + expandVertically(tween(260)))
                .togetherWith(fadeOut(tween(180)) + shrinkVertically(tween(220)))
        },
        label = "heroStateTransform",
    ) { _ ->
        when {
            ongoing != null -> {
                val theme = AppTheme.current
                val parsed = CourseDisplay.parse(ongoing.courseName, ongoing.courseCode, ongoing.courseType)
                val secLeft = (ongoing.endMinutes * 60 - nowSec).coerceAtLeast(0)
                val secElapsed = (nowSec - ongoing.startMinutes * 60).coerceAtLeast(0)
                val totalSec = ((ongoing.endMinutes - ongoing.startMinutes) * 60).coerceAtLeast(1)
                val elapsed = (secElapsed.toFloat() / totalSec.toFloat()).coerceIn(0f, 1f)
                val accent = courseAccentColor(ongoing.courseCode, colors, isDark = true)
                val heroBg = when (theme.style) {
                    DesignStyle.NOTHING_OS -> theme.colors.onSurface
                    DesignStyle.ONE_UI -> theme.colors.surfaceContainer
                    DesignStyle.MATERIAL3 -> colors.primary
                }
                val heroFg = when (theme.style) {
                    DesignStyle.NOTHING_OS -> theme.colors.background
                    DesignStyle.ONE_UI -> theme.colors.onSurface
                    DesignStyle.MATERIAL3 -> colors.onPrimary
                }
                Surface(
                    onClick = { onTapTarget(ongoing) },
                    shape = theme.shapes.card,
                    color = heroBg,
                    contentColor = heroFg,
                    modifier = Modifier.fillMaxWidth().designCardBorder().pressableScale(),
                ) {
                    Row(modifier = Modifier.fillMaxWidth()) {
                        if (theme.style == DesignStyle.ONE_UI) {
                            Box(
                                modifier = Modifier
                                    .width(4.dp)
                                    .height(148.dp)
                                    .background(theme.colors.primary),
                            )
                        }
                        Column(
                            modifier = Modifier
                                .weight(1f)
                                .then(
                                    if (theme.style == DesignStyle.ONE_UI) Modifier
                                    else Modifier.heroWatermark(heroFg.copy(alpha = 0.09f)),
                                )
                                .padding(20.dp),
                        ) {
                            Row(verticalAlignment = Alignment.CenterVertically) {
                                Column(modifier = Modifier.weight(1f)) {
                                    StatusChip(
                                        label = "LIVE NOW",
                                        containerColor = if (theme.style == DesignStyle.NOTHING_OS) theme.colors.live else heroFg.copy(alpha = 0.16f),
                                        contentColor = if (theme.style == DesignStyle.NOTHING_OS) theme.colors.onLive else heroFg,
                                    )
                                    Spacer(Modifier.height(10.dp))
                                    Text(
                                        text = parsed.name,
                                        style = MaterialTheme.typography.titleLarge.copy(fontWeight = FontWeight.Bold),
                                        color = heroFg,
                                        maxLines = 2,
                                        overflow = TextOverflow.Ellipsis,
                                    )
                                    Spacer(Modifier.height(4.dp))
                                    Text(
                                        text = buildString {
                                            append("${ongoing.startTime}–${ongoing.endTime}")
                                            val fac = CourseDisplay.formatFacultySchool(ongoing.faculty)
                                            if (fac.isNotBlank()) append(" · $fac")
                                        },
                                        style = MaterialTheme.typography.bodySmall,
                                        color = heroFg.copy(alpha = 0.8f),
                                        maxLines = 1,
                                        overflow = TextOverflow.Ellipsis,
                                    )
                                }
                                if (ongoing.formattedRoom.isNotEmpty()) {
                                    Spacer(Modifier.width(12.dp))
                                    RoomTile(
                                        room = ongoing.formattedRoom,
                                        containerColor = when (theme.style) {
                                            DesignStyle.NOTHING_OS -> Color.Transparent
                                            DesignStyle.ONE_UI -> theme.colors.surfaceContainerHigh
                                            DesignStyle.MATERIAL3 -> lerp(colors.primaryContainer, accent, 0.25f)
                                        },
                                        contentColor = when (theme.style) {
                                            DesignStyle.NOTHING_OS -> heroFg
                                            DesignStyle.ONE_UI -> theme.colors.onSurface
                                            DesignStyle.MATERIAL3 -> colors.onPrimaryContainer
                                        },
                                        breathing = theme.style == DesignStyle.MATERIAL3,
                                        ringColor = heroFg,
                                        outlined = theme.style == DesignStyle.NOTHING_OS,
                                    )
                                }
                            }
                            Spacer(Modifier.height(14.dp))
                            PulseHeartbeatLine(
                                progress = elapsed,
                                color = if (theme.style == DesignStyle.ONE_UI) theme.colors.primary else heroFg,
                                trackColor = heroFg.copy(alpha = 0.22f),
                            )
                            Spacer(Modifier.height(4.dp))
                            Row(
                                horizontalArrangement = Arrangement.SpaceBetween,
                                modifier = Modifier.fillMaxWidth(),
                            ) {
                                RollingNumberText(
                                    text = "${formatSec(secElapsed)} elapsed",
                                    style = MaterialTheme.typography.labelSmall,
                                    color = heroFg.copy(alpha = 0.78f),
                                )
                                RollingNumberText(
                                    text = "${formatSec(secLeft)} left",
                                    style = MaterialTheme.typography.labelSmall.copy(fontWeight = FontWeight.Bold),
                                    color = heroFg,
                                )
                            }
                        }
                    }
                }
            }
            nextClass != null && completedCount > 0 -> {
                val secUntil = (nextClass.startMinutes * 60 - nowSec).coerceAtLeast(0)
                val totalGapSec = ((nextClass.startMinutes - (lastCompleted?.endMinutes ?: nextClass.startMinutes)) * 60)
                    .coerceAtLeast(1)
                val remainingFrac = (secUntil.toFloat() / totalGapSec.toFloat()).coerceIn(0f, 1f)
                Surface(
                    onClick = { onTapTarget(nextClass) },
                    shape = AppShapes.card,
                    color = colors.surfaceContainerHigh,
                    modifier = Modifier.fillMaxWidth().pressableScale(),
                ) {
                    Column(modifier = Modifier.padding(18.dp)) {
                        Row(verticalAlignment = Alignment.CenterVertically) {
                            Icon(Icons.Rounded.Schedule, contentDescription = null, tint = colors.primary, modifier = Modifier.size(18.dp))
                            Spacer(Modifier.width(10.dp))
                            Column(modifier = Modifier.weight(1f)) {
                                RollingNumberText(
                                    text = "Free for ${formatSec(secUntil)}",
                                    style = MaterialTheme.typography.titleMedium.copy(fontWeight = FontWeight.Bold),
                                    color = colors.primary,
                                )
                                Text(
                                    text = buildString {
                                        append("Next: ${nextClass.courseName} · ${nextClass.startTime}")
                                        if (nextClass.formattedRoom.isNotEmpty()) append(" · ${nextClass.formattedRoom}")
                                    },
                                    style = MaterialTheme.typography.bodySmall,
                                    color = colors.onSurfaceVariant,
                                    maxLines = 1,
                                    overflow = TextOverflow.Ellipsis,
                                )
                            }
                        }
                        Spacer(Modifier.height(10.dp))
                        PulseHeartbeatLine(
                            progress = remainingFrac,
                            color = colors.primary,
                            trackColor = colors.surfaceContainerHighest,
                        )
                    }
                }
            }
            nextClass != null -> {
                val theme = AppTheme.current
                val parsed = CourseDisplay.parse(nextClass.courseName, nextClass.courseCode, nextClass.courseType)
                val secUntil = (nextClass.startMinutes * 60 - nowSec).coerceAtLeast(0)
                val accent = courseAccentColor(nextClass.courseCode, colors, isDark = true)
                val heroBg = when (theme.style) {
                    DesignStyle.NOTHING_OS -> theme.colors.onSurface
                    DesignStyle.ONE_UI -> theme.colors.surfaceContainer
                    DesignStyle.MATERIAL3 -> colors.primaryContainer
                }
                val heroFg = when (theme.style) {
                    DesignStyle.NOTHING_OS -> theme.colors.background
                    DesignStyle.ONE_UI -> theme.colors.onSurface
                    DesignStyle.MATERIAL3 -> colors.onPrimaryContainer
                }
                Surface(
                    onClick = { onTapTarget(nextClass) },
                    shape = theme.shapes.card,
                    color = heroBg,
                    modifier = Modifier.fillMaxWidth().designCardBorder().pressableScale(),
                ) {
                    Column(
                        modifier = Modifier
                            .then(
                                if (theme.style == DesignStyle.ONE_UI) Modifier
                                else Modifier.heroWatermark(heroFg.copy(alpha = 0.11f)),
                            )
                            .padding(20.dp),
                    ) {
                        Row(verticalAlignment = Alignment.CenterVertically) {
                            Column(modifier = Modifier.weight(1f)) {
                                Text(
                                    text = "UP NEXT",
                                    style = MaterialTheme.typography.labelSmall.copy(fontWeight = FontWeight.Bold),
                                    color = heroFg.copy(alpha = 0.78f),
                                )
                                RollingNumberText(
                                    text = formatSec(secUntil),
                                    style = MaterialTheme.typography.displayMedium,
                                    color = heroFg,
                                )
                                Spacer(Modifier.height(4.dp))
                                Text(
                                    text = parsed.name,
                                    style = MaterialTheme.typography.titleLarge.copy(fontWeight = FontWeight.Bold),
                                    color = heroFg,
                                    maxLines = 2,
                                    overflow = TextOverflow.Ellipsis,
                                )
                                Text(
                                    text = buildString {
                                        append("${nextClass.startTime}–${nextClass.endTime}")
                                        val fac = CourseDisplay.formatFacultySchool(nextClass.faculty)
                                        if (fac.isNotBlank()) append(" · $fac")
                                    },
                                    style = MaterialTheme.typography.bodySmall,
                                    color = heroFg.copy(alpha = 0.8f),
                                    maxLines = 1,
                                    overflow = TextOverflow.Ellipsis,
                                )
                            }
                            if (nextClass.formattedRoom.isNotEmpty()) {
                                Spacer(Modifier.width(12.dp))
                                RoomTile(
                                    room = nextClass.formattedRoom,
                                    containerColor = when (theme.style) {
                                        DesignStyle.NOTHING_OS -> Color.Transparent
                                        DesignStyle.ONE_UI -> theme.colors.surfaceContainerHigh
                                        DesignStyle.MATERIAL3 -> lerp(colors.primary, accent, 0.2f)
                                    },
                                    contentColor = when (theme.style) {
                                        DesignStyle.NOTHING_OS -> heroFg
                                        DesignStyle.ONE_UI -> theme.colors.onSurface
                                        DesignStyle.MATERIAL3 -> colors.onPrimary
                                    },
                                    outlined = theme.style == DesignStyle.NOTHING_OS,
                                )
                            }
                        }
                        Spacer(Modifier.height(12.dp))
                        PulseHeartbeatLine(
                            progress = 0.12f,
                            color = if (theme.style == DesignStyle.ONE_UI) theme.colors.primary else heroFg,
                            trackColor = heroFg.copy(alpha = 0.20f),
                        )
                    }
                }
            }
            else -> {
                val todayIdx = (LocalDate.now().dayOfWeek.value - 1).coerceIn(0, 6)
                var nextDayLabel = "No upcoming classes"
                for (offset in 1..7) {
                    val idx = (todayIdx + offset) % 7
                    val dName = TimetableClass.dayNames[idx]
                    val first = (weeklyClasses[dName] ?: emptyList()).minByOrNull { it.startMinutes }
                    if (first != null) {
                        nextDayLabel = "Next: ${dName.take(3)} ${first.startTime}"
                        break
                    }
                }
                Surface(
                    shape = AppShapes.card,
                    color = colors.surfaceContainer,
                    modifier = Modifier.fillMaxWidth(),
                ) {
                    Row(
                        verticalAlignment = Alignment.CenterVertically,
                        modifier = Modifier.padding(16.dp),
                    ) {
                        Box(
                            contentAlignment = Alignment.Center,
                            modifier = Modifier
                                .size(44.dp)
                                .clip(AppShapes.expressiveBadge(12, 0.10f))
                                .background(colors.primaryContainer),
                        ) {
                            Icon(Icons.Rounded.DoneAll, contentDescription = null, tint = colors.onPrimaryContainer, modifier = Modifier.size(20.dp))
                        }
                        Spacer(Modifier.width(12.dp))
                        Column {
                            Text(
                                text = if (todayClasses.isEmpty()) "No classes today" else "$completedCount of ${todayClasses.size} completed",
                                style = MaterialTheme.typography.titleMedium,
                                color = colors.onSurface,
                            )
                            Text(
                                text = nextDayLabel,
                                style = MaterialTheme.typography.bodySmall,
                                color = colors.onSurfaceVariant,
                            )
                        }
                    }
                }
            }
        }
    }
}

private data class MergedTimetableSlot(
    val primary: TimetableClass,
    val periodCount: Int,
    val endTime: String,
    val endMinutes: Int,
)

private fun mergeConsecutiveClasses(classes: List<TimetableClass>): List<MergedTimetableSlot> {
    if (classes.isEmpty()) return emptyList()
    val sorted = classes.sortedBy { it.startMinutes }
    val out = mutableListOf<MergedTimetableSlot>()
    var cur = MergedTimetableSlot(
        primary = sorted.first(),
        periodCount = 1,
        endTime = sorted.first().endTime,
        endMinutes = sorted.first().endMinutes,
    )
    for (i in 1 until sorted.size) {
        val next = sorted[i]
        val gap = next.startMinutes - cur.endMinutes
        val sameCourse = next.courseCode.equals(cur.primary.courseCode, ignoreCase = true) &&
            next.kind.equals(cur.primary.kind, ignoreCase = true)
        if (sameCourse && gap in 0..15) {
            cur = cur.copy(
                periodCount = cur.periodCount + 1,
                endTime = next.endTime,
                endMinutes = next.endMinutes,
            )
        } else {
            out.add(cur)
            cur = MergedTimetableSlot(
                primary = next,
                periodCount = 1,
                endTime = next.endTime,
                endMinutes = next.endMinutes,
            )
        }
    }
    out.add(cur)
    return out
}

@Composable
private fun RoomTile(
    room: String,
    containerColor: Color,
    contentColor: Color,
    breathing: Boolean = false,
    ringColor: Color = containerColor,
    outlined: Boolean = false,
) {
    val parts = room.split("·").map { it.trim() }
    val badgeShape = AppTheme.current.shapes.badge
    BreathingPulseRing(
        active = breathing,
        color = ringColor,
        shape = badgeShape,
        size = 70.dp,
    ) {
        Surface(
            shape = badgeShape,
            color = containerColor,
            contentColor = contentColor,
            border = if (outlined) BorderStroke(1.5.dp, contentColor) else null,
            modifier = Modifier.size(64.dp),
        ) {
            Column(
                horizontalAlignment = Alignment.CenterHorizontally,
                verticalArrangement = Arrangement.Center,
                modifier = Modifier.padding(6.dp),
            ) {
                if (parts.size >= 2) {
                    Text(
                        text = parts[0],
                        style = MaterialTheme.typography.labelSmall.copy(fontWeight = FontWeight.Bold),
                        color = contentColor.copy(alpha = 0.85f),
                    )
                    Text(
                        text = parts[1],
                        style = MaterialTheme.typography.titleSmall.copy(fontWeight = FontWeight.ExtraBold),
                        color = contentColor,
                    )
                } else {
                    Text(
                        text = room,
                        style = MaterialTheme.typography.labelMedium.copy(fontWeight = FontWeight.Bold),
                        color = contentColor,
                    )
                }
            }
        }
    }
}

@Composable
private fun TimetableClassCard(
    item: TimetableClass,
    endTimeOverride: String = item.endTime,
    periodCount: Int = 1,
    isInHero: Boolean = false,
    isOngoing: Boolean,
    isUpNext: Boolean,
    isPast: Boolean,
    liveProgress: Float,
    isDark: Boolean,
    onClick: () -> Unit,
    modifier: Modifier = Modifier,
) {
    val theme = AppTheme.current
    val colors = theme.colors
    val parsed = CourseDisplay.parse(item.courseName, item.courseCode, item.courseType)
    val accent = if (theme.style == DesignStyle.NOTHING_OS) {
        colors.onSurface
    } else {
        courseAccentColor(item.courseCode, MaterialTheme.colorScheme, isDark)
    }
    val cardShape = theme.shapes.card
    val fillColor = when {
        theme.style == DesignStyle.NOTHING_OS && isOngoing -> colors.onSurface.copy(alpha = 0.06f)
        theme.style == DesignStyle.NOTHING_OS -> colors.background
        else -> Color.Transparent
    }

    Surface(
        onClick = onClick,
        shape = cardShape,
        color = when {
            isInHero -> Color.Transparent
            theme.style == DesignStyle.NOTHING_OS -> colors.surface
            isOngoing && theme.style == DesignStyle.MATERIAL3 -> colors.primaryContainer
            isPast -> colors.surfaceContainerLow
            else -> colors.surfaceContainer
        },
        border = when {
            isInHero -> BorderStroke(1.3.dp, if (theme.style == DesignStyle.NOTHING_OS) colors.live else colors.primary.copy(alpha = 0.55f))
            theme.style == DesignStyle.NOTHING_OS -> BorderStroke(1.dp, colors.outlineVariant)
            isUpNext && !isOngoing && theme.style == DesignStyle.MATERIAL3 -> BorderStroke(1.2.dp, colors.next.copy(alpha = 0.45f))
            else -> null
        },
        modifier = modifier.fillMaxWidth(),
    ) {
        Box(
            modifier = Modifier
                .clip(cardShape)
                .drawBehind {
                    if (isOngoing && liveProgress > 0f) {
                        val fillW = (size.width * liveProgress).coerceAtLeast(1f)
                        val tint = if (theme.style == DesignStyle.NOTHING_OS) {
                            colors.onSurface.copy(alpha = 0.06f)
                        } else {
                            colors.primary.copy(alpha = 0.14f)
                        }
                        val edgeStart = ((fillW - 14.dp.toPx()).coerceAtLeast(0f) / fillW).coerceIn(0f, 1f)
                        drawRect(
                            brush = Brush.horizontalGradient(
                                0f to tint,
                                edgeStart to tint,
                                1f to Color.Transparent,
                                startX = 0f,
                                endX = fillW,
                            ),
                            size = Size(fillW, size.height),
                        )
                    } else if (fillColor != Color.Transparent) {
                        drawRect(color = fillColor)
                    }
                },
        ) {
            Row(
                verticalAlignment = Alignment.CenterVertically,
                modifier = Modifier.padding(horizontal = 14.dp, vertical = 14.dp),
            ) {
                Column(modifier = Modifier.width(50.dp)) {
                    Text(
                        text = item.startTime,
                        style = MaterialTheme.typography.labelMedium.copy(fontWeight = FontWeight.Bold),
                        color = if (isOngoing && !isInHero && theme.style == DesignStyle.MATERIAL3) colors.onPrimaryContainer else if (isPast) colors.onSurfaceVariant else colors.onSurface,
                    )
                    Text(
                        text = endTimeOverride,
                        style = MaterialTheme.typography.labelSmall,
                        color = if (isOngoing && !isInHero && theme.style == DesignStyle.MATERIAL3) colors.onPrimaryContainer.copy(alpha = 0.75f) else colors.onSurfaceVariant,
                    )
                }
                if (theme.style != DesignStyle.NOTHING_OS) {
                    Box(
                        modifier = Modifier
                            .size(8.dp)
                            .clip(CircleShape)
                            .background(if (isPast) accent.copy(alpha = 0.45f) else accent),
                    )
                    Spacer(Modifier.width(10.dp))
                }
                Column(modifier = Modifier.weight(1f)) {
                    Row(
                        verticalAlignment = Alignment.CenterVertically,
                        horizontalArrangement = Arrangement.spacedBy(6.dp),
                    ) {
                        Text(
                            text = parsed.code,
                            style = MaterialTheme.typography.labelSmall,
                            color = if (isOngoing && !isInHero && theme.style == DesignStyle.MATERIAL3) colors.onPrimaryContainer.copy(alpha = 0.8f) else colors.onSurfaceVariant,
                        )
                        if (periodCount > 1) {
                            StatusChip(
                                label = "×$periodCount",
                                containerColor = colors.secondaryContainer,
                                contentColor = colors.onSecondaryContainer,
                            )
                        }
                        if (isUpNext && !isInHero) {
                            if (theme.style == DesignStyle.NOTHING_OS) {
                                Surface(
                                    shape = RoundedCornerShape(50),
                                    color = Color.Transparent,
                                    border = BorderStroke(1.dp, colors.onSurface),
                                ) {
                                    Text(
                                        text = "NEXT",
                                        style = MaterialTheme.typography.labelSmall,
                                        color = colors.onSurface,
                                        modifier = Modifier.padding(horizontal = 8.dp, vertical = 2.dp),
                                    )
                                }
                            } else {
                                StatusChip(
                                    label = "Up next",
                                    containerColor = colors.safeContainer,
                                    contentColor = colors.onSafeContainer,
                                )
                            }
                        }
                    }
                    Text(
                        text = parsed.name,
                        style = MaterialTheme.typography.titleSmall.copy(fontWeight = FontWeight.SemiBold),
                        color = if (isOngoing && !isInHero && theme.style == DesignStyle.MATERIAL3) colors.onPrimaryContainer else if (isPast) colors.onSurfaceVariant else colors.onSurface,
                        maxLines = 2,
                        overflow = TextOverflow.Ellipsis,
                    )
                }
                if (item.formattedRoom.isNotEmpty() && !isInHero) {
                    Spacer(Modifier.width(8.dp))
                    StatusChip(
                        label = item.formattedRoom,
                        containerColor = if (isOngoing && theme.style == DesignStyle.MATERIAL3) colors.primary else colors.surfaceContainerHighest,
                        contentColor = if (isOngoing && theme.style == DesignStyle.MATERIAL3) colors.onPrimary else colors.onSurfaceVariant,
                    )
                }
            }
        }
    }
}

@Composable
private fun ClassDetailSheetContent(
    cls: TimetableClass,
    attendance: AttendanceItem?,
    onSimulateSkip: (String) -> Unit,
    onOpenCoursePage: () -> Unit,
) {
    val colors = MaterialTheme.colorScheme
    val sem = LocalSemanticColors.current
    val clipboard = LocalClipboardManager.current
    val context = LocalContext.current
    val room = cls.formattedRoom

    Column(
        modifier = Modifier
            .fillMaxWidth()
            .padding(horizontal = 20.dp)
            .padding(bottom = 28.dp),
        verticalArrangement = Arrangement.spacedBy(12.dp),
    ) {
        Text(text = cls.courseCode, style = MaterialTheme.typography.labelMedium, color = colors.primary)
        Text(text = cls.courseName, style = MaterialTheme.typography.headlineSmall.copy(fontWeight = FontWeight.SemiBold))

        // One UI Connected Bento Grid
        Column(verticalArrangement = Arrangement.spacedBy(3.dp)) {
            Row(horizontalArrangement = Arrangement.spacedBy(3.dp), modifier = Modifier.fillMaxWidth()) {
                BentoInfoTile("When", "${cls.startTime} – ${cls.endTime}", Modifier.weight(1f), connectedHorizontalShape(0, 2))
                BentoInfoTile("Where", room.ifEmpty { "TBA" }, Modifier.weight(1f), connectedHorizontalShape(1, 2))
            }
            if (cls.faculty.isNotEmpty() || cls.slot.isNotEmpty()) {
                Row(horizontalArrangement = Arrangement.spacedBy(3.dp), modifier = Modifier.fillMaxWidth()) {
                    if (cls.faculty.isNotEmpty()) {
                        BentoInfoTile("Faculty", cls.faculty, Modifier.weight(1f), connectedHorizontalShape(0, if (cls.slot.isNotEmpty()) 2 else 1))
                    }
                    if (cls.slot.isNotEmpty()) {
                        BentoInfoTile("Slot", cls.slot, Modifier.weight(1f), connectedHorizontalShape(if (cls.faculty.isNotEmpty()) 1 else 0, if (cls.faculty.isNotEmpty()) 2 else 1))
                    }
                }
            }
        }

        if (attendance != null) {
            if (attendance.totalClasses <= 0) {
                Surface(
                    shape = RoundedCornerShape(18.dp),
                    color = colors.surfaceContainerHighest,
                    modifier = Modifier.fillMaxWidth(),
                ) {
                    Text(
                        text = "No classes yet",
                        style = MaterialTheme.typography.bodyMedium,
                        color = colors.onSurfaceVariant,
                        modifier = Modifier.padding(14.dp),
                    )
                }
            } else {
                val tone = sem.forAttendance(attendance.attendancePercentage)
                val skipBudget = attendance.marginToBunk()
                val msg = when {
                    attendance.attendancePercentage < 75.0 ->
                        "Attend ${attendance.classesNeededToReach()} more to reach 75%"
                    skipBudget == 0 -> "At the limit · can't skip"
                    else -> "Can skip $skipBudget more"
                }
                Surface(
                    shape = RoundedCornerShape(20.dp),
                    color = tone.container,
                    modifier = Modifier.fillMaxWidth(),
                ) {
                    Row(
                        verticalAlignment = Alignment.CenterVertically,
                        modifier = Modifier.padding(14.dp),
                    ) {
                        StatRing(
                            progress = (attendance.attendancePercentage / 100.0).toFloat(),
                            color = tone.color,
                            trackColor = colors.surface.copy(alpha = 0.35f),
                            size = 36.dp,
                            strokeWidth = 3.5.dp,
                        )
                        Spacer(Modifier.width(12.dp))
                        Column {
                            Text(
                                text = "Attendance · ${"%.1f".format(attendance.attendancePercentage)}% (${attendance.attendedClasses}/${attendance.totalClasses})",
                                style = MaterialTheme.typography.titleSmall,
                                color = tone.onContainer,
                            )
                            Text(
                                text = msg,
                                style = MaterialTheme.typography.bodySmall,
                                color = tone.onContainer.copy(alpha = 0.85f),
                            )
                        }
                    }
                }
            }
        }

        Row(
            horizontalArrangement = Arrangement.spacedBy(8.dp),
            modifier = Modifier.fillMaxWidth(),
        ) {
            if (attendance != null) {
                FilledTonalButton(
                    onClick = { onSimulateSkip(attendance.uniqueKey) },
                    contentPadding = PaddingValues(horizontal = 8.dp, vertical = 10.dp),
                    modifier = Modifier.weight(1f),
                ) {
                    Icon(Icons.Rounded.EventBusy, contentDescription = null, modifier = Modifier.size(16.dp))
                    Spacer(Modifier.width(4.dp))
                    Text("Skip", maxLines = 1, letterSpacing = 0.sp)
                }
            }
            FilledTonalButton(
                onClick = onOpenCoursePage,
                contentPadding = PaddingValues(horizontal = 8.dp, vertical = 10.dp),
                modifier = Modifier.weight(1f),
            ) {
                Icon(Icons.Rounded.MenuBook, contentDescription = null, modifier = Modifier.size(16.dp))
                Spacer(Modifier.width(4.dp))
                Text("Course", maxLines = 1, letterSpacing = 0.sp)
            }
            if (room.isNotEmpty()) {
                FilledTonalButton(
                    onClick = {
                        clipboard.setText(AnnotatedString(room))
                        Toast.makeText(context, "Copied $room", Toast.LENGTH_SHORT).show()
                    },
                    contentPadding = PaddingValues(horizontal = 8.dp, vertical = 10.dp),
                    modifier = Modifier.weight(1f),
                ) {
                    Icon(Icons.Rounded.ContentCopy, contentDescription = null, modifier = Modifier.size(16.dp))
                    Spacer(Modifier.width(4.dp))
                    Text("Copy", maxLines = 1, letterSpacing = 0.sp)
                }
            }
        }
    }
}

@Composable
private fun BentoInfoTile(
    label: String,
    value: String,
    modifier: Modifier = Modifier,
    shape: androidx.compose.ui.graphics.Shape = RoundedCornerShape(18.dp),
) {
    Surface(
        shape = shape,
        color = MaterialTheme.colorScheme.surfaceContainerHigh,
        modifier = modifier,
    ) {
        Column(modifier = Modifier.padding(horizontal = 14.dp, vertical = 12.dp)) {
            Text(
                text = label.uppercase(),
                style = MaterialTheme.typography.labelSmall,
                color = MaterialTheme.colorScheme.onSurfaceVariant,
            )
            Spacer(Modifier.height(2.dp))
            Text(
                text = value,
                style = MaterialTheme.typography.bodyMedium.copy(fontWeight = FontWeight.SemiBold),
                color = MaterialTheme.colorScheme.onSurface,
                maxLines = 1,
                overflow = TextOverflow.Ellipsis,
            )
        }
    }
}

private fun matchAttendance(cls: TimetableClass, list: List<AttendanceItem>): AttendanceItem? {
    val code = cls.courseCode.trim().uppercase()
    val isLab = cls.kind.equals("Lab", ignoreCase = true)
    return list.firstOrNull { it.courseCode.trim().uppercase() == code && it.isLab == isLab }
        ?: list.firstOrNull { it.courseCode.trim().uppercase() == code }
}

private fun formatDurationMins(mins: Int): String {
    val h = mins / 60
    val m = mins % 60
    return if (h > 0) "${h}h ${m}m" else "${m}m"
}

private fun formatSec(totalSec: Int): String {
    val h = totalSec / 3600
    val m = (totalSec % 3600) / 60
    val s = totalSec % 60
    return when {
        h > 0 -> "${h}h ${m.toString().padStart(2, '0')}m"
        m > 0 -> "${m}m ${s.toString().padStart(2, '0')}s"
        else -> "${s}s"
    }
}
