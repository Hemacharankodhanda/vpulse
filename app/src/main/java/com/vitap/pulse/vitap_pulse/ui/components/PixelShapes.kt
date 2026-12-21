package com.vitap.pulse.vitap_pulse.ui.components

import android.provider.Settings
import androidx.compose.animation.core.FastOutSlowInEasing
import androidx.compose.animation.core.LinearEasing
import androidx.compose.animation.core.RepeatMode
import androidx.compose.animation.core.animateFloat
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.infiniteRepeatable
import androidx.compose.animation.core.rememberInfiniteTransition
import androidx.compose.animation.core.tween
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.composed
import androidx.compose.ui.draw.drawWithCache
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Outline
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.Shape
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.StrokeJoin
import androidx.compose.ui.graphics.drawOutline
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.drawscope.translate
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.graphics.luminance
import androidx.compose.material3.MaterialTheme
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.unit.Density
import com.vitap.pulse.vitap_pulse.ui.theme.DesignStyle
import com.vitap.pulse.vitap_pulse.ui.theme.LocalDesignStyle
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.LayoutDirection
import androidx.compose.ui.unit.dp
import kotlin.math.PI
import kotlin.math.cos
import kotlin.math.min
import kotlin.math.sin

/**
 * Shared shape system for VitapPulse:
 * - Material 3 Expressive cards & polygon badges (room number + attendance %).
 * - Samsung One UI utility groups, sheets, and dialogs.
 */
object AppShapes {
    val card: Shape
        @Composable
        get() = when (LocalDesignStyle.current) {
            DesignStyle.MATERIAL3 -> RoundedCornerShape(28.dp)
            DesignStyle.ONE_UI -> RoundedCornerShape(26.dp)
            DesignStyle.NOTHING_OS -> RoundedCornerShape(18.dp)
        }

    val group: Shape
        @Composable
        get() = when (LocalDesignStyle.current) {
            DesignStyle.MATERIAL3 -> RoundedCornerShape(26.dp)
            DesignStyle.ONE_UI -> RoundedCornerShape(26.dp)
            DesignStyle.NOTHING_OS -> RoundedCornerShape(18.dp)
        }

    val sheet: Shape
        @Composable
        get() = when (LocalDesignStyle.current) {
            DesignStyle.MATERIAL3 -> RoundedCornerShape(topStart = 32.dp, topEnd = 32.dp)
            DesignStyle.ONE_UI -> RoundedCornerShape(topStart = 30.dp, topEnd = 30.dp)
            DesignStyle.NOTHING_OS -> RoundedCornerShape(topStart = 22.dp, topEnd = 22.dp)
        }

    val dialog: Shape
        @Composable
        get() = when (LocalDesignStyle.current) {
            DesignStyle.MATERIAL3 -> RoundedCornerShape(28.dp)
            DesignStyle.ONE_UI -> RoundedCornerShape(26.dp)
            DesignStyle.NOTHING_OS -> RoundedCornerShape(18.dp)
        }

    val pill = RoundedCornerShape(999.dp)

    @Composable
    fun expressiveBadge(lobes: Int = 10, depth: Float = 0.12f): Shape =
        when (LocalDesignStyle.current) {
            DesignStyle.MATERIAL3 -> ScallopShape(lobes = lobes, depthFraction = depth)
            DesignStyle.ONE_UI -> RoundedCornerShape(18.dp)
            DesignStyle.NOTHING_OS -> CircleShape
        }
}

/**
 * Material 3 Expressive scalloped / cookie shape (e.g. 8-lobed for course badges,
 * 12-lobed for overall attendance & hero icons, 9-lobed for watermarks).
 */
class ScallopShape(
    private val lobes: Int = 12,
    private val depthFraction: Float = 0.085f,
) : Shape {
    override fun createOutline(
        size: Size,
        layoutDirection: LayoutDirection,
        density: Density,
    ): Outline {
        val path = Path()
        val cx = size.width / 2f
        val cy = size.height / 2f
        val maxR = min(cx, cy)
        val steps = lobes * 16
        for (i in 0..steps) {
            val theta = (i.toFloat() / steps.toFloat()) * (2f * PI.toFloat())
            val wave = cos(lobes * theta)
            val r = maxR * (1f - depthFraction * (1f - wave) * 0.5f)
            val x = cx + r * cos(theta)
            val y = cy + r * sin(theta)
            if (i == 0) path.moveTo(x, y) else path.lineTo(x, y)
        }
        path.close()
        return Outline.Generic(path)
    }
}

