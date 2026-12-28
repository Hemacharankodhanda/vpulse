package com.vitap.pulse.vitap_pulse.feature.timetable

import androidx.compose.animation.AnimatedContent
import androidx.compose.animation.SizeTransform
import androidx.compose.animation.core.FastOutSlowInEasing
import androidx.compose.animation.core.RepeatMode
import androidx.compose.animation.core.animateFloat
import androidx.compose.animation.core.infiniteRepeatable
import androidx.compose.animation.core.rememberInfiniteTransition
import androidx.compose.animation.core.tween
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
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
import androidx.compose.foundation.pager.PagerState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.*
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.PathEffect
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.graphics.lerp
import androidx.compose.ui.hapticfeedback.HapticFeedbackType
import androidx.compose.ui.platform.LocalClipboardManager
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
import com.vitap.pulse.vitap_pulse.core.model.AttendanceItem
import com.vitap.pulse.vitap_pulse.core.model.TimetableClass
import com.vitap.pulse.vitap_pulse.ui.components.*
import com.vitap.pulse.vitap_pulse.ui.theme.AppTheme
import com.vitap.pulse.vitap_pulse.ui.theme.DesignStyle
import com.vitap.pulse.vitap_pulse.ui.theme.courseSpineColor
import java.time.LocalDate
import kotlin.math.abs
import kotlin.math.roundToInt

private val M3_TIME_COL_WIDTH = 46.dp
private val M3_RAIL_WIDTH = 22.dp
private val NODE_ANCHOR_Y = 24.dp

@Composable
internal fun ThemeDateStrip(
    pagerState: PagerState,
    todayIndex: Int,
    weeklyClasses: Map<String, List<TimetableClass>>,
    onSelectDay: (Int) -> Unit,
) {
    when (AppTheme.current.style) {
        DesignStyle.MATERIAL3 -> Material3DateStrip(pagerState, todayIndex, weeklyClasses, onSelectDay)
        DesignStyle.ONE_UI -> OneUiDateStrip(pagerState, todayIndex, weeklyClasses, onSelectDay)
        DesignStyle.NOTHING_OS -> NothingDateStrip(pagerState, todayIndex, weeklyClasses, onSelectDay)
    }
}

@Composable
private fun Material3DateStrip(
    pagerState: PagerState,
    todayIndex: Int,
    weeklyClasses: Map<String, List<TimetableClass>>,
    onSelectDay: (Int) -> Unit,
) {
    val theme = AppTheme.current
    val colors = theme.colors
    val startOfWeek = remember(todayIndex) { LocalDate.now().minusDays(todayIndex.toLong()) }

    Surface(
        shape = theme.shapes.card,
        color = colors.surfaceContainer,
        border = if (!theme.isDark) BorderStroke(0.75.dp, colors.outlineVariant.copy(alpha = 0.45f)) else null,
        modifier = Modifier
            .fillMaxWidth()
            .padding(horizontal = theme.spacing.screenHorizontal),
    ) {
        Row(
            modifier = Modifier
                .fillMaxWidth()
                .padding(6.dp)
                .drawBehind {
                    val pos = (pagerState.currentPage + pagerState.currentPageOffsetFraction).coerceIn(0f, 6f)
                    val colW = size.width / 7f
                    val padX = 2.dp.toPx()
                    val left = pos * colW + padX
                    val w = (colW - padX * 2f).coerceAtLeast(1f)
                    val r = 20.dp.toPx()
                    drawRoundRect(
                        color = colors.primary,
                        topLeft = Offset(left, 0f),
                        size = Size(w, size.height),
                        cornerRadius = CornerRadius(r, r),
                    )
                },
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
                val isToday = i == todayIndex
                val coverage by remember(pagerState, i) {
                    derivedStateOf {
                        (1f - abs(pagerState.currentPage + pagerState.currentPageOffsetFraction - i)).coerceIn(0f, 1f)
                    }
                }
                val labelColor = lerp(if (isToday) colors.primary else colors.onSurfaceVariant, colors.onPrimary, coverage)
                val numColor = lerp(if (isToday) colors.primary else colors.onSurface, colors.onPrimary, coverage)

                Column(
                    horizontalAlignment = Alignment.CenterHorizontally,
                    verticalArrangement = Arrangement.Center,
                    modifier = Modifier
                        .weight(1f)
                        .height(60.dp)
                        .clip(RoundedCornerShape(20.dp))
                        .then(
                            if (isToday && coverage < 0.35f) {
                                Modifier.border(1.dp, colors.primary.copy(alpha = 0.45f), RoundedCornerShape(20.dp))
                            } else Modifier,
                        )
                        .clickable(
                            interactionSource = remember { MutableInteractionSource() },
                            indication = null,
                        ) { onSelectDay(i) }
                        .padding(vertical = 6.dp),
                ) {
                    Text(
                        text = dayName.take(3),
                        style = MaterialTheme.typography.labelSmall.copy(
                            fontWeight = if (coverage > 0.5f || isToday) FontWeight.Bold else FontWeight.Medium,
                        ),
                        color = labelColor,
                        maxLines = 1,
                    )
                    Spacer(Modifier.height(2.dp))
                    Text(
                        text = date.dayOfMonth.toString(),
                        style = MaterialTheme.typography.titleMedium.copy(
                            fontWeight = FontWeight.Bold,
                            fontFeatureSettings = "tnum",
                        ),
                        color = numColor,
                        maxLines = 1,
                    )
                    Spacer(Modifier.height(4.dp))
                    Row(
                        horizontalArrangement = Arrangement.spacedBy(2.5.dp),
                        modifier = Modifier.height(4.dp),
                    ) {
                        repeat(dots) {
                            Box(
                                modifier = Modifier
                                    .size(3.dp)
                                    .clip(CircleShape)
                                    .background(lerp(colors.primary.copy(alpha = 0.7f), colors.onPrimary, coverage)),
                            )
                        }
                    }
                }
            }
        }
    }
}

@Composable
private fun OneUiDateStrip(
    pagerState: PagerState,
    todayIndex: Int,
    weeklyClasses: Map<String, List<TimetableClass>>,
    onSelectDay: (Int) -> Unit,
) {
    val theme = AppTheme.current
    val colors = theme.colors
    val startOfWeek = remember(todayIndex) { LocalDate.now().minusDays(todayIndex.toLong()) }

    Column(modifier = Modifier.fillMaxWidth()) {
        Row(
            modifier = Modifier
                .fillMaxWidth()
                .padding(horizontal = theme.spacing.screenHorizontal, vertical = 4.dp),
        ) {
            for (i in 0 until 7) {
                val dayName = TimetableClass.dayNames[i]
                val hasClasses = weeklyClasses[dayName].orEmpty().isNotEmpty()
                val date = startOfWeek.plusDays(i.toLong())
                val isToday = i == todayIndex
                val coverage by remember(pagerState, i) {
                    derivedStateOf {
                        (1f - abs(pagerState.currentPage + pagerState.currentPageOffsetFraction - i)).coerceIn(0f, 1f)
                    }
                }
                val selectedCircleBg = colors.primary.copy(alpha = coverage)
                val numColor = lerp(if (isToday) colors.primary else colors.onSurface, colors.onPrimary, coverage)

                Column(
                    horizontalAlignment = Alignment.CenterHorizontally,
                    modifier = Modifier
                        .weight(1f)
                        .clickable(
                            interactionSource = remember { MutableInteractionSource() },
                            indication = null,
                        ) { onSelectDay(i) }
                        .padding(vertical = 4.dp),
                ) {
                    Text(
                        text = dayName.take(3),
                        style = MaterialTheme.typography.labelSmall.copy(
                            fontWeight = if (isToday || coverage > 0.5f) FontWeight.SemiBold else FontWeight.Normal,
                        ),
                        color = if (isToday || coverage > 0.5f) colors.primary else colors.onSurfaceVariant,
                    )
                    Spacer(Modifier.height(6.dp))
                    Box(
                        contentAlignment = Alignment.Center,
                        modifier = Modifier
                            .size(34.dp)
                            .clip(CircleShape)
                            .background(selectedCircleBg)
                            .then(
                                if (isToday && coverage < 0.35f) {
                                    Modifier.border(1.2.dp, colors.primary.copy(alpha = 0.7f), CircleShape)
                                } else Modifier,
                            ),
                    ) {
                        Text(
                            text = date.dayOfMonth.toString(),
                            style = MaterialTheme.typography.titleSmall.copy(
                                fontWeight = FontWeight.Bold,
                                fontFeatureSettings = "tnum",
                            ),
                            color = numColor,
                        )
                    }
                    Spacer(Modifier.height(4.dp))
                    Box(modifier = Modifier.height(4.dp), contentAlignment = Alignment.Center) {
                        if (hasClasses) {
                            Box(
                                modifier = Modifier
                                    .size(3.dp)
                                    .clip(CircleShape)
                                    .background(if (coverage > 0.5f || isToday) colors.primary else colors.onSurfaceVariant.copy(alpha = 0.45f)),
                            )
                        }
                    }
                }
            }
        }
        AppInsetDivider(
            insetStart = theme.spacing.screenHorizontal,
            modifier = Modifier.padding(end = theme.spacing.screenHorizontal, top = 4.dp),
        )
    }
}

