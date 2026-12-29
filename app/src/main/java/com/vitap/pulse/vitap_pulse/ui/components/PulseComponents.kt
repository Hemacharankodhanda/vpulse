package com.vitap.pulse.vitap_pulse.ui.components

import androidx.compose.animation.AnimatedContent
import androidx.compose.animation.animateColorAsState
import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.FastOutSlowInEasing
import androidx.compose.animation.core.RepeatMode
import androidx.compose.animation.core.Spring
import androidx.compose.animation.core.animateFloat
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.infiniteRepeatable
import androidx.compose.animation.core.rememberInfiniteTransition
import androidx.compose.animation.core.spring
import androidx.compose.animation.core.tween
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.slideInVertically
import androidx.compose.animation.slideOutVertically
import androidx.compose.animation.togetherWith
import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.ChevronRight
import androidx.compose.material3.*
import com.vitap.pulse.vitap_pulse.ui.theme.AppTheme
import com.vitap.pulse.vitap_pulse.ui.theme.DesignStyle
import com.vitap.pulse.vitap_pulse.ui.theme.LocalDesignStyle
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.composed
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.graphics.lerp
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.hapticfeedback.HapticFeedbackType
import androidx.compose.ui.input.pointer.PointerEventPass
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.platform.LocalHapticFeedback
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp

@Composable
fun ScreenHeader(
    overline: String,
    title: String,
    modifier: Modifier = Modifier,
    leading: (@Composable () -> Unit)? = null,
    action: (@Composable () -> Unit)? = null,
) {
    val theme = AppTheme.current
    val colors = theme.colors
    val typography = MaterialTheme.typography
    val style = theme.style
    val isRoot = leading == null
    val topPad = when {
        style == DesignStyle.ONE_UI && isRoot -> 22.dp
        style == DesignStyle.ONE_UI -> 12.dp
        isRoot -> 14.dp
        else -> 10.dp
    }
    val bottomPad = if (style == DesignStyle.ONE_UI) 12.dp else 10.dp
    val displayTitle = if (style == DesignStyle.NOTHING_OS) title.uppercase() else title
    val displayOverline = if (style == DesignStyle.NOTHING_OS) "// ${overline.uppercase()}" else overline.uppercase()
    val overlineStyle = typography.labelSmall.copy(
        fontFamily = theme.typography.monoFont,
        letterSpacing = theme.typography.overlineTracking,
        fontWeight = FontWeight.Medium,
    )
    val overlineColor = if (style == DesignStyle.NOTHING_OS) colors.live else colors.onSurfaceVariant

    Box(
        modifier = modifier
            .fillMaxWidth()
            .padding(
                start = theme.spacing.screenHorizontal,
                end = theme.spacing.screenHorizontal,
                top = topPad,
                bottom = bottomPad,
            ),
    ) {
        if (leading != null) {
            Row(
                verticalAlignment = Alignment.CenterVertically,
                modifier = Modifier.fillMaxWidth(),
            ) {
                leading()
                Spacer(Modifier.width(12.dp))
                Column(modifier = Modifier.weight(1f)) {
                    if (style != DesignStyle.ONE_UI) {
                        Text(
                            text = displayOverline,
                            style = overlineStyle,
                            color = overlineColor,
                            maxLines = 1,
                            overflow = TextOverflow.Ellipsis,
                        )
                        Spacer(Modifier.height(2.dp))
                    }
                    Text(
                        text = displayTitle,
                        style = typography.headlineMedium.copy(
                            fontFamily = theme.typography.displayFont,
                            fontWeight = if (style == DesignStyle.ONE_UI) FontWeight.SemiBold else FontWeight.Bold,
                        ),
                        color = colors.onSurface,
                        maxLines = 1,
                        overflow = TextOverflow.Ellipsis,
                    )
                }
                if (action != null) {
                    Spacer(Modifier.width(8.dp))
                    action()
                }
            }
        } else {
            Column(modifier = Modifier.fillMaxWidth()) {
                if (style != DesignStyle.ONE_UI) {
                    Row(verticalAlignment = Alignment.CenterVertically) {
                        if (style == DesignStyle.MATERIAL3) {
                            PulseLogoMark(color = colors.primary, size = 13.dp)
                            Spacer(Modifier.width(6.dp))
                        }
                        Text(
                            text = displayOverline,
                            style = overlineStyle,
                            color = overlineColor,
                            maxLines = 1,
                            overflow = TextOverflow.Ellipsis,
                        )
                    }
                    Spacer(Modifier.height(4.dp))
                }
                Row(
                    verticalAlignment = Alignment.CenterVertically,
                    modifier = Modifier.fillMaxWidth(),
                ) {
                    Text(
                        text = displayTitle,
                        style = typography.headlineLarge.copy(
                            fontFamily = theme.typography.displayFont,
                            fontWeight = if (style == DesignStyle.ONE_UI) FontWeight.SemiBold else FontWeight.Bold,
                        ),
                        color = colors.onSurface,
                        maxLines = 1,
                        overflow = TextOverflow.Ellipsis,
                        modifier = Modifier.weight(1f),
                    )
                    if (action != null) {
                        Spacer(Modifier.width(8.dp))
                        action()
                    }
                }
            }
        }
    }
}