/** Material 3 Expressive 4-leaf clover shape for profile avatars & faculty badges. */
class Clover4Shape(
    private val pinchFraction: Float = 0.24f,
) : Shape {
    override fun createOutline(
        size: Size,
        layoutDirection: LayoutDirection,
        density: Density,
    ): Outline {
        val path = Path()
        val cx = size.width / 2f
        val cy = size.height / 2f
        val maxR = min(cx, cy)
        val steps = 96
        for (i in 0..steps) {
            val theta = (i.toFloat() / steps.toFloat()) * (2f * PI.toFloat())
            // Lobes centered at 45°, 135°, 225°, 315°
            val wave = -cos(4f * theta)
            val r = maxR * (1f - pinchFraction * (1f - wave) * 0.5f)
            val x = cx + r * cos(theta)
            val y = cy + r * sin(theta)
            if (i == 0) path.moveTo(x, y) else path.lineTo(x, y)
        }
        path.close()
        return Outline.Generic(path)
    }
}

val Scallop12Shape: Shape = ScallopShape(lobes = 12, depthFraction = 0.09f)
val Scallop8Shape: Shape = ScallopShape(lobes = 8, depthFraction = 0.10f)
val Scallop9Shape: Shape = ScallopShape(lobes = 9, depthFraction = 0.085f)
val SunnyBurstShape: Shape = ScallopShape(lobes = 10, depthFraction = 0.14f)
val Clover4: Shape = Clover4Shape()
val SquircleIconShape: Shape = RoundedCornerShape(16.dp)

fun courseBadgeShape(code: String): Shape {
    val shapes = listOf(Scallop8Shape, Clover4, SquircleIconShape, Scallop12Shape)
    val idx = kotlin.math.abs(code.hashCode()) % shapes.size
    return shapes[idx]
}

/**
 * Connected bento corner shape inside a 2D grid or horizontal strip (One UI + M3 Expressive).
 */
fun connectedHorizontalShape(index: Int, total: Int): Shape {
    if (total <= 1) return RoundedCornerShape(22.dp)
    return when (index) {
        0 -> RoundedCornerShape(topStart = 22.dp, bottomStart = 22.dp, topEnd = 6.dp, bottomEnd = 6.dp)
        total - 1 -> RoundedCornerShape(topStart = 6.dp, bottomStart = 6.dp, topEnd = 22.dp, bottomEnd = 22.dp)
        else -> RoundedCornerShape(6.dp)
    }
}

/**
 * Pixel OS segmented grouped list item shape (24dp outer corners, 6dp inner corners).
 */
fun groupedItemShape(index: Int, total: Int): Shape {
    if (total <= 1) return RoundedCornerShape(24.dp)
    return when (index) {
        0 -> RoundedCornerShape(topStart = 24.dp, topEnd = 24.dp, bottomStart = 6.dp, bottomEnd = 6.dp)
        total - 1 -> RoundedCornerShape(topStart = 6.dp, topEnd = 6.dp, bottomStart = 24.dp, bottomEnd = 24.dp)
        else -> RoundedCornerShape(6.dp)
    }
}

/**
 * Decorative 9-sided cookie watermark behind accent-filled hero cards (matching vitap-mate).
 */
fun Modifier.heroCookie(color: Color): Modifier = drawWithCache {
    val side = 200.dp.toPx()
    val outline = Scallop9Shape.createOutline(Size(side, side), layoutDirection, this)
    val left = if (layoutDirection == LayoutDirection.Ltr) size.width - side + 64.dp.toPx() else -64.dp.toPx()
    onDrawBehind {
        translate(left, -72.dp.toPx()) {
            drawOutline(outline, color)
        }
    }
}

/**
 * Style-aware hero watermark:
 * - Material 3: Scalloped 9-lobe cookie
 * - One UI: Soft minimal corner arc
 * - Nothing OS: Dot-matrix LED grid
 */