@Composable
private fun NothingDateStrip(
    pagerState: PagerState,
    todayIndex: Int,
    weeklyClasses: Map<String, List<TimetableClass>>,
    onSelectDay: (Int) -> Unit,
) {
    val theme = AppTheme.current
    val colors = theme.colors
    val startOfWeek = remember(todayIndex) { LocalDate.now().minusDays(todayIndex.toLong()) }

    Surface(
        shape = RoundedCornerShape(14.dp),
        color = colors.surface,
        border = BorderStroke(1.dp, colors.outlineVariant),
        modifier = Modifier
            .fillMaxWidth()
            .padding(horizontal = theme.spacing.screenHorizontal),
    ) {
        Row(
            modifier = Modifier
                .fillMaxWidth()
                .padding(4.dp)
                .drawBehind {
                    val pos = (pagerState.currentPage + pagerState.currentPageOffsetFraction).coerceIn(0f, 6f)
                    val colW = size.width / 7f
                    val padX = 2.dp.toPx()
                    val left = pos * colW + padX
                    val w = (colW - padX * 2f).coerceAtLeast(1f)
                    drawRoundRect(
                        color = colors.onSurface,
                        topLeft = Offset(left, 0f),
                        size = Size(w, size.height),
                        cornerRadius = CornerRadius(10.dp.toPx(), 10.dp.toPx()),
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
                        (1f - abs(pagerState.currentPage + pagerState.currentPageOffsetFraction - i)).coerceIn(0f, 1f)
                    }
                }
                val fg = lerp(colors.onSurface, colors.surface, coverage)
                val sub = lerp(colors.onSurfaceVariant, colors.surface.copy(alpha = 0.72f), coverage)

                Column(
                    horizontalAlignment = Alignment.CenterHorizontally,
                    verticalArrangement = Arrangement.Center,
                    modifier = Modifier
                        .weight(1f)
                        .height(56.dp)
                        .clickable(
                            interactionSource = remember { MutableInteractionSource() },
                            indication = null,
                        ) { onSelectDay(i) }
                        .padding(vertical = 5.dp),
                ) {
                    Text(
                        text = dayName.take(2).uppercase(),
                        style = MaterialTheme.typography.labelSmall.copy(
                            fontFamily = theme.typography.monoFont,
                            fontSize = 10.sp,
                            letterSpacing = 0.8.sp,
                            fontWeight = FontWeight.SemiBold,
                        ),
                        color = if (isToday && coverage < 0.35f) colors.live else sub,
                    )
                    Spacer(Modifier.height(2.dp))
                    Text(
                        text = date.dayOfMonth.toString(),
                        style = MaterialTheme.typography.titleMedium.copy(
                            fontFamily = theme.typography.displayFont,
                            fontWeight = FontWeight.Bold,
                            fontFeatureSettings = "tnum",
                        ),
                        color = fg,
                    )
                    Spacer(Modifier.height(3.dp))
                    Box(modifier = Modifier.height(4.dp), contentAlignment = Alignment.Center) {
                        if (isToday) {
                            Box(
                                modifier = Modifier
                                    .size(4.dp)
                                    .clip(CircleShape)
                                    .background(colors.live),
                            )
                        } else if (hasClasses) {
                            Box(
                                modifier = Modifier
                                    .size(2.5.dp)
                                    .clip(CircleShape)
                                    .background(sub.copy(alpha = 0.7f)),
                            )
                        }
                    }
                }
            }
        }
    }
}

@Composable
internal fun ThemeGlanceCard(
    glance: GlanceState,
    isToday: Boolean,
    announceMinuteKey: Int,
    onTapClass: (ClassBlock) -> Unit,
) {
    val theme = AppTheme.current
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
    val clickAction: (() -> Unit)? = when (glance) {
        is GlanceState.InClass -> ({ onTapClass(glance.current) })
        is GlanceState.Break -> ({ onTapClass(glance.next) })
        is GlanceState.BeforeFirstClass -> ({ onTapClass(glance.next) })
        else -> null
    }

    Box(
        modifier = Modifier
            .fillMaxWidth()
            .padding(horizontal = theme.spacing.screenHorizontal)
            .semantics(mergeDescendants = true) {
                contentDescription = talkBackText
                liveRegion = LiveRegionMode.Polite
            },
    ) {
        AnimatedContent(
            targetState = stateKey,
            transitionSpec = {
                val dur = theme.motion.duration(220)
                (fadeIn(tween(dur)) togetherWith fadeOut(tween(dur)))
                    .using(SizeTransform(clip = false))
            },
            label = "glanceHeroTransition",
        ) { _ ->
            when (theme.style) {
                DesignStyle.MATERIAL3 -> Material3HeroCard(glance, isToday, stateKey, clickAction)
                DesignStyle.ONE_UI -> OneUiHeroCard(glance, isToday, stateKey, clickAction)
                DesignStyle.NOTHING_OS -> NothingHeroCard(glance, isToday, stateKey, clickAction)
            }
        }
    }
}

@Composable
private fun Material3HeroCard(
    glance: GlanceState,
    isToday: Boolean,
    stateKey: String,
    onClick: (() -> Unit)?,
) {
    val theme = AppTheme.current
    val colors = theme.colors
    val isLive = glance is GlanceState.InClass
    val isBefore = glance is GlanceState.BeforeFirstClass
    val bg = when {
        isLive -> colors.primary
        isBefore -> colors.glanceContainer
        else -> colors.surfaceContainerHigh
    }
    val fg = when {
        isLive -> colors.onPrimary
        isBefore -> colors.onGlanceContainer
        else -> colors.onSurface
    }
    val accent = when {
        isLive -> colors.onPrimary
        else -> colors.primary
    }

    Surface(
        onClick = { onClick?.invoke() },
        enabled = onClick != null,
        shape = theme.shapes.card,
        color = bg,
        modifier = Modifier.fillMaxWidth().pressableScale(0.985f),
    ) {
        Column(
            modifier = Modifier
                .heroCookie(fg.copy(alpha = 0.08f))
                .padding(20.dp),
            verticalArrangement = Arrangement.spacedBy(12.dp),
        ) {
            when (glance) {
                is GlanceState.InClass -> {
                    Row(verticalAlignment = Alignment.CenterVertically) {
                        Column(modifier = Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(4.dp)) {
                            StatusChip(
                                label = "LIVE NOW · ${glance.current.code}",
                                containerColor = fg.copy(alpha = 0.16f),
                                contentColor = fg,
                            )
                            Text(
                                text = formatCountdown(glance.secondsRemaining),
                                style = MaterialTheme.typography.displayMedium.copy(
                                    fontWeight = FontWeight.ExtraBold,
                                    fontFeatureSettings = "tnum",
                                ),
                                color = fg,
                            )
                            Text(
                                text = glance.current.name,
                                style = MaterialTheme.typography.titleMedium.copy(fontWeight = FontWeight.SemiBold),
                                color = fg,
                                maxLines = 2,
                                overflow = TextOverflow.Ellipsis,
                            )
                        }
                        if (glance.current.room.isNotEmpty()) {
                            Spacer(Modifier.width(12.dp))
                            BreathingPulseRing(
                                active = true,
                                color = fg,
                                shape = Scallop12Shape,
                                size = 76.dp,
                            ) {
                                ExpressiveRoomBadge(
                                    room = glance.current.room,
                                    bg = fg.copy(alpha = 0.18f),
                                    fg = fg,
                                    shape = Scallop12Shape,
                                )
                            }
                        }
                    }
                    PulseHeartbeatLine(
                        progress = glance.progress,
                        color = accent,
                        trackColor = fg.copy(alpha = 0.22f),
                        height = 18.dp,
                    )
                    HeroTimeFoot(glance.current.startTime, glance.current.endTime, fg.copy(alpha = 0.78f))
                }
                is GlanceState.Break -> {
                    Row(verticalAlignment = Alignment.CenterVertically) {
                        Column(modifier = Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(4.dp)) {
                            StatusChip(
                                label = "FREE BREAK · UNTIL ${glance.next.startTime}",
                                containerColor = colors.secondaryContainer,
                                contentColor = colors.onSecondaryContainer,
                            )
                            Text(
                                text = formatCountdown(glance.secondsRemaining),
                                style = MaterialTheme.typography.headlineLarge.copy(
                                    fontWeight = FontWeight.ExtraBold,
                                    fontFeatureSettings = "tnum",
                                ),
                                color = accent,
                            )
                            Text(
                                text = "Next: ${glance.next.name}",
                                style = MaterialTheme.typography.titleSmall.copy(fontWeight = FontWeight.SemiBold),
                                color = fg,
                                maxLines = 2,
                                overflow = TextOverflow.Ellipsis,
                            )
                        }
                        if (glance.next.room.isNotEmpty()) {
                            Spacer(Modifier.width(12.dp))
                            ExpressiveRoomBadge(
                                room = glance.next.room,
                                bg = colors.primaryContainer,
                                fg = colors.onPrimaryContainer,
                                shape = theme.shapes.badge,
                            )
                        }
                    }
                    PulseHeartbeatLine(
                        progress = glance.progress,
                        color = accent,
                        trackColor = fg.copy(alpha = 0.18f),
                        height = 16.dp,
                    )
                    HeroTimeFoot(glance.gapStartTime, glance.gapEndTime, fg.copy(alpha = 0.72f))
                }
                is GlanceState.BeforeFirstClass -> {
                    Row(verticalAlignment = Alignment.CenterVertically) {
                        Column(modifier = Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(4.dp)) {
                            StatusChip(
                                label = if (isToday) "FIRST CLASS TODAY" else "FIRST CLASS · ${glance.next.primaryPeriod.day.take(3).uppercase()}",
                                containerColor = fg.copy(alpha = 0.14f),
                                contentColor = fg,
                            )
                            Text(
                                text = if (isToday) formatCountdown(glance.secondsUntil) else glance.next.startTime,
                                style = MaterialTheme.typography.displayMedium.copy(
                                    fontWeight = FontWeight.ExtraBold,
                                    fontFeatureSettings = "tnum",
                                ),
                                color = fg,
                            )
                            Text(
                                text = glance.next.name,
                                style = MaterialTheme.typography.titleMedium.copy(fontWeight = FontWeight.SemiBold),
                                color = fg,
                                maxLines = 2,
                                overflow = TextOverflow.Ellipsis,
                            )
                            if (glance.next.faculty.isNotBlank()) {
                                Text(
                                    text = "${glance.next.startTime}–${glance.next.endTime} · ${CourseDisplay.formatFacultySchool(glance.next.faculty)}",
                                    style = MaterialTheme.typography.bodySmall,
                                    color = fg.copy(alpha = 0.78f),
                                    maxLines = 1,
                                    overflow = TextOverflow.Ellipsis,
                                )
                            }
                        }
                        if (glance.next.room.isNotEmpty()) {
                            Spacer(Modifier.width(12.dp))
                            ExpressiveRoomBadge(
                                room = glance.next.room,
                                bg = fg.copy(alpha = 0.14f),
                                fg = fg,
                                shape = theme.shapes.badge,
                            )
                        }
                    }
                }
                is GlanceState.DayFinished -> HeroCompactNotice(
                    icon = Icons.Rounded.DoneAll,
                    overline = "COMPLETED",
                    title = "Done for today",
                    subtitle = if (glance.nextDayLabel != null && glance.nextClassTime != null) {
                        "${glance.completedCount} classes done · Next ${glance.nextDayLabel} at ${glance.nextClassTime}"
                    } else "${glance.completedCount} classes finished",
                    tint = colors.safe,
                    fg = fg,
                )
                is GlanceState.NoClasses -> HeroCompactNotice(
                    icon = Icons.Rounded.EventAvailable,
                    overline = "OPEN SCHEDULE",
                    title = "No classes on ${glance.dayName}",
                    subtitle = if (glance.nextDayLabel != null && glance.nextClassTime != null) {
                        "Next class ${glance.nextDayLabel} at ${glance.nextClassTime}"
                    } else "Enjoy your free day",
                    tint = colors.primary,
                    fg = fg,
                )
                is GlanceState.Holiday -> HeroCompactNotice(
                    icon = Icons.Rounded.Celebration,
                    overline = "HOLIDAY",
                    title = glance.title,
                    subtitle = "Regular class schedule shown below without progress",
                    tint = colors.caution,
                    fg = fg,
                )
            }
        }
    }
}