@Composable
fun RoundedIconButton(
    icon: ImageVector,
    contentDescription: String?,
    onClick: () -> Unit,
    modifier: Modifier = Modifier,
    containerColor: Color = AppTheme.current.colors.surfaceContainerHigh,
    contentColor: Color = AppTheme.current.colors.onSurface,
) {
    val theme = AppTheme.current
    val style = theme.style
    val btnShape = if (style == DesignStyle.NOTHING_OS) RoundedCornerShape(12.dp) else CircleShape
    val borderMod = if (style == DesignStyle.NOTHING_OS) {
        Modifier.border(1.dp, theme.colors.outlineVariant, btnShape)
    } else Modifier
    FilledTonalIconButton(
        onClick = onClick,
        modifier = modifier
            .minimumInteractiveComponentSize()
            .size(44.dp)
            .then(borderMod),
        shape = btnShape,
        colors = IconButtonDefaults.filledTonalIconButtonColors(
            containerColor = containerColor,
            contentColor = contentColor,
        ),
    ) {
        Icon(icon, contentDescription = contentDescription, modifier = Modifier.size(20.dp))
    }
}

@Composable
fun AppSectionLabel(
    text: String,
    modifier: Modifier = Modifier,
) {
    val theme = AppTheme.current
    val display = if (theme.style == DesignStyle.NOTHING_OS) "// ${text.uppercase()}" else text.uppercase()
    Text(
        text = display,
        style = MaterialTheme.typography.labelSmall.copy(
            fontFamily = theme.typography.monoFont,
            letterSpacing = theme.typography.overlineTracking,
            fontWeight = FontWeight.SemiBold,
        ),
        color = if (theme.style == DesignStyle.ONE_UI) theme.colors.onSurfaceVariant else theme.colors.primary,
        maxLines = 1,
        overflow = TextOverflow.Ellipsis,
        modifier = modifier.padding(horizontal = 4.dp),
    )
}

