package com.vitap.pulse.vitap_pulse.ui.components

import androidx.compose.animation.core.LinearEasing
import androidx.compose.animation.core.RepeatMode
import androidx.compose.animation.core.animateFloat
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.infiniteRepeatable
import androidx.compose.animation.core.rememberInfiniteTransition
import androidx.compose.animation.core.tween
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.drawWithCache
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Outline
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.Shape
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.drawOutline
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.drawscope.translate
import androidx.compose.ui.unit.Density
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.LayoutDirection
import androidx.compose.ui.unit.dp
import kotlin.math.PI
import kotlin.math.cos
import kotlin.math.min
import kotlin.math.sin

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