@Composable
private fun OneUiHeroCard(
    glance: GlanceState,
    isToday: Boolean,
    stateKey: String,
    onClick: (() -> Unit)?,
) {
    val theme = AppTheme.current
    val colors = theme.colors
    val isLive = glance is GlanceState.InClass

    Surface(
        onClick = { onClick?.invoke() },
        enabled = onClick != null,
        shape = theme.shapes.card,
        color = colors.surfaceContainer,
        border = if (!theme.isDark) BorderStroke(0.75.dp, colors.outlineVariant.copy(alpha = 0.45f)) else null,
        modifier = Modifier.fillMaxWidth().pressableScale(0.99f),
    ) {
        Box(modifier = Modifier.fillMaxWidth()) {
            if (isLive || glance is GlanceState.BeforeFirstClass) {
                Box(
                    modifier = Modifier
                        .align(Alignment.CenterStart)
                        .padding(vertical = 20.dp)
                        .width(4.dp)
                        .height(54.dp)
                        .clip(RoundedCornerShape(50))
                        .background(colors.primary),
                )
            }
            Column(
                modifier = Modifier.padding(start = 20.dp, end = 20.dp, top = 18.dp, bottom = 18.dp),
                verticalArrangement = Arrangement.spacedBy(12.dp),
            ) {
                when (glance) {
                    is GlanceState.InClass -> {
                        Row(verticalAlignment = Alignment.CenterVertically) {
                            Column(modifier = Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(3.dp)) {
                                Text(
                                    text = "IN PROGRESS · ${glance.current.code}",
                                    style = MaterialTheme.typography.labelSmall.copy(fontWeight = FontWeight.Bold),
                                    color = colors.primary,
                                )
                                Text(
                                    text = glance.current.name,
                                    style = MaterialTheme.typography.titleLarge.copy(fontWeight = FontWeight.Bold),
                                    color = colors.onSurface,
                                    maxLines = 2,
                                    overflow = TextOverflow.Ellipsis,
                                )
                                Text(
                                    text = "${formatCountdown(glance.secondsRemaining)} remaining · ${glance.current.startTime}–${glance.current.endTime}",
                                    style = MaterialTheme.typography.bodySmall.copy(fontFeatureSettings = "tnum"),
                                    color = colors.onSurfaceVariant,
                                )
                            }
                            if (glance.current.room.isNotEmpty()) {
                                Spacer(Modifier.width(14.dp))
                                CircleRoomBadge(glance.current.room, ringColor = colors.primary, fg = colors.onSurface)
                            }
                        }
                        PulseHeartbeatLine(
                            progress = glance.progress,
                            color = colors.primary,
                            trackColor = colors.surfaceContainerHighest,
                            height = 10.dp,
                        )
                    }
                    is GlanceState.Break -> {
                        Row(verticalAlignment = Alignment.CenterVertically) {
                            Column(modifier = Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(3.dp)) {
                                Text(
                                    text = "FREE FOR ${formatCountdown(glance.secondsRemaining).uppercase()}",
                                    style = MaterialTheme.typography.labelSmall.copy(
                                        fontWeight = FontWeight.Bold,
                                        fontFeatureSettings = "tnum",
                                    ),
                                    color = colors.primary,
                                )
                                Text(
                                    text = "Next: ${glance.next.name}",
                                    style = MaterialTheme.typography.titleMedium.copy(fontWeight = FontWeight.SemiBold),
                                    color = colors.onSurface,
                                    maxLines = 2,
                                    overflow = TextOverflow.Ellipsis,
                                )
                                Text(
                                    text = "Starts at ${glance.next.startTime}",
                                    style = MaterialTheme.typography.bodySmall,
                                    color = colors.onSurfaceVariant,
                                )
                            }
                            if (glance.next.room.isNotEmpty()) {
                                Spacer(Modifier.width(14.dp))
                                CircleRoomBadge(glance.next.room, ringColor = colors.outlineVariant, fg = colors.onSurface)
                            }
                        }
                        PulseHeartbeatLine(
                            progress = glance.progress,
                            color = colors.primary,
                            trackColor = colors.surfaceContainerHighest,
                            height = 10.dp,
                        )
                    }
                    is GlanceState.BeforeFirstClass -> {
                        Row(verticalAlignment = Alignment.CenterVertically) {
                            Column(modifier = Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(3.dp)) {
                                Text(
                                    text = if (isToday) "FIRST CLASS IN ${formatCountdown(glance.secondsUntil).uppercase()}" else "FIRST CLASS",
                                    style = MaterialTheme.typography.labelSmall.copy(
                                        fontWeight = FontWeight.Bold,
                                        fontFeatureSettings = "tnum",
                                    ),
                                    color = colors.primary,
                                )
                                Text(
                                    text = glance.next.name,
                                    style = MaterialTheme.typography.titleLarge.copy(fontWeight = FontWeight.SemiBold),
                                    color = colors.onSurface,
                                    maxLines = 2,
                                    overflow = TextOverflow.Ellipsis,
                                )
                                Text(
                                    text = "${glance.next.startTime} – ${glance.next.endTime}",
                                    style = MaterialTheme.typography.bodySmall.copy(fontFeatureSettings = "tnum"),
                                    color = colors.onSurfaceVariant,
                                )
                            }
                            if (glance.next.room.isNotEmpty()) {
                                Spacer(Modifier.width(14.dp))
                                CircleRoomBadge(glance.next.room, ringColor = colors.outlineVariant, fg = colors.onSurface)
                            }
                        }
                    }
                    is GlanceState.DayFinished -> HeroCompactNotice(
                        icon = Icons.Rounded.CheckCircleOutline,
                        overline = "COMPLETED",
                        title = "All ${glance.completedCount} classes done",
                        subtitle = if (glance.nextDayLabel != null && glance.nextClassTime != null) {
                            "Next class ${glance.nextDayLabel} at ${glance.nextClassTime}"
                        } else "Schedule clear for today",
                        tint = colors.primary,
                        fg = colors.onSurface,
                    )
                    is GlanceState.NoClasses -> HeroCompactNotice(
                        icon = Icons.Rounded.EventAvailable,
                        overline = "FREE DAY",
                        title = "No classes scheduled",
                        subtitle = if (glance.nextDayLabel != null && glance.nextClassTime != null) {
                            "Next class ${glance.nextDayLabel} at ${glance.nextClassTime}"
                        } else glance.dayName,
                        tint = colors.primary,
                        fg = colors.onSurface,
                    )
                    is GlanceState.Holiday -> HeroCompactNotice(
                        icon = Icons.Rounded.Celebration,
                        overline = "HOLIDAY",
                        title = glance.title,
                        subtitle = "Classes listed below without progress tracking",
                        tint = colors.primary,
                        fg = colors.onSurface,
                    )
                }
            }
        }
    }
}