fun Modifier.heroWatermark(color: Color): Modifier = composed {
    when (LocalDesignStyle.current) {
        DesignStyle.MATERIAL3 -> heroCookie(color)
        DesignStyle.ONE_UI -> drawWithCache {
            val radius = 110.dp.toPx()
            val cx = size.width - 24.dp.toPx()
            val cy = -18.dp.toPx()
            onDrawBehind {
                drawCircle(color = color.copy(alpha = color.alpha * 0.55f), radius = radius, center = Offset(cx, cy))
            }
        }
        DesignStyle.NOTHING_OS -> drawWithCache {
            val step = 12.dp.toPx()
            val dotR = 1.6.dp.toPx()
            onDrawBehind {
                val startX = (size.width * 0.48f)
                var y = 10.dp.toPx()
                while (y < size.height * 0.8f) {
                    var x = startX
                    while (x < size.width - 10.dp.toPx()) {
                        drawCircle(color = color, radius = dotR, center = Offset(x, y))
                        x += step
                    }
                    y += step
                }
            }
        }
    }
}

/**
 * Style-aware card border (Nothing OS uses crisp 1dp industrial borders).
 */
fun Modifier.designCardBorder(highlighted: Boolean = false): Modifier = composed {
    val style = LocalDesignStyle.current
    val colors = MaterialTheme.colorScheme
    val isLight = colors.background.luminance() > 0.5f
    when {
        style == DesignStyle.NOTHING_OS -> border(
            width = if (highlighted) 1.4.dp else 1.dp,
            color = if (highlighted) colors.secondary else colors.outlineVariant,
            shape = AppShapes.card,
        )
        highlighted -> border(
            width = 1.2.dp,
            color = colors.primary.copy(alpha = 0.55f),
            shape = AppShapes.card,
        )
        isLight -> border(
            width = 0.75.dp,
            color = colors.outlineVariant.copy(alpha = 0.5f),
            shape = AppShapes.card,
        )
        else -> this
    }
}

/**
 * Pixel OS animated wavy progress indicator for batch downloads and loading bars.
 */
@Composable
fun PixelWavyProgress(
    progress: Float,
    color: Color,
    trackColor: Color,
    modifier: Modifier = Modifier,
    height: Dp = 12.dp,
    strokeWidth: Dp = 3.5.dp,
    waveAmplitude: Dp = 2.5.dp,
) {
    val animProgress by animateFloatAsState(
        targetValue = progress.coerceIn(0f, 1f),
        animationSpec = tween(durationMillis = 300),
        label = "wavyProgress",
    )
    val infinite = rememberInfiniteTransition(label = "wavyPhase")
    val phase by infinite.animateFloat(
        initialValue = 0f,
        targetValue = (2f * PI).toFloat(),
        animationSpec = infiniteRepeatable(
            animation = tween(durationMillis = 1200, easing = LinearEasing),
            repeatMode = RepeatMode.Restart,
        ),
        label = "phase",
    )

    Canvas(
        modifier = modifier
            .fillMaxWidth()
            .height(height),
    ) {
        val cy = size.height / 2f
        val strokePx = strokeWidth.toPx()
        val ampPx = waveAmplitude.toPx()
        val activeW = size.width * animProgress

        // Inactive straight track
        if (activeW < size.width) {
            drawLine(
                color = trackColor,
                start = Offset((activeW + 4.dp.toPx()).coerceAtMost(size.width), cy),
                end = Offset(size.width, cy),
                strokeWidth = strokePx,
                cap = StrokeCap.Round,
            )
        }

        // Active wavy path
        if (activeW > 1f) {
            val path = Path()
            val wavelength = 18.dp.toPx()
            val step = 2.dp.toPx()
            var x = 0f
            var first = true
            while (x <= activeW) {
                val y = cy + ampPx * sin((x / wavelength) * 2f * PI.toFloat() - phase)
                if (first) {
                    path.moveTo(x, y)
                    first = false
                } else {
                    path.lineTo(x, y)
                }
                x += step
            }
            drawPath(
                path = path,
                color = color,
                style = Stroke(width = strokePx, cap = StrokeCap.Round),
            )
        }
    }
}

