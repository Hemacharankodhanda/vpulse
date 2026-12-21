package com.vitap.pulse.vitap_pulse.ui.theme

import android.os.Build
import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.material3.ColorScheme
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Typography
import androidx.compose.material3.darkColorScheme
import androidx.compose.material3.dynamicDarkColorScheme
import androidx.compose.material3.dynamicLightColorScheme
import androidx.compose.material3.lightColorScheme
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.Immutable
import androidx.compose.runtime.staticCompositionLocalOf
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.lerp
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.sp
import kotlin.math.abs

@Immutable
data class SemanticTone(
    val color: Color,
    val container: Color,
    val onContainer: Color,
)

@Immutable
data class SemanticColors(
    val safe: Color,
    val safeContainer: Color,
    val onSafeContainer: Color,
    val caution: Color,
    val cautionContainer: Color,
    val onCautionContainer: Color,
    val danger: Color,
    val dangerContainer: Color,
    val onDangerContainer: Color,
) {
    fun forAttendance(
        percentage: Double,
        threshold: Double = 75.0,
        cautionBuffer: Double = 3.0,
    ): SemanticTone {
        return when {
            percentage < threshold -> SemanticTone(danger, dangerContainer, onDangerContainer)
            percentage < threshold + cautionBuffer -> SemanticTone(caution, cautionContainer, onCautionContainer)
            else -> SemanticTone(safe, safeContainer, onSafeContainer)
        }
    }

    companion object {
        fun fromColorScheme(scheme: ColorScheme, isDark: Boolean): SemanticColors {
            val primary = scheme.primary
            val safeBase = if (isDark) Color(0xFF81C784) else Color(0xFF2E7D32)
            val safeContainerBase = if (isDark) Color(0xFF1B5E20) else Color(0xFFC8E6C9)
            val onSafeContainerBase = if (isDark) Color(0xFFC8E6C9) else Color(0xFF1B5E20)

            val cautionBase = if (isDark) Color(0xFFFFD54F) else Color(0xFFB26A00)
            val cautionContainerBase = if (isDark) Color(0xFF5D4200) else Color(0xFFFFE082)
            val onCautionContainerBase = if (isDark) Color(0xFFFFECB3) else Color(0xFF422C00)

            return SemanticColors(
                safe = lerp(safeBase, primary, 0.12f),
                safeContainer = lerp(safeContainerBase, primary, 0.08f),
                onSafeContainer = onSafeContainerBase,
                caution = lerp(cautionBase, primary, 0.10f),
                cautionContainer = lerp(cautionContainerBase, primary, 0.08f),
                onCautionContainer = onCautionContainerBase,
                danger = scheme.error,
                dangerContainer = lerp(scheme.errorContainer, scheme.surfaceContainerHighest, 0.25f),
                onDangerContainer = scheme.onErrorContainer,
            )
        }
    }
}

val LocalSemanticColors = staticCompositionLocalOf {
    SemanticColors.fromColorScheme(darkColorScheme(), isDark = true)
}

fun courseAccentColor(courseCode: String, scheme: ColorScheme, isDark: Boolean): Color {
    if (courseCode.isBlank()) return scheme.primary
    var hash = -0x7ee3623b
    for (ch in courseCode) {
        hash = (hash xor ch.code) * 0x01000193
    }
    val hue = (abs(hash) % 360).toFloat()
    val sat = if (isDark) 0.52f else 0.65f
    val lit = if (isDark) 0.72f else 0.42f
    val base = Color.hsl(hue, sat, lit)
    return lerp(base, scheme.primary, 0.18f)
}

private val FallbackDarkColors = darkColorScheme(
    primary = Color(0xFFD0BCFF),
    onPrimary = Color(0xFF381E72),
    primaryContainer = Color(0xFF4F378B),
    onPrimaryContainer = Color(0xFFEADDFF),
    secondary = Color(0xFFCCC2DC),
    onSecondary = Color(0xFF332D41),
    secondaryContainer = Color(0xFF4A4458),
    onSecondaryContainer = Color(0xFFE8DEF8),
    tertiary = Color(0xFFEFB8C8),
    background = Color(0xFF111318),
    surface = Color(0xFF181A20),
    surfaceContainerLowest = Color(0xFF0E1014),
    surfaceContainerLow = Color(0xFF16181D),
    surfaceContainer = Color(0xFF1E2026),
    surfaceContainerHigh = Color(0xFF26282F),
    surfaceContainerHighest = Color(0xFF2E3038),
)