@Composable
private fun NothingHeroCard(
    glance: GlanceState,
    isToday: Boolean,
    stateKey: String,
    onClick: (() -> Unit)?,
) {
    val theme = AppTheme.current
    val colors = theme.colors
    val isLive = glance is GlanceState.InClass

    Surface(
        onClick = { onClick?.invoke() },
        enabled = onClick != null,
        shape = theme.shapes.card,
        color = colors.surface,
        border = BorderStroke(1.dp, if (isLive) colors.live else colors.outlineVariant),
        modifier = Modifier.fillMaxWidth().pressableScale(0.99f),
    ) {
        Box(modifier = Modifier.fillMaxWidth()) {
            // Top-right dot matrix grid (Nothing signature)
            Canvas(modifier = Modifier.matchParentSize()) {
                val step = 9.dp.toPx()
                val r = 1.25.dp.toPx()
                val dotColor = colors.onSurface.copy(alpha = 0.09f)
                var y = 12.dp.toPx()
                while (y < size.height * 0.6f) {
                    var x = size.width * 0.64f
                    while (x < size.width - 12.dp.toPx()) {
                        drawCircle(color = dotColor, radius = r, center = Offset(x, y))
                        x += step
                    }
                    y += step
                }
            }

            Column(
                modifier = Modifier.padding(18.dp),
                verticalArrangement = Arrangement.spacedBy(10.dp),
            ) {
                when (glance) {
                    is GlanceState.InClass -> {
                        Row(verticalAlignment = Alignment.CenterVertically) {
                            Column(modifier = Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(4.dp)) {
                                Row(verticalAlignment = Alignment.CenterVertically) {
                                    Box(Modifier.size(7.dp).clip(CircleShape).background(colors.live))
                                    Spacer(Modifier.width(7.dp))
                                    Text(
                                        text = "LIVE // ${glance.current.code}",
                                        style = MaterialTheme.typography.labelSmall.copy(
                                            fontFamily = theme.typography.monoFont,
                                            letterSpacing = theme.typography.overlineTracking,
                                            fontWeight = FontWeight.Bold,
                                        ),
                                        color = colors.live,
                                    )
                                }
                                Text(
                                    text = formatCountdown(glance.secondsRemaining),
                                    style = MaterialTheme.typography.displayMedium.copy(
                                        fontFamily = theme.typography.displayFont,
                                        fontWeight = FontWeight.Bold,
                                        fontFeatureSettings = "tnum",
                                    ),
                                    color = colors.onSurface,
                                )
                                Text(
                                    text = glance.current.name.uppercase(),
                                    style = MaterialTheme.typography.titleSmall.copy(
                                        fontFamily = theme.typography.monoFont,
                                        fontWeight = FontWeight.SemiBold,
                                    ),
                                    color = colors.onSurface,
                                    maxLines = 2,
                                    overflow = TextOverflow.Ellipsis,
                                )
                            }
                            if (glance.current.room.isNotEmpty()) {
                                Spacer(Modifier.width(12.dp))
                                CircleRoomBadge(glance.current.room, ringColor = colors.live, fg = colors.onSurface)
                            }
                        }
                        PulseHeartbeatLine(
                            progress = glance.progress,
                            color = colors.onSurface,
                            trackColor = colors.surfaceContainerHighest,
                            height = 14.dp,
                        )
                        HeroTimeFoot(glance.current.startTime, glance.current.endTime, colors.onSurfaceVariant)
                    }
                    is GlanceState.Break -> {
                        Row(verticalAlignment = Alignment.CenterVertically) {
                            Column(modifier = Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(4.dp)) {
                                Text(
                                    text = "// BREAK · NEXT IN",
                                    style = MaterialTheme.typography.labelSmall.copy(
                                        fontFamily = theme.typography.monoFont,
                                        letterSpacing = theme.typography.overlineTracking,
                                    ),
                                    color = colors.live,
                                )
                                Text(
                                    text = formatCountdown(glance.secondsRemaining),
                                    style = MaterialTheme.typography.headlineLarge.copy(
                                        fontFamily = theme.typography.displayFont,
                                        fontWeight = FontWeight.Bold,
                                        fontFeatureSettings = "tnum",
                                    ),
                                    color = colors.onSurface,
                                )
                                Text(
                                    text = glance.next.name.uppercase(),
                                    style = MaterialTheme.typography.titleSmall.copy(fontFamily = theme.typography.monoFont),
                                    color = colors.onSurfaceVariant,
                                    maxLines = 1,
                                    overflow = TextOverflow.Ellipsis,
                                )
                            }
                            if (glance.next.room.isNotEmpty()) {
                                Spacer(Modifier.width(12.dp))
                                CircleRoomBadge(glance.next.room, ringColor = colors.outlineVariant, fg = colors.onSurface)
                            }
                        }
                        PulseHeartbeatLine(
                            progress = glance.progress,
                            color = colors.onSurface,
                            trackColor = colors.surfaceContainerHighest,
                            height = 14.dp,
                        )
                        HeroTimeFoot(glance.gapStartTime, glance.gapEndTime, colors.onSurfaceVariant)
                    }
                    is GlanceState.BeforeFirstClass -> {
                        Row(verticalAlignment = Alignment.CenterVertically) {
                            Column(modifier = Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(4.dp)) {
                                Text(
                                    text = if (isToday) "// FIRST CLASS IN" else "// FIRST ON ${glance.next.primaryPeriod.day.take(3).uppercase()}",
                                    style = MaterialTheme.typography.labelSmall.copy(
                                        fontFamily = theme.typography.monoFont,
                                        letterSpacing = theme.typography.overlineTracking,
                                    ),
                                    color = colors.live,
                                )
                                Text(
                                    text = if (isToday) formatCountdown(glance.secondsUntil) else glance.next.startTime,
                                    style = MaterialTheme.typography.displayMedium.copy(
                                        fontFamily = theme.typography.displayFont,
                                        fontWeight = FontWeight.Bold,
                                        fontFeatureSettings = "tnum",
                                    ),
                                    color = colors.onSurface,
                                )
                                Text(
                                    text = "${glance.next.name.uppercase()} · ${glance.next.startTime}",
                                    style = MaterialTheme.typography.bodySmall.copy(fontFamily = theme.typography.monoFont),
                                    color = colors.onSurfaceVariant,
                                    maxLines = 2,
                                    overflow = TextOverflow.Ellipsis,
                                )
                            }
                            if (glance.next.room.isNotEmpty()) {
                                Spacer(Modifier.width(12.dp))
                                CircleRoomBadge(glance.next.room, ringColor = colors.outlineVariant, fg = colors.onSurface)
                            }
                        }
                    }
                    is GlanceState.DayFinished -> HeroCompactNotice(
                        icon = Icons.Rounded.DoneAll,
                        overline = "// SESSION COMPLETE",
                        title = "DAY FINISHED (${glance.completedCount})",
                        subtitle = if (glance.nextDayLabel != null && glance.nextClassTime != null) {
                            "NEXT: ${glance.nextDayLabel.uppercase()} ${glance.nextClassTime}"
                        } else "ALL CLASSES LOGGED",
                        tint = colors.onSurface,
                        fg = colors.onSurface,
                    )
                    is GlanceState.NoClasses -> HeroCompactNotice(
                        icon = Icons.Rounded.EventAvailable,
                        overline = "// OPEN DAY",
                        title = "NO CLASSES (${glance.dayName.take(3).uppercase()})",
                        subtitle = if (glance.nextDayLabel != null && glance.nextClassTime != null) {
                            "NEXT: ${glance.nextDayLabel.uppercase()} ${glance.nextClassTime}"
                        } else "FREE SCHEDULE",
                        tint = colors.onSurface,
                        fg = colors.onSurface,
                    )
                    is GlanceState.Holiday -> HeroCompactNotice(
                        icon = Icons.Rounded.Celebration,
                        overline = "// HOLIDAY",
                        title = glance.title.uppercase(),
                        subtitle = "TIMETABLE LISTED BELOW WITHOUT LIVE PROGRESS",
                        tint = colors.live,
                        fg = colors.onSurface,
                    )
                }
            }
        }
    }
}

@Composable
private fun ExpressiveRoomBadge(
    room: String,
    bg: Color,
    fg: Color,
    shape: androidx.compose.ui.graphics.Shape,
) {
    val parts = room.split("·").map { it.trim() }.filter { it.isNotEmpty() }
    Box(
        contentAlignment = Alignment.Center,
        modifier = Modifier
            .size(66.dp)
            .clip(shape)
            .background(bg),
    ) {
        Column(horizontalAlignment = Alignment.CenterHorizontally) {
            if (parts.size >= 2) {
                Text(parts[0], style = MaterialTheme.typography.labelSmall.copy(fontSize = 10.sp, fontWeight = FontWeight.Bold), color = fg.copy(alpha = 0.85f))
                Text(parts[1], style = MaterialTheme.typography.titleMedium.copy(fontWeight = FontWeight.ExtraBold, fontFeatureSettings = "tnum"), color = fg)
            } else {
                Text(room, style = MaterialTheme.typography.labelMedium.copy(fontWeight = FontWeight.Bold), color = fg)
            }
        }
    }
}

