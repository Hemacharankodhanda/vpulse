package com.vitap.pulse.vitap_pulse.feature.timetable

import android.widget.Toast
import androidx.compose.animation.AnimatedContent
import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.animateColorAsState
import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.FastOutSlowInEasing
import androidx.compose.animation.core.RepeatMode
import androidx.compose.animation.core.animateFloat
import androidx.compose.animation.core.infiniteRepeatable
import androidx.compose.animation.core.rememberInfiniteTransition
import androidx.compose.animation.core.spring
import androidx.compose.animation.core.tween
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.scaleIn
import androidx.compose.animation.scaleOut
import androidx.compose.animation.SizeTransform
import androidx.compose.animation.togetherWith
import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.ExperimentalFoundationApi
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.combinedClickable
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.pager.HorizontalPager
import androidx.compose.foundation.pager.rememberPagerState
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
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.PathEffect
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.StrokeJoin
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.hapticfeedback.HapticFeedbackType
import androidx.compose.ui.platform.LocalClipboardManager
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.LocalHapticFeedback
import androidx.compose.ui.semantics.LiveRegionMode
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.liveRegion
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.AnnotatedString
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.vitap.pulse.vitap_pulse.core.model.AcademicCalendarDay
import com.vitap.pulse.vitap_pulse.core.model.AttendanceItem
import com.vitap.pulse.vitap_pulse.core.model.TimetableClass
import com.vitap.pulse.vitap_pulse.core.repository.PulseRepository
import com.vitap.pulse.vitap_pulse.core.repository.UiState
import com.vitap.pulse.vitap_pulse.ui.components.*
import com.vitap.pulse.vitap_pulse.ui.navigation.LocalNavBottomPadding
import com.vitap.pulse.vitap_pulse.ui.theme.AppTheme
import com.vitap.pulse.vitap_pulse.ui.theme.DesignStyle
import com.vitap.pulse.vitap_pulse.ui.theme.courseSpineColor
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch
import java.time.LocalDate
import java.time.LocalTime
import java.time.format.DateTimeFormatter
import java.util.Locale

