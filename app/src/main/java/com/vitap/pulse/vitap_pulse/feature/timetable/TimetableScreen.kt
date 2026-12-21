package com.vitap.pulse.vitap_pulse.feature.timetable

import android.widget.Toast
import androidx.compose.animation.AnimatedContent
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.togetherWith
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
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
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.platform.LocalClipboardManager
import androidx.compose.ui.platform.LocalContext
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
import com.vitap.pulse.vitap_pulse.ui.theme.LocalSemanticColors
import com.vitap.pulse.vitap_pulse.ui.theme.courseAccentColor
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch
import java.time.LocalDate
import java.time.LocalTime
import java.time.format.DateTimeFormatter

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
                        modifier = Modifier.size(40.dp).pressableScale(0.92f),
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
                Box(Modifier.fillMaxSize(), contentAlignment = Alignment.Center) {
                    CircularProgressIndicator()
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
                val selectedDayName = TimetableClass.dayNames[selectedDayIndex]
                val selectedClasses = (weekly[selectedDayName] ?: emptyList()).sortedBy { it.startMinutes }

                DayStrip(
                    selectedDayIndex = selectedDayIndex,
                    todayIndex = todayIndex,
                    weeklyClasses = weekly,
                    onSelectDay = { idx -> scope.launch { pagerState.animateScrollToPage(idx) } },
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
                        style = MaterialTheme.typography.labelMedium.copy(letterSpacing = 1.sp),
                        color = MaterialTheme.colorScheme.onSurfaceVariant,
                        modifier = Modifier.weight(1f),
                    )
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
                        val isTodayTab = pageIdx == todayIndex
                        val nowMin = nowMinute.hour * 60 + nowMinute.minute

                        LazyColumn(
                            contentPadding = PaddingValues(
                                start = 20.dp,
                                end = 20.dp,
                                top = 4.dp,
                                bottom = 110.dp,
                            ),
                            verticalArrangement = Arrangement.spacedBy(10.dp),
                            modifier = Modifier.fillMaxSize(),
                        ) {
                            if (isTodayTab) {
                                item(key = "hero") {
                                    TimetableHeroCard(
                                        todayClasses = dayClasses,
                                        weeklyClasses = weekly,
                                        onTapTarget = { target ->
                                            selectedClassForSheet = target to matchAttendance(target, attendance)
                                        },
                                    )
                                }
                            }

                            if (dayClasses.isEmpty()) {
                                item(key = "empty") {
                                    EmptyStateCard(
                                        icon = Icons.Rounded.EventAvailable,
                                        title = "No classes on $dayName",
                                        description = "Enjoy your free day or review upcoming coursework.",
                                    )
                                }
                            } else {
                                var nextClassIdx = -1
                                if (isTodayTab) {
                                    for (i in dayClasses.indices) {
                                        val c = dayClasses[i]
                                        if (!c.isOngoingAt(nowMinute, dayName) && nowMin < c.startMinutes) {
                                            nextClassIdx = i
                                            break
                                        }
                                    }
                                }
                                itemsIndexed(
                                    items = dayClasses,
                                    key = { idx, item -> "${dayName}_${item.courseCode}_${item.slot}_$idx" },
                                ) { idx, item ->
                                    val isOngoing = isTodayTab && item.isOngoingAt(nowMinute, dayName)
                                    val isUpNext = idx == nextClassIdx
                                    val nextClass = dayClasses.getOrNull(idx + 1)
                                    val gapMins = if (nextClass != null) nextClass.startMinutes - item.endMinutes else 0
                                    val showGap = gapMins >= 15
                                    val isInGapNow = isTodayTab && showGap && nowMin in item.endMinutes until nextClass!!.startMinutes

                                    TimetableClassCard(
                                        item = item,
                                        isOngoing = isOngoing,
                                        isUpNext = isUpNext,
                                        isDark = isDark,
                                        modifier = Modifier.animateItem().pressableScale(),
                                        onClick = {
                                            selectedClassForSheet = item to matchAttendance(item, attendance)
                                        },
                                    )

                                    if (showGap && !isInGapNow && nextClass != null) {
                                        Row(
                                            horizontalArrangement = Arrangement.Center,
                                            verticalAlignment = Alignment.CenterVertically,
                                            modifier = Modifier
                                                .fillMaxWidth()
                                                .padding(vertical = 4.dp),
                                        ) {
                                            Icon(
                                                Icons.Rounded.Schedule,
                                                contentDescription = null,
                                                modifier = Modifier.size(14.dp),
                                                tint = MaterialTheme.colorScheme.onSurfaceVariant,
                                            )
                                            Spacer(Modifier.width(6.dp))
                                            Text(
                                                text = "Free until ${nextClass.startTime} · ${formatDurationMins(gapMins)}",
                                                style = MaterialTheme.typography.labelMedium,
                                                color = MaterialTheme.colorScheme.onSurfaceVariant,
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
                            modifier = Modifier.fillMaxWidth(),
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
        shape = RoundedCornerShape(22.dp),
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

                Column(
                    horizontalAlignment = Alignment.CenterHorizontally,
                    modifier = Modifier
                        .weight(1f)
                        .clip(RoundedCornerShape(16.dp))
                        .background(
                            when {
                                isSelected -> colors.primaryContainer
                                isToday -> colors.surfaceContainerHigh
                                else -> colors.surfaceContainer
                            },
                        )
                        .clickable { onSelectDay(i) }
                        .padding(vertical = 8.dp),
                ) {
                    Text(
                        text = dayName.take(3),
                        style = MaterialTheme.typography.labelSmall,
                        color = if (isSelected) colors.onPrimaryContainer else colors.onSurfaceVariant,
                    )
                    Spacer(Modifier.height(2.dp))
                    Text(
                        text = date.dayOfMonth.toString(),
                        style = MaterialTheme.typography.titleSmall.copy(fontWeight = FontWeight.Bold),
                        color = if (isSelected) colors.onPrimaryContainer else colors.onSurface,
                    )
                    Spacer(Modifier.height(4.dp))
                    Row(
                        horizontalArrangement = Arrangement.spacedBy(2.dp),
                        modifier = Modifier.height(5.dp),
                    ) {
                        repeat(dots) {
                            Box(
                                modifier = Modifier
                                    .size(4.dp)
                                    .clip(CircleShape)
                                    .background(if (isSelected) colors.onPrimaryContainer else colors.primary),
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
                    strokeWidth = 2.5.dp.toPx(),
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

    when {
        ongoing != null -> {
            val secLeft = (ongoing.endMinutes * 60 - nowSec).coerceAtLeast(0)
            Surface(
                onClick = { onTapTarget(ongoing) },
                shape = RoundedCornerShape(24.dp),
                color = colors.tertiaryContainer,
                modifier = Modifier.fillMaxWidth().pressableScale(),
            ) {
                Column(modifier = Modifier.heroCookie(colors.tertiary.copy(alpha = 0.12f)).padding(18.dp)) {
                    Row(verticalAlignment = Alignment.CenterVertically) {
                        StatusChip(
                            label = "ONGOING · ${formatSec(secLeft)} left",
                            containerColor = colors.tertiary,
                            contentColor = colors.onTertiary,
                        )
                        Spacer(Modifier.weight(1f))
                        if (ongoing.formattedRoom.isNotEmpty()) {
                            StatusChip(label = ongoing.formattedRoom)
                        }
                    }
                    Spacer(Modifier.height(8.dp))
                    Text(
                        text = ongoing.courseName,
                        style = MaterialTheme.typography.titleMedium.copy(fontWeight = FontWeight.SemiBold),
                        color = colors.onTertiaryContainer,
                        maxLines = 1,
                        overflow = TextOverflow.Ellipsis,
                    )
                    Text(
                        text = "${ongoing.startTime} – ${ongoing.endTime}",
                        style = MaterialTheme.typography.bodySmall,
                        color = colors.onTertiaryContainer.copy(alpha = 0.85f),
                    )
                }
            }
        }
        nextClass != null && completedCount > 0 -> {
            val secUntil = (nextClass.startMinutes * 60 - nowSec).coerceAtLeast(0)
            val totalGapSec = ((nextClass.startMinutes - (lastCompleted?.endMinutes ?: nextClass.startMinutes)) * 60)
                .coerceAtLeast(1)
            val elapsedFrac = if (lastCompleted != null) {
                ((nowSec - lastCompleted.endMinutes * 60).toFloat() / totalGapSec.toFloat()).coerceIn(0f, 1f)
            } else {
                0f
            }
            Surface(
                onClick = { onTapTarget(nextClass) },
                shape = RoundedCornerShape(24.dp),
                color = colors.surfaceContainerHigh,
                modifier = Modifier.fillMaxWidth(),
            ) {
                Column(modifier = Modifier.padding(horizontal = 16.dp, vertical = 14.dp)) {
                    Row(verticalAlignment = Alignment.CenterVertically) {
                        Icon(Icons.Rounded.Schedule, contentDescription = null, tint = colors.primary, modifier = Modifier.size(18.dp))
                        Spacer(Modifier.width(10.dp))
                        Column(modifier = Modifier.weight(1f)) {
                            Text(
                                text = "Free for ${formatSec(secUntil)}",
                                style = MaterialTheme.typography.labelMedium.copy(fontWeight = FontWeight.Bold),
                                color = colors.primary,
                            )
                            Text(
                                text = "${nextClass.courseName} · ${nextClass.startTime}",
                                style = MaterialTheme.typography.titleSmall,
                                color = colors.onSurface,
                                maxLines = 1,
                                overflow = TextOverflow.Ellipsis,
                            )
                        }
                        if (nextClass.formattedRoom.isNotEmpty()) {
                            Spacer(Modifier.width(8.dp))
                            StatusChip(label = nextClass.formattedRoom)
                        }
                    }
                    Spacer(Modifier.height(10.dp))
                    LinearProgressIndicator(
                        progress = { elapsedFrac },
                        modifier = Modifier
                            .fillMaxWidth()
                            .height(4.dp)
                            .clip(RoundedCornerShape(50)),
                    )
                }
            }
        }
        nextClass != null -> {
            val secUntil = (nextClass.startMinutes * 60 - nowSec).coerceAtLeast(0)
            Surface(
                onClick = { onTapTarget(nextClass) },
                shape = RoundedCornerShape(24.dp),
                color = colors.primaryContainer,
                modifier = Modifier.fillMaxWidth().pressableScale(),
            ) {
                Row(
                    verticalAlignment = Alignment.CenterVertically,
                    modifier = Modifier.heroCookie(colors.primary.copy(alpha = 0.12f)).padding(18.dp),
                ) {
                    Column(modifier = Modifier.weight(1f)) {
                        Text(
                            text = "FIRST CLASS IN ${formatSec(secUntil)}",
                            style = MaterialTheme.typography.labelSmall.copy(fontWeight = FontWeight.Bold),
                            color = colors.onPrimaryContainer.copy(alpha = 0.85f),
                        )
                        Spacer(Modifier.height(4.dp))
                        Text(
                            text = nextClass.courseName,
                            style = MaterialTheme.typography.titleMedium,
                            color = colors.onPrimaryContainer,
                            maxLines = 1,
                            overflow = TextOverflow.Ellipsis,
                        )
                        Text(
                            text = "${nextClass.startTime} – ${nextClass.endTime}",
                            style = MaterialTheme.typography.bodySmall,
                            color = colors.onPrimaryContainer.copy(alpha = 0.8f),
                        )
                    }
                    if (nextClass.formattedRoom.isNotEmpty()) {
                        Spacer(Modifier.width(8.dp))
                        StatusChip(
                            label = nextClass.formattedRoom,
                            containerColor = colors.primary,
                            contentColor = colors.onPrimary,
                        )
                    }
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
                shape = RoundedCornerShape(24.dp),
                color = colors.surfaceContainer,
                modifier = Modifier.fillMaxWidth(),
            ) {
                Row(
                    verticalAlignment = Alignment.CenterVertically,
                    modifier = Modifier.padding(16.dp),
                ) {
                    Icon(Icons.Rounded.DoneAll, contentDescription = null, tint = colors.primary)
                    Spacer(Modifier.width(12.dp))
                    Column {
                        Text(
                            text = if (todayClasses.isEmpty()) "No classes today" else "$completedCount of ${todayClasses.size} completed",
                            style = MaterialTheme.typography.titleSmall,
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

@Composable
private fun TimetableClassCard(
    item: TimetableClass,
    isOngoing: Boolean,
    isUpNext: Boolean,
    isDark: Boolean,
    onClick: () -> Unit,
    modifier: Modifier = Modifier,
) {
    val colors = MaterialTheme.colorScheme
    val sem = LocalSemanticColors.current
    val accent = courseAccentColor(item.courseCode, colors, isDark)
    Surface(
        onClick = onClick,
        shape = RoundedCornerShape(22.dp),
        color = if (isOngoing) colors.primaryContainer else colors.surfaceContainer,
        modifier = modifier.fillMaxWidth(),
    ) {
        Row(
            verticalAlignment = Alignment.CenterVertically,
            modifier = Modifier.padding(horizontal = 16.dp, vertical = 14.dp),
        ) {
            Column(modifier = Modifier.width(54.dp)) {
                Text(
                    text = item.startTime,
                    style = MaterialTheme.typography.labelMedium.copy(fontWeight = FontWeight.Bold),
                    color = if (isOngoing) colors.onPrimaryContainer else colors.onSurface,
                )
                Text(
                    text = item.endTime,
                    style = MaterialTheme.typography.labelSmall,
                    color = if (isOngoing) colors.onPrimaryContainer.copy(alpha = 0.75f) else colors.onSurfaceVariant,
                )
            }
            Box(
                modifier = Modifier
                    .size(8.dp)
                    .clip(CircleShape)
                    .background(accent),
            )
            Spacer(Modifier.width(12.dp))
            Column(modifier = Modifier.weight(1f)) {
                Row(
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.spacedBy(6.dp),
                ) {
                    Text(
                        text = item.courseCode,
                        style = MaterialTheme.typography.labelSmall,
                        color = if (isOngoing) colors.onPrimaryContainer.copy(alpha = 0.8f) else colors.onSurfaceVariant,
                    )
                    if (isUpNext) {
                        StatusChip(
                            label = "Up next",
                            containerColor = sem.safeContainer,
                            contentColor = sem.onSafeContainer,
                        )
                    }
                }
                Text(
                    text = item.courseName,
                    style = MaterialTheme.typography.titleSmall.copy(fontWeight = FontWeight.SemiBold),
                    color = if (isOngoing) colors.onPrimaryContainer else colors.onSurface,
                    maxLines = 2,
                    overflow = TextOverflow.Ellipsis,
                )
            }
            if (item.formattedRoom.isNotEmpty()) {
                Spacer(Modifier.width(8.dp))
                StatusChip(
                    label = item.formattedRoom,
                    containerColor = if (isOngoing) colors.primary else colors.surfaceContainerHighest,
                    contentColor = if (isOngoing) colors.onPrimary else colors.onSurfaceVariant,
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

        Surface(
            shape = RoundedCornerShape(18.dp),
            color = colors.surfaceContainerHigh,
            modifier = Modifier.fillMaxWidth(),
        ) {
            Column(
                modifier = Modifier.padding(14.dp),
                verticalArrangement = Arrangement.spacedBy(8.dp),
            ) {
                DetailRow(Icons.Rounded.Schedule, "Time", "${cls.startTime} – ${cls.endTime}")
                if (room.isNotEmpty()) DetailRow(Icons.Rounded.LocationOn, "Venue", room)
                if (cls.faculty.isNotEmpty()) DetailRow(Icons.Rounded.Person, "Faculty", cls.faculty)
                if (cls.slot.isNotEmpty()) DetailRow(Icons.Rounded.GridView, "Slot", cls.slot)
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
                    shape = RoundedCornerShape(18.dp),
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
private fun DetailRow(icon: androidx.compose.ui.graphics.vector.ImageVector, label: String, value: String) {
    Row(verticalAlignment = Alignment.CenterVertically) {
        Icon(icon, contentDescription = null, modifier = Modifier.size(16.dp), tint = MaterialTheme.colorScheme.onSurfaceVariant)
        Spacer(Modifier.width(8.dp))
        Text(text = "$label: ", style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
        Text(text = value, style = MaterialTheme.typography.bodySmall.copy(fontWeight = FontWeight.Medium), color = MaterialTheme.colorScheme.onSurface)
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