@Composable
private fun CircleRoomBadge(
    room: String,
    ringColor: Color,
    fg: Color,
) {
    val theme = AppTheme.current
    val parts = room.split("·").map { it.trim() }.filter { it.isNotEmpty() }
    Box(
        contentAlignment = Alignment.Center,
        modifier = Modifier
            .size(60.dp)
            .clip(CircleShape)
            .border(1.6.dp, ringColor, CircleShape),
    ) {
        Column(horizontalAlignment = Alignment.CenterHorizontally) {
            if (parts.size >= 2) {
                Text(
                    parts[0],
                    style = MaterialTheme.typography.labelSmall.copy(fontFamily = theme.typography.monoFont, fontSize = 9.5.sp),
                    color = fg.copy(alpha = 0.72f),
                )
                Text(
                    parts[1],
                    style = MaterialTheme.typography.titleSmall.copy(
                        fontFamily = theme.typography.displayFont,
                        fontWeight = FontWeight.ExtraBold,
                        fontFeatureSettings = "tnum",
                    ),
                    color = fg,
                )
            } else {
                Text(
                    room,
                    style = MaterialTheme.typography.labelSmall.copy(fontFamily = theme.typography.monoFont, fontWeight = FontWeight.Bold),
                    color = fg,
                )
            }
        }
    }
}

@Composable
private fun HeroCompactNotice(
    icon: androidx.compose.ui.graphics.vector.ImageVector,
    overline: String,
    title: String,
    subtitle: String,
    tint: Color,
    fg: Color,
) {
    val theme = AppTheme.current
    Row(verticalAlignment = Alignment.CenterVertically, modifier = Modifier.fillMaxWidth()) {
        Box(
            contentAlignment = Alignment.Center,
            modifier = Modifier
                .size(44.dp)
                .clip(theme.shapes.iconContainer)
                .background(tint.copy(alpha = 0.14f)),
        ) {
            Icon(icon, contentDescription = null, tint = tint, modifier = Modifier.size(22.dp))
        }
        Spacer(Modifier.width(14.dp))
        Column(modifier = Modifier.weight(1f)) {
            Text(
                text = overline,
                style = MaterialTheme.typography.labelSmall.copy(
                    fontFamily = theme.typography.monoFont,
                    letterSpacing = theme.typography.overlineTracking,
                    fontWeight = FontWeight.Bold,
                ),
                color = tint,
            )
            Text(
                text = title,
                style = MaterialTheme.typography.titleMedium.copy(
                    fontFamily = theme.typography.displayFont,
                    fontWeight = FontWeight.Bold,
                ),
                color = fg,
                maxLines = 2,
                overflow = TextOverflow.Ellipsis,
            )
            Text(
                text = subtitle,
                style = MaterialTheme.typography.bodySmall,
                color = theme.colors.onSurfaceVariant,
                maxLines = 2,
                overflow = TextOverflow.Ellipsis,
            )
        }
    }
}

@Composable
private fun HeroTimeFoot(start: String, end: String, color: Color) {
    val theme = AppTheme.current
    Row(
        horizontalArrangement = Arrangement.SpaceBetween,
        modifier = Modifier.fillMaxWidth(),
    ) {
        Text(
            text = start,
            style = MaterialTheme.typography.labelSmall.copy(fontFamily = theme.typography.monoFont, fontFeatureSettings = "tnum"),
            color = color,
        )
        Text(
            text = end,
            style = MaterialTheme.typography.labelSmall.copy(fontFamily = theme.typography.monoFont, fontFeatureSettings = "tnum"),
            color = color,
        )
    }
}

private sealed interface ScheduleSegment {
    data class ClassGroup(val blocks: List<Pair<Int, ClassBlock>>) : ScheduleSegment
    data class Break(val index: Int, val gap: GapBlock) : ScheduleSegment
}

private fun groupTimelineSegments(items: List<TimelineItem>): List<ScheduleSegment> {
    val out = mutableListOf<ScheduleSegment>()
    var run = mutableListOf<Pair<Int, ClassBlock>>()
    items.forEachIndexed { idx, item ->
        when (item) {
            is ClassBlock -> run.add(idx to item)
            is GapBlock -> if (!item.compressed) {
                if (run.isNotEmpty()) {
                    out.add(ScheduleSegment.ClassGroup(run.toList()))
                    run = mutableListOf()
                }
                out.add(ScheduleSegment.Break(idx, item))
            }
        }
    }
    if (run.isNotEmpty()) out.add(ScheduleSegment.ClassGroup(run.toList()))
    return out
}

@Composable
internal fun ThemeDaySchedule(
    dayName: String,
    model: DayModel,
    attendance: List<AttendanceItem>,
    onTapBlock: (ClassBlock) -> Unit,
    onCopyRoom: (String) -> Unit,
    onSimulateSkip: (TimetableClass) -> Unit,
    onOpenCoursePage: () -> Unit,
) {
    when (AppTheme.current.style) {
        DesignStyle.ONE_UI -> OneUiDaySchedule(dayName, model, attendance, onTapBlock, onCopyRoom, onSimulateSkip, onOpenCoursePage)
        DesignStyle.NOTHING_OS -> NothingDaySchedule(dayName, model, attendance, onTapBlock, onCopyRoom, onSimulateSkip, onOpenCoursePage)
        DesignStyle.MATERIAL3 -> Material3DaySchedule(dayName, model, attendance, onTapBlock, onCopyRoom, onSimulateSkip, onOpenCoursePage)
    }
}

@Composable
private fun Material3DaySchedule(
    dayName: String,
    model: DayModel,
    attendance: List<AttendanceItem>,
    onTapBlock: (ClassBlock) -> Unit,
    onCopyRoom: (String) -> Unit,
    onSimulateSkip: (TimetableClass) -> Unit,
    onOpenCoursePage: () -> Unit,
) {
    val theme = AppTheme.current
    val colors = theme.colors
    val segments = remember(model.items) { groupTimelineSegments(model.items) }

    Column(modifier = Modifier.fillMaxWidth()) {
        DayHeaderBar(dayName, model)
        segments.forEachIndexed { segIdx, seg ->
            when (seg) {
                is ScheduleSegment.Break -> {
                    val markerHere = model.nowMarker?.takeIf { it.itemIndex == seg.index }
                    val filled = model.nowMarker != null && seg.index < model.nowMarker.itemIndex
                    RailBreakRow(gap = seg.gap, railFilled = filled, nowMarker = markerHere, dotColor = colors.primary)
                }
                is ScheduleSegment.ClassGroup -> {
                    seg.blocks.forEachIndexed { pos, (idx, block) ->
                        val markerHere = model.nowMarker?.takeIf { it.itemIndex == idx }
                        val isAboveNow = model.nowMarker != null && idx < model.nowMarker.itemIndex
                        val cardShape = groupedItemShape(pos, seg.blocks.size)
                        val spineColor = theme.courseSpineColor(block.code)
                        val att = matchAttendance(block.primaryPeriod, attendance)
                        Row(
                            modifier = Modifier
                                .fillMaxWidth()
                                .height(IntrinsicSize.Min)
                                .semantics(mergeDescendants = true) { contentDescription = block.accessibilitySentence() },
                        ) {
                            TimeColumn(block, block.status == BlockStatus.DONE)
                            RailSegment(
                                status = block.status,
                                showTop = !(segIdx == 0 && pos == 0),
                                showBottom = !(segIdx == segments.lastIndex && pos == seg.blocks.lastIndex),
                                topFilled = isAboveNow || markerHere != null || block.status == BlockStatus.DONE,
                                bottomFilled = isAboveNow,
                                activeColor = colors.primary,
                                neutralColor = colors.outlineVariant.copy(alpha = 0.5f),
                                surfaceColor = colors.background,
                                reducedMotion = theme.motion.reducedMotion,
                            )
                            ExpressiveClassCard(
                                block = block,
                                att = att,
                                shape = cardShape,
                                accentDot = spineColor,
                                liveProgress = markerHere?.fraction ?: 0f,
                                onTap = { onTapBlock(block) },
                                onCopyRoom = { if (block.room.isNotEmpty()) onCopyRoom(block.room) },
                                onSimulateSkip = { onSimulateSkip(block.primaryPeriod) },
                                onOpenCoursePage = onOpenCoursePage,
                                modifier = Modifier
                                    .weight(1f)
                                    .padding(bottom = if (pos < seg.blocks.lastIndex) 4.dp else 0.dp),
                            )
                        }
                    }
                }
            }
        }
    }
}