@Composable
fun AppSegmentedControl(
    options: List<String>,
    selectedIndex: Int,
    onSelect: (Int) -> Unit,
    modifier: Modifier = Modifier,
) {
    val theme = AppTheme.current
    val style = theme.style
    val colors = theme.colors
    val trackShape = if (style == DesignStyle.NOTHING_OS) RoundedCornerShape(14.dp) else RoundedCornerShape(50)
    val pillShape = if (style == DesignStyle.NOTHING_OS) RoundedCornerShape(10.dp) else RoundedCornerShape(50)
    val border = if (style == DesignStyle.NOTHING_OS) BorderStroke(1.dp, colors.outlineVariant) else null

    Surface(
        shape = trackShape,
        color = if (style == DesignStyle.NOTHING_OS) colors.surfaceContainer else colors.surfaceContainerHigh,
        border = border,
        modifier = modifier.fillMaxWidth(),
    ) {
        Row(
            modifier = Modifier
                .fillMaxWidth()
                .padding(4.dp),
            horizontalArrangement = Arrangement.spacedBy(4.dp),
        ) {
            options.forEachIndexed { idx, label ->
                val selected = idx == selectedIndex
                val pillBg by animateColorAsState(
                    targetValue = when {
                        !selected -> Color.Transparent
                        style == DesignStyle.NOTHING_OS -> colors.onSurface
                        style == DesignStyle.ONE_UI -> colors.primary
                        else -> colors.secondaryContainer
                    },
                    animationSpec = tween(theme.motion.duration(180)),
                    label = "segBg",
                )
                val labelColor by animateColorAsState(
                    targetValue = when {
                        !selected -> colors.onSurfaceVariant
                        style == DesignStyle.NOTHING_OS -> colors.surface
                        style == DesignStyle.ONE_UI -> colors.onPrimary
                        else -> colors.onSecondaryContainer
                    },
                    animationSpec = tween(theme.motion.duration(180)),
                    label = "segFg",
                )
                Box(
                    contentAlignment = Alignment.Center,
                    modifier = Modifier
                        .weight(1f)
                        .heightIn(min = 38.dp)
                        .clip(pillShape)
                        .background(pillBg)
                        .clickable { onSelect(idx) }
                        .padding(horizontal = 10.dp, vertical = 8.dp),
                ) {
                    Text(
                        text = if (style == DesignStyle.NOTHING_OS) label.uppercase() else label,
                        style = MaterialTheme.typography.labelLarge.copy(
                            fontFamily = if (style == DesignStyle.NOTHING_OS) theme.typography.monoFont else theme.typography.bodyFont,
                            letterSpacing = if (style == DesignStyle.NOTHING_OS) 0.8.sp else 0.sp,
                            fontWeight = if (selected) FontWeight.SemiBold else FontWeight.Medium,
                        ),
                        color = labelColor,
                        maxLines = 1,
                        overflow = TextOverflow.Ellipsis,
                    )
                }
            }
        }
    }
}

@Composable
fun AppInsetGroup(
    modifier: Modifier = Modifier,
    containerColor: Color = AppTheme.current.colors.surfaceContainer,
    content: @Composable ColumnScope.() -> Unit,
) {
    val theme = AppTheme.current
    val border = if (theme.borders.cardWidth > 0.dp) {
        BorderStroke(theme.borders.cardWidth, theme.borders.cardColor)
    } else null

    Surface(
        shape = theme.shapes.group,
        color = containerColor,
        border = border,
        modifier = modifier.fillMaxWidth(),
    ) {
        Column(modifier = Modifier.fillMaxWidth(), content = content)
    }
}

@Composable
fun AppInsetDivider(
    insetStart: Dp = 0.dp,
    modifier: Modifier = Modifier,
) {
    val theme = AppTheme.current
    HorizontalDivider(
        thickness = if (theme.style == DesignStyle.NOTHING_OS) 1.dp else 0.75.dp,
        color = theme.colors.outlineVariant.copy(alpha = if (theme.style == DesignStyle.NOTHING_OS) 0.9f else 0.45f),
        modifier = modifier.padding(start = insetStart),
    )
}