@Composable
fun rememberReducedMotion(): Boolean {
    val context = LocalContext.current
    return remember(context) {
        runCatching {
            Settings.Global.getFloat(
                context.contentResolver,
                Settings.Global.ANIMATOR_DURATION_SCALE,
                1f,
            ) == 0f
        }.getOrDefault(false)
    }
}

/**
 * Signature PULSE motif: flat baseline with a travelling ECG heartbeat spike
 * positioned at the elapsed progress (or sweeping in indeterminate mode).
 */
@Composable
fun PulseHeartbeatLine(
    progress: Float,
    color: Color,
    trackColor: Color,
    modifier: Modifier = Modifier,
    height: Dp = 20.dp,
    strokeWidth: Dp = 2.6.dp,
    indeterminate: Boolean = false,
) {
    val style = LocalDesignStyle.current
    val nothingAccent = MaterialTheme.colorScheme.secondary
    val reducedMotion = rememberReducedMotion()
    val clamped = progress.coerceIn(0f, 1f)
    val animProgress by animateFloatAsState(
        targetValue = clamped,
        animationSpec = tween(durationMillis = if (reducedMotion) 0 else 280),
        label = "ecgProgress",
    )

    val sweepFraction = if (indeterminate && !reducedMotion) {
        val inf = rememberInfiniteTransition(label = "ecgSweep")
        inf.animateFloat(
            initialValue = 0.08f,
            targetValue = 0.92f,
            animationSpec = infiniteRepeatable(
                animation = tween(durationMillis = 1500, easing = FastOutSlowInEasing),
                repeatMode = RepeatMode.Reverse,
            ),
            label = "ecgPos",
        ).value
    } else if (indeterminate) {
        0.5f
    } else {
        animProgress
    }

    val spikeScale = if (!reducedMotion) {
        val inf = rememberInfiniteTransition(label = "ecgBeat")
        inf.animateFloat(
            initialValue = 0.88f,
            targetValue = 1.08f,
            animationSpec = infiniteRepeatable(
                animation = tween(durationMillis = 1100, easing = FastOutSlowInEasing),
                repeatMode = RepeatMode.Reverse,
            ),
            label = "beat",
        ).value
    } else {
        1f
    }

    Canvas(
        modifier = modifier
            .fillMaxWidth()
            .height(height)
            .graphicsLayer { },
    ) {
        val cy = size.height / 2f
        when (style) {
            DesignStyle.NOTHING_OS -> {
                val dots = 24
                val dotRadius = 2.6.dp.toPx()
                val step = if (dots > 1) (size.width - dotRadius * 2f) / (dots - 1) else 0f
                val activeCount = (sweepFraction * dots).toInt().coerceIn(0, dots)
                for (i in 0 until dots) {
                    val x = dotRadius + i * step
                    val isLit = if (indeterminate) {
                        kotlin.math.abs(i - activeCount) <= 2
                    } else {
                        i <= activeCount
                    }
                    val isHead = i == activeCount
                    drawCircle(
                        color = when {
                            isHead -> nothingAccent
                            isLit -> color
                            else -> trackColor
                        },
                        radius = if (isHead) dotRadius * 1.25f else dotRadius,
                        center = Offset(x, cy),
                    )
                }
            }
            DesignStyle.ONE_UI -> {
                val barH = 7.dp.toPx()
                drawLine(
                    color = trackColor,
                    start = Offset(0f, cy),
                    end = Offset(size.width, cy),
                    strokeWidth = barH,
                    cap = StrokeCap.Round,
                )
                val activeEnd = size.width * sweepFraction
                if (activeEnd > 0f) {
                    drawLine(
                        color = color,
                        start = Offset(0f, cy),
                        end = Offset(activeEnd, cy),
                        strokeWidth = barH,
                        cap = StrokeCap.Round,
                    )
                }
            }
            DesignStyle.MATERIAL3 -> {
                val strokePx = strokeWidth.toPx()
                val spikeHalfW = 12.dp.toPx()
                val amp = (size.height * 0.40f) * spikeScale
                val center = (size.width * sweepFraction).coerceIn(
                    spikeHalfW + 2.dp.toPx(),
                    (size.width - spikeHalfW - 2.dp.toPx()).coerceAtLeast(spikeHalfW + 2.dp.toPx()),
                )
                val pre = (center - spikeHalfW).coerceAtLeast(0f)
                val post = (center + spikeHalfW).coerceAtMost(size.width)

                // Inactive track ONLY after the ECG spike (never cuts through the spike)
                val trackStart = (post + 3.dp.toPx()).coerceAtMost(size.width)
                if (trackStart < size.width) {
                    drawLine(
                        color = trackColor,
                        start = Offset(trackStart, cy),
                        end = Offset(size.width, cy),
                        strokeWidth = strokePx * 0.85f,
                        cap = StrokeCap.Round,
                    )
                }

                // Active baseline + crisp ECG P-Q-R-S-T spike
                val ecg = Path().apply {
                    moveTo(0f, cy)
                    lineTo(pre, cy)
                    lineTo(pre + spikeHalfW * 0.35f, cy + amp * 0.30f)
                    lineTo(center, cy - amp)
                    lineTo(center + spikeHalfW * 0.38f, cy + amp * 0.55f)
                    lineTo(post, cy)
                }

                drawPath(
                    path = ecg,
                    color = color,
                    style = Stroke(width = strokePx, cap = StrokeCap.Round, join = StrokeJoin.Round),
                )

                // Clean terminal dot at the leading edge of the pulse
                drawCircle(
                    color = color,
                    radius = strokePx * 1.15f,
                    center = Offset(post, cy),
                )
            }
        }
    }
}

