package com.vitap.pulse.vitap_pulse.ui.components

import androidx.compose.animation.AnimatedContent
import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.FastOutSlowInEasing
import androidx.compose.animation.core.LinearEasing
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
import androidx.compose.foundation.gestures.detectTapGestures
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.*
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
    val colors = MaterialTheme.colorScheme
    val typography = MaterialTheme.typography
    val style = LocalDesignStyle.current
    val topPad = if (style == DesignStyle.ONE_UI) 20.dp else 12.dp
    val bottomPad = if (style == DesignStyle.ONE_UI) 14.dp else 10.dp
    val displayTitle = if (style == DesignStyle.NOTHING_OS) title.uppercase() else title
    val displayOverline = if (style == DesignStyle.NOTHING_OS) "// ${overline.uppercase()}" else overline.uppercase()

    Box(
        modifier = modifier
            .fillMaxWidth()
            .padding(start = 20.dp, end = 20.dp, top = topPad, bottom = bottomPad),
    ) {
        if (leading != null) {
            Row(
                verticalAlignment = Alignment.CenterVertically,
                modifier = Modifier.fillMaxWidth(),
            ) {
                leading()
                Spacer(Modifier.width(12.dp))
                Column(modifier = Modifier.weight(1f)) {
                    Text(
                        text = displayOverline,
                        style = typography.labelMedium.copy(letterSpacing = 1.2.sp),
                        color = if (style == DesignStyle.NOTHING_OS) colors.secondary else colors.onSurfaceVariant,
                        maxLines = 1,
                        overflow = TextOverflow.Ellipsis,
                    )
                    Spacer(Modifier.height(4.dp))
                    Text(
                        text = displayTitle,
                        style = typography.headlineLarge.copy(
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
                            PulseLogoMark(color = colors.primary, size = 14.dp)
                            Spacer(Modifier.width(6.dp))
                        }
                        Text(
                            text = displayOverline,
                            style = typography.labelMedium.copy(letterSpacing = 1.2.sp),
                            color = if (style == DesignStyle.NOTHING_OS) colors.secondary else colors.onSurfaceVariant,
                            maxLines = 1,
                            overflow = TextOverflow.Ellipsis,
                        )
                    }
                    Spacer(Modifier.height(4.dp))
                } else {
                    Spacer(Modifier.height(10.dp))
                }
                Row(
                    verticalAlignment = Alignment.CenterVertically,
                    modifier = Modifier.fillMaxWidth(),
                ) {
                    Text(
                        text = displayTitle,
                        style = typography.headlineLarge.copy(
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
    containerColor: Color = MaterialTheme.colorScheme.surfaceContainerHigh,
    contentColor: Color = MaterialTheme.colorScheme.onSurface,
) {
    val style = LocalDesignStyle.current
    val btnShape = if (style == DesignStyle.NOTHING_OS) RoundedCornerShape(12.dp) else CircleShape
    val borderMod = if (style == DesignStyle.NOTHING_OS) {
        Modifier.border(1.dp, MaterialTheme.colorScheme.outlineVariant, btnShape)
    } else Modifier
    FilledTonalIconButton(
        onClick = onClick,
        modifier = modifier.size(44.dp).then(borderMod),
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
            detectTapGestures(
                onPress = {
                    pressed = true
                    if (hapticTick) {
                        haptics.performHapticFeedback(HapticFeedbackType.TextHandleMove)
                    }
                    tryAwaitRelease()
                    pressed = false
                },
            )
        }
}

/**
 * Zero-recomposition pulsing skeleton placeholder (reads infinite animation inside drawBehind).
 */
@Composable
fun SkeletonBox(
    modifier: Modifier = Modifier,
    cornerRadius: Dp = 22.dp,
) {
    val colors = MaterialTheme.colorScheme
    val infinite = rememberInfiniteTransition(label = "skeletonPulse")
    val pulse by infinite.animateFloat(
        initialValue = 0f,
        targetValue = 1f,
        animationSpec = infiniteRepeatable(
            animation = tween(durationMillis = 1000, easing = FastOutSlowInEasing),
            repeatMode = RepeatMode.Reverse,
        ),
        label = "pulseAlpha",
    )
    Box(
        modifier = modifier.drawBehind {
            val fill = lerp(colors.surfaceContainerHigh, colors.surfaceContainerHighest, pulse)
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
    cardHeight: Dp = 96.dp,
    modifier: Modifier = Modifier,
) {
    Column(
        verticalArrangement = Arrangement.spacedBy(12.dp),
        modifier = modifier
            .fillMaxWidth()
            .padding(horizontal = 20.dp, vertical = 12.dp),
    ) {
        repeat(count) { idx ->
            SkeletonBox(
                cornerRadius = 22.dp,
                modifier = Modifier
                    .fillMaxWidth()
                    .height(if (idx == 0) cardHeight + 18.dp else cardHeight),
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
    containerColor: Color = MaterialTheme.colorScheme.surfaceContainerHighest,
    contentColor: Color = MaterialTheme.colorScheme.onSurfaceVariant,
    modifier: Modifier = Modifier,
) {
    Surface(
        modifier = modifier,
        shape = RoundedCornerShape(50),
        color = containerColor,
        contentColor = contentColor,
    ) {
        Text(
            text = label,
            style = MaterialTheme.typography.labelMedium.copy(fontWeight = FontWeight.SemiBold),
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
    val colors = MaterialTheme.colorScheme
    Surface(
        modifier = modifier.fillMaxWidth(),
        shape = RoundedCornerShape(24.dp),
        color = colors.surfaceContainer,
    ) {
        Column(
            horizontalAlignment = Alignment.CenterHorizontally,
            modifier = Modifier.padding(horizontal = 24.dp, vertical = 32.dp),
        ) {
            Box(
                contentAlignment = Alignment.Center,
                modifier = Modifier
                    .size(56.dp)
                    .clip(CircleShape)
                    .background(colors.surfaceContainerHighest),
            ) {
                Icon(icon, contentDescription = null, tint = colors.onSurfaceVariant, modifier = Modifier.size(26.dp))
            }
            Spacer(Modifier.height(14.dp))
            Text(
                text = title,
                style = MaterialTheme.typography.titleMedium,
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
    val colors = MaterialTheme.colorScheme
    Surface(
        modifier = modifier.fillMaxWidth(),
        shape = RoundedCornerShape(24.dp),
        color = colors.errorContainer,
    ) {
        Column(modifier = Modifier.padding(20.dp)) {
            Text(
                text = "Something went wrong",
                style = MaterialTheme.typography.titleMedium,
                color = colors.onErrorContainer,
            )
            Spacer(Modifier.height(6.dp))
            Text(
                text = message,
                style = MaterialTheme.typography.bodySmall,
                color = colors.onErrorContainer.copy(alpha = 0.85f),
            )
            Spacer(Modifier.height(12.dp))
            FilledTonalButton(onClick = onRetry) {
                Text("Retry")
            }
        }
    }
}