@Composable
fun AppInsetRow(
    title: String,
    modifier: Modifier = Modifier,
    subtitle: String? = null,
    icon: ImageVector? = null,
    iconContainerColor: Color = AppTheme.current.colors.surfaceContainerHigh,
    iconTint: Color = AppTheme.current.colors.primary,
    onClick: (() -> Unit)? = null,
    trailing: (@Composable () -> Unit)? = null,
) {
    val theme = AppTheme.current
    val clickMod = if (onClick != null) Modifier.clickable(onClick = onClick) else Modifier
    Row(
        verticalAlignment = Alignment.CenterVertically,
        modifier = modifier
            .fillMaxWidth()
            .heightIn(min = 58.dp)
            .then(clickMod)
            .padding(
                horizontal = theme.spacing.groupRowPaddingH,
                vertical = theme.spacing.groupRowPaddingV,
            ),
    ) {
        if (icon != null) {
            Box(
                contentAlignment = Alignment.Center,
                modifier = Modifier
                    .size(40.dp)
                    .clip(theme.shapes.iconContainer)
                    .background(iconContainerColor),
            ) {
                Icon(
                    imageVector = icon,
                    contentDescription = null,
                    tint = iconTint,
                    modifier = Modifier.size(20.dp),
                )
            }
            Spacer(Modifier.width(12.dp))
        }
        Column(modifier = Modifier.weight(1f)) {
            Text(
                text = title,
                style = MaterialTheme.typography.titleSmall.copy(
                    fontWeight = FontWeight.SemiBold,
                    letterSpacing = theme.typography.bodyTracking,
                ),
                color = theme.colors.onSurface,
                maxLines = 1,
                overflow = TextOverflow.Ellipsis,
            )
            if (!subtitle.isNullOrBlank()) {
                Spacer(Modifier.height(2.dp))
                Text(
                    text = subtitle,
                    style = MaterialTheme.typography.bodySmall,
                    color = theme.colors.onSurfaceVariant,
                    maxLines = 2,
                    overflow = TextOverflow.Ellipsis,
                )
            }
        }
        if (trailing != null) {
            Spacer(Modifier.width(10.dp))
            trailing()
        } else if (onClick != null) {
            Spacer(Modifier.width(6.dp))
            Icon(
                imageVector = Icons.Rounded.ChevronRight,
                contentDescription = null,
                tint = theme.colors.onSurfaceVariant,
                modifier = Modifier.size(20.dp),
            )
        }
    }
}

@Composable
fun StatRing(
    progress: Float,
    color: Color,
    trackColor: Color,
    modifier: Modifier = Modifier,
    size: Dp = 32.dp,
    strokeWidth: Dp = 3.dp,
) {
    val clamped = progress.coerceIn(0f, 1f)
    val animated = remember { Animatable(0f) }
    LaunchedEffect(clamped) {
        animated.animateTo(
            targetValue = clamped,
            animationSpec = tween(durationMillis = 400, easing = FastOutSlowInEasing),
        )
    }

    Canvas(modifier = modifier.size(size)) {
        val strokePx = strokeWidth.toPx()
        val inset = strokePx / 2f
        val arcSize = Size(this.size.width - strokePx, this.size.height - strokePx)
        drawArc(
            color = trackColor,
            startAngle = 0f,
            sweepAngle = 360f,
            useCenter = false,
            topLeft = Offset(inset, inset),
            size = arcSize,
            style = Stroke(width = strokePx, cap = StrokeCap.Round),
        )
        val sweep = animated.value * 360f
        if (sweep > 0f) {
            drawArc(
                color = color,
                startAngle = -90f,
                sweepAngle = sweep,
                useCenter = false,
                topLeft = Offset(inset, inset),
                size = arcSize,
                style = Stroke(width = strokePx, cap = StrokeCap.Round),
            )
        }
    }
}

@Composable
fun AttendanceProgressBar(
    progress: Float,
    color: Color,
    trackColor: Color,
    modifier: Modifier = Modifier,
    threshold: Float = 0.75f,
    thresholdColor: Color = MaterialTheme.colorScheme.onSurface,
) {
    val style = LocalDesignStyle.current
    val clamped = progress.coerceIn(0f, 1f)
    val animatedProgress by animateFloatAsState(
        targetValue = clamped,
        animationSpec = tween(durationMillis = 300, easing = FastOutSlowInEasing),
        label = "progressBarAnim",
    )
    val barHeight = when (style) {
        DesignStyle.ONE_UI -> 10.dp
        DesignStyle.NOTHING_OS -> 10.dp
        DesignStyle.MATERIAL3 -> 8.dp
    }
    Canvas(
        modifier = modifier
            .fillMaxWidth()
            .height(barHeight)
            .clip(RoundedCornerShape(50)),
    ) {
        val h = size.height
        val w = size.width
        if (style == DesignStyle.NOTHING_OS) {
            val dots = 22
            val dotR = 2.6.dp.toPx()
            val step = if (dots > 1) (w - dotR * 2f) / (dots - 1) else 0f
            val activeCount = (animatedProgress * dots).toInt().coerceIn(0, dots)
            for (i in 0 until dots) {
                val x = dotR + i * step
                drawCircle(
                    color = if (i < activeCount) color else trackColor,
                    radius = dotR,
                    center = Offset(x, h / 2f),
                )
            }
        } else {
            drawLine(
                color = trackColor,
                start = Offset(0f, h / 2f),
                end = Offset(w, h / 2f),
                strokeWidth = h,
                cap = StrokeCap.Round,
            )
            if (animatedProgress > 0f) {
                drawLine(
                    color = color,
                    start = Offset(0f, h / 2f),
                    end = Offset(w * animatedProgress, h / 2f),
                    strokeWidth = h,
                    cap = StrokeCap.Round,
                )
            }
        }
        val tickX = w * threshold.coerceIn(0f, 1f)
        drawLine(
            color = thresholdColor,
            start = Offset(tickX, 0f),
            end = Offset(tickX, h),
            strokeWidth = 2.dp.toPx(),
            cap = StrokeCap.Round,
        )
    }
}

