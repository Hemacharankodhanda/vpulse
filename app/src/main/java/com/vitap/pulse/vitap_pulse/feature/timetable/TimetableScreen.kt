package com.vitap.pulse.vitap_pulse.feature.timetable

import android.widget.Toast
import androidx.compose.animation.AnimatedContent
import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.SizeTransform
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
import androidx.compose.animation.togetherWith
import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.ExperimentalFoundationApi
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.combinedClickable
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.pager.HorizontalPager
import androidx.compose.foundation.pager.PagerState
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
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.PathEffect
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.graphics.lerp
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
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch
import java.time.LocalDate
import java.time.LocalTime
import java.time.format.DateTimeFormatter
import java.util.Locale
import kotlin.math.abs
import kotlin.math.roundToInt

private val TIMETABLE_TIME_WIDTH = 48.dp
private val TIMETABLE_RAIL_WIDTH = 22.dp
private val NODE_CENTER_Y = 23.dp
private val BREAK_ROW_HEIGHT = 38.dp
private val COMPACT_GAP_HEIGHT = 6.dp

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
                    verticalArrangement = Arrangement.spacedBy(12.dp),
                    modifier = Modifier.fillMaxWidth(),
                ) {
                    SkeletonBox(
                        modifier = Modifier
                            .fillMaxWidth()
                            .padding(horizontal = theme.spacing.screenHorizontal)
                            .height(92.dp),
                        cornerRadius = if (style == DesignStyle.NOTHING_OS) 16.dp else 22.dp,
                    )
                    SkeletonCardList(count = 4, cardHeight = 68.dp)
                }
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
                val weekly = state.value.timetable
                val attendance = state.value.attendance
                val selectedDayIndex = pagerState.currentPage
                val selectedDate = remember(selectedDayIndex, todayIndex) {
                    LocalDate.now().minusDays(todayIndex.toLong()).plusDays(selectedDayIndex.toLong())
                }
                val selectedDayEvents = remember(calendarDays, selectedDate) {
                    eventsForDate(calendarDays, selectedDate)
                }

                var lastPage by remember { mutableIntStateOf(todayIndex) }
                LaunchedEffect(selectedDayIndex) {
                    if (selectedDayIndex != lastPage) {
                        lastPage = selectedDayIndex
                        haptics.performHapticFeedback(HapticFeedbackType.TextHandleMove)
                    }
                }

                DateStripRow(
                    pagerState = pagerState,
                    todayIndex = todayIndex,
                    weeklyClasses = weekly,
                    onSelectDay = { idx ->
                        haptics.performHapticFeedback(HapticFeedbackType.TextHandleMove)
                        scope.launch { pagerState.animateScrollToPage(idx) }
                    },
                )

                Spacer(Modifier.height(10.dp))
                AppInsetDivider(
                    insetStart = theme.spacing.screenHorizontal,
                    modifier = Modifier.padding(end = theme.spacing.screenHorizontal),
                )
                Spacer(Modifier.height(14.dp))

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

                Box(modifier = Modifier.padding(horizontal = theme.spacing.screenHorizontal)) {
                    CompactGlanceCard(
                        glance = selectedModel.glance,
                        isToday = selectedDayIndex == todayIndex,
                        announceMinuteKey = nowMinuteKey,
                        onTapClass = { block ->
                            selectedClassForSheet = block.primaryPeriod to matchAttendance(block.primaryPeriod, attendance)
                        },
                    )
                }

                Spacer(Modifier.height(12.dp))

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

                    // Bottom gradient fade into background above navigation bar
                    Box(
                        modifier = Modifier
                            .align(Alignment.BottomCenter)
                            .fillMaxWidth()
                            .height(84.dp)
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
            containerColor = colors.surfaceContainerLow,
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
                    .fillMaxHeight(0.76f)
                    .padding(horizontal = theme.spacing.sheetHorizontal),
            ) {
                Text(
                    text = if (style == DesignStyle.NOTHING_OS) "SEARCH TIMETABLE" else "Search Timetable",
                    style = MaterialTheme.typography.titleLarge.copy(
                        fontFamily = theme.typography.displayFont,
                        fontWeight = FontWeight.Bold,
                    ),
                    color = colors.onSurface,
                )
                Spacer(Modifier.height(10.dp))
                OutlinedTextField(
                    value = query,
                    onValueChange = { query = it },
                    placeholder = { Text("Course, faculty, slot, room...") },
                    leadingIcon = { Icon(Icons.Rounded.Search, contentDescription = null) },
                    singleLine = true,
                    shape = RoundedCornerShape(16.dp),
                    modifier = Modifier.fillMaxWidth(),
                )
                Spacer(Modifier.height(12.dp))
                LazyColumn(
                    verticalArrangement = Arrangement.spacedBy(8.dp),
                    contentPadding = PaddingValues(bottom = theme.spacing.sheetBottom),
                ) {
                    items(matches) { cls ->
                        val parsed = CourseDisplay.parse(cls.courseName, cls.courseCode, cls.courseType)
                        Surface(
                            onClick = {
                                showSearchSheet = false
                                selectedClassForSheet = cls to matchAttendance(cls, data.attendance)
                            },
                            shape = theme.shapes.group,
                            color = colors.surfaceContainer,
                            border = if (theme.borders.cardWidth > 0.dp) BorderStroke(theme.borders.cardWidth, theme.borders.cardColor) else null,
                            modifier = Modifier.fillMaxWidth().pressableScale(),
                        ) {
                            Row(
                                verticalAlignment = Alignment.CenterVertically,
                                modifier = Modifier.padding(14.dp),
                            ) {
                                Column(modifier = Modifier.weight(1f)) {
                                    Text(
                                        "${cls.day.take(3).uppercase()} · ${cls.startTime}–${cls.endTime}",
                                        style = MaterialTheme.typography.labelSmall.copy(fontFamily = theme.typography.monoFont),
                                        color = if (style == DesignStyle.NOTHING_OS) colors.live else colors.primary,
                                    )
                                    Spacer(Modifier.height(2.dp))
                                    Text(
                                        parsed.name,
                                        style = MaterialTheme.typography.titleSmall.copy(fontWeight = FontWeight.SemiBold),
                                        color = colors.onSurface,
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
                                    Spacer(Modifier.width(10.dp))
                                    Text(
                                        text = room,
                                        style = MaterialTheme.typography.labelSmall.copy(
                                            fontFamily = theme.typography.monoFont,
                                            fontWeight = FontWeight.SemiBold,
                                        ),
                                        color = colors.onSurfaceVariant,
                                    )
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
            containerColor = colors.surfaceContainerLow,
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
    pagerState: PagerState,
    todayIndex: Int,
    weeklyClasses: Map<String, List<TimetableClass>>,
    onSelectDay: (Int) -> Unit,
) {
    val theme = AppTheme.current
    val colors = theme.colors
    val style = theme.style
    val isNothing = style == DesignStyle.NOTHING_OS
    val startOfWeek = remember(todayIndex) { LocalDate.now().minusDays(todayIndex.toLong()) }
    val pillFill = if (isNothing) colors.onSurface else colors.primary
    val pillFg = if (isNothing) colors.surface else colors.onPrimary

    Row(
        modifier = Modifier
            .fillMaxWidth()
            .padding(horizontal = theme.spacing.screenHorizontal)
            .drawBehind {
                val pos = (pagerState.currentPage + pagerState.currentPageOffsetFraction).coerceIn(0f, 6f)
                val colW = size.width / 7f
                val padX = 2.dp.toPx()
                val left = pos * colW + padX
                val pillW = (colW - padX * 2f).coerceAtLeast(1f)
                val radius = if (isNothing) 12.dp.toPx() else 16.dp.toPx()
                drawRoundRect(
                    color = pillFill,
                    topLeft = Offset(left, 0f),
                    size = Size(pillW, size.height),
                    cornerRadius = CornerRadius(radius, radius),
                )
            },
    ) {
        for (i in 0 until 7) {
            val dayName = TimetableClass.dayNames[i]
            val hasClasses = weeklyClasses[dayName].orEmpty().isNotEmpty()
            val date = startOfWeek.plusDays(i.toLong())
            val isToday = i == todayIndex

            val coverage by remember(pagerState, i) {
                derivedStateOf {
                    val pos = pagerState.currentPage + pagerState.currentPageOffsetFraction
                    (1f - abs(pos - i)).coerceIn(0f, 1f)
                }
            }
            val dayColor = lerp(
                if (isToday) (if (isNothing) colors.live else colors.primary) else colors.onSurfaceVariant,
                pillFg,
                coverage,
            )
            val numColor = lerp(
                if (isToday) (if (isNothing) colors.live else colors.primary) else colors.onSurface,
                pillFg,
                coverage,
            )

            Column(
                horizontalAlignment = Alignment.CenterHorizontally,
                verticalArrangement = Arrangement.Center,
                modifier = Modifier
                    .weight(1f)
                    .height(58.dp)
                    .clickable(
                        interactionSource = remember { MutableInteractionSource() },
                        indication = null,
                    ) { onSelectDay(i) }
                    .padding(vertical = 6.dp),
            ) {
                Text(
                    text = if (isNothing) dayName.take(2).uppercase() else dayName.take(3),
                    style = MaterialTheme.typography.labelSmall.copy(
                        fontFamily = theme.typography.monoFont,
                        fontSize = 10.5.sp,
                        letterSpacing = if (isNothing) 0.8.sp else 0.sp,
                        fontWeight = if (coverage > 0.5f || isToday) FontWeight.Bold else FontWeight.Medium,
                    ),
                    color = dayColor,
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
                    color = numColor,
                    maxLines = 1,
                )
                Spacer(Modifier.height(3.dp))
                Box(modifier = Modifier.height(4.dp), contentAlignment = Alignment.Center) {
                    if (isToday || hasClasses) {
                        val dotColor = when {
                            coverage > 0.5f -> pillFg
                            isToday && isNothing -> colors.live
                            isToday -> colors.primary
                            else -> colors.onSurfaceVariant.copy(alpha = 0.4f)
                        }
                        Box(
                            modifier = Modifier
                                .size(if (isToday) 4.dp else 3.dp)
                                .clip(CircleShape)
                                .background(dotColor),
                        )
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

    val isLive = glance is GlanceState.InClass
    val isActiveState = isLive || glance is GlanceState.BeforeFirstClass || glance is GlanceState.Break

    val bg = when {
        isNothing -> colors.surface
        isOneUi -> colors.surfaceContainer
        isLive || glance is GlanceState.BeforeFirstClass -> colors.glanceContainer
        else -> colors.surfaceContainer
    }
    val fg = when {
        isNothing || isOneUi -> colors.onSurface
        isLive || glance is GlanceState.BeforeFirstClass -> colors.onGlanceContainer
        else -> colors.onSurface
    }
    val accent = when {
        isNothing && isLive -> colors.live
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

    val cardBorder = when {
        isNothing && isLive -> BorderStroke(1.dp, colors.live)
        isNothing -> BorderStroke(1.dp, colors.outlineVariant)
        !theme.isDark -> BorderStroke(0.75.dp, colors.outlineVariant.copy(alpha = 0.45f))
        else -> null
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
        enabled = isActiveState,
        shape = theme.shapes.card,
        color = bg,
        border = cardBorder,
        modifier = Modifier
            .fillMaxWidth()
            .semantics(mergeDescendants = true) {
                contentDescription = talkBackText
                liveRegion = LiveRegionMode.Polite
            },
    ) {
        Box(modifier = Modifier.fillMaxWidth()) {
            if (isNothing && isActiveState) {
                NothingCornerDots(
                    dotColor = colors.onSurface.copy(alpha = 0.08f),
                    modifier = Modifier.matchParentSize(),
                )
            }
            if (isOneUi && isLive) {
                Box(
                    modifier = Modifier
                        .align(Alignment.CenterStart)
                        .width(3.dp)
                        .height(44.dp)
                        .clip(RoundedCornerShape(50))
                        .background(colors.primary),
                )
            }

            AnimatedContent(
                targetState = stateKey,
                transitionSpec = {
                    val dur = theme.motion.duration(200)
                    (fadeIn(tween(dur)) togetherWith fadeOut(tween(dur)))
                        .using(SizeTransform(clip = false))
                },
                label = "glanceState",
            ) { _ ->
                Column(
                    modifier = Modifier.padding(
                        horizontal = if (isOneUi && isLive) 20.dp else theme.spacing.cardPadding,
                        vertical = 15.dp,
                    ),
                    verticalArrangement = Arrangement.spacedBy(8.dp),
                ) {
                    when (glance) {
                        is GlanceState.InClass -> {
                            GlanceHeaderRow(
                                label = if (isNothing) "// LIVE NOW" else "LIVE NOW",
                                labelColor = if (isNothing) colors.live else accent,
                                showPulseDot = true,
                                trailingMeta = listOfNotNull(
                                    glance.current.room.takeIf { it.isNotEmpty() },
                                    "${glance.current.startTime}–${glance.current.endTime}",
                                ).joinToString("  ·  "),
                                metaColor = fg.copy(alpha = 0.72f),
                            )
                            Row(verticalAlignment = Alignment.CenterVertically) {
                                Text(
                                    text = glance.current.name,
                                    style = MaterialTheme.typography.titleMedium.copy(fontWeight = FontWeight.Bold),
                                    color = fg,
                                    maxLines = 2,
                                    overflow = TextOverflow.Ellipsis,
                                    modifier = Modifier.weight(1f),
                                )
                                Spacer(Modifier.width(12.dp))
                                Text(
                                    text = formatCountdown(glance.secondsRemaining),
                                    style = MaterialTheme.typography.titleMedium.copy(
                                        fontFamily = theme.typography.displayFont,
                                        fontWeight = FontWeight.ExtraBold,
                                        fontFeatureSettings = "tnum",
                                    ),
                                    color = fg,
                                    maxLines = 1,
                                )
                            }
                            PulseLine(
                                progress = glance.progress,
                                stateKey = stateKey,
                                elapsedColor = accent,
                                remainingColor = fg.copy(alpha = 0.18f),
                            )
                        }
                        is GlanceState.Break -> {
                            GlanceHeaderRow(
                                label = if (isNothing) "// FREE BREAK" else "Free until ${glance.next.startTime}",
                                labelColor = accent,
                                showPulseDot = false,
                                trailingMeta = glance.next.room,
                                metaColor = fg.copy(alpha = 0.72f),
                            )
                            Row(verticalAlignment = Alignment.CenterVertically) {
                                Text(
                                    text = "Up next: ${glance.next.name}",
                                    style = MaterialTheme.typography.titleMedium.copy(fontWeight = FontWeight.SemiBold),
                                    color = fg,
                                    maxLines = 2,
                                    overflow = TextOverflow.Ellipsis,
                                    modifier = Modifier.weight(1f),
                                )
                                Spacer(Modifier.width(12.dp))
                                Text(
                                    text = formatCountdown(glance.secondsRemaining),
                                    style = MaterialTheme.typography.titleMedium.copy(
                                        fontFamily = theme.typography.displayFont,
                                        fontWeight = FontWeight.Bold,
                                        fontFeatureSettings = "tnum",
                                    ),
                                    color = accent,
                                    maxLines = 1,
                                )
                            }
                            PulseLine(
                                progress = glance.progress,
                                stateKey = stateKey,
                                elapsedColor = accent,
                                remainingColor = fg.copy(alpha = 0.18f),
                            )
                        }
                        is GlanceState.BeforeFirstClass -> {
                            GlanceHeaderRow(
                                label = when {
                                    isNothing && isToday -> "// NEXT UP"
                                    isToday -> "First class"
                                    else -> "First on ${glance.next.primaryPeriod.day.take(3)}"
                                },
                                labelColor = fg.copy(alpha = 0.74f),
                                showPulseDot = false,
                                trailingMeta = listOfNotNull(
                                    glance.next.room.takeIf { it.isNotEmpty() },
                                    glance.next.startTime,
                                ).joinToString("  ·  "),
                                metaColor = fg.copy(alpha = 0.72f),
                            )
                            Row(verticalAlignment = Alignment.CenterVertically) {
                                Text(
                                    text = glance.next.name,
                                    style = MaterialTheme.typography.titleMedium.copy(fontWeight = FontWeight.Bold),
                                    color = fg,
                                    maxLines = 2,
                                    overflow = TextOverflow.Ellipsis,
                                    modifier = Modifier.weight(1f),
                                )
                                if (isToday) {
                                    Spacer(Modifier.width(12.dp))
                                    Text(
                                        text = formatCountdown(glance.secondsUntil),
                                        style = MaterialTheme.typography.titleMedium.copy(
                                            fontFamily = theme.typography.displayFont,
                                            fontWeight = FontWeight.ExtraBold,
                                            fontFeatureSettings = "tnum",
                                        ),
                                        color = fg,
                                        maxLines = 1,
                                    )
                                }
                            }
                        }
                        is GlanceState.DayFinished -> {
                            GlanceHeaderRow(
                                label = if (isNothing) "// COMPLETED" else "Completed",
                                labelColor = colors.onSurfaceVariant,
                                showPulseDot = false,
                                trailingMeta = if (glance.nextDayLabel != null && glance.nextClassTime != null) {
                                    "Next ${glance.nextDayLabel} ${glance.nextClassTime}"
                                } else "",
                                metaColor = colors.onSurfaceVariant,
                            )
                            Text(
                                text = "Done for today · ${glance.completedCount} classes",
                                style = MaterialTheme.typography.titleMedium.copy(fontWeight = FontWeight.SemiBold),
                                color = fg,
                            )
                        }
                        is GlanceState.NoClasses -> {
                            GlanceHeaderRow(
                                label = if (isNothing) "// OPEN DAY" else "Open Day",
                                labelColor = colors.onSurfaceVariant,
                                showPulseDot = false,
                                trailingMeta = if (glance.nextDayLabel != null && glance.nextClassTime != null) {
                                    "Next ${glance.nextDayLabel} ${glance.nextClassTime}"
                                } else "",
                                metaColor = colors.onSurfaceVariant,
                            )
                            Text(
                                text = "No classes on ${glance.dayName}",
                                style = MaterialTheme.typography.titleMedium.copy(fontWeight = FontWeight.SemiBold),
                                color = fg,
                            )
                        }
                        is GlanceState.Holiday -> {
                            GlanceHeaderRow(
                                label = if (isNothing) "// HOLIDAY" else "Holiday",
                                labelColor = colors.primary,
                                showPulseDot = false,
                                trailingMeta = "",
                                metaColor = colors.onSurfaceVariant,
                            )
                            Text(
                                text = glance.title,
                                style = MaterialTheme.typography.titleMedium.copy(fontWeight = FontWeight.Bold),
                                color = fg,
                                maxLines = 2,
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
private fun GlanceHeaderRow(
    label: String,
    labelColor: Color,
    showPulseDot: Boolean,
    trailingMeta: String,
    metaColor: Color,
) {
    val theme = AppTheme.current
    Row(
        verticalAlignment = Alignment.CenterVertically,
        modifier = Modifier.fillMaxWidth(),
    ) {
        if (showPulseDot) {
            Box(
                modifier = Modifier
                    .size(6.dp)
                    .clip(CircleShape)
                    .background(labelColor),
            )
            Spacer(Modifier.width(6.dp))
        }
        Text(
            text = label,
            style = MaterialTheme.typography.labelSmall.copy(
                fontFamily = theme.typography.monoFont,
                letterSpacing = if (theme.style == DesignStyle.NOTHING_OS) theme.typography.overlineTracking else 0.3.sp,
                fontWeight = FontWeight.Bold,
            ),
            color = labelColor,
            maxLines = 1,
            modifier = Modifier.weight(1f),
        )
        if (trailingMeta.isNotBlank()) {
            Spacer(Modifier.width(8.dp))
            Text(
                text = trailingMeta,
                style = MaterialTheme.typography.labelSmall.copy(
                    fontFamily = theme.typography.monoFont,
                    fontFeatureSettings = "tnum",
                ),
                color = metaColor,
                maxLines = 1,
            )
        }
    }
}

@Composable
private fun NothingCornerDots(dotColor: Color, modifier: Modifier = Modifier) {
    Canvas(modifier = modifier) {
        val step = 10.dp.toPx()
        val r = 1.2.dp.toPx()
        var y = 10.dp.toPx()
        while (y < size.height * 0.55f) {
            var x = size.width * 0.72f
            while (x < size.width - 10.dp.toPx()) {
                drawCircle(color = dotColor, radius = r, center = Offset(x, y))
                x += step
            }
            y += step
        }
    }
}

@Composable
fun PulseLine(
    progress: Float,
    stateKey: String,
    elapsedColor: Color,
    remainingColor: Color,
    modifier: Modifier = Modifier,
) {
    val theme = AppTheme.current
    val clamped = progress.coerceIn(0f, 1f)
    val animProgress = remember(stateKey) { Animatable(if (theme.motion.reducedMotion) clamped else 0f) }
    LaunchedEffect(clamped, theme.motion.reducedMotion) {
        if (theme.motion.reducedMotion) animProgress.snapTo(clamped)
        else animProgress.animateTo(clamped, tween(durationMillis = 280, easing = FastOutSlowInEasing))
    }

    Canvas(
        modifier = modifier
            .fillMaxWidth()
            .height(6.dp)
            .graphicsLayer { },
    ) {
        val cy = size.height / 2f
        val h = 3.5.dp.toPx()
        drawLine(
            color = remainingColor,
            start = Offset(0f, cy),
            end = Offset(size.width, cy),
            strokeWidth = h,
            cap = StrokeCap.Round,
        )
        val endX = size.width * animProgress.value
        if (endX > 0f) {
            drawLine(
                color = elapsedColor,
                start = Offset(0f, cy),
                end = Offset(endX, cy),
                strokeWidth = h,
                cap = StrokeCap.Round,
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

    val nowMarkerPx = remember(model, density) {
        val marker = model.nowMarker ?: return@remember null
        var dpAcc = 32f
        for (i in 0 until marker.itemIndex.coerceAtMost(model.items.size)) {
            dpAcc += when (val it = model.items[i]) {
                is ClassBlock -> 82f
                is GapBlock -> if (it.compressed) COMPACT_GAP_HEIGHT.value else BREAK_ROW_HEIGHT.value
            }
        }
        with(density) { dpAcc.dp.toPx() }.toInt()
    }

    LaunchedEffect(isToday, model.nowMarker != null) {
        if (isToday && nowMarkerPx != null && nowMarkerPx > 0) {
            scrollState.animateScrollTo(
                (nowMarkerPx - 100).coerceAtLeast(0),
                animationSpec = spring(dampingRatio = 0.85f, stiffness = 400f),
            )
        }
    }

    val showNowChip by remember(scrollState, nowMarkerPx) {
        derivedStateOf {
            isToday && nowMarkerPx != null && abs(scrollState.value - nowMarkerPx) > 260
        }
    }

    Box(modifier = Modifier.fillMaxSize()) {
        if (model.items.isEmpty()) {
            Box(
                modifier = Modifier
                    .fillMaxSize()
                    .verticalScroll(scrollState)
                    .padding(horizontal = theme.spacing.screenHorizontal, vertical = 16.dp),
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
                        start = theme.spacing.screenHorizontal,
                        end = theme.spacing.screenHorizontal,
                        top = 2.dp,
                        bottom = navBottom + 20.dp,
                    ),
            ) {
                // Clean section label row aligned with cards
                Row(
                    verticalAlignment = Alignment.CenterVertically,
                    modifier = Modifier
                        .fillMaxWidth()
                        .padding(bottom = 10.dp),
                ) {
                    AppSectionLabel(
                        text = "$dayName · ${model.classCount} ${if (model.classCount == 1) "class" else "classes"}",
                        modifier = Modifier.weight(1f),
                    )
                    if (model.dayStartTime != null && model.dayEndTime != null) {
                        Text(
                            text = "${model.dayStartTime} – ${model.dayEndTime}",
                            style = MaterialTheme.typography.labelSmall.copy(
                                fontFamily = theme.typography.monoFont,
                                fontFeatureSettings = "tnum",
                            ),
                            color = colors.onSurfaceVariant,
                        )
                    }
                }

                model.items.forEachIndexed { idx, item ->
                    val markerHere = model.nowMarker?.takeIf { it.itemIndex == idx }
                    val isAboveNow = model.nowMarker != null && idx < model.nowMarker.itemIndex
                    val showTop = idx > 0
                    val showBottom = idx < model.items.lastIndex

                    when (item) {
                        is ClassBlock -> {
                            TimelineClassRow(
                                block = item,
                                attendance = matchAttendance(item.primaryPeriod, attendance),
                                showTopLine = showTop,
                                showBottomLine = showBottom,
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
                .padding(top = 4.dp, end = theme.spacing.screenHorizontal),
        ) {
            Surface(
                onClick = {
                    nowMarkerPx?.let { target ->
                        scope.launch {
                            scrollState.animateScrollTo(
                                (target - 100).coerceAtLeast(0),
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
    val cardAlpha = if (block.status == BlockStatus.DONE) 0.5f else 1f
    val clipboard = LocalClipboardManager.current
    val haptics = LocalHapticFeedback.current
    var menuExpanded by remember { mutableStateOf(false) }

    val activeNodeColor = if (isNothing) colors.live else colors.primary
    val cardShape = when (style) {
        DesignStyle.NOTHING_OS -> RoundedCornerShape(14.dp)
        DesignStyle.ONE_UI -> RoundedCornerShape(20.dp)
        DesignStyle.MATERIAL3 -> RoundedCornerShape(20.dp)
    }

    val cardBg = if (isNothing) colors.surface else colors.surfaceContainer
    val cardBorder = when {
        isNothing && block.status == BlockStatus.LIVE -> BorderStroke(1.dp, colors.live)
        isNothing && block.status == BlockStatus.NEXT -> BorderStroke(1.dp, colors.onSurface)
        isNothing -> BorderStroke(1.dp, colors.outlineVariant)
        block.status == BlockStatus.LIVE -> BorderStroke(1.dp, colors.primary.copy(alpha = 0.45f))
        !theme.isDark -> BorderStroke(0.75.dp, colors.outlineVariant.copy(alpha = 0.45f))
        else -> null
    }

    Row(
        modifier = Modifier
            .fillMaxWidth()
            .height(IntrinsicSize.Min)
            .semantics(mergeDescendants = true) {
                contentDescription = block.accessibilitySentence()
            },
    ) {
        // Time column anchored cleanly to Row 1 top baseline
        Column(
            horizontalAlignment = Alignment.Start,
            modifier = Modifier
                .width(TIMETABLE_TIME_WIDTH)
                .padding(top = 14.dp)
                .alpha(cardAlpha),
        ) {
            Text(
                text = block.startTime,
                style = MaterialTheme.typography.labelMedium.copy(
                    fontWeight = FontWeight.SemiBold,
                    fontFamily = theme.typography.monoFont,
                    fontFeatureSettings = "tnum",
                ),
                color = colors.onSurface,
                maxLines = 1,
            )
            Spacer(Modifier.height(2.dp))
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

        // Rail with node centered on Title/StartTime baseline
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

        // Uniform minimalist class card
        Box(
            modifier = Modifier
                .weight(1f)
                .padding(bottom = 8.dp),
        ) {
            val liveProgress = nowMarker?.fraction ?: 0f
            Surface(
                shape = cardShape,
                color = cardBg,
                border = cardBorder,
                modifier = Modifier
                    .fillMaxWidth()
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
                                val tint = if (isNothing) {
                                    colors.onSurface.copy(alpha = 0.08f)
                                } else {
                                    colors.primary.copy(alpha = 0.11f)
                                }
                                drawRect(color = tint, size = Size(fillW, size.height))
                            }
                        },
                ) {
                    Column(
                        modifier = Modifier
                            .fillMaxWidth()
                            .padding(horizontal = 16.dp, vertical = 14.dp),
                    ) {
                        Row(
                            verticalAlignment = Alignment.Top,
                            modifier = Modifier.fillMaxWidth(),
                        ) {
                            Text(
                                text = block.name,
                                style = MaterialTheme.typography.titleSmall.copy(
                                    fontWeight = FontWeight.SemiBold,
                                    letterSpacing = 0.sp,
                                ),
                                color = colors.onSurface,
                                maxLines = 2,
                                overflow = TextOverflow.Ellipsis,
                                modifier = Modifier.weight(1f),
                            )
                            if (block.room.isNotEmpty()) {
                                Spacer(Modifier.width(10.dp))
                                Text(
                                    text = block.room,
                                    style = MaterialTheme.typography.labelSmall.copy(
                                        fontWeight = FontWeight.SemiBold,
                                        fontFamily = theme.typography.monoFont,
                                        fontFeatureSettings = "tnum",
                                    ),
                                    color = if (block.status == BlockStatus.LIVE) activeNodeColor else colors.onSurfaceVariant,
                                    maxLines = 1,
                                )
                            }
                        }

                        Spacer(Modifier.height(4.dp))

                        Row(
                            verticalAlignment = Alignment.CenterVertically,
                            modifier = Modifier.fillMaxWidth(),
                        ) {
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
                                modifier = Modifier.weight(1f),
                            )
                            when (block.status) {
                                BlockStatus.LIVE -> {
                                    Text(
                                        text = if (isNothing) "LIVE" else "In progress",
                                        style = MaterialTheme.typography.labelSmall.copy(
                                            fontWeight = FontWeight.Bold,
                                            fontFamily = theme.typography.monoFont,
                                        ),
                                        color = activeNodeColor,
                                    )
                                }
                                BlockStatus.NEXT -> {
                                    Text(
                                        text = if (isNothing) "UP NEXT" else "Next",
                                        style = MaterialTheme.typography.labelSmall.copy(
                                            fontWeight = FontWeight.Bold,
                                            fontFamily = theme.typography.monoFont,
                                        ),
                                        color = activeNodeColor,
                                    )
                                }
                                else -> {
                                    if (attendance != null && attendance.totalClasses > 0) {
                                        val pctColor = when {
                                            attendance.attendancePercentage < 75.0 -> colors.danger
                                            attendance.attendancePercentage < 80.0 -> colors.caution
                                            else -> colors.onSurfaceVariant
                                        }
                                        Text(
                                            text = "${attendance.attendancePercentage.roundToInt()}%",
                                            style = MaterialTheme.typography.labelSmall.copy(
                                                fontFamily = theme.typography.monoFont,
                                                fontWeight = FontWeight.SemiBold,
                                                fontFeatureSettings = "tnum",
                                            ),
                                            color = pctColor,
                                        )
                                    }
                                }
                            }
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
}

@Composable
private fun CompressedGapRow(
    railFilled: Boolean,
    nowMarker: NowMarker?,
) {
    val theme = AppTheme.current
    val colors = theme.colors
    val accent = if (theme.style == DesignStyle.NOTHING_OS) colors.live else colors.primary

    Row(
        modifier = Modifier
            .fillMaxWidth()
            .height(COMPACT_GAP_HEIGHT),
    ) {
        Spacer(Modifier.width(TIMETABLE_TIME_WIDTH))
        Canvas(
            modifier = Modifier
                .width(TIMETABLE_RAIL_WIDTH)
                .fillMaxHeight(),
        ) {
            val cx = size.width / 2f
            drawLine(
                color = if (railFilled || nowMarker != null) accent else colors.outlineVariant.copy(alpha = 0.55f),
                start = Offset(cx, -2.dp.toPx()),
                end = Offset(cx, size.height + 2.dp.toPx()),
                strokeWidth = 2.dp.toPx(),
            )
        }
        Spacer(Modifier.weight(1f))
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

    Row(
        verticalAlignment = Alignment.CenterVertically,
        modifier = Modifier
            .fillMaxWidth()
            .height(BREAK_ROW_HEIGHT),
    ) {
        Spacer(Modifier.width(TIMETABLE_TIME_WIDTH))
        Box(
            contentAlignment = Alignment.Center,
            modifier = Modifier
                .width(TIMETABLE_RAIL_WIDTH)
                .fillMaxHeight(),
        ) {
            Canvas(modifier = Modifier.fillMaxSize()) {
                val cx = size.width / 2f
                val dash = PathEffect.dashPathEffect(floatArrayOf(5f, 5f))
                if (nowMarker != null) {
                    val cy = size.height / 2f
                    drawLine(
                        color = accent,
                        start = Offset(cx, -2.dp.toPx()),
                        end = Offset(cx, cy),
                        strokeWidth = 2.dp.toPx(),
                    )
                    drawLine(
                        color = colors.outlineVariant.copy(alpha = 0.55f),
                        start = Offset(cx, cy),
                        end = Offset(cx, size.height + 2.dp.toPx()),
                        strokeWidth = 2.dp.toPx(),
                        pathEffect = dash,
                    )
                } else {
                    drawLine(
                        color = if (railFilled) accent else colors.outlineVariant.copy(alpha = 0.55f),
                        start = Offset(cx, -2.dp.toPx()),
                        end = Offset(cx, size.height + 2.dp.toPx()),
                        strokeWidth = 2.dp.toPx(),
                        pathEffect = if (railFilled) null else dash,
                    )
                }
            }
            Box(
                contentAlignment = Alignment.Center,
                modifier = Modifier
                    .size(16.dp)
                    .clip(CircleShape)
                    .background(colors.background),
            ) {
                Icon(
                    imageVector = Icons.Rounded.Coffee,
                    contentDescription = null,
                    tint = if (nowMarker != null) accent else colors.onSurfaceVariant,
                    modifier = Modifier.size(12.dp),
                )
            }
        }
        Spacer(Modifier.width(4.dp))
        Text(
            text = if (nowMarker != null) {
                "${nowMarker.timeLabel} · ${gap.label}"
            } else {
                "Free until ${gap.endTime} · ${gap.label.removePrefix("Free · ")}"
            },
            style = MaterialTheme.typography.labelSmall.copy(
                fontFamily = theme.typography.monoFont,
                fontWeight = if (nowMarker != null) FontWeight.SemiBold else FontWeight.Normal,
                fontFeatureSettings = "tnum",
            ),
            color = if (nowMarker != null) accent else colors.onSurfaceVariant,
            maxLines = 1,
            overflow = TextOverflow.Ellipsis,
        )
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
        val cy = NODE_CENTER_Y.toPx().coerceAtMost(size.height / 2f)
        val overlap = 3.dp.toPx()

        if (showTopLine) {
            drawLine(
                color = if (topFilled) progressColor else neutralColor,
                start = Offset(cx, -overlap),
                end = Offset(cx, cy - 6.dp.toPx()),
                strokeWidth = 2.dp.toPx(),
                cap = StrokeCap.Round,
            )
        }
        if (showBottomLine) {
            drawLine(
                color = if (bottomFilled) progressColor else neutralColor,
                start = Offset(cx, cy + 6.dp.toPx()),
                end = Offset(cx, size.height + overlap),
                strokeWidth = 2.dp.toPx(),
                cap = StrokeCap.Round,
            )
        }

        when (status) {
            BlockStatus.DONE -> {
                drawCircle(color = progressColor, radius = 4.dp.toPx(), center = Offset(cx, cy))
            }
            BlockStatus.LIVE -> {
                if (!reducedMotion) {
                    drawCircle(
                        color = progressColor.copy(alpha = (1f - pulse) * 0.35f),
                        radius = (5.5.dp + 6.dp * pulse).toPx(),
                        center = Offset(cx, cy),
                    )
                }
                drawCircle(color = progressColor, radius = 5.5.dp.toPx(), center = Offset(cx, cy))
                drawCircle(color = surfaceColor, radius = 2.dp.toPx(), center = Offset(cx, cy))
            }
            BlockStatus.NEXT -> {
                drawCircle(color = surfaceColor, radius = 5.dp.toPx(), center = Offset(cx, cy))
                drawCircle(
                    color = progressColor,
                    radius = 5.dp.toPx(),
                    center = Offset(cx, cy),
                    style = Stroke(width = 2.dp.toPx()),
                )
            }
            BlockStatus.UPCOMING -> {
                drawCircle(color = surfaceColor, radius = 4.dp.toPx(), center = Offset(cx, cy))
                drawCircle(
                    color = neutralColor,
                    radius = 4.dp.toPx(),
                    center = Offset(cx, cy),
                    style = Stroke(width = 1.6.dp.toPx()),
                )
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
            .padding(horizontal = theme.spacing.sheetHorizontal)
            .padding(bottom = theme.spacing.sheetBottom),
        verticalArrangement = Arrangement.spacedBy(12.dp),
    ) {
        Text(
            text = if (isNothing) "// ${parsed.code} · ${parsed.kindLabel.uppercase()}" else "${parsed.code} · ${parsed.kindLabel}",
            style = MaterialTheme.typography.labelSmall.copy(
                fontFamily = theme.typography.monoFont,
                letterSpacing = theme.typography.overlineTracking,
                fontWeight = FontWeight.Bold,
            ),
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

        val facClean = CourseDisplay.formatFacultySchool(cls.faculty)
        val detailPairs = listOfNotNull(
            "Time" to "${cls.startTime} – ${cls.endTime}",
            "Venue" to room.ifEmpty { "TBA" },
            facClean.takeIf { it.isNotEmpty() }?.let { "Faculty" to it },
            cls.slot.takeIf { it.isNotEmpty() }?.let { "Slot" to it },
        )
        AppInsetGroup {
            detailPairs.forEachIndexed { idx, (label, value) ->
                Row(
                    verticalAlignment = Alignment.CenterVertically,
                    modifier = Modifier
                        .fillMaxWidth()
                        .padding(horizontal = 16.dp, vertical = 12.dp),
                ) {
                    Text(
                        text = label,
                        style = MaterialTheme.typography.labelMedium,
                        color = colors.onSurfaceVariant,
                        modifier = Modifier.width(68.dp),
                    )
                    Text(
                        text = value,
                        style = MaterialTheme.typography.bodyMedium.copy(fontWeight = FontWeight.Medium),
                        color = colors.onSurface,
                        modifier = Modifier.weight(1f),
                    )
                }
                if (idx < detailPairs.lastIndex) {
                    AppInsetDivider(insetStart = 16.dp, modifier = Modifier.padding(end = 16.dp))
                }
            }
        }

        if (attendance != null) {
            if (attendance.totalClasses <= 0) {
                Surface(
                    shape = theme.shapes.group,
                    color = colors.surfaceContainer,
                    border = if (theme.borders.cardWidth > 0.dp) BorderStroke(theme.borders.cardWidth, theme.borders.cardColor) else null,
                    modifier = Modifier.fillMaxWidth(),
                ) {
                    Text(
                        text = "No classes conducted yet",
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
                    shape = theme.shapes.group,
                    color = if (isNothing) Color.Transparent else attBg,
                    border = if (isNothing) BorderStroke(1.dp, attColor) else null,
                    modifier = Modifier.fillMaxWidth(),
                ) {
                    Row(verticalAlignment = Alignment.CenterVertically, modifier = Modifier.padding(14.dp)) {
                        StatRing(
                            progress = (attendance.attendancePercentage / 100.0).toFloat(),
                            color = attColor,
                            trackColor = colors.surface.copy(alpha = 0.35f),
                            size = 34.dp,
                            strokeWidth = 3.2.dp,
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
                colors = ButtonDefaults.buttonColors(
                    containerColor = if (isNothing) colors.onSurface else colors.primary,
                    contentColor = if (isNothing) colors.surface else colors.onPrimary,
                ),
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