/**
 * Breathing ring behind the room badge during a live class (2.4s loop, 1.0 -> 1.08).
 */
@Composable
fun BreathingPulseRing(
    active: Boolean,
    color: Color,
    shape: Shape,
    modifier: Modifier = Modifier,
    size: Dp = 56.dp,
    content: @Composable () -> Unit,
) {
    val style = LocalDesignStyle.current
    val nothingAccent = MaterialTheme.colorScheme.secondary
    val reducedMotion = rememberReducedMotion()
    Box(modifier = modifier, contentAlignment = Alignment.Center) {
        if (active && !reducedMotion) {
            val inf = rememberInfiniteTransition(label = "breathingRing")
            val scale by inf.animateFloat(
                initialValue = 1.0f,
                targetValue = 1.08f,
                animationSpec = infiniteRepeatable(
                    animation = tween(durationMillis = 2400, easing = FastOutSlowInEasing),
                    repeatMode = RepeatMode.Restart,
                ),
                label = "ringScale",
            )
            val alpha by inf.animateFloat(
                initialValue = 0.52f,
                targetValue = 0.0f,
                animationSpec = infiniteRepeatable(
                    animation = tween(durationMillis = 2400, easing = FastOutSlowInEasing),
                    repeatMode = RepeatMode.Restart,
                ),
                label = "ringAlpha",
            )
            Box(
                modifier = Modifier
                    .size(size)
                    .graphicsLayer {
                        scaleX = scale
                        scaleY = scale
                        this.alpha = alpha
                    }
                    .border(2.dp, color, shape),
            )
        }
        content()
    }
}

/**
 * Tiny PULSE ECG logo glyph for headers & empty states.
 */
@Composable
fun PulseLogoMark(
    color: Color,
    modifier: Modifier = Modifier,
    size: Dp = 18.dp,
) {
    Canvas(
        modifier = modifier
            .size(size)
            .graphicsLayer { },
    ) {
        val cy = this.size.height / 2f
        val w = this.size.width
        val h = this.size.height
        val p = Path().apply {
            moveTo(0f, cy)
            lineTo(w * 0.24f, cy)
            lineTo(w * 0.36f, cy + h * 0.18f)
            lineTo(w * 0.50f, cy - h * 0.38f)
            lineTo(w * 0.64f, cy + h * 0.28f)
            lineTo(w * 0.76f, cy)
            lineTo(w, cy)
        }
        drawPath(
            path = p,
            color = color,
            style = Stroke(width = 2.dp.toPx(), cap = StrokeCap.Round, join = StrokeJoin.Round),
        )
    }
}