fun Modifier.pressableScale(
    pressedScale: Float = 0.97f,
    hapticTick: Boolean = true,
): Modifier = composed {
    val reducedMotion = rememberReducedMotion()
    var pressed by remember { mutableStateOf(false) }
    val haptics = LocalHapticFeedback.current
    val scale by animateFloatAsState(
        targetValue = if (pressed && !reducedMotion) pressedScale else 1f,
        animationSpec = spring(
            dampingRatio = Spring.DampingRatioMediumBouncy,
            stiffness = Spring.StiffnessMedium,
        ),
        label = "pressScale",
    )
    this
        .graphicsLayer {
            scaleX = scale
            scaleY = scale
        }
        .pointerInput(hapticTick) {
            awaitPointerEventScope {
                while (true) {
                    val event = awaitPointerEvent(PointerEventPass.Initial)
                    val anyPressed = event.changes.any { it.pressed }
                    if (anyPressed && !pressed) {
                        pressed = true
                        if (hapticTick) {
                            haptics.performHapticFeedback(HapticFeedbackType.TextHandleMove)
                        }
                    } else if (!anyPressed && pressed) {
                        pressed = false
                    }
                }
            }
        }
}

/**
 * Zero-recomposition pulsing skeleton placeholder (reads infinite animation inside drawBehind).
 */
@Composable
fun SkeletonBox(
    modifier: Modifier = Modifier,
    cornerRadius: Dp = 20.dp,
) {
    val theme = AppTheme.current
    val colors = theme.colors
    val pulse = if (theme.motion.reducedMotion) {
        0.5f
    } else {
        val infinite = rememberInfiniteTransition(label = "skeletonPulse")
        infinite.animateFloat(
            initialValue = 0f,
            targetValue = 1f,
            animationSpec = infiniteRepeatable(
                animation = tween(durationMillis = 1000, easing = FastOutSlowInEasing),
                repeatMode = RepeatMode.Reverse,
            ),
            label = "pulseAlpha",
        ).value
    }
    Box(
        modifier = modifier.drawBehind {
            val fill = lerp(colors.surfaceContainer, colors.surfaceContainerHigh, pulse)
            val r = cornerRadius.toPx()
            drawRoundRect(
                color = fill,
                cornerRadius = CornerRadius(r, r),
            )
        },
    )
}

@Composable
fun SkeletonCardList(
    count: Int = 5,
    cardHeight: Dp = 88.dp,
    modifier: Modifier = Modifier,
) {
    val theme = AppTheme.current
    val radius = if (theme.style == DesignStyle.NOTHING_OS) 16.dp else 22.dp
    Column(
        verticalArrangement = Arrangement.spacedBy(theme.spacing.itemGap),
        modifier = modifier
            .fillMaxWidth()
            .padding(horizontal = theme.spacing.screenHorizontal, vertical = 12.dp),
    ) {
        repeat(count) { idx ->
            SkeletonBox(
                cornerRadius = radius,
                modifier = Modifier
                    .fillMaxWidth()
                    .height(if (idx == 0) cardHeight + 16.dp else cardHeight),
            )
        }
    }
}