@Composable
private fun OneUiDaySchedule(
    dayName: String,
    model: DayModel,
    attendance: List<AttendanceItem>,
    onTapBlock: (ClassBlock) -> Unit,
    onCopyRoom: (String) -> Unit,
    onSimulateSkip: (TimetableClass) -> Unit,
    onOpenCoursePage: () -> Unit,
) {
    val theme = AppTheme.current
    val colors = theme.colors
    val segments = remember(model.items) { groupTimelineSegments(model.items) }

    Column(modifier = Modifier.fillMaxWidth()) {
        DayHeaderBar(dayName, model)
        segments.forEach { seg ->
            when (seg) {
                is ScheduleSegment.Break -> {
                    val markerHere = model.nowMarker?.takeIf { it.itemIndex == seg.index }
                    Row(
                        verticalAlignment = Alignment.CenterVertically,
                        modifier = Modifier
                            .fillMaxWidth()
                            .padding(vertical = 12.dp, horizontal = 6.dp),
                    ) {
                        HorizontalDivider(
                            thickness = 0.75.dp,
                            color = colors.outlineVariant.copy(alpha = 0.4f),
                            modifier = Modifier.weight(1f),
                        )
                        Row(
                            verticalAlignment = Alignment.CenterVertically,
                            modifier = Modifier.padding(horizontal = 12.dp),
                        ) {
                            Icon(
                                Icons.Rounded.Coffee,
                                contentDescription = null,
                                tint = if (markerHere != null) colors.primary else colors.onSurfaceVariant,
                                modifier = Modifier.size(13.dp),
                            )
                            Spacer(Modifier.width(6.dp))
                            Text(
                                text = if (markerHere != null) "${markerHere.timeLabel} · ${seg.gap.label}" else "Free until ${seg.gap.endTime} · ${seg.gap.label.removePrefix("Free · ")}",
                                style = MaterialTheme.typography.labelSmall.copy(fontFeatureSettings = "tnum"),
                                color = if (markerHere != null) colors.primary else colors.onSurfaceVariant,
                            )
                        }
                        HorizontalDivider(
                            thickness = 0.75.dp,
                            color = colors.outlineVariant.copy(alpha = 0.4f),
                            modifier = Modifier.weight(1f),
                        )
                    }
                }
                is ScheduleSegment.ClassGroup -> {
                    AppInsetGroup {
                        seg.blocks.forEachIndexed { pos, (idx, block) ->
                            val markerHere = model.nowMarker?.takeIf { it.itemIndex == idx }
                            val att = matchAttendance(block.primaryPeriod, attendance)
                            OneUiClassRow(
                                block = block,
                                att = att,
                                liveProgress = markerHere?.fraction ?: 0f,
                                onTap = { onTapBlock(block) },
                                onCopyRoom = { if (block.room.isNotEmpty()) onCopyRoom(block.room) },
                                onSimulateSkip = { onSimulateSkip(block.primaryPeriod) },
                                onOpenCoursePage = onOpenCoursePage,
                            )
                            if (pos < seg.blocks.lastIndex) {
                                AppInsetDivider(insetStart = 76.dp, modifier = Modifier.padding(end = 16.dp))
                            }
                        }
                    }
                }
            }
        }
    }
}

@Composable
private fun NothingDaySchedule(
    dayName: String,
    model: DayModel,
    attendance: List<AttendanceItem>,
    onTapBlock: (ClassBlock) -> Unit,
    onCopyRoom: (String) -> Unit,
    onSimulateSkip: (TimetableClass) -> Unit,
    onOpenCoursePage: () -> Unit,
) {
    val theme = AppTheme.current
    val colors = theme.colors
    val segments = remember(model.items) { groupTimelineSegments(model.items) }

    Column(modifier = Modifier.fillMaxWidth()) {
        DayHeaderBar(dayName, model)
        segments.forEachIndexed { segIdx, seg ->
            when (seg) {
                is ScheduleSegment.Break -> {
                    val markerHere = model.nowMarker?.takeIf { it.itemIndex == seg.index }
                    val filled = model.nowMarker != null && seg.index < model.nowMarker.itemIndex
                    RailBreakRow(gap = seg.gap, railFilled = filled, nowMarker = markerHere, dotColor = colors.live)
                }
                is ScheduleSegment.ClassGroup -> {
                    seg.blocks.forEachIndexed { pos, (idx, block) ->
                        val markerHere = model.nowMarker?.takeIf { it.itemIndex == idx }
                        val isAboveNow = model.nowMarker != null && idx < model.nowMarker.itemIndex
                        val att = matchAttendance(block.primaryPeriod, attendance)
                        Row(
                            modifier = Modifier
                                .fillMaxWidth()
                                .height(IntrinsicSize.Min)
                                .semantics(mergeDescendants = true) { contentDescription = block.accessibilitySentence() },
                        ) {
                            TimeColumn(block, block.status == BlockStatus.DONE)
                            RailSegment(
                                status = block.status,
                                showTop = !(segIdx == 0 && pos == 0),
                                showBottom = !(segIdx == segments.lastIndex && pos == seg.blocks.lastIndex),
                                topFilled = isAboveNow || markerHere != null || block.status == BlockStatus.DONE,
                                bottomFilled = isAboveNow,
                                activeColor = colors.live,
                                neutralColor = colors.outlineVariant,
                                surfaceColor = colors.background,
                                reducedMotion = theme.motion.reducedMotion,
                            )
                            NothingClassCard(
                                block = block,
                                att = att,
                                liveProgress = markerHere?.fraction ?: 0f,
                                onTap = { onTapBlock(block) },
                                onCopyRoom = { if (block.room.isNotEmpty()) onCopyRoom(block.room) },
                                onSimulateSkip = { onSimulateSkip(block.primaryPeriod) },
                                onOpenCoursePage = onOpenCoursePage,
                                modifier = Modifier
                                    .weight(1f)
                                    .padding(bottom = if (pos < seg.blocks.lastIndex) 8.dp else 0.dp),
                            )
                        }
                    }
                }
            }
        }
    }
}

@Composable
private fun DayHeaderBar(dayName: String, model: DayModel) {
    val theme = AppTheme.current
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
                color = theme.colors.onSurfaceVariant,
            )
        }
    }
}

@Composable
private fun TimeColumn(block: ClassBlock, isDone: Boolean) {
    val theme = AppTheme.current
    Column(
        horizontalAlignment = Alignment.Start,
        modifier = Modifier
            .width(M3_TIME_COL_WIDTH)
            .padding(top = 15.dp)
            .alpha(if (isDone) 0.48f else 1f),
    ) {
        Text(
            text = block.startTime,
            style = MaterialTheme.typography.labelMedium.copy(
                fontWeight = FontWeight.SemiBold,
                fontFamily = theme.typography.monoFont,
                fontFeatureSettings = "tnum",
            ),
            color = theme.colors.onSurface,
        )
        Spacer(Modifier.height(2.dp))
        Text(
            text = block.endTime,
            style = MaterialTheme.typography.labelSmall.copy(
                fontFamily = theme.typography.monoFont,
                fontFeatureSettings = "tnum",
            ),
            color = theme.colors.onSurfaceVariant,
        )
    }
}

@OptIn(ExperimentalFoundationApi::class)
@Composable
private fun ExpressiveClassCard(
    block: ClassBlock,
    att: AttendanceItem?,
    shape: androidx.compose.ui.graphics.Shape,
    accentDot: Color,
    liveProgress: Float,
    onTap: () -> Unit,
    onCopyRoom: () -> Unit,
    onSimulateSkip: () -> Unit,
    onOpenCoursePage: () -> Unit,
    modifier: Modifier = Modifier,
) {
    val theme = AppTheme.current
    val colors = theme.colors
    val isDone = block.status == BlockStatus.DONE
    val isLive = block.status == BlockStatus.LIVE
    val isNext = block.status == BlockStatus.NEXT
    val clipboard = LocalClipboardManager.current
    val haptics = LocalHapticFeedback.current
    var menuExpanded by remember { mutableStateOf(false) }

    Box(modifier = modifier) {
        Surface(
            shape = shape,
            color = colors.surfaceContainer,
            border = when {
                isLive -> BorderStroke(1.2.dp, colors.primary.copy(alpha = 0.5f))
                isNext -> BorderStroke(1.dp, colors.primary.copy(alpha = 0.35f))
                !theme.isDark -> BorderStroke(0.75.dp, colors.outlineVariant.copy(alpha = 0.45f))
                else -> null
            },
            modifier = Modifier
                .fillMaxWidth()
                .alpha(if (isDone) 0.52f else 1f)
                .clip(shape)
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
                    .drawBehind {
                        if (isLive && liveProgress > 0f) {
                            drawRect(
                                color = colors.primary.copy(alpha = 0.14f),
                                size = Size((size.width * liveProgress).coerceAtLeast(1f), size.height),
                            )
                        }
                    },
            ) {
                Column(modifier = Modifier.padding(horizontal = 16.dp, vertical = 14.dp)) {
                    Row(verticalAlignment = Alignment.Top) {
                        Column(modifier = Modifier.weight(1f)) {
                            Row(
                                verticalAlignment = Alignment.CenterVertically,
                                horizontalArrangement = Arrangement.spacedBy(6.dp),
                            ) {
                                Box(Modifier.size(7.dp).clip(CircleShape).background(accentDot))
                                Text(
                                    text = buildString {
                                        append("${block.code} · ${block.kind}")
                                        if (block.isMerged) append(" · ×${block.periodCount}")
                                    },
                                    style = MaterialTheme.typography.labelSmall.copy(fontWeight = FontWeight.SemiBold),
                                    color = colors.onSurfaceVariant,
                                    maxLines = 1,
                                    overflow = TextOverflow.Ellipsis,
                                )
                                if (isNext || isLive) {
                                    StatusChip(
                                        label = if (isLive) "Live" else "Next",
                                        containerColor = if (isLive) colors.primary else colors.secondaryContainer,
                                        contentColor = if (isLive) colors.onPrimary else colors.onSecondaryContainer,
                                    )
                                }
                            }
                            Spacer(Modifier.height(4.dp))
                            Text(
                                text = block.name,
                                style = MaterialTheme.typography.titleSmall.copy(fontWeight = FontWeight.SemiBold),
                                color = colors.onSurface,
                                maxLines = 2,
                                overflow = TextOverflow.Ellipsis,
                            )
                        }
                        if (block.room.isNotEmpty()) {
                            Spacer(Modifier.width(10.dp))
                            StatusChip(
                                label = block.room,
                                containerColor = if (isLive) colors.primaryContainer else colors.chipSurface,
                                contentColor = if (isLive) colors.onPrimaryContainer else colors.onSurfaceVariant,
                            )
                        }
                    }
                    if (att != null && att.totalClasses > 0) {
                        val pctColor = when {
                            att.attendancePercentage < 75.0 -> colors.danger
                            att.attendancePercentage < 80.0 -> colors.caution
                            else -> colors.safe
                        }
                        Spacer(Modifier.height(6.dp))
                        Text(
                            text = "Attendance ${att.attendancePercentage.roundToInt()}% · ${att.attendedClasses}/${att.totalClasses}",
                            style = MaterialTheme.typography.labelSmall.copy(fontFeatureSettings = "tnum"),
                            color = pctColor,
                        )
                    }
                }
            }
        }
        ClassContextMenu(menuExpanded, { menuExpanded = false }, block, att, clipboard, onCopyRoom, onOpenCoursePage, onSimulateSkip)
    }
}