private val FallbackLightColors = lightColorScheme(
    primary = Color(0xFF6750A4),
    onPrimary = Color(0xFFFFFFFF),
    primaryContainer = Color(0xFFEADDFF),
    onPrimaryContainer = Color(0xFF21005D),
    secondary = Color(0xFF625B71),
    secondaryContainer = Color(0xFFE8DEF8),
    onSecondaryContainer = Color(0xFF1D192B),
    tertiary = Color(0xFF7D5260),
    background = Color(0xFFFDF8FD),
    surface = Color(0xFFFDF8FD),
)

val PulseTypography = Typography(
    displayLarge = TextStyle(
        fontFamily = FontFamily.SansSerif,
        fontWeight = FontWeight.ExtraBold,
        fontSize = 58.sp,
        lineHeight = 62.sp,
        letterSpacing = (-1.5).sp,
        fontFeatureSettings = "tnum",
    ),
    displayMedium = TextStyle(
        fontFamily = FontFamily.SansSerif,
        fontWeight = FontWeight.ExtraBold,
        fontSize = 42.sp,
        lineHeight = 46.sp,
        letterSpacing = (-1.0).sp,
        fontFeatureSettings = "tnum",
    ),
    headlineLarge = TextStyle(
        fontFamily = FontFamily.SansSerif,
        fontWeight = FontWeight.Bold,
        fontSize = 32.sp,
        lineHeight = 38.sp,
        letterSpacing = (-0.6).sp,
    ),
    headlineMedium = TextStyle(
        fontFamily = FontFamily.SansSerif,
        fontWeight = FontWeight.Bold,
        fontSize = 26.sp,
        lineHeight = 32.sp,
        letterSpacing = (-0.4).sp,
    ),
    titleLarge = TextStyle(
        fontFamily = FontFamily.SansSerif,
        fontWeight = FontWeight.Bold,
        fontSize = 21.sp,
        lineHeight = 27.sp,
        letterSpacing = (-0.2).sp,
    ),
    titleMedium = TextStyle(
        fontFamily = FontFamily.SansSerif,
        fontWeight = FontWeight.SemiBold,
        fontSize = 16.sp,
        lineHeight = 22.sp,
    ),
    labelLarge = TextStyle(
        fontFamily = FontFamily.SansSerif,
        fontWeight = FontWeight.Medium,
        fontSize = 14.sp,
        lineHeight = 20.sp,
    ),
    labelMedium = TextStyle(
        fontFamily = FontFamily.SansSerif,
        fontWeight = FontWeight.Medium,
        fontSize = 12.sp,
        lineHeight = 16.sp,
        letterSpacing = 0.2.sp,
    ),
    labelSmall = TextStyle(
        fontFamily = FontFamily.SansSerif,
        fontWeight = FontWeight.Medium,
        fontSize = 11.sp,
        lineHeight = 14.sp,
        letterSpacing = 0.5.sp,
    ),
)

@Composable
fun VitapPulseTheme(
    themeMode: Int = 1, // 0 = System, 1 = Dark, 2 = Light
    content: @Composable () -> Unit,
) {
    val darkTheme = when (themeMode) {
        1 -> true
        2 -> false
        else -> isSystemInDarkTheme()
    }
    val context = LocalContext.current
    val colorScheme = when {
        Build.VERSION.SDK_INT >= Build.VERSION_CODES.S && darkTheme -> dynamicDarkColorScheme(context)
        Build.VERSION.SDK_INT >= Build.VERSION_CODES.S && !darkTheme -> dynamicLightColorScheme(context)
        darkTheme -> FallbackDarkColors
        else -> FallbackLightColors
    }
    val semantic = SemanticColors.fromColorScheme(colorScheme, darkTheme)

    CompositionLocalProvider(LocalSemanticColors provides semantic) {
        MaterialTheme(
            colorScheme = colorScheme,
            typography = PulseTypography,
            content = content,
        )
    }
}