@Composable
fun RollingNumberText(
    text: String,
    style: TextStyle,
    color: Color,
    modifier: Modifier = Modifier,
) {
    AnimatedContent(
        targetState = text,
        transitionSpec = {
            (slideInVertically(tween(180)) { it / 3 } + fadeIn(tween(180)))
                .togetherWith(slideOutVertically(tween(160)) { -it / 3 } + fadeOut(tween(160)))
        },
        modifier = modifier,
        label = "rollingText",
    ) { value ->
        Text(
            text = value,
            style = style,
            color = color,
            maxLines = 1,
        )
    }
}

@Composable
fun StatusChip(
    label: String,
    containerColor: Color = AppTheme.current.colors.chipSurface,
    contentColor: Color = AppTheme.current.colors.onSurfaceVariant,
    border: BorderStroke? = null,
    modifier: Modifier = Modifier,
) {
    val theme = AppTheme.current
    Surface(
        modifier = modifier,
        shape = theme.shapes.chip,
        color = containerColor,
        contentColor = contentColor,
        border = border,
    ) {
        Text(
            text = label,
            style = MaterialTheme.typography.labelMedium.copy(
                fontFamily = if (theme.style == DesignStyle.NOTHING_OS) theme.typography.monoFont else theme.typography.bodyFont,
                fontWeight = FontWeight.SemiBold,
            ),
            maxLines = 1,
            overflow = TextOverflow.Ellipsis,
            modifier = Modifier.padding(horizontal = 10.dp, vertical = 4.dp),
        )
    }
}

@Composable
fun EmptyStateCard(
    icon: ImageVector,
    title: String,
    description: String,
    modifier: Modifier = Modifier,
) {
    val theme = AppTheme.current
    val colors = theme.colors
    val border = if (theme.borders.cardWidth > 0.dp) BorderStroke(theme.borders.cardWidth, theme.borders.cardColor) else null
    Surface(
        modifier = modifier.fillMaxWidth(),
        shape = theme.shapes.card,
        color = colors.surfaceContainer,
        border = border,
    ) {
        Column(
            horizontalAlignment = Alignment.CenterHorizontally,
            modifier = Modifier.padding(horizontal = 24.dp, vertical = 32.dp),
        ) {
            Box(
                contentAlignment = Alignment.Center,
                modifier = Modifier
                    .size(52.dp)
                    .clip(theme.shapes.iconContainer)
                    .background(colors.surfaceContainerHigh),
            ) {
                Icon(icon, contentDescription = null, tint = colors.onSurfaceVariant, modifier = Modifier.size(24.dp))
            }
            Spacer(Modifier.height(14.dp))
            Text(
                text = title,
                style = MaterialTheme.typography.titleMedium.copy(fontWeight = FontWeight.SemiBold),
                color = colors.onSurface,
            )
            Spacer(Modifier.height(6.dp))
            Text(
                text = description,
                style = MaterialTheme.typography.bodySmall,
                color = colors.onSurfaceVariant,
            )
        }
    }
}

@Composable
fun ErrorCard(
    message: String,
    onRetry: () -> Unit,
    modifier: Modifier = Modifier,
) {
    val theme = AppTheme.current
    val colors = theme.colors
    Surface(
        modifier = modifier.fillMaxWidth(),
        shape = theme.shapes.card,
        color = colors.dangerContainer,
    ) {
        Column(modifier = Modifier.padding(theme.spacing.cardPadding)) {
            Text(
                text = "Unable to load",
                style = MaterialTheme.typography.titleMedium.copy(fontWeight = FontWeight.SemiBold),
                color = colors.onDangerContainer,
            )
            Spacer(Modifier.height(6.dp))
            Text(
                text = message,
                style = MaterialTheme.typography.bodySmall,
                color = colors.onDangerContainer.copy(alpha = 0.85f),
            )
            Spacer(Modifier.height(14.dp))
            FilledTonalButton(
                onClick = onRetry,
                shape = theme.shapes.button,
            ) {
                Text("Retry")
            }
        }
    }
}