@OptIn(ExperimentalFoundationApi::class)
@Composable
private fun OneUiClassRow(
    block: ClassBlock,
    att: AttendanceItem?,
    liveProgress: Float,
    onTap: () -> Unit,
    onCopyRoom: () -> Unit,
    onSimulateSkip: () -> Unit,
    onOpenCoursePage: () -> Unit,
) {
    val theme = AppTheme.current
    val colors = theme.colors
    val isDone = block.status == BlockStatus.DONE
    val isLive = block.status == BlockStatus.LIVE
    val clipboard = LocalClipboardManager.current
    val haptics = LocalHapticFeedback.current
    var menuExpanded by remember { mutableStateOf(false) }

    Box(modifier = Modifier.fillMaxWidth()) {
        Row(
            verticalAlignment = Alignment.CenterVertically,
            modifier = Modifier
                .fillMaxWidth()
                .alpha(if (isDone) 0.5f else 1f)
                .drawBehind {
                    if (isLive && liveProgress > 0f) {
                        drawRect(
                            color = colors.primary.copy(alpha = 0.11f),
                            size = Size((size.width * liveProgress).coerceAtLeast(1f), size.height),
                        )
                    }
                }
                .combinedClickable(
                    onClick = onTap,
                    onLongClick = {
                        haptics.performHapticFeedback(HapticFeedbackType.LongPress)
                        menuExpanded = true
                    },
                )
                .padding(horizontal = 16.dp, vertical = 14.dp),
        ) {
            Column(modifier = Modifier.width(50.dp)) {
                Text(
                    text = block.startTime,
                    style = MaterialTheme.typography.labelMedium.copy(
                        fontWeight = FontWeight.Bold,
                        fontFeatureSettings = "tnum",
                    ),
                    color = if (isLive) colors.primary else colors.onSurface,
                )
                Text(
                    text = block.endTime,
                    style = MaterialTheme.typography.labelSmall.copy(fontFeatureSettings = "tnum"),
                    color = colors.onSurfaceVariant,
                )
            }
            Box(
                modifier = Modifier
                    .width(3.dp)
                    .height(34.dp)
                    .clip(RoundedCornerShape(50))
                    .background(
                        when (block.status) {
                            BlockStatus.LIVE -> colors.primary
                            BlockStatus.NEXT -> colors.primary.copy(alpha = 0.5f)
                            BlockStatus.DONE -> colors.outlineVariant.copy(alpha = 0.5f)
                            BlockStatus.UPCOMING -> theme.courseSpineColor(block.code)
                        },
                    ),
            )
            Spacer(Modifier.width(12.dp))
            Column(modifier = Modifier.weight(1f)) {
                Text(
                    text = block.name,
                    style = MaterialTheme.typography.titleSmall.copy(fontWeight = FontWeight.SemiBold),
                    color = colors.onSurface,
                    maxLines = 2,
                    overflow = TextOverflow.Ellipsis,
                )
                Spacer(Modifier.height(2.dp))
                Text(
                    text = buildString {
                        append("${block.code} · ${block.kind}")
                        if (block.isMerged) append(" · ×${block.periodCount}")
                        if (att != null && att.totalClasses > 0) append(" · ${att.attendancePercentage.roundToInt()}%")
                    },
                    style = MaterialTheme.typography.bodySmall.copy(fontFeatureSettings = "tnum"),
                    color = if (isLive) colors.primary else colors.onSurfaceVariant,
                    maxLines = 1,
                    overflow = TextOverflow.Ellipsis,
                )
            }
            if (block.room.isNotEmpty()) {
                Spacer(Modifier.width(10.dp))
                Surface(
                    shape = RoundedCornerShape(10.dp),
                    color = if (isLive) colors.primaryContainer else colors.chipSurface,
                ) {
                    Text(
                        text = block.room,
                        style = MaterialTheme.typography.labelSmall.copy(
                            fontWeight = FontWeight.SemiBold,
                            fontFeatureSettings = "tnum",
                        ),
                        color = if (isLive) colors.onPrimaryContainer else colors.onSurfaceVariant,
                        modifier = Modifier.padding(horizontal = 8.dp, vertical = 4.dp),
                    )
                }
            }
        }
        ClassContextMenu(menuExpanded, { menuExpanded = false }, block, att, clipboard, onCopyRoom, onOpenCoursePage, onSimulateSkip)
    }
}

@OptIn(ExperimentalFoundationApi::class)
@Composable
private fun NothingClassCard(
    block: ClassBlock,
    att: AttendanceItem?,
    liveProgress: Float,
    onTap: () -> Unit,
    onCopyRoom: () -> Unit,
    onSimulateSkip: () -> Unit,
    onOpenCoursePage: () -> Unit,
    modifier: Modifier = Modifier,
) {
    val theme = AppTheme.current
    val colors = theme.colors
    val isDone = block.status == BlockStatus.DONE
    val isLive = block.status == BlockStatus.LIVE
    val isNext = block.status == BlockStatus.NEXT
    val clipboard = LocalClipboardManager.current
    val haptics = LocalHapticFeedback.current
    var menuExpanded by remember { mutableStateOf(false) }

    Box(modifier = modifier) {
        Surface(
            shape = RoundedCornerShape(14.dp),
            color = colors.surface,
            border = BorderStroke(
                width = 1.dp,
                color = when {
                    isLive -> colors.live
                    isNext -> colors.onSurface
                    else -> colors.outlineVariant
                },
            ),
            modifier = Modifier
                .fillMaxWidth()
                .alpha(if (isDone) 0.48f else 1f)
                .clip(RoundedCornerShape(14.dp))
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
                    .drawBehind {
                        if (isLive && liveProgress > 0f) {
                            drawRect(
                                color = colors.onSurface.copy(alpha = 0.08f),
                                size = Size((size.width * liveProgress).coerceAtLeast(1f), size.height),
                            )
                        }
                    },
            ) {
                Column(modifier = Modifier.padding(horizontal = 14.dp, vertical = 13.dp)) {
                    Row(verticalAlignment = Alignment.Top) {
                        Column(modifier = Modifier.weight(1f)) {
                            Row(
                                verticalAlignment = Alignment.CenterVertically,
                                horizontalArrangement = Arrangement.spacedBy(6.dp),
                            ) {
                                if (isLive || isNext) {
                                    Surface(
                                        shape = RoundedCornerShape(4.dp),
                                        color = if (isLive) colors.live else colors.onSurface,
                                    ) {
                                        Text(
                                            text = if (isLive) "LIVE" else "NEXT",
                                            style = MaterialTheme.typography.labelSmall.copy(
                                                fontSize = 9.sp,
                                                fontFamily = theme.typography.monoFont,
                                                letterSpacing = 0.8.sp,
                                                fontWeight = FontWeight.Bold,
                                            ),
                                            color = if (isLive) colors.onLive else colors.surface,
                                            modifier = Modifier.padding(horizontal = 5.dp, vertical = 1.dp),
                                        )
                                    }
                                }
                                Text(
                                    text = buildString {
                                        append("${block.code} // ${block.kind.uppercase()}")
                                        if (block.isMerged) append(" ×${block.periodCount}")
                                    },
                                    style = MaterialTheme.typography.labelSmall.copy(
                                        fontFamily = theme.typography.monoFont,
                                        letterSpacing = 0.5.sp,
                                    ),
                                    color = colors.onSurfaceVariant,
                                    maxLines = 1,
                                    overflow = TextOverflow.Ellipsis,
                                )
                            }
                            Spacer(Modifier.height(4.dp))
                            Text(
                                text = block.name,
                                style = MaterialTheme.typography.titleSmall.copy(fontWeight = FontWeight.SemiBold),
                                color = colors.onSurface,
                                maxLines = 2,
                                overflow = TextOverflow.Ellipsis,
                            )
                        }
                        if (block.room.isNotEmpty()) {
                            Spacer(Modifier.width(10.dp))
                            Surface(
                                shape = RoundedCornerShape(6.dp),
                                color = Color.Transparent,
                                border = BorderStroke(1.dp, if (isLive) colors.live else colors.outlineVariant),
                            ) {
                                Text(
                                    text = block.room,
                                    style = MaterialTheme.typography.labelSmall.copy(
                                        fontFamily = theme.typography.monoFont,
                                        fontWeight = FontWeight.Bold,
                                    ),
                                    color = if (isLive) colors.live else colors.onSurface,
                                    modifier = Modifier.padding(horizontal = 7.dp, vertical = 3.dp),
                                )
                            }
                        }
                    }
                    if (att != null && att.totalClasses > 0) {
                        Spacer(Modifier.height(6.dp))
                        val isLow = att.attendancePercentage < 75.0
                        Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                            Box(
                                modifier = Modifier
                                    .size(5.dp)
                                    .clip(CircleShape)
                                    .background(if (isLow) colors.live else colors.onSurfaceVariant),
                            )
                            Text(
                                text = "ATT ${att.attendancePercentage.roundToInt()}% (${att.attendedClasses}/${att.totalClasses})",
                                style = MaterialTheme.typography.labelSmall.copy(
                                    fontFamily = theme.typography.monoFont,
                                    fontFeatureSettings = "tnum",
                                ),
                                color = if (isLow) colors.live else colors.onSurfaceVariant,
                            )
                        }
                    }
                }
            }
        }
        ClassContextMenu(menuExpanded, { menuExpanded = false }, block, att, clipboard, onCopyRoom, onOpenCoursePage, onSimulateSkip)
    }
}