private val TIMETABLE_RAIL_WIDTH = 28.dp
private val TIMETABLE_TIME_WIDTH = 44.dp
private const val DP_PER_MINUTE = 1.1f
private val MIN_CLASS_HEIGHT = 52.dp
private val GAP_ROW_HEIGHT = 50.dp
private val COMPRESSED_GAP_HEIGHT = 6.dp

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun TimetableScreen(
    repo: PulseRepository,
    onOpenProfile: () -> Unit,
    onOpenCoursePage: () -> Unit,
) {
    val dashboardState by repo.dashboard.collectAsState()
    val campusState by repo.campus.collectAsState()
    val theme = AppTheme.current
    val colors = theme.colors
    val style = theme.style
    val scope = rememberCoroutineScope()
    val haptics = LocalHapticFeedback.current
    val context = LocalContext.current

    val todayIndex = remember { (LocalDate.now().dayOfWeek.value - 1).coerceIn(0, 6) }
    val pagerState = rememberPagerState(initialPage = todayIndex, pageCount = { 7 })

    // Single 1s ticker; minute key avoids churning the whole timeline every second.
    var nowSecState by remember { mutableStateOf(LocalTime.now()) }
    LaunchedEffect(Unit) {
        while (true) {
            nowSecState = LocalTime.now()
            delay(1000L)
        }
    }
    val nowMinuteKey = nowSecState.hour * 60 + nowSecState.minute
    val nowForModel = remember(nowMinuteKey) { LocalTime.of(nowSecState.hour, nowSecState.minute) }

    var isRefreshing by remember { mutableStateOf(false) }
    var showSearchSheet by remember { mutableStateOf(false) }
    var selectedClassForSheet by remember { mutableStateOf<Pair<TimetableClass, AttendanceItem?>?>(null) }

    val calendarDays = (campusState as? UiState.Data)?.value?.calendarDays.orEmpty()

    Column(
        modifier = Modifier
            .fillMaxSize()
            .background(colors.background)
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
                }
            },
        )

        when (val state = dashboardState) {
            UiState.Loading -> {
                Column(
                    modifier = Modifier.padding(horizontal = 20.dp),
                    verticalArrangement = Arrangement.spacedBy(10.dp),
                ) {
                    SkeletonBox(modifier = Modifier.fillMaxWidth().height(110.dp), cornerRadius = 24.dp)
                    SkeletonCardList(count = 3, cardHeight = 68.dp)
                }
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
                val selectedDate = remember(selectedDayIndex, todayIndex) {
                    LocalDate.now().minusDays(todayIndex.toLong()).plusDays(selectedDayIndex.toLong())
                }
                val selectedDayEvents = remember(calendarDays, selectedDate) {
                    eventsForDate(calendarDays, selectedDate)
                }

                // Trigger haptic click when user swipes to another day.
                var lastPage by remember { mutableIntStateOf(todayIndex) }
                LaunchedEffect(selectedDayIndex) {
                    if (selectedDayIndex != lastPage) {
                        lastPage = selectedDayIndex
                        haptics.performHapticFeedback(HapticFeedbackType.TextHandleMove)
                    }
                }

                DateStripRow(
                    selectedDayIndex = selectedDayIndex,
                    todayIndex = todayIndex,
                    weeklyClasses = weekly,
                    onSelectDay = { idx ->
                        haptics.performHapticFeedback(HapticFeedbackType.TextHandleMove)
                        scope.launch { pagerState.animateScrollToPage(idx) }
                    },
                )

                Spacer(Modifier.height(10.dp))

                // Compact Glance Card for the selected day (full countdown on today).
                val selectedDayName = TimetableClass.dayNames[selectedDayIndex]
                val selectedPeriods = remember(weekly, selectedDayName) {
                    weekly[selectedDayName].orEmpty()
                }
                val nextSummary = remember(weekly, selectedDayIndex) {
                    findNextClassSummary(weekly, selectedDayIndex)
                }
                val selectedModel by remember(selectedPeriods, nowSecState, selectedDayEvents, selectedDayIndex, nextSummary) {
                    derivedStateOf {
                        buildDayModel(
                            periods = selectedPeriods,
                            now = nowSecState,
                            calendarEvents = selectedDayEvents,
                            dayName = selectedDayName,
                            isToday = selectedDayIndex == todayIndex,
                            nextDaySummary = nextSummary,
                        )
                    }
                }

                Box(modifier = Modifier.padding(horizontal = 20.dp)) {
                    CompactGlanceCard(
                        glance = selectedModel.glance,
                        isToday = selectedDayIndex == todayIndex,
                        announceMinuteKey = nowMinuteKey,
                        onTapClass = { block ->
                            selectedClassForSheet = block.primaryPeriod to matchAttendance(block.primaryPeriod, attendance)
                        },
                    )
                }

                Spacer(Modifier.height(10.dp))

                PullToRefreshBox(
                    isRefreshing = isRefreshing,
                    onRefresh = {
                        scope.launch {
                            isRefreshing = true
                            repo.refreshDashboard(force = true)
                            isRefreshing = false
                        }
                    },
                    modifier = Modifier.weight(1f),
                ) {
                    HorizontalPager(
                        state = pagerState,
                        modifier = Modifier.fillMaxSize(),
                    ) { pageIdx ->
                        val dayName = TimetableClass.dayNames[pageIdx]
                        val dayDate = remember(pageIdx, todayIndex) {
                            LocalDate.now().minusDays(todayIndex.toLong()).plusDays(pageIdx.toLong())
                        }
                        val dayEvents = remember(calendarDays, dayDate) {
                            eventsForDate(calendarDays, dayDate)
                        }
                        val dayPeriods = remember(weekly, dayName) { weekly[dayName].orEmpty() }
                        val dayNext = remember(weekly, pageIdx) { findNextClassSummary(weekly, pageIdx) }
                        val dayModel by remember(dayPeriods, nowForModel, dayEvents, pageIdx, dayNext) {
                            derivedStateOf {
                                buildDayModel(
                                    periods = dayPeriods,
                                    now = nowForModel,
                                    calendarEvents = dayEvents,
                                    dayName = dayName,
                                    isToday = pageIdx == todayIndex,
                                    nextDaySummary = dayNext,
                                )
                            }
                        }

                        DayTimelinePane(
                            dayName = dayName,
                            model = dayModel,
                            isToday = pageIdx == todayIndex,
                            attendance = attendance,
                            onTapBlock = { block ->
                                selectedClassForSheet = block.primaryPeriod to matchAttendance(block.primaryPeriod, attendance)
                            },
                            onCopyRoom = { room ->
                                Toast.makeText(context, "Copied $room", Toast.LENGTH_SHORT).show()
                            },
                            onSimulateSkip = { cls ->
                                matchAttendance(cls, attendance)?.let { att ->
                                    val cur = repo.attendanceSim.value.missOffsets[att.uniqueKey] ?: 0
                                    repo.setMissOffset(att.uniqueKey, cur + 1)
                                    Toast.makeText(context, "Simulated skipping ${cls.courseCode}", Toast.LENGTH_SHORT).show()
                                }
                            },
                            onOpenCoursePage = onOpenCoursePage,
                        )
                    }

                    // Bottom gradient fade into background above floating nav bar
                    Box(
                        modifier = Modifier
                            .align(Alignment.BottomCenter)
                            .fillMaxWidth()
                            .height(120.dp)
                            .background(
                                Brush.verticalGradient(
                                    colors = listOf(Color.Transparent, colors.background),
                                ),
                            ),
                    )
                }
            }
        }
    }

    if (showSearchSheet && dashboardState is UiState.Data) {
        val data = (dashboardState as UiState.Data).value
        ModalBottomSheet(
            onDismissRequest = { showSearchSheet = false },
            shape = theme.shapes.sheet,
            containerColor = colors.surfaceContainer,
        ) {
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
                    shape = theme.shapes.group,
                    modifier = Modifier.fillMaxWidth(),
                )
                Spacer(Modifier.height(12.dp))
                LazyColumn(
                    verticalArrangement = Arrangement.spacedBy(8.dp),
                    contentPadding = PaddingValues(bottom = 24.dp),
                ) {
                    items(matches) { cls ->
                        val parsed = CourseDisplay.parse(cls.courseName, cls.courseCode, cls.courseType)
                        Surface(
                            onClick = {
                                showSearchSheet = false
                                selectedClassForSheet = cls to matchAttendance(cls, data.attendance)
                            },
                            shape = theme.shapes.card,
                            color = colors.surfaceContainerHigh,
                            modifier = Modifier.fillMaxWidth().pressableScale(),
                        ) {
                            Row(
                                verticalAlignment = Alignment.CenterVertically,
                                modifier = Modifier.padding(14.dp),
                            ) {
                                Column(modifier = Modifier.weight(1f)) {
                                    Text(
                                        "${cls.day} · ${cls.startTime}–${cls.endTime}",
                                        style = MaterialTheme.typography.labelSmall.copy(fontFamily = theme.typography.monoFont),
                                        color = if (style == DesignStyle.NOTHING_OS) colors.live else colors.primary,
                                    )
                                    Text(
                                        parsed.name,
                                        style = MaterialTheme.typography.titleSmall,
                                        maxLines = 1,
                                        overflow = TextOverflow.Ellipsis,
                                    )
                                    Text(
                                        "${parsed.code} · ${CourseDisplay.formatFacultySchool(cls.faculty)}",
                                        style = MaterialTheme.typography.bodySmall,
                                        color = colors.onSurfaceVariant,
                                        maxLines = 1,
                                        overflow = TextOverflow.Ellipsis,
                                    )
                                }
                                val room = normalizeRoomFormat(cls)
                                if (room.isNotEmpty()) {
                                    Spacer(Modifier.width(8.dp))
                                    RoomChip(room = room, highlighted = false)
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    selectedClassForSheet?.let { (cls, att) ->
        ModalBottomSheet(
            onDismissRequest = { selectedClassForSheet = null },
            shape = theme.shapes.sheet,
            containerColor = colors.surfaceContainer,
        ) {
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
private fun DateStripRow(
    selectedDayIndex: Int,
    todayIndex: Int,
    weeklyClasses: Map<String, List<TimetableClass>>,
    onSelectDay: (Int) -> Unit,
) {
    val theme = AppTheme.current
    val colors = theme.colors
    val style = theme.style
    val isNothing = style == DesignStyle.NOTHING_OS
    val isOneUi = style == DesignStyle.ONE_UI
    val startOfWeek = remember(todayIndex) { LocalDate.now().minusDays(todayIndex.toLong()) }

    Surface(
        shape = theme.shapes.card,
        color = if (isNothing) colors.surface else colors.surfaceContainer,
        border = when {
            isNothing -> BorderStroke(1.dp, colors.outlineVariant)
            !theme.isDark -> BorderStroke(0.75.dp, colors.outlineVariant.copy(alpha = 0.45f))
            else -> null
        },
        modifier = Modifier
            .fillMaxWidth()
            .padding(horizontal = 20.dp),
    ) {
        Row(
            horizontalArrangement = Arrangement.spacedBy(4.dp),
            modifier = Modifier
                .fillMaxWidth()
                .padding(horizontal = 8.dp, vertical = 8.dp),
        ) {
            for (i in 0 until 7) {
                val dayName = TimetableClass.dayNames[i]
                val count = weeklyClasses[dayName].orEmpty().size
                val dots = when {
                    count <= 0 -> 0
                    count <= 2 -> 1
                    count <= 4 -> 2
                    else -> 3
                }
                val date = startOfWeek.plusDays(i.toLong())
                val isSelected = i == selectedDayIndex
                val isToday = i == todayIndex

                val pillBg by animateColorAsState(
                    targetValue = when {
                        isSelected && isNothing -> colors.onSurface
                        isSelected && isOneUi -> colors.primary
                        isSelected -> colors.primary
                        else -> Color.Transparent
                    },
                    animationSpec = tween(180),
                    label = "dayPill",
                )
                val pillFg = when {
                    isSelected && isNothing -> colors.background
                    isSelected -> colors.onPrimary
                    else -> colors.onSurface
                }
                val pillShape = if (isNothing) RoundedCornerShape(12.dp) else RoundedCornerShape(18.dp)

                Column(
                    horizontalAlignment = Alignment.CenterHorizontally,
                    verticalArrangement = Arrangement.Center,
                    modifier = Modifier
                        .weight(1f)
                        .defaultMinSize(minHeight = 56.dp)
                        .clip(pillShape)
                        .background(pillBg)
                        .then(
                            if (isToday && !isSelected) {
                                Modifier.border(
                                    width = 1.2.dp,
                                    color = if (isNothing) colors.live else colors.primary.copy(alpha = 0.6f),
                                    shape = pillShape,
                                )
                            } else Modifier,
                        )
                        .pressableScale(0.92f)
                        .clickable { onSelectDay(i) }
                        .padding(vertical = 6.dp),
                ) {
                    Text(
                        text = if (isNothing) dayName.take(2).uppercase() else dayName.take(3),
                        style = MaterialTheme.typography.labelSmall.copy(
                            fontFamily = theme.typography.monoFont,
                            letterSpacing = if (isNothing) theme.typography.overlineTracking else 0.sp,
                            fontWeight = if (isSelected) FontWeight.Bold else FontWeight.Medium,
                        ),
                        color = if (isSelected) pillFg else colors.onSurfaceVariant,
                        maxLines = 1,
                    )
                    Spacer(Modifier.height(2.dp))
                    Text(
                        text = date.dayOfMonth.toString(),
                        style = MaterialTheme.typography.titleMedium.copy(
                            fontFamily = theme.typography.displayFont,
                            fontWeight = FontWeight.Bold,
                            fontFeatureSettings = "tnum",
                        ),
                        color = pillFg,
                        maxLines = 1,
                    )
                    Spacer(Modifier.height(3.dp))
                    Row(
                        horizontalArrangement = Arrangement.spacedBy(2.dp),
                        verticalAlignment = Alignment.CenterVertically,
                        modifier = Modifier.height(4.dp),
                    ) {
                        repeat(dots) {
                            Box(
                                modifier = Modifier
                                    .size(3.dp)
                                    .clip(CircleShape)
                                    .background(
                                        when {
                                            isSelected -> pillFg
                                            isToday && isNothing -> colors.live
                                            isNothing -> colors.onSurfaceVariant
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
private fun CompactGlanceCard(
    glance: GlanceState,
    isToday: Boolean,
    announceMinuteKey: Int,
    onTapClass: (ClassBlock) -> Unit,
) {
    val theme = AppTheme.current
    val colors = theme.colors
    val style = theme.style
    val isNothing = style == DesignStyle.NOTHING_OS
    val isOneUi = style == DesignStyle.ONE_UI

    val bg = when {
        isNothing -> colors.surface
        isOneUi -> colors.surfaceContainer
        glance is GlanceState.InClass || glance is GlanceState.BeforeFirstClass -> colors.glanceContainer
        else -> colors.surfaceContainerHigh
    }
    val fg = when {
        isNothing -> colors.onSurface
        isOneUi -> colors.onSurface
        glance is GlanceState.InClass || glance is GlanceState.BeforeFirstClass -> colors.onGlanceContainer
        else -> colors.onSurface
    }
    val accent = when {
        isNothing && (glance is GlanceState.InClass) -> colors.live
        isNothing -> colors.onSurface
        else -> colors.primary
    }

    val stateKey = when (glance) {
        is GlanceState.InClass -> "live_${glance.current.code}"
        is GlanceState.Break -> "break_${glance.next.code}"
        is GlanceState.BeforeFirstClass -> "before_${glance.next.code}"
        is GlanceState.DayFinished -> "done"
        is GlanceState.NoClasses -> "none"
        is GlanceState.Holiday -> "holiday_${glance.title}"
    }

    // TalkBack announces only once per minute via keyed semantics.
    val talkBackText = remember(stateKey, announceMinuteKey) {
        when (glance) {
            is GlanceState.InClass -> "In class: ${glance.current.name}, ${formatCountdownShort(glance.secondsRemaining)} remaining"
            is GlanceState.Break -> "Break: next class ${glance.next.name} in ${formatCountdownShort(glance.secondsRemaining)}"
            is GlanceState.BeforeFirstClass -> if (isToday) "First class ${glance.next.name} in ${formatCountdownShort(glance.secondsUntil)}" else "First class ${glance.next.name} at ${glance.next.startTime}"
            is GlanceState.DayFinished -> "Done for today"
            is GlanceState.NoClasses -> "No classes scheduled"
            is GlanceState.Holiday -> "Holiday: ${glance.title}"
        }
    }

    Surface(
        onClick = {
            when (glance) {
                is GlanceState.InClass -> onTapClass(glance.current)
                is GlanceState.Break -> onTapClass(glance.next)
                is GlanceState.BeforeFirstClass -> onTapClass(glance.next)
                else -> Unit
            }
        },
        enabled = glance is GlanceState.InClass || glance is GlanceState.Break || glance is GlanceState.BeforeFirstClass,
        shape = theme.shapes.card,
        color = bg,
        border = when {
            isNothing -> BorderStroke(1.dp, colors.outlineVariant)
            !theme.isDark -> BorderStroke(0.75.dp, colors.outlineVariant.copy(alpha = 0.45f))
            else -> null
        },
        modifier = Modifier
            .fillMaxWidth()
            .defaultMinSize(minHeight = 104.dp)
            .semantics(mergeDescendants = true) {
                contentDescription = talkBackText
                liveRegion = LiveRegionMode.Polite
            },
    ) {
        AnimatedContent(
            targetState = stateKey,
            transitionSpec = {
                (fadeIn(tween(220)) togetherWith fadeOut(tween(160)))
                    .using(SizeTransform(clip = false))
            },
            label = "glanceState",
        ) { _ ->
            when (glance) {
                is GlanceState.InClass -> {
                    Box(modifier = Modifier.fillMaxWidth()) {
                        if (isNothing) {
                            NothingRoomDotTexture(
                                dotColor = colors.onSurface.copy(alpha = 0.12f),
                                modifier = Modifier.matchParentSize(),
                            )
                        }
                        Column(
                            modifier = Modifier.padding(horizontal = 16.dp, vertical = 14.dp),
                            verticalArrangement = Arrangement.spacedBy(8.dp),
                        ) {
                            Row(verticalAlignment = Alignment.CenterVertically) {
                                GlanceBadgeIcon(
                                    icon = Icons.Rounded.Sensors,
                                    tint = if (isNothing) colors.live else accent,
                                    bg = if (isNothing) Color.Transparent else accent.copy(alpha = 0.16f),
                                )
                                Spacer(Modifier.width(10.dp))
                                Column(modifier = Modifier.weight(1f)) {
                                    Text(
                                        text = if (isNothing) "LIVE NOW" else "In class",
                                        style = MaterialTheme.typography.labelSmall.copy(
                                            fontFamily = theme.typography.monoFont,
                                            letterSpacing = if (isNothing) theme.typography.overlineTracking else 0.sp,
                                            fontWeight = FontWeight.Bold,
                                        ),
                                        color = if (isNothing) colors.live else fg.copy(alpha = 0.78f),
                                    )
                                    Text(
                                        text = glance.current.name,
                                        style = MaterialTheme.typography.titleMedium.copy(fontWeight = FontWeight.Bold),
                                        color = fg,
                                        maxLines = 1,
                                        overflow = TextOverflow.Ellipsis,
                                    )
                                }
                                Spacer(Modifier.width(8.dp))
                                Column(horizontalAlignment = Alignment.End) {
                                    Text(
                                        text = formatCountdown(glance.secondsRemaining),
                                        style = MaterialTheme.typography.titleLarge.copy(
                                            fontFamily = theme.typography.displayFont,
                                            fontWeight = FontWeight.ExtraBold,
                                            fontFeatureSettings = "tnum",
                                        ),
                                        color = fg,
                                        maxLines = 1,
                                    )
                                    if (glance.current.room.isNotEmpty()) {
                                        Text(
                                            text = glance.current.room,
                                            style = MaterialTheme.typography.labelSmall.copy(fontFamily = theme.typography.monoFont),
                                            color = fg.copy(alpha = 0.75f),
                                        )
                                    }
                                }
                            }
                            PulseLine(
                                progress = glance.progress,
                                stateKey = stateKey,
                                elapsedColor = accent,
                                remainingColor = fg.copy(alpha = 0.24f),
                                startLabel = glance.current.startTime,
                                endLabel = glance.current.endTime,
                                labelColor = fg.copy(alpha = 0.72f),
                            )
                        }
                    }
                }
                is GlanceState.Break -> {
                    Box(modifier = Modifier.fillMaxWidth()) {
                        if (isNothing) {
                            NothingRoomDotTexture(
                                dotColor = colors.onSurface.copy(alpha = 0.12f),
                                modifier = Modifier.matchParentSize(),
                            )
                        }
                        Column(
                            modifier = Modifier.padding(horizontal = 16.dp, vertical = 14.dp),
                            verticalArrangement = Arrangement.spacedBy(8.dp),
                        ) {
                            Row(verticalAlignment = Alignment.CenterVertically) {
                                GlanceBadgeIcon(
                                    icon = Icons.Rounded.Coffee,
                                    tint = accent,
                                    bg = if (isNothing) Color.Transparent else accent.copy(alpha = 0.14f),
                                )
                                Spacer(Modifier.width(10.dp))
                                Column(modifier = Modifier.weight(1f)) {
                                    Text(
                                        text = "Free now · next in ${formatCountdown(glance.secondsRemaining)}",
                                        style = MaterialTheme.typography.labelSmall.copy(
                                            fontFamily = theme.typography.monoFont,
                                            fontWeight = FontWeight.Bold,
                                            fontFeatureSettings = "tnum",
                                        ),
                                        color = accent,
                                        maxLines = 1,
                                        overflow = TextOverflow.Ellipsis,
                                    )
                                    Text(
                                        text = glance.next.name,
                                        style = MaterialTheme.typography.titleMedium.copy(fontWeight = FontWeight.Bold),
                                        color = fg,
                                        maxLines = 1,
                                        overflow = TextOverflow.Ellipsis,
                                    )
                                }
                                if (glance.next.room.isNotEmpty()) {
                                    Spacer(Modifier.width(8.dp))
                                    RoomChip(room = glance.next.room, highlighted = false)
                                }
                            }
                            PulseLine(
                                progress = glance.progress,
                                stateKey = stateKey,
                                elapsedColor = accent,
                                remainingColor = fg.copy(alpha = 0.24f),
                                startLabel = glance.gapStartTime,
                                endLabel = glance.gapEndTime,
                                labelColor = fg.copy(alpha = 0.72f),
                            )
                        }
                    }
                }
                is GlanceState.BeforeFirstClass -> {
                    Box(modifier = Modifier.fillMaxWidth()) {
                        if (isNothing) {
                            NothingRoomDotTexture(
                                dotColor = colors.onSurface.copy(alpha = 0.12f),
                                modifier = Modifier.matchParentSize(),
                            )
                        }
                        Column(
                            modifier = Modifier.padding(horizontal = 16.dp, vertical = 14.dp),
                            verticalArrangement = Arrangement.spacedBy(8.dp),
                        ) {
                            Row(verticalAlignment = Alignment.CenterVertically) {
                                GlanceBadgeIcon(
                                    icon = Icons.Rounded.Schedule,
                                    tint = accent,
                                    bg = if (isNothing) Color.Transparent else accent.copy(alpha = 0.16f),
                                )
                                Spacer(Modifier.width(10.dp))
                                Column(modifier = Modifier.weight(1f)) {
                                    Text(
                                        text = if (isToday) {
                                            "First class in ${formatCountdown(glance.secondsUntil)}"
                                        } else {
                                            "Starts at ${glance.next.startTime}"
                                        },
                                        style = MaterialTheme.typography.labelSmall.copy(
                                            fontFamily = theme.typography.monoFont,
                                            fontWeight = FontWeight.Bold,
                                            fontFeatureSettings = "tnum",
                                        ),
                                        color = fg.copy(alpha = 0.80f),
                                        maxLines = 1,
                                    )
                                    Text(
                                        text = glance.next.name,
                                        style = MaterialTheme.typography.titleMedium.copy(fontWeight = FontWeight.Bold),
                                        color = fg,
                                        maxLines = 1,
                                        overflow = TextOverflow.Ellipsis,
                                    )
                                }
                                if (glance.next.room.isNotEmpty()) {
                                    Spacer(Modifier.width(8.dp))
                                    RoomChip(room = glance.next.room, highlighted = !isNothing && !isOneUi)
                                }
                            }
                            PulseLine(
                                progress = 0.08f,
                                stateKey = stateKey,
                                elapsedColor = accent,
                                remainingColor = fg.copy(alpha = 0.24f),
                                startLabel = glance.next.startTime,
                                endLabel = glance.next.endTime,
                                labelColor = fg.copy(alpha = 0.72f),
                            )
                        }
                    }
                }
                is GlanceState.DayFinished -> {
                    Row(
                        verticalAlignment = Alignment.CenterVertically,
                        modifier = Modifier.padding(horizontal = 16.dp, vertical = 18.dp),
                    ) {
                        GlanceBadgeIcon(
                            icon = Icons.Rounded.DoneAll,
                            tint = accent,
                            bg = if (isNothing) Color.Transparent else accent.copy(alpha = 0.14f),
                        )
                        Spacer(Modifier.width(12.dp))
                        Column(modifier = Modifier.weight(1f)) {
                            Text(
                                text = "Done for today",
                                style = MaterialTheme.typography.titleMedium.copy(fontWeight = FontWeight.Bold),
                                color = fg,
                            )
                            Text(
                                text = if (glance.nextDayLabel != null && glance.nextClassTime != null) {
                                    "Next class ${glance.nextDayLabel} ${glance.nextClassTime}"
                                } else {
                                    "${glance.completedCount} completed"
                                },
                                style = MaterialTheme.typography.bodySmall.copy(fontFamily = theme.typography.monoFont),
                                color = colors.onSurfaceVariant,
                            )
                        }
                    }
                }
                is GlanceState.NoClasses -> {
                    Row(
                        verticalAlignment = Alignment.CenterVertically,
                        modifier = Modifier.padding(horizontal = 16.dp, vertical = 18.dp),
                    ) {
                        GlanceBadgeIcon(
                            icon = Icons.Rounded.EventAvailable,
                            tint = accent,
                            bg = if (isNothing) Color.Transparent else accent.copy(alpha = 0.14f),
                        )
                        Spacer(Modifier.width(12.dp))
                        Column(modifier = Modifier.weight(1f)) {
                            Text(
                                text = "No classes on ${glance.dayName}",
                                style = MaterialTheme.typography.titleMedium.copy(fontWeight = FontWeight.Bold),
                                color = fg,
                            )
                            if (glance.nextDayLabel != null && glance.nextClassTime != null) {
                                Text(
                                    text = "Next class ${glance.nextDayLabel} ${glance.nextClassTime}",
                                    style = MaterialTheme.typography.bodySmall.copy(fontFamily = theme.typography.monoFont),
                                    color = colors.onSurfaceVariant,
                                )
                            }
                        }
                    }
                }
                is GlanceState.Holiday -> {
                    Row(
                        verticalAlignment = Alignment.CenterVertically,
                        modifier = Modifier.padding(horizontal = 16.dp, vertical = 18.dp),
                    ) {
                        GlanceBadgeIcon(
                            icon = Icons.Rounded.Celebration,
                            tint = accent,
                            bg = if (isNothing) Color.Transparent else accent.copy(alpha = 0.14f),
                        )
                        Spacer(Modifier.width(12.dp))
                        Column(modifier = Modifier.weight(1f)) {
                            Text(
                                text = "Holiday",
                                style = MaterialTheme.typography.labelSmall.copy(
                                    fontFamily = theme.typography.monoFont,
                                    letterSpacing = if (isNothing) theme.typography.overlineTracking else 0.sp,
                                ),
                                color = colors.onSurfaceVariant,
                            )
                            Text(
                                text = glance.title,
                                style = MaterialTheme.typography.titleMedium.copy(fontWeight = FontWeight.Bold),
                                color = fg,
                                maxLines = 1,
                                overflow = TextOverflow.Ellipsis,
                            )
                        }
                    }
                }
            }
        }
    }
}

@Composable
private fun GlanceBadgeIcon(
    icon: androidx.compose.ui.graphics.vector.ImageVector,
    tint: Color,
    bg: Color,
) {
    val theme = AppTheme.current
    val isNothing = theme.style == DesignStyle.NOTHING_OS
    Box(
        contentAlignment = Alignment.Center,
        modifier = Modifier
            .size(40.dp)
            .clip(theme.shapes.iconContainer)
            .background(bg)
            .then(
                if (isNothing) Modifier.border(1.dp, theme.colors.outlineVariant, theme.shapes.iconContainer)
                else Modifier,
            ),
    ) {
        Icon(icon, contentDescription = null, tint = tint, modifier = Modifier.size(20.dp))
    }
}

/**
 * Nothing OS dot-matrix texture confined to the top-right room chip area (never behind text).
 */
@Composable
private fun NothingRoomDotTexture(dotColor: Color, modifier: Modifier = Modifier) {
    Canvas(modifier = modifier) {
        val step = 8.dp.toPx()
        val r = 1.2.dp.toPx()
        var y = 8.dp.toPx()
        while (y < size.height * 0.65f) {
            var x = size.width * 0.68f
            while (x < size.width - 8.dp.toPx()) {
                drawCircle(color = dotColor, radius = r, center = Offset(x, y))
                x += step
            }
            y += step
        }
    }
}

/**
 * Signature PULSE line: flat baseline + single ECG spike at progress point + head dot.
 * Animates in once on state change; respects reduce-motion.
 */
@Composable
fun PulseLine(
    progress: Float,
    stateKey: String,
    elapsedColor: Color,
    remainingColor: Color,
    startLabel: String,
    endLabel: String,
    labelColor: Color,
    modifier: Modifier = Modifier,
) {
    val theme = AppTheme.current
    val reducedMotion = theme.motion.reducedMotion
    val spikeReveal = remember(stateKey) { Animatable(if (reducedMotion) 1f else 0f) }
    LaunchedEffect(stateKey, reducedMotion) {
        if (reducedMotion) spikeReveal.snapTo(1f)
        else spikeReveal.animateTo(1f, tween(durationMillis = 360, easing = FastOutSlowInEasing))
    }

    val clamped = progress.coerceIn(0f, 1f)
    Column(modifier = modifier.fillMaxWidth()) {
        Canvas(
            modifier = Modifier
                .fillMaxWidth()
                .height(18.dp)
                .graphicsLayer { },
        ) {
            val cy = size.height / 2f
            val strokePx = 2.4.dp.toPx()
            val spikeHalfW = 10.dp.toPx()
            val amp = size.height * 0.38f * spikeReveal.value
            val center = (size.width * clamped).coerceIn(
                spikeHalfW + 2.dp.toPx(),
                (size.width - spikeHalfW - 2.dp.toPx()).coerceAtLeast(spikeHalfW + 2.dp.toPx()),
            )
            val pre = (center - spikeHalfW).coerceAtLeast(0f)
            val post = (center + spikeHalfW).coerceAtMost(size.width)

            val trackStart = (post + 3.dp.toPx()).coerceAtMost(size.width)
            if (trackStart < size.width) {
                drawLine(
                    color = remainingColor,
                    start = Offset(trackStart, cy),
                    end = Offset(size.width, cy),
                    strokeWidth = 2.dp.toPx(),
                    cap = StrokeCap.Round,
                )
            }

            val ecg = Path().apply {
                moveTo(0f, cy)
                lineTo(pre, cy)
                lineTo(pre + spikeHalfW * 0.32f, cy + amp * 0.28f)
                lineTo(center, cy - amp)
                lineTo(center + spikeHalfW * 0.38f, cy + amp * 0.52f)
                lineTo(post, cy)
            }
            drawPath(
                path = ecg,
                color = elapsedColor,
                style = Stroke(width = strokePx, cap = StrokeCap.Round, join = StrokeJoin.Round),
            )
            drawCircle(color = elapsedColor, radius = 3.dp.toPx(), center = Offset(post, cy))
        }
        Spacer(Modifier.height(2.dp))
        Row(
            horizontalArrangement = Arrangement.SpaceBetween,
            modifier = Modifier.fillMaxWidth(),
        ) {
            Text(
                text = startLabel,
                style = MaterialTheme.typography.labelSmall.copy(
                    fontFamily = theme.typography.monoFont,
                    fontFeatureSettings = "tnum",
                ),
                color = labelColor,
            )
            Text(
                text = endLabel,
                style = MaterialTheme.typography.labelSmall.copy(
                    fontFamily = theme.typography.monoFont,
                    fontFeatureSettings = "tnum",
                ),
                color = labelColor,
            )
        }
    }
}

@Composable
private fun DayTimelinePane(
    dayName: String,
    model: DayModel,
    isToday: Boolean,
    attendance: List<AttendanceItem>,
    onTapBlock: (ClassBlock) -> Unit,
    onCopyRoom: (String) -> Unit,
    onSimulateSkip: (TimetableClass) -> Unit,
    onOpenCoursePage: () -> Unit,
) {
    val theme = AppTheme.current
    val colors = theme.colors
    val navBottom = LocalNavBottomPadding.current
    val scrollState = rememberScrollState()
    val scope = rememberCoroutineScope()
    val density = LocalDensity.current

    // Estimate pixel offset to NOW marker for auto-scroll on first open.
    val nowMarkerPx = remember(model, density) {
        val marker = model.nowMarker ?: return@remember null
        var dpAcc = 0f
        for (i in 0 until marker.itemIndex.coerceAtMost(model.items.size)) {
            dpAcc += when (val it = model.items[i]) {
                is ClassBlock -> maxOf(MIN_CLASS_HEIGHT.value, it.durationMinutes * DP_PER_MINUTE) + 6f
                is GapBlock -> if (it.compressed) COMPRESSED_GAP_HEIGHT.value else GAP_ROW_HEIGHT.value
            }
        }
        with(density) { dpAcc.dp.toPx() }.toInt()
    }

    LaunchedEffect(isToday, model.nowMarker != null) {
        if (isToday && nowMarkerPx != null && nowMarkerPx > 0) {
            scrollState.animateScrollTo(
                (nowMarkerPx - 120).coerceAtLeast(0),
                animationSpec = spring(dampingRatio = 0.85f, stiffness = 400f),
            )
        }
    }

    val showNowChip by remember(scrollState, nowMarkerPx) {
        derivedStateOf {
            isToday && nowMarkerPx != null && kotlin.math.abs(scrollState.value - nowMarkerPx) > 260
        }
    }

    Box(modifier = Modifier.fillMaxSize()) {
        if (model.items.isEmpty()) {
            Box(
                modifier = Modifier
                    .fillMaxSize()
                    .verticalScroll(scrollState)
                    .padding(horizontal = 20.dp, vertical = 24.dp),
            ) {
                EmptyStateCard(
                    icon = if (model.glance is GlanceState.Holiday) Icons.Rounded.Celebration else Icons.Rounded.EventAvailable,
                    title = when (val g = model.glance) {
                        is GlanceState.Holiday -> g.title
                        else -> "No classes on $dayName"
                    },
                    description = "Enjoy your free day or review upcoming coursework.",
                )
            }
        } else {
            Column(
                modifier = Modifier
                    .fillMaxSize()
                    .verticalScroll(scrollState)
                    .padding(
                        start = 12.dp,
                        end = 16.dp,
                        top = 4.dp,
                        bottom = navBottom + 24.dp,
                    ),
            ) {
                model.items.forEachIndexed { idx, item ->
                    val markerHere = model.nowMarker?.takeIf { it.itemIndex == idx }
                    val isAboveNow = model.nowMarker != null && idx < model.nowMarker.itemIndex

                    when (item) {
                        is ClassBlock -> {
                            TimelineClassRow(
                                block = item,
                                attendance = matchAttendance(item.primaryPeriod, attendance),
                                showTopLine = idx > 0,
                                showBottomLine = idx < model.items.lastIndex,
                                railAboveFilled = isAboveNow || item.status == BlockStatus.DONE,
                                railBelowFilled = isAboveNow && idx < (model.nowMarker?.itemIndex ?: -1),
                                nowMarker = markerHere,
                                onTap = { onTapBlock(item) },
                                onCopyRoom = {
                                    if (item.room.isNotEmpty()) onCopyRoom(item.room)
                                },
                                onSimulateSkip = { onSimulateSkip(item.primaryPeriod) },
                                onOpenCoursePage = onOpenCoursePage,
                            )
                        }
                        is GapBlock -> {
                            if (item.compressed) {
                                CompressedGapRow(
                                    railFilled = isAboveNow,
                                    nowMarker = markerHere,
                                )
                            } else {
                                ExpandedGapRow(
                                    gap = item,
                                    railFilled = isAboveNow,
                                    nowMarker = markerHere,
                                )
                            }
                        }
                    }
                }
            }
        }

        AnimatedVisibility(
            visible = showNowChip,
            enter = fadeIn(tween(180)) + scaleIn(tween(180)),
            exit = fadeOut(tween(140)) + scaleOut(tween(140)),
            modifier = Modifier
                .align(Alignment.TopEnd)
                .padding(top = 6.dp, end = 20.dp),
        ) {
            Surface(
                onClick = {
                    nowMarkerPx?.let { target ->
                        scope.launch {
                            scrollState.animateScrollTo(
                                (target - 120).coerceAtLeast(0),
                                animationSpec = spring(dampingRatio = 0.85f, stiffness = 400f),
                            )
                        }
                    }
                },
                shape = theme.shapes.chip,
                color = if (theme.style == DesignStyle.NOTHING_OS) colors.live else colors.primary,
                contentColor = if (theme.style == DesignStyle.NOTHING_OS) colors.onLive else colors.onPrimary,
            ) {
                Row(
                    verticalAlignment = Alignment.CenterVertically,
                    modifier = Modifier.padding(horizontal = 10.dp, vertical = 5.dp),
                ) {
                    Icon(Icons.Rounded.MyLocation, contentDescription = null, modifier = Modifier.size(13.dp))
                    Spacer(Modifier.width(4.dp))
                    Text(
                        text = "Now",
                        style = MaterialTheme.typography.labelSmall.copy(
                            fontWeight = FontWeight.Bold,
                            fontFamily = theme.typography.monoFont,
                        ),
                    )
                }
            }
        }
    }
}

@OptIn(ExperimentalFoundationApi::class)
@Composable
private fun TimelineClassRow(
    block: ClassBlock,
    attendance: AttendanceItem?,
    showTopLine: Boolean,
    showBottomLine: Boolean,
    railAboveFilled: Boolean,
    railBelowFilled: Boolean,
    nowMarker: NowMarker?,
    onTap: () -> Unit,
    onCopyRoom: () -> Unit,
    onSimulateSkip: () -> Unit,
    onOpenCoursePage: () -> Unit,
) {
    val theme = AppTheme.current
    val colors = theme.colors
    val style = theme.style
    val isNothing = style == DesignStyle.NOTHING_OS
    val spineColor = theme.courseSpineColor(block.code)
    val minBlockHeight = maxOf(MIN_CLASS_HEIGHT.value, block.durationMinutes * DP_PER_MINUTE).dp
    val cardAlpha = if (block.status == BlockStatus.DONE) 0.5f else 1f
    val clipboard = LocalClipboardManager.current
    val haptics = LocalHapticFeedback.current
    var menuExpanded by remember { mutableStateOf(false) }

    val activeNodeColor = when {
        isNothing -> colors.live
        else -> colors.primary
    }

    Box(
        modifier = Modifier
            .fillMaxWidth()
            .padding(vertical = 3.dp)
            .semantics(mergeDescendants = true) {
                contentDescription = block.accessibilitySentence()
            },
    ) {
        Row(
            modifier = Modifier
                .fillMaxWidth()
                .height(IntrinsicSize.Min),
        ) {
            // Left time column
            Column(
                horizontalAlignment = Alignment.End,
                verticalArrangement = Arrangement.SpaceBetween,
                modifier = Modifier
                    .width(TIMETABLE_TIME_WIDTH)
                    .fillMaxHeight()
                    .padding(vertical = 6.dp)
                    .alpha(cardAlpha),
            ) {
                Text(
                    text = block.startTime,
                    style = MaterialTheme.typography.labelSmall.copy(
                        fontWeight = FontWeight.SemiBold,
                        fontFamily = theme.typography.monoFont,
                        fontFeatureSettings = "tnum",
                    ),
                    color = colors.onSurface,
                    maxLines = 1,
                )
                block.splitTimes.forEach { split ->
                    Text(
                        text = split,
                        style = MaterialTheme.typography.labelSmall.copy(
                            fontSize = 10.sp,
                            fontFamily = theme.typography.monoFont,
                            fontFeatureSettings = "tnum",
                        ),
                        color = colors.onSurfaceVariant.copy(alpha = 0.72f),
                        maxLines = 1,
                    )
                }
                Text(
                    text = block.endTime,
                    style = MaterialTheme.typography.labelSmall.copy(
                        fontFamily = theme.typography.monoFont,
                        fontFeatureSettings = "tnum",
                    ),
                    color = colors.onSurfaceVariant,
                    maxLines = 1,
                )
            }

            // Continuous rail + status node
            TimelineRailSegment(
                status = block.status,
                showTopLine = showTopLine,
                showBottomLine = showBottomLine,
                topFilled = railAboveFilled || nowMarker != null,
                bottomFilled = railBelowFilled,
                progressColor = activeNodeColor,
                neutralColor = colors.outlineVariant.copy(alpha = 0.55f),
                surfaceColor = colors.background,
                reducedMotion = theme.motion.reducedMotion,
                modifier = Modifier
                    .width(TIMETABLE_RAIL_WIDTH)
                    .fillMaxHeight(),
            )

            // Time-proportional class card
            Box(modifier = Modifier.weight(1f)) {
                val cardShape = theme.shapes.card
                val liveProgress = nowMarker?.fraction ?: 0f
                val cardBg = when {
                    isNothing -> colors.surface
                    else -> colors.surfaceContainer
                }
                val cardBorder = when {
                    isNothing && block.status == BlockStatus.LIVE -> BorderStroke(1.dp, colors.live)
                    isNothing && block.status == BlockStatus.NEXT -> BorderStroke(1.dp, colors.onSurface)
                    isNothing -> BorderStroke(1.dp, colors.outlineVariant)
                    !theme.isDark -> BorderStroke(0.75.dp, colors.outlineVariant.copy(alpha = 0.45f))
                    else -> null
                }

                Surface(
                    shape = cardShape,
                    color = cardBg,
                    border = cardBorder,
                    modifier = Modifier
                        .fillMaxWidth()
                        .defaultMinSize(minHeight = minBlockHeight)
                        .alpha(cardAlpha)
                        .clip(cardShape)
                        .combinedClickable(
                            onClick = onTap,
                            onLongClick = {
                                haptics.performHapticFeedback(HapticFeedbackType.LongPress)
                                menuExpanded = true
                            },
                        ),
                ) {
                    Box(
                        modifier = Modifier
                            .fillMaxWidth()
                            .clip(cardShape)
                            .drawBehind {
                                if (block.status == BlockStatus.LIVE && liveProgress > 0f) {
                                    val fillW = (size.width * liveProgress).coerceAtLeast(1f)
                                    val tint = if (isNothing) colors.onSurface.copy(alpha = 0.08f) else colors.primary.copy(alpha = 0.12f)
                                    drawRect(color = tint, size = Size(fillW, size.height))
                                }
                                // Split hairline for merged consecutive periods
                                if (block.splitTimes.isNotEmpty()) {
                                    val count = block.splitTimes.size + 1
                                    for (s in 1 until count) {
                                        val sy = size.height * (s.toFloat() / count.toFloat())
                                        drawLine(
                                            color = colors.outlineVariant.copy(alpha = 0.4f),
                                            start = Offset(12.dp.toPx(), sy),
                                            end = Offset(size.width - 12.dp.toPx(), sy),
                                            strokeWidth = 1.dp.toPx(),
                                            pathEffect = PathEffect.dashPathEffect(floatArrayOf(6f, 6f)),
                                        )
                                    }
                                }
                            },
                    ) {
                        Row(
                            verticalAlignment = Alignment.CenterVertically,
                            modifier = Modifier
                                .fillMaxWidth()
                                .height(IntrinsicSize.Min)
                                .padding(horizontal = 12.dp, vertical = 10.dp),
                        ) {
                            // 4dp course-color spine
                            Box(
                                modifier = Modifier
                                    .width(4.dp)
                                    .fillMaxHeight()
                                    .padding(vertical = 2.dp)
                                    .clip(RoundedCornerShape(50))
                                    .background(if (block.status == BlockStatus.LIVE && isNothing) colors.live else spineColor),
                            )
                            Spacer(Modifier.width(10.dp))
                            Column(modifier = Modifier.weight(1f), verticalArrangement = Arrangement.Center) {
                                Row(
                                    verticalAlignment = Alignment.CenterVertically,
                                    horizontalArrangement = Arrangement.spacedBy(6.dp),
                                ) {
                                    if (block.status == BlockStatus.NEXT) {
                                        Surface(
                                            shape = if (isNothing) RoundedCornerShape(4.dp) else theme.shapes.chip,
                                            color = if (isNothing) colors.live else colors.primaryContainer,
                                        ) {
                                            Text(
                                                text = "NEXT",
                                                style = MaterialTheme.typography.labelSmall.copy(
                                                    fontSize = 9.sp,
                                                    fontWeight = FontWeight.ExtraBold,
                                                    fontFamily = theme.typography.monoFont,
                                                    letterSpacing = if (isNothing) 0.8.sp else 0.sp,
                                                ),
                                                color = if (isNothing) colors.onLive else colors.onPrimaryContainer,
                                                modifier = Modifier.padding(horizontal = 5.dp, vertical = 1.dp),
                                            )
                                        }
                                    }
                                    Text(
                                        text = block.name,
                                        style = MaterialTheme.typography.titleSmall.copy(
                                            fontWeight = FontWeight.SemiBold,
                                            letterSpacing = 0.sp,
                                        ),
                                        color = colors.onSurface,
                                        maxLines = 1,
                                        overflow = TextOverflow.Ellipsis,
                                        modifier = Modifier.weight(1f, fill = false),
                                    )
                                }
                                Spacer(Modifier.height(2.dp))
                                Text(
                                    text = buildString {
                                        append("${block.code} · ${block.kind}")
                                        if (block.isMerged) append(" · ×${block.periodCount}")
                                    },
                                    style = MaterialTheme.typography.labelSmall.copy(
                                        fontFamily = theme.typography.monoFont,
                                        letterSpacing = 0.sp,
                                    ),
                                    color = colors.onSurfaceVariant,
                                    maxLines = 1,
                                    overflow = TextOverflow.Ellipsis,
                                )
                            }
                            if (block.room.isNotEmpty()) {
                                Spacer(Modifier.width(8.dp))
                                RoomChip(room = block.room, highlighted = block.status == BlockStatus.LIVE)
                            }
                        }
                    }
                }

                DropdownMenu(
                    expanded = menuExpanded,
                    onDismissRequest = { menuExpanded = false },
                ) {
                    if (block.room.isNotEmpty()) {
                        DropdownMenuItem(
                            text = { Text("Copy room") },
                            leadingIcon = { Icon(Icons.Rounded.ContentCopy, contentDescription = null) },
                            onClick = {
                                menuExpanded = false
                                clipboard.setText(AnnotatedString(block.room))
                                onCopyRoom()
                            },
                        )
                    }
                    DropdownMenuItem(
                        text = { Text("Open course page") },
                        leadingIcon = { Icon(Icons.Rounded.MenuBook, contentDescription = null) },
                        onClick = {
                            menuExpanded = false
                            onOpenCoursePage()
                        },
                    )
                    if (attendance != null) {
                        DropdownMenuItem(
                            text = { Text("Simulate skip") },
                            leadingIcon = { Icon(Icons.Rounded.EventBusy, contentDescription = null) },
                            onClick = {
                                menuExpanded = false
                                onSimulateSkip()
                            },
                        )
                    }
                }
            }
        }

        // Proportional NOW marker pill + dashed line across
        if (nowMarker != null) {
            NowMarkerOverlay(
                timeLabel = nowMarker.timeLabel,
                fraction = nowMarker.fraction,
                accentColor = activeNodeColor,
                onAccentColor = if (isNothing) colors.onLive else colors.onPrimary,
            )
        }
    }
}

@Composable
private fun CompressedGapRow(
    railFilled: Boolean,
    nowMarker: NowMarker?,
) {
    val theme = AppTheme.current
    val colors = theme.colors
    val accent = if (theme.style == DesignStyle.NOTHING_OS) colors.live else colors.primary

    Box(
        modifier = Modifier
            .fillMaxWidth()
            .height(COMPRESSED_GAP_HEIGHT),
    ) {
        Row(modifier = Modifier.fillMaxSize()) {
            Spacer(Modifier.width(TIMETABLE_TIME_WIDTH))
            Canvas(
                modifier = Modifier
                    .width(TIMETABLE_RAIL_WIDTH)
                    .fillMaxHeight(),
            ) {
                drawLine(
                    color = if (railFilled) accent else colors.outlineVariant.copy(alpha = 0.55f),
                    start = Offset(size.width / 2f, -2.dp.toPx()),
                    end = Offset(size.width / 2f, size.height + 2.dp.toPx()),
                    strokeWidth = 2.dp.toPx(),
                )
            }
            Spacer(Modifier.weight(1f))
        }
        if (nowMarker != null) {
            NowMarkerOverlay(
                timeLabel = nowMarker.timeLabel,
                fraction = nowMarker.fraction,
                accentColor = accent,
                onAccentColor = if (theme.style == DesignStyle.NOTHING_OS) colors.onLive else colors.onPrimary,
            )
        }
    }
}

@Composable
private fun ExpandedGapRow(
    gap: GapBlock,
    railFilled: Boolean,
    nowMarker: NowMarker?,
) {
    val theme = AppTheme.current
    val colors = theme.colors
    val isNothing = theme.style == DesignStyle.NOTHING_OS
    val accent = if (isNothing) colors.live else colors.primary

    Box(
        modifier = Modifier
            .fillMaxWidth()
            .height(GAP_ROW_HEIGHT),
    ) {
        Row(
            verticalAlignment = Alignment.CenterVertically,
            modifier = Modifier.fillMaxSize(),
        ) {
            Spacer(Modifier.width(TIMETABLE_TIME_WIDTH))
            Canvas(
                modifier = Modifier
                    .width(TIMETABLE_RAIL_WIDTH)
                    .fillMaxHeight(),
            ) {
                val cx = size.width / 2f
                val splitY = nowMarker?.let { size.height * it.fraction }
                if (splitY != null) {
                    drawLine(
                        color = accent,
                        start = Offset(cx, -2.dp.toPx()),
                        end = Offset(cx, splitY),
                        strokeWidth = 2.dp.toPx(),
                    )
                    drawLine(
                        color = colors.outlineVariant.copy(alpha = 0.55f),
                        start = Offset(cx, splitY),
                        end = Offset(cx, size.height + 2.dp.toPx()),
                        strokeWidth = 2.dp.toPx(),
                        pathEffect = PathEffect.dashPathEffect(floatArrayOf(6f, 6f)),
                    )
                } else {
                    drawLine(
                        color = if (railFilled) accent else colors.outlineVariant.copy(alpha = 0.55f),
                        start = Offset(cx, -2.dp.toPx()),
                        end = Offset(cx, size.height + 2.dp.toPx()),
                        strokeWidth = 2.dp.toPx(),
                        pathEffect = if (railFilled) null else PathEffect.dashPathEffect(floatArrayOf(6f, 6f)),
                    )
                }
            }
            Surface(
                shape = if (isNothing) RoundedCornerShape(6.dp) else theme.shapes.chip,
                color = if (isNothing) Color.Transparent else colors.chipSurface,
                border = if (isNothing) BorderStroke(1.dp, colors.outlineVariant) else null,
            ) {
                Row(
                    verticalAlignment = Alignment.CenterVertically,
                    modifier = Modifier.padding(horizontal = 10.dp, vertical = 5.dp),
                ) {
                    Icon(
                        Icons.Rounded.Coffee,
                        contentDescription = null,
                        modifier = Modifier.size(13.dp),
                        tint = if (isNothing) colors.onSurfaceVariant else colors.primary,
                    )
                    Spacer(Modifier.width(6.dp))
                    Text(
                        text = if (isNothing) gap.label.uppercase() else gap.label,
                        style = MaterialTheme.typography.labelSmall.copy(
                            fontFamily = theme.typography.monoFont,
                            letterSpacing = if (isNothing) theme.typography.overlineTracking else 0.sp,
                        ),
                        color = colors.onSurfaceVariant,
                    )
                }
            }
        }
        if (nowMarker != null) {
            NowMarkerOverlay(
                timeLabel = nowMarker.timeLabel,
                fraction = nowMarker.fraction,
                accentColor = accent,
                onAccentColor = if (isNothing) colors.onLive else colors.onPrimary,
            )
        }
    }
}

@Composable
private fun TimelineRailSegment(
    status: BlockStatus,
    showTopLine: Boolean,
    showBottomLine: Boolean,
    topFilled: Boolean,
    bottomFilled: Boolean,
    progressColor: Color,
    neutralColor: Color,
    surfaceColor: Color,
    reducedMotion: Boolean,
    modifier: Modifier = Modifier,
) {
    val pulse = if (status == BlockStatus.LIVE && !reducedMotion) {
        val inf = rememberInfiniteTransition(label = "railNodePulse")
        inf.animateFloat(
            initialValue = 0f,
            targetValue = 1f,
            animationSpec = infiniteRepeatable(
                animation = tween(durationMillis = 1500, easing = FastOutSlowInEasing),
                repeatMode = RepeatMode.Restart,
            ),
            label = "nodePulse",
        ).value
    } else 0f

    Canvas(modifier = modifier.graphicsLayer { }) {
        val cx = size.width / 2f
        val cy = size.height / 2f
        val overlap = 3.dp.toPx()

        if (showTopLine) {
            drawLine(
                color = if (topFilled) progressColor else neutralColor,
                start = Offset(cx, -overlap),
                end = Offset(cx, cy - 7.dp.toPx()),
                strokeWidth = 2.dp.toPx(),
                cap = StrokeCap.Round,
            )
        }
        if (showBottomLine) {
            drawLine(
                color = if (bottomFilled) progressColor else neutralColor,
                start = Offset(cx, cy + 7.dp.toPx()),
                end = Offset(cx, size.height + overlap),
                strokeWidth = 2.dp.toPx(),
                cap = StrokeCap.Round,
            )
        }

        when (status) {
            BlockStatus.DONE -> {
                drawCircle(color = progressColor, radius = 5.dp.toPx(), center = Offset(cx, cy))
            }
            BlockStatus.LIVE -> {
                if (!reducedMotion) {
                    drawCircle(
                        color = progressColor.copy(alpha = (1f - pulse) * 0.4f),
                        radius = (6.dp + 7.dp * pulse).toPx(),
                        center = Offset(cx, cy),
                    )
                }
                drawCircle(color = progressColor, radius = 6.dp.toPx(), center = Offset(cx, cy))
                drawCircle(color = surfaceColor, radius = 2.2.dp.toPx(), center = Offset(cx, cy))
            }
            BlockStatus.NEXT -> {
                drawCircle(color = surfaceColor, radius = 5.5.dp.toPx(), center = Offset(cx, cy))
                drawCircle(
                    color = progressColor,
                    radius = 5.5.dp.toPx(),
                    center = Offset(cx, cy),
                    style = Stroke(width = 2.4.dp.toPx()),
                )
            }
            BlockStatus.UPCOMING -> {
                drawCircle(color = surfaceColor, radius = 4.5.dp.toPx(), center = Offset(cx, cy))
                drawCircle(
                    color = neutralColor,
                    radius = 4.5.dp.toPx(),
                    center = Offset(cx, cy),
                    style = Stroke(width = 1.6.dp.toPx()),
                )
            }
        }
    }
}

@Composable
private fun BoxScope.NowMarkerOverlay(
    timeLabel: String,
    fraction: Float,
    accentColor: Color,
    onAccentColor: Color,
) {
    val theme = AppTheme.current
    val yBias = (fraction.coerceIn(0f, 1f) * 2f) - 1f
    Row(
        verticalAlignment = Alignment.CenterVertically,
        modifier = Modifier
            .align(Alignment.CenterStart)
            .fillMaxWidth()
            .offset(y = (yBias * 14f).dp),
    ) {
        Surface(
            shape = theme.shapes.chip,
            color = accentColor,
            contentColor = onAccentColor,
            modifier = Modifier.width(TIMETABLE_TIME_WIDTH + 4.dp),
        ) {
            Box(contentAlignment = Alignment.Center, modifier = Modifier.padding(vertical = 1.dp)) {
                Text(
                    text = timeLabel,
                    style = MaterialTheme.typography.labelSmall.copy(
                        fontSize = 10.sp,
                        fontWeight = FontWeight.ExtraBold,
                        fontFamily = theme.typography.monoFont,
                        fontFeatureSettings = "tnum",
                    ),
                    maxLines = 1,
                )
            }
        }
        Canvas(
            modifier = Modifier
                .weight(1f)
                .height(2.dp),
        ) {
            drawLine(
                color = accentColor.copy(alpha = 0.75f),
                start = Offset(0f, size.height / 2f),
                end = Offset(size.width, size.height / 2f),
                strokeWidth = 1.5.dp.toPx(),
                pathEffect = PathEffect.dashPathEffect(floatArrayOf(8f, 6f)),
            )
        }
    }
}

@Composable
private fun RoomChip(room: String, highlighted: Boolean) {
    val theme = AppTheme.current
    val colors = theme.colors
    val isNothing = theme.style == DesignStyle.NOTHING_OS
    Surface(
        shape = if (isNothing) RoundedCornerShape(6.dp) else theme.shapes.chip,
        color = when {
            isNothing -> Color.Transparent
            highlighted -> colors.primary
            else -> colors.chipSurface
        },
        border = if (isNothing) BorderStroke(1.dp, if (highlighted) colors.live else colors.outlineVariant) else null,
    ) {
        Text(
            text = room,
            style = MaterialTheme.typography.labelSmall.copy(
                fontWeight = FontWeight.Bold,
                fontFamily = theme.typography.monoFont,
                letterSpacing = 0.sp,
            ),
            color = when {
                isNothing -> if (highlighted) colors.live else colors.onSurface
                highlighted -> colors.onPrimary
                else -> colors.onSurfaceVariant
            },
            modifier = Modifier.padding(horizontal = 8.dp, vertical = 3.dp),
            maxLines = 1,
        )
    }
}

@Composable
private fun ClassDetailSheetContent(
    cls: TimetableClass,
    attendance: AttendanceItem?,
    onSimulateSkip: (String) -> Unit,
    onOpenCoursePage: () -> Unit,
) {
    val theme = AppTheme.current
    val colors = theme.colors
    val isNothing = theme.style == DesignStyle.NOTHING_OS
    val parsed = CourseDisplay.parse(cls.courseName, cls.courseCode, cls.courseType)
    val room = normalizeRoomFormat(cls)
    val clipboard = LocalClipboardManager.current
    val context = LocalContext.current

    Column(
        modifier = Modifier
            .fillMaxWidth()
            .padding(horizontal = 20.dp)
            .padding(bottom = 28.dp),
        verticalArrangement = Arrangement.spacedBy(12.dp),
    ) {
        Text(
            text = if (isNothing) "// ${parsed.code} · ${parsed.kindLabel.uppercase()}" else "${parsed.code} · ${parsed.kindLabel}",
            style = MaterialTheme.typography.labelMedium.copy(fontFamily = theme.typography.monoFont),
            color = if (isNothing) colors.live else colors.primary,
        )
        Text(
            text = parsed.name,
            style = MaterialTheme.typography.headlineSmall.copy(
                fontWeight = FontWeight.SemiBold,
                fontFamily = theme.typography.displayFont,
            ),
            color = colors.onSurface,
        )

        Column(verticalArrangement = Arrangement.spacedBy(3.dp)) {
            Row(horizontalArrangement = Arrangement.spacedBy(3.dp), modifier = Modifier.fillMaxWidth()) {
                BentoInfoTile("When", "${cls.startTime} – ${cls.endTime}", Modifier.weight(1f), connectedHorizontalShape(0, 2))
                BentoInfoTile("Where", room.ifEmpty { "TBA" }, Modifier.weight(1f), connectedHorizontalShape(1, 2))
            }
            val facClean = CourseDisplay.formatFacultySchool(cls.faculty)
            if (facClean.isNotEmpty() || cls.slot.isNotEmpty()) {
                Row(horizontalArrangement = Arrangement.spacedBy(3.dp), modifier = Modifier.fillMaxWidth()) {
                    if (facClean.isNotEmpty()) {
                        BentoInfoTile("Faculty", facClean, Modifier.weight(1f), connectedHorizontalShape(0, if (cls.slot.isNotEmpty()) 2 else 1))
                    }
                    if (cls.slot.isNotEmpty()) {
                        BentoInfoTile("Slot", cls.slot, Modifier.weight(1f), connectedHorizontalShape(if (facClean.isNotEmpty()) 1 else 0, if (facClean.isNotEmpty()) 2 else 1))
                    }
                }
            }
        }

        if (attendance != null) {
            if (attendance.totalClasses <= 0) {
                Surface(
                    shape = theme.shapes.group,
                    color = colors.chipSurface,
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
                val (attColor, attBg, attFg) = when {
                    attendance.attendancePercentage < 75.0 -> Triple(colors.danger, colors.dangerContainer, colors.onDangerContainer)
                    attendance.attendancePercentage < 80.0 -> Triple(colors.caution, colors.cautionContainer, colors.onCautionContainer)
                    else -> Triple(colors.safe, colors.safeContainer, colors.onSafeContainer)
                }
                val skipBudget = attendance.marginToBunk()
                val msg = when {
                    attendance.attendancePercentage < 75.0 -> "Attend ${attendance.classesNeededToReach()} more to reach 75%"
                    skipBudget == 0 && attendance.attendancePercentage >= 80.0 -> "0 skips left"
                    skipBudget == 0 -> "At the limit · 0 skips left"
                    else -> "Can skip $skipBudget"
                }
                Surface(
                    shape = theme.shapes.card,
                    color = if (isNothing) Color.Transparent else attBg,
                    border = if (isNothing) BorderStroke(1.dp, attColor) else null,
                    modifier = Modifier.fillMaxWidth(),
                ) {
                    Row(verticalAlignment = Alignment.CenterVertically, modifier = Modifier.padding(14.dp)) {
                        StatRing(
                            progress = (attendance.attendancePercentage / 100.0).toFloat(),
                            color = attColor,
                            trackColor = colors.surface.copy(alpha = 0.35f),
                            size = 36.dp,
                            strokeWidth = 3.5.dp,
                        )
                        Spacer(Modifier.width(12.dp))
                        Column {
                            Text(
                                text = "Attendance · ${"%.1f".format(attendance.attendancePercentage)}% (${attendance.attendedClasses}/${attendance.totalClasses})",
                                style = MaterialTheme.typography.titleSmall.copy(fontFamily = theme.typography.monoFont),
                                color = if (isNothing) attColor else attFg,
                            )
                            Text(
                                text = msg,
                                style = MaterialTheme.typography.bodySmall,
                                color = (if (isNothing) colors.onSurfaceVariant else attFg).copy(alpha = 0.85f),
                            )
                        }
                    }
                }
            }
        }

        // Action row (One UI: two equal pill buttons; M3/Nothing: balanced action pills)
        Row(horizontalArrangement = Arrangement.spacedBy(8.dp), modifier = Modifier.fillMaxWidth()) {
            if (room.isNotEmpty()) {
                FilledTonalButton(
                    onClick = {
                        clipboard.setText(AnnotatedString(room))
                        Toast.makeText(context, "Copied $room", Toast.LENGTH_SHORT).show()
                    },
                    shape = theme.shapes.button,
                    modifier = Modifier.weight(1f).defaultMinSize(minHeight = 48.dp),
                ) {
                    Icon(Icons.Rounded.ContentCopy, contentDescription = null, modifier = Modifier.size(16.dp))
                    Spacer(Modifier.width(4.dp))
                    Text("Copy room", maxLines = 1, letterSpacing = 0.sp)
                }
            }
            Button(
                onClick = onOpenCoursePage,
                shape = theme.shapes.button,
                modifier = Modifier.weight(1f).defaultMinSize(minHeight = 48.dp),
            ) {
                Icon(Icons.Rounded.MenuBook, contentDescription = null, modifier = Modifier.size(16.dp))
                Spacer(Modifier.width(4.dp))
                Text("Course page", maxLines = 1, letterSpacing = 0.sp)
            }
        }
        if (attendance != null) {
            OutlinedButton(
                onClick = { onSimulateSkip(attendance.uniqueKey) },
                shape = theme.shapes.button,
                modifier = Modifier.fillMaxWidth().defaultMinSize(minHeight = 48.dp),
            ) {
                Icon(Icons.Rounded.EventBusy, contentDescription = null, modifier = Modifier.size(16.dp))
                Spacer(Modifier.width(6.dp))
                Text("Simulate skip", letterSpacing = 0.sp)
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
    val theme = AppTheme.current
    val isNothing = theme.style == DesignStyle.NOTHING_OS
    Surface(
        shape = if (isNothing) RoundedCornerShape(10.dp) else shape,
        color = if (isNothing) Color.Transparent else theme.colors.surfaceContainerHigh,
        border = if (isNothing) BorderStroke(1.dp, theme.colors.outlineVariant) else null,
        modifier = modifier,
    ) {
        Column(modifier = Modifier.padding(horizontal = 14.dp, vertical = 12.dp)) {
            Text(
                text = label.uppercase(),
                style = MaterialTheme.typography.labelSmall.copy(fontFamily = theme.typography.monoFont),
                color = theme.colors.onSurfaceVariant,
            )
            Spacer(Modifier.height(2.dp))
            Text(
                text = value,
                style = MaterialTheme.typography.bodyMedium.copy(fontWeight = FontWeight.SemiBold),
                color = theme.colors.onSurface,
                maxLines = 1,
                overflow = TextOverflow.Ellipsis,
            )
        }
    }
}

private fun eventsForDate(days: List<AcademicCalendarDay>, date: LocalDate): List<AcademicCalendarDay> {
    if (days.isEmpty()) return emptyList()
    val formats = listOf("d-MMM-yyyy", "dd-MMM-yyyy", "yyyy-MM-dd", "dd/MM/yyyy")
    return days.filter { day ->
        val norm = Regex("\\b([A-Za-z]{3,})\\b").replace(day.date.trim()) { m ->
            m.value.lowercase().replaceFirstChar { it.uppercase() }
        }
        val parsed = formats.firstNotNullOfOrNull { fmt ->
            runCatching { LocalDate.parse(norm, DateTimeFormatter.ofPattern(fmt, Locale.US)) }.getOrNull()
        }
        parsed == date
    }
}

private fun findNextClassSummary(
    weekly: Map<String, List<TimetableClass>>,
    fromDayIdx: Int,
): Pair<String, String>? {
    for (offset in 1..7) {
        val idx = (fromDayIdx + offset) % 7
        val dName = TimetableClass.dayNames[idx]
        val first = weekly[dName].orEmpty().minByOrNull { it.startMinutes }
        if (first != null) return dName.take(3) to first.startTime
    }
    return null
}

private fun matchAttendance(cls: TimetableClass, list: List<AttendanceItem>): AttendanceItem? {
    val code = cls.courseCode.trim().uppercase()
    val isLab = cls.kind.equals("Lab", ignoreCase = true)
    return list.firstOrNull { it.courseCode.trim().uppercase() == code && it.isLab == isLab }
        ?: list.firstOrNull { it.courseCode.trim().uppercase() == code }
}

private fun formatCountdown(totalSec: Int): String {
    val h = totalSec / 3600
    val m = (totalSec % 3600) / 60
    val s = totalSec % 60
    return when {
        h > 0 -> "${h}h ${m.toString().padStart(2, '0')}m"
        m > 0 -> "${m}m ${s.toString().padStart(2, '0')}s"
        else -> "${s}s"
    }
}

private fun formatCountdownShort(totalSec: Int): String {
    val h = totalSec / 3600
    val m = (totalSec % 3600) / 60
    return when {
        h > 0 -> "$h hours $m minutes"
        m > 0 -> "$m minutes"
        else -> "less than a minute"
    }
}
