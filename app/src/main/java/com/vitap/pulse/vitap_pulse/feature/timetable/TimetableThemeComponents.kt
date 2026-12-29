package com.vitap.pulse.vitap_pulse.feature.timetable

import androidx.compose.animation.AnimatedContent
import androidx.compose.animation.SizeTransform
import androidx.compose.animation.core.FastOutSlowInEasing
import androidx.compose.animation.core.animateFloatAsState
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
import androidx.compose.ui.graphics.StrokeCap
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
import androidx.compose.ui.unit.Dp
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
                DesignStyle.MATERIAL3 -> Material3HeroCard(glance, isToday, clickAction)
                DesignStyle.ONE_UI -> OneUiHeroCard(glance, isToday, clickAction)
                DesignStyle.NOTHING_OS -> NothingHeroCard(glance, isToday, clickAction)
            }
        }
    }
}

@Composable
private fun Material3HeroCard(
    glance: GlanceState,
    isToday: Boolean,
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
    val barColor = if (isLive) colors.onPrimary else colors.primary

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
                    ThemeProgressBar(
                        progress = glance.progress,
                        activeColor = barColor,
                        trackColor = fg.copy(alpha = 0.22f),
                        height = 8.dp,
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
                                color = barColor,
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
                    ThemeProgressBar(
                        progress = glance.progress,
                        activeColor = barColor,
                        trackColor = fg.copy(alpha = 0.18f),
                        height = 8.dp,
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
                        ThemeProgressBar(
                            progress = glance.progress,
                            activeColor = colors.primary,
                            trackColor = colors.surfaceContainerHighest,
                            height = 7.dp,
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
                        ThemeProgressBar(
                            progress = glance.progress,
                            activeColor = colors.primary,
                            trackColor = colors.surfaceContainerHighest,
                            height = 7.dp,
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
                        ThemeProgressBar(
                            progress = glance.progress,
                            activeColor = colors.onSurface,
                            trackColor = colors.surfaceContainerHighest,
                            headColor = colors.live,
                            dots = 22,
                            height = 10.dp,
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
                        ThemeProgressBar(
                            progress = glance.progress,
                            activeColor = colors.onSurface,
                            trackColor = colors.surfaceContainerHighest,
                            headColor = colors.live,
                            dots = 22,
                            height = 10.dp,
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

/**
 * Unified theme-matched progress bar used cleanly inside Hero, Class cards, and Breaks:
 * - Material 3: split active/track rounded bars separated by a crisp vertical crest marker
 * - One UI: smooth thick Samsung rounded pill bar
 * - Nothing OS: discrete circular LED dot-matrix array with an illuminated head LED
 */
@Composable
internal fun ThemeProgressBar(
    progress: Float,
    activeColor: Color,
    trackColor: Color,
    modifier: Modifier = Modifier,
    headColor: Color = activeColor,
    dots: Int = 18,
    height: Dp = 8.dp,
) {
    val theme = AppTheme.current
    val style = theme.style
    val clamped = progress.coerceIn(0f, 1f)
    val animProgress by animateFloatAsState(
        targetValue = clamped,
        animationSpec = tween(durationMillis = theme.motion.duration(280), easing = FastOutSlowInEasing),
        label = "themeProgressAnim",
    )

    Canvas(
        modifier = modifier
            .fillMaxWidth()
            .height(height)
            .graphicsLayer { },
    ) {
        val cy = size.height / 2f
        val w = size.width
        when (style) {
            DesignStyle.NOTHING_OS -> {
                val r = (size.height * 0.28f).coerceIn(2.dp.toPx(), 3.2.dp.toPx())
                val step = if (dots > 1) (w - r * 2f) / (dots - 1) else 0f
                val headIdx = (animProgress * (dots - 1)).roundToInt().coerceIn(0, dots - 1)
                for (i in 0 until dots) {
                    val x = r + i * step
                    val isHead = animProgress > 0f && i == headIdx
                    val isLit = animProgress > 0f && i < headIdx
                    drawCircle(
                        color = when {
                            isHead -> headColor
                            isLit -> activeColor
                            else -> trackColor
                        },
                        radius = if (isHead) r * 1.3f else r,
                        center = Offset(x, cy),
                    )
                }
            }
            DesignStyle.ONE_UI -> {
                val barH = size.height * 0.78f
                drawLine(
                    color = trackColor,
                    start = Offset(0f, cy),
                    end = Offset(w, cy),
                    strokeWidth = barH,
                    cap = StrokeCap.Round,
                )
                val endX = w * animProgress
                if (endX > 0f) {
                    drawLine(
                        color = activeColor,
                        start = Offset(0f, cy),
                        end = Offset(endX, cy),
                        strokeWidth = barH,
                        cap = StrokeCap.Round,
                    )
                }
            }
            DesignStyle.MATERIAL3 -> {
                val activeH = size.height * 0.85f
                val trackH = size.height * 0.56f
                val gap = 6.dp.toPx()
                val tipX = (w * animProgress).coerceIn(4.dp.toPx(), (w - 4.dp.toPx()).coerceAtLeast(4.dp.toPx()))
                val activeEnd = (tipX - gap).coerceAtLeast(0f)
                if (activeEnd > 2.dp.toPx()) {
                    drawLine(
                        color = activeColor,
                        start = Offset(0f, cy),
                        end = Offset(activeEnd, cy),
                        strokeWidth = activeH,
                        cap = StrokeCap.Round,
                    )
                }
                val trackStart = (tipX + gap).coerceAtMost(w)
                if (trackStart < w - 2.dp.toPx()) {
                    drawLine(
                        color = trackColor,
                        start = Offset(trackStart, cy),
                        end = Offset(w, cy),
                        strokeWidth = trackH,
                        cap = StrokeCap.Round,
                    )
                }
                drawLine(
                    color = activeColor,
                    start = Offset(tipX, 0f),
                    end = Offset(tipX, size.height),
                    strokeWidth = 3.dp.toPx(),
                    cap = StrokeCap.Round,
                )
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
    val segments = remember(model.items) { groupTimelineSegments(model.items) }

    Column(
        modifier = Modifier.fillMaxWidth(),
        verticalArrangement = Arrangement.spacedBy(10.dp),
    ) {
        DayHeaderBar(dayName, model)
        segments.forEach { seg ->
            when (seg) {
                is ScheduleSegment.Break -> {
                    val markerHere = model.nowMarker?.takeIf { it.itemIndex == seg.index }
                    Material3BreakBand(gap = seg.gap, nowMarker = markerHere)
                }
                is ScheduleSegment.ClassGroup -> {
                    Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
                        seg.blocks.forEach { (idx, block) ->
                            val markerHere = model.nowMarker?.takeIf { it.itemIndex == idx }
                            Material3BentoClassCard(
                                block = block,
                                att = matchAttendance(block.primaryPeriod, attendance),
                                liveProgress = markerHere?.fraction ?: 0f,
                                onTap = { onTapBlock(block) },
                                onCopyRoom = { if (block.room.isNotEmpty()) onCopyRoom(block.room) },
                                onSimulateSkip = { onSimulateSkip(block.primaryPeriod) },
                                onOpenCoursePage = onOpenCoursePage,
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
    val segments = remember(model.items) { groupTimelineSegments(model.items) }

    Column(
        modifier = Modifier.fillMaxWidth(),
        verticalArrangement = Arrangement.spacedBy(10.dp),
    ) {
        DayHeaderBar(dayName, model)
        segments.forEach { seg ->
            when (seg) {
                is ScheduleSegment.Break -> {
                    val markerHere = model.nowMarker?.takeIf { it.itemIndex == seg.index }
                    OneUiBreakBand(gap = seg.gap, nowMarker = markerHere)
                }
                is ScheduleSegment.ClassGroup -> {
                    AppInsetGroup {
                        seg.blocks.forEachIndexed { pos, (idx, block) ->
                            val markerHere = model.nowMarker?.takeIf { it.itemIndex == idx }
                            OneUiClassRow(
                                block = block,
                                att = matchAttendance(block.primaryPeriod, attendance),
                                liveProgress = markerHere?.fraction ?: 0f,
                                onTap = { onTapBlock(block) },
                                onCopyRoom = { if (block.room.isNotEmpty()) onCopyRoom(block.room) },
                                onSimulateSkip = { onSimulateSkip(block.primaryPeriod) },
                                onOpenCoursePage = onOpenCoursePage,
                            )
                            if (pos < seg.blocks.lastIndex) {
                                AppInsetDivider(insetStart = 18.dp, modifier = Modifier.padding(end = 18.dp))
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
    val segments = remember(model.items) { groupTimelineSegments(model.items) }

    Column(
        modifier = Modifier.fillMaxWidth(),
        verticalArrangement = Arrangement.spacedBy(10.dp),
    ) {
        DayHeaderBar(dayName, model)
        segments.forEach { seg ->
            when (seg) {
                is ScheduleSegment.Break -> {
                    val markerHere = model.nowMarker?.takeIf { it.itemIndex == seg.index }
                    NothingBreakBand(gap = seg.gap, nowMarker = markerHere)
                }
                is ScheduleSegment.ClassGroup -> {
                    Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
                        seg.blocks.forEach { (idx, block) ->
                            val markerHere = model.nowMarker?.takeIf { it.itemIndex == idx }
                            NothingClassModule(
                                block = block,
                                att = matchAttendance(block.primaryPeriod, attendance),
                                liveProgress = markerHere?.fraction ?: 0f,
                                onTap = { onTapBlock(block) },
                                onCopyRoom = { if (block.room.isNotEmpty()) onCopyRoom(block.room) },
                                onSimulateSkip = { onSimulateSkip(block.primaryPeriod) },
                                onOpenCoursePage = onOpenCoursePage,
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
            .padding(bottom = 2.dp),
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

@OptIn(ExperimentalFoundationApi::class)
@Composable
private fun Material3BentoClassCard(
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
    val isNext = block.status == BlockStatus.NEXT
    val spineColor = theme.courseSpineColor(block.code)
    val clipboard = LocalClipboardManager.current
    val haptics = LocalHapticFeedback.current
    var menuExpanded by remember { mutableStateOf(false) }

    val cardShape = RoundedCornerShape(24.dp)
    val pillBg = when {
        isLive -> colors.primary
        isNext -> colors.primaryContainer
        else -> colors.surfaceContainerHigh
    }
    val pillFg = when {
        isLive -> colors.onPrimary
        isNext -> colors.onPrimaryContainer
        else -> colors.onSurface
    }

    Box(
        modifier = Modifier
            .fillMaxWidth()
            .semantics(mergeDescendants = true) { contentDescription = block.accessibilitySentence() },
    ) {
        Surface(
            shape = cardShape,
            color = if (isLive) colors.surfaceContainerHigh else colors.surfaceContainer,
            border = when {
                isLive -> BorderStroke(1.2.dp, colors.primary.copy(alpha = 0.55f))
                isNext -> BorderStroke(1.dp, colors.primary.copy(alpha = 0.35f))
                !theme.isDark -> BorderStroke(0.75.dp, colors.outlineVariant.copy(alpha = 0.45f))
                else -> null
            },
            modifier = Modifier
                .fillMaxWidth()
                .alpha(if (isDone) 0.54f else 1f)
                .clip(cardShape)
                .combinedClickable(
                    onClick = onTap,
                    onLongClick = {
                        haptics.performHapticFeedback(HapticFeedbackType.LongPress)
                        menuExpanded = true
                    },
                ),
        ) {
            Column(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(horizontal = 16.dp, vertical = 14.dp),
                verticalArrangement = Arrangement.spacedBy(8.dp),
            ) {
                // Top metadata bar: self-contained time capsule + kind/code + room badge
                Row(
                    verticalAlignment = Alignment.CenterVertically,
                    modifier = Modifier.fillMaxWidth(),
                ) {
                    Surface(
                        shape = RoundedCornerShape(50),
                        color = pillBg,
                        contentColor = pillFg,
                    ) {
                        Text(
                            text = "${block.startTime}–${block.endTime}",
                            style = MaterialTheme.typography.labelSmall.copy(
                                fontWeight = FontWeight.Bold,
                                fontFeatureSettings = "tnum",
                            ),
                            modifier = Modifier.padding(horizontal = 10.dp, vertical = 4.dp),
                        )
                    }
                    Spacer(Modifier.width(8.dp))
                    Box(Modifier.size(7.dp).clip(CircleShape).background(spineColor))
                    Spacer(Modifier.width(6.dp))
                    Text(
                        text = buildString {
                            append("${block.code} · ${block.kind}")
                            if (block.isMerged) append(" · ×${block.periodCount}")
                            if (isNext) append(" · Next")
                        },
                        style = MaterialTheme.typography.labelSmall.copy(fontWeight = FontWeight.SemiBold),
                        color = if (isNext) colors.primary else colors.onSurfaceVariant,
                        maxLines = 1,
                        overflow = TextOverflow.Ellipsis,
                        modifier = Modifier.weight(1f),
                    )
                    if (block.room.isNotEmpty()) {
                        Spacer(Modifier.width(8.dp))
                        StatusChip(
                            label = block.room,
                            containerColor = if (isLive) colors.primaryContainer else colors.chipSurface,
                            contentColor = if (isLive) colors.onPrimaryContainer else colors.onSurfaceVariant,
                        )
                    }
                }

                // Course name & faculty/attendance line
                Row(
                    verticalAlignment = Alignment.Bottom,
                    modifier = Modifier.fillMaxWidth(),
                ) {
                    Column(modifier = Modifier.weight(1f)) {
                        Text(
                            text = block.name,
                            style = MaterialTheme.typography.titleMedium.copy(fontWeight = FontWeight.SemiBold),
                            color = colors.onSurface,
                            maxLines = 2,
                            overflow = TextOverflow.Ellipsis,
                        )
                        val fac = CourseDisplay.formatFacultySchool(block.faculty)
                        if (fac.isNotEmpty()) {
                            Text(
                                text = fac,
                                style = MaterialTheme.typography.bodySmall,
                                color = colors.onSurfaceVariant,
                                maxLines = 1,
                                overflow = TextOverflow.Ellipsis,
                            )
                        }
                    }
                    if (att != null && att.totalClasses > 0) {
                        val pctColor = when {
                            att.attendancePercentage < 75.0 -> colors.danger
                            att.attendancePercentage < 80.0 -> colors.caution
                            else -> colors.safe
                        }
                        Spacer(Modifier.width(10.dp))
                        Text(
                            text = "${att.attendancePercentage.roundToInt()}%",
                            style = MaterialTheme.typography.labelMedium.copy(
                                fontWeight = FontWeight.Bold,
                                fontFeatureSettings = "tnum",
                            ),
                            color = pctColor,
                        )
                    }
                }

                // Matching expressive progress bar on live class card
                if (isLive) {
                    ThemeProgressBar(
                        progress = liveProgress,
                        activeColor = colors.primary,
                        trackColor = colors.surfaceContainerHighest,
                        height = 8.dp,
                    )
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
    val isNext = block.status == BlockStatus.NEXT
    val clipboard = LocalClipboardManager.current
    val haptics = LocalHapticFeedback.current
    var menuExpanded by remember { mutableStateOf(false) }

    Box(
        modifier = Modifier
            .fillMaxWidth()
            .semantics(mergeDescendants = true) { contentDescription = block.accessibilitySentence() },
    ) {
        Column(
            modifier = Modifier
                .fillMaxWidth()
                .alpha(if (isDone) 0.5f else 1f)
                .combinedClickable(
                    onClick = onTap,
                    onLongClick = {
                        haptics.performHapticFeedback(HapticFeedbackType.LongPress)
                        menuExpanded = true
                    },
                )
                .padding(horizontal = 18.dp, vertical = 15.dp),
            verticalArrangement = Arrangement.spacedBy(10.dp),
        ) {
            Row(verticalAlignment = Alignment.CenterVertically) {
                Column(modifier = Modifier.width(62.dp)) {
                    Text(
                        text = block.startTime,
                        style = MaterialTheme.typography.titleSmall.copy(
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
                            when {
                                isLive -> colors.primary
                                isNext -> colors.primary.copy(alpha = 0.5f)
                                isDone -> colors.outlineVariant.copy(alpha = 0.45f)
                                else -> theme.courseSpineColor(block.code)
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
                            if (isNext) append(" · Up next")
                            if (att != null && att.totalClasses > 0) append(" · ${att.attendancePercentage.roundToInt()}%")
                        },
                        style = MaterialTheme.typography.bodySmall.copy(fontFeatureSettings = "tnum"),
                        color = if (isLive || isNext) colors.primary else colors.onSurfaceVariant,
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
            if (isLive) {
                ThemeProgressBar(
                    progress = liveProgress,
                    activeColor = colors.primary,
                    trackColor = colors.surfaceContainerHighest,
                    height = 6.dp,
                )
            }
        }
        ClassContextMenu(menuExpanded, { menuExpanded = false }, block, att, clipboard, onCopyRoom, onOpenCoursePage, onSimulateSkip)
    }
}

@OptIn(ExperimentalFoundationApi::class)
@Composable
private fun NothingClassModule(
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
    val isNext = block.status == BlockStatus.NEXT
    val clipboard = LocalClipboardManager.current
    val haptics = LocalHapticFeedback.current
    var menuExpanded by remember { mutableStateOf(false) }

    val cardShape = RoundedCornerShape(16.dp)
    Box(
        modifier = Modifier
            .fillMaxWidth()
            .semantics(mergeDescendants = true) { contentDescription = block.accessibilitySentence() },
    ) {
        Surface(
            shape = cardShape,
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
                .alpha(if (isDone) 0.5f else 1f)
                .clip(cardShape)
                .combinedClickable(
                    onClick = onTap,
                    onLongClick = {
                        haptics.performHapticFeedback(HapticFeedbackType.LongPress)
                        menuExpanded = true
                    },
                ),
        ) {
            Column(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(horizontal = 16.dp, vertical = 14.dp),
                verticalArrangement = Arrangement.spacedBy(8.dp),
            ) {
                // Hardware top telemetry bar: Time range + status LED + room box
                Row(
                    verticalAlignment = Alignment.CenterVertically,
                    modifier = Modifier.fillMaxWidth(),
                ) {
                    Text(
                        text = "${block.startTime}–${block.endTime}",
                        style = MaterialTheme.typography.labelMedium.copy(
                            fontFamily = theme.typography.monoFont,
                            fontWeight = FontWeight.Bold,
                            fontFeatureSettings = "tnum",
                        ),
                        color = if (isLive) colors.live else colors.onSurface,
                    )
                    Spacer(Modifier.width(8.dp))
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
                    } else {
                        Text(
                            text = "// ${block.code}",
                            style = MaterialTheme.typography.labelSmall.copy(fontFamily = theme.typography.monoFont),
                            color = colors.onSurfaceVariant,
                        )
                    }
                    Spacer(Modifier.weight(1f))
                    if (block.room.isNotEmpty()) {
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
                                modifier = Modifier.padding(horizontal = 7.dp, vertical = 2.dp),
                            )
                        }
                    }
                }

                // Course title & monochrome metadata
                Text(
                    text = block.name,
                    style = MaterialTheme.typography.titleSmall.copy(fontWeight = FontWeight.SemiBold),
                    color = colors.onSurface,
                    maxLines = 2,
                    overflow = TextOverflow.Ellipsis,
                )

                Row(
                    verticalAlignment = Alignment.CenterVertically,
                    modifier = Modifier.fillMaxWidth(),
                ) {
                    Text(
                        text = buildString {
                            append("${block.code} · ${block.kind.uppercase()}")
                            if (block.isMerged) append(" ×${block.periodCount}")
                        },
                        style = MaterialTheme.typography.labelSmall.copy(
                            fontFamily = theme.typography.monoFont,
                            letterSpacing = 0.4.sp,
                        ),
                        color = colors.onSurfaceVariant,
                        maxLines = 1,
                        overflow = TextOverflow.Ellipsis,
                        modifier = Modifier.weight(1f),
                    )
                    if (att != null && att.totalClasses > 0) {
                        val isLow = att.attendancePercentage < 75.0
                        Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(5.dp)) {
                            Box(
                                modifier = Modifier
                                    .size(5.dp)
                                    .clip(CircleShape)
                                    .background(if (isLow) colors.live else colors.onSurfaceVariant),
                            )
                            Text(
                                text = "${att.attendancePercentage.roundToInt()}%",
                                style = MaterialTheme.typography.labelSmall.copy(
                                    fontFamily = theme.typography.monoFont,
                                    fontWeight = FontWeight.Bold,
                                    fontFeatureSettings = "tnum",
                                ),
                                color = if (isLow) colors.live else colors.onSurfaceVariant,
                            )
                        }
                    }
                }

                if (isLive) {
                    ThemeProgressBar(
                        progress = liveProgress,
                        activeColor = colors.onSurface,
                        trackColor = colors.surfaceContainerHighest,
                        headColor = colors.live,
                        dots = 20,
                        height = 10.dp,
                    )
                }
            }
        }
        ClassContextMenu(menuExpanded, { menuExpanded = false }, block, att, clipboard, onCopyRoom, onOpenCoursePage, onSimulateSkip)
    }
}

@Composable
private fun Material3BreakBand(
    gap: GapBlock,
    nowMarker: NowMarker?,
) {
    val theme = AppTheme.current
    val colors = theme.colors
    val isActive = nowMarker != null
    Surface(
        shape = RoundedCornerShape(18.dp),
        color = if (isActive) colors.primaryContainer.copy(alpha = 0.55f) else colors.surfaceContainerLow,
        border = if (!theme.isDark) BorderStroke(0.75.dp, colors.outlineVariant.copy(alpha = 0.35f)) else null,
        modifier = Modifier.fillMaxWidth(),
    ) {
        Column(
            modifier = Modifier
                .fillMaxWidth()
                .padding(horizontal = 16.dp, vertical = 10.dp),
            verticalArrangement = Arrangement.spacedBy(8.dp),
        ) {
            Row(verticalAlignment = Alignment.CenterVertically) {
                Box(
                    modifier = Modifier
                        .size(8.dp)
                        .clip(CircleShape)
                        .background(if (isActive) colors.primary else colors.onSurfaceVariant.copy(alpha = 0.5f)),
                )
                Spacer(Modifier.width(10.dp))
                Text(
                    text = if (isActive) "Free window · ${gap.label.removePrefix("Free · ")}" else gap.label,
                    style = MaterialTheme.typography.labelMedium.copy(fontWeight = FontWeight.SemiBold),
                    color = if (isActive) colors.onPrimaryContainer else colors.onSurface,
                    modifier = Modifier.weight(1f),
                )
                Text(
                    text = "${gap.startTime}–${gap.endTime}",
                    style = MaterialTheme.typography.labelSmall.copy(fontFeatureSettings = "tnum"),
                    color = if (isActive) colors.onPrimaryContainer else colors.onSurfaceVariant,
                )
            }
            if (isActive) {
                ThemeProgressBar(
                    progress = nowMarker!!.fraction,
                    activeColor = colors.primary,
                    trackColor = colors.onPrimaryContainer.copy(alpha = 0.16f),
                    height = 6.dp,
                )
            }
        }
    }
}

@Composable
private fun OneUiBreakBand(
    gap: GapBlock,
    nowMarker: NowMarker?,
) {
    val theme = AppTheme.current
    val colors = theme.colors
    val isActive = nowMarker != null
    if (isActive) {
        Surface(
            shape = RoundedCornerShape(22.dp),
            color = colors.surfaceContainer,
            border = if (!theme.isDark) BorderStroke(0.75.dp, colors.outlineVariant.copy(alpha = 0.45f)) else null,
            modifier = Modifier.fillMaxWidth(),
        ) {
            Column(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(horizontal = 18.dp, vertical = 12.dp),
                verticalArrangement = Arrangement.spacedBy(8.dp),
            ) {
                Row(verticalAlignment = Alignment.CenterVertically) {
                    Text(
                        text = "FREE WINDOW · ${gap.label.removePrefix("Free · ").uppercase()}",
                        style = MaterialTheme.typography.labelSmall.copy(fontWeight = FontWeight.Bold),
                        color = colors.primary,
                        modifier = Modifier.weight(1f),
                    )
                    Text(
                        text = "${gap.startTime}–${gap.endTime}",
                        style = MaterialTheme.typography.labelSmall.copy(fontFeatureSettings = "tnum"),
                        color = colors.onSurfaceVariant,
                    )
                }
                ThemeProgressBar(
                    progress = nowMarker!!.fraction,
                    activeColor = colors.primary,
                    trackColor = colors.surfaceContainerHighest,
                    height = 6.dp,
                )
            }
        }
    } else {
        Row(
            verticalAlignment = Alignment.CenterVertically,
            modifier = Modifier
                .fillMaxWidth()
                .padding(horizontal = 8.dp, vertical = 6.dp),
        ) {
            HorizontalDivider(
                thickness = 0.75.dp,
                color = colors.outlineVariant.copy(alpha = 0.4f),
                modifier = Modifier.weight(1f),
            )
            Text(
                text = "Break · ${gap.label.removePrefix("Free · ")} (${gap.startTime}–${gap.endTime})",
                style = MaterialTheme.typography.labelSmall.copy(fontFeatureSettings = "tnum"),
                color = colors.onSurfaceVariant,
                modifier = Modifier.padding(horizontal = 12.dp),
            )
            HorizontalDivider(
                thickness = 0.75.dp,
                color = colors.outlineVariant.copy(alpha = 0.4f),
                modifier = Modifier.weight(1f),
            )
        }
    }
}

@Composable
private fun NothingBreakBand(
    gap: GapBlock,
    nowMarker: NowMarker?,
) {
    val theme = AppTheme.current
    val colors = theme.colors
    val isActive = nowMarker != null
    Surface(
        shape = RoundedCornerShape(12.dp),
        color = colors.surfaceContainerLow,
        border = BorderStroke(1.dp, if (isActive) colors.live else colors.outlineVariant),
        modifier = Modifier.fillMaxWidth(),
    ) {
        Column(
            modifier = Modifier
                .fillMaxWidth()
                .padding(horizontal = 16.dp, vertical = 10.dp),
            verticalArrangement = Arrangement.spacedBy(8.dp),
        ) {
            Row(verticalAlignment = Alignment.CenterVertically) {
                Text(
                    text = "// BREAK · ${gap.label.removePrefix("Free · ").uppercase()}",
                    style = MaterialTheme.typography.labelSmall.copy(
                        fontFamily = theme.typography.monoFont,
                        letterSpacing = theme.typography.overlineTracking,
                        fontWeight = if (isActive) FontWeight.Bold else FontWeight.Medium,
                    ),
                    color = if (isActive) colors.live else colors.onSurfaceVariant,
                    modifier = Modifier.weight(1f),
                )
                Text(
                    text = "${gap.startTime}–${gap.endTime}",
                    style = MaterialTheme.typography.labelSmall.copy(
                        fontFamily = theme.typography.monoFont,
                        fontFeatureSettings = "tnum",
                    ),
                    color = colors.onSurfaceVariant,
                )
            }
            if (isActive) {
                ThemeProgressBar(
                    progress = nowMarker!!.fraction,
                    activeColor = colors.onSurface,
                    trackColor = colors.surfaceContainerHighest,
                    headColor = colors.live,
                    dots = 18,
                    height = 8.dp,
                )
            }
        }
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