@Composable
private fun ClassContextMenu(
    expanded: Boolean,
    onDismiss: () -> Unit,
    block: ClassBlock,
    att: AttendanceItem?,
    clipboard: androidx.compose.ui.platform.ClipboardManager,
    onCopyRoom: () -> Unit,
    onOpenCoursePage: () -> Unit,
    onSimulateSkip: () -> Unit,
) {
    DropdownMenu(expanded = expanded, onDismissRequest = onDismiss) {
        if (block.room.isNotEmpty()) {
            DropdownMenuItem(
                text = { Text("Copy room") },
                leadingIcon = { Icon(Icons.Rounded.ContentCopy, contentDescription = null) },
                onClick = {
                    onDismiss()
                    clipboard.setText(AnnotatedString(block.room))
                    onCopyRoom()
                },
            )
        }
        DropdownMenuItem(
            text = { Text("Open course page") },
            leadingIcon = { Icon(Icons.Rounded.MenuBook, contentDescription = null) },
            onClick = {
                onDismiss()
                onOpenCoursePage()
            },
        )
        if (att != null) {
            DropdownMenuItem(
                text = { Text("Simulate skip") },
                leadingIcon = { Icon(Icons.Rounded.EventBusy, contentDescription = null) },
                onClick = {
                    onDismiss()
                    onSimulateSkip()
                },
            )
        }
    }
}

@Composable
private fun RailBreakRow(
    gap: GapBlock,
    railFilled: Boolean,
    nowMarker: NowMarker?,
    dotColor: Color,
) {
    val theme = AppTheme.current
    val colors = theme.colors
    val isNothing = theme.style == DesignStyle.NOTHING_OS
    Row(
        verticalAlignment = Alignment.CenterVertically,
        modifier = Modifier
            .fillMaxWidth()
            .height(44.dp),
    ) {
        Spacer(Modifier.width(M3_TIME_COL_WIDTH))
        Box(
            contentAlignment = Alignment.Center,
            modifier = Modifier
                .width(M3_RAIL_WIDTH)
                .fillMaxHeight(),
        ) {
            Canvas(modifier = Modifier.fillMaxSize()) {
                val cx = size.width / 2f
                val dash = PathEffect.dashPathEffect(floatArrayOf(5f, 5f))
                drawLine(
                    color = if (railFilled || nowMarker != null) dotColor else colors.outlineVariant.copy(alpha = 0.55f),
                    start = Offset(cx, -2.dp.toPx()),
                    end = Offset(cx, size.height + 2.dp.toPx()),
                    strokeWidth = 2.dp.toPx(),
                    pathEffect = if (railFilled) null else dash,
                )
            }
            Box(
                contentAlignment = Alignment.Center,
                modifier = Modifier
                    .size(16.dp)
                    .clip(CircleShape)
                    .background(colors.background),
            ) {
                Icon(
                    Icons.Rounded.Coffee,
                    contentDescription = null,
                    tint = if (nowMarker != null) dotColor else colors.onSurfaceVariant,
                    modifier = Modifier.size(12.dp),
                )
            }
        }
        Spacer(Modifier.width(4.dp))
        Surface(
            shape = if (isNothing) RoundedCornerShape(6.dp) else theme.shapes.chip,
            color = if (isNothing) Color.Transparent else colors.chipSurface,
            border = if (isNothing) BorderStroke(1.dp, if (nowMarker != null) dotColor else colors.outlineVariant) else null,
        ) {
            Text(
                text = when {
                    nowMarker != null && isNothing -> "${nowMarker.timeLabel} // ${gap.label.uppercase()}"
                    nowMarker != null -> "${nowMarker.timeLabel} · ${gap.label}"
                    isNothing -> "// ${gap.label.uppercase()}"
                    else -> "Free until ${gap.endTime} · ${gap.label.removePrefix("Free · ")}"
                },
                style = MaterialTheme.typography.labelSmall.copy(
                    fontFamily = theme.typography.monoFont,
                    fontWeight = if (nowMarker != null) FontWeight.Bold else FontWeight.Medium,
                    fontFeatureSettings = "tnum",
                ),
                color = if (nowMarker != null) dotColor else colors.onSurfaceVariant,
                modifier = Modifier.padding(horizontal = 10.dp, vertical = 4.dp),
            )
        }
    }
}

@Composable
private fun RailSegment(
    status: BlockStatus,
    showTop: Boolean,
    showBottom: Boolean,
    topFilled: Boolean,
    bottomFilled: Boolean,
    activeColor: Color,
    neutralColor: Color,
    surfaceColor: Color,
    reducedMotion: Boolean,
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

    Canvas(
        modifier = Modifier
            .width(M3_RAIL_WIDTH)
            .fillMaxHeight()
            .graphicsLayer { },
    ) {
        val cx = size.width / 2f
        val cy = NODE_ANCHOR_Y.toPx().coerceAtMost(size.height / 2f)
        val overlap = 3.dp.toPx()

        if (showTop) {
            drawLine(
                color = if (topFilled) activeColor else neutralColor,
                start = Offset(cx, -overlap),
                end = Offset(cx, cy - 6.dp.toPx()),
                strokeWidth = 2.dp.toPx(),
                cap = StrokeCap.Round,
            )
        }
        if (showBottom) {
            drawLine(
                color = if (bottomFilled) activeColor else neutralColor,
                start = Offset(cx, cy + 6.dp.toPx()),
                end = Offset(cx, size.height + overlap),
                strokeWidth = 2.dp.toPx(),
                cap = StrokeCap.Round,
            )
        }

        when (status) {
            BlockStatus.DONE -> drawCircle(color = activeColor, radius = 4.dp.toPx(), center = Offset(cx, cy))
            BlockStatus.LIVE -> {
                if (!reducedMotion) {
                    drawCircle(
                        color = activeColor.copy(alpha = (1f - pulse) * 0.36f),
                        radius = (5.5.dp + 6.5.dp * pulse).toPx(),
                        center = Offset(cx, cy),
                    )
                }
                drawCircle(color = activeColor, radius = 5.5.dp.toPx(), center = Offset(cx, cy))
                drawCircle(color = surfaceColor, radius = 2.dp.toPx(), center = Offset(cx, cy))
            }
            BlockStatus.NEXT -> {
                drawCircle(color = surfaceColor, radius = 5.dp.toPx(), center = Offset(cx, cy))
                drawCircle(color = activeColor, radius = 5.dp.toPx(), center = Offset(cx, cy), style = Stroke(width = 2.dp.toPx()))
            }
            BlockStatus.UPCOMING -> {
                drawCircle(color = surfaceColor, radius = 4.dp.toPx(), center = Offset(cx, cy))
                drawCircle(color = neutralColor, radius = 4.dp.toPx(), center = Offset(cx, cy), style = Stroke(width = 1.6.dp.toPx()))
            }
        }
    }
}

internal fun formatCountdown(totalSec: Int): String {
    val h = totalSec / 3600
    val m = (totalSec % 3600) / 60
    val s = totalSec % 60
    return when {
        h > 0 -> "${h}h ${m.toString().padStart(2, '0')}m"
        m > 0 -> "${m}m ${s.toString().padStart(2, '0')}s"
        else -> "${s}s"
    }
}

internal fun formatCountdownShort(totalSec: Int): String {
    val h = totalSec / 3600
    val m = (totalSec % 3600) / 60
    return when {
        h > 0 -> "$h hours $m minutes"
        m > 0 -> "$m minutes"
        else -> "less than a minute"
    }
}

internal fun matchAttendance(cls: TimetableClass, list: List<AttendanceItem>): AttendanceItem? {
    val code = cls.courseCode.trim().uppercase()
    val isLab = cls.kind.equals("Lab", ignoreCase = true)
    return list.firstOrNull { it.courseCode.trim().uppercase() == code && it.isLab == isLab }
        ?: list.firstOrNull { it.courseCode.trim().uppercase() == code }
}
