package com.vitap.pulse.vitap_pulse.ui.theme

import android.app.Activity
import android.os.Build
import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.ColorScheme
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Shapes
import androidx.compose.material3.Typography
import androidx.compose.material3.darkColorScheme
import androidx.compose.material3.dynamicDarkColorScheme
import androidx.compose.material3.dynamicLightColorScheme
import androidx.compose.material3.lightColorScheme
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.Immutable
import androidx.compose.runtime.SideEffect
import androidx.compose.runtime.staticCompositionLocalOf
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.lerp
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalView
import androidx.core.view.WindowCompat
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import kotlin.math.abs

enum class DesignStyle(val id: Int, val label: String, val subtitle: String) {
    MATERIAL3(0, "Material 3", "Pixel Expressive · Dynamic Color"),
    ONE_UI(1, "One UI", "Samsung Bold · Inset Groups"),
    NOTHING_OS(2, "Nothing OS", "Monochrome · Red Accent"),
    ;

    companion object {
        fun fromId(id: Int): DesignStyle = entries.firstOrNull { it.id == id } ?: MATERIAL3
    }
}

val LocalDesignStyle = staticCompositionLocalOf { DesignStyle.MATERIAL3 }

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
    primary = Color(0xFFA8C8FF),
    onPrimary = Color(0xFF0A2A56),
    primaryContainer = Color(0xFF263F66),
    onPrimaryContainer = Color(0xFFD6E5FF),
    secondary = Color(0xFFBCC7DC),
    onSecondary = Color(0xFF263141),
    secondaryContainer = Color(0xFF2D4A7A),
    onSecondaryContainer = Color(0xFFDCE6F7),
    tertiary = Color(0xFFDFBCE0),
    background = Color(0xFF111318),
    surface = Color(0xFF161920),
    onSurface = Color(0xFFE7EAF0),
    onSurfaceVariant = Color(0xFFA7AEBC),
    outline = Color(0xFF424754),
    outlineVariant = Color(0xFF2A2F3A),
    surfaceContainerLowest = Color(0xFF0D0F14),
    surfaceContainerLow = Color(0xFF15181F),
    surfaceContainer = Color(0xFF1B1E26),
    surfaceContainerHigh = Color(0xFF272B36),
    surfaceContainerHighest = Color(0xFF2F3441),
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
    background = Color(0xFFF6F4FB),
    surface = Color(0xFFFDF8FD),
    onSurface = Color(0xFF1C1B1F),
    onSurfaceVariant = Color(0xFF49454F),
    outlineVariant = Color(0xFFCFC7D9),
    surfaceContainerLowest = Color(0xFFFFFFFF),
    surfaceContainerLow = Color(0xFFF5EFF7),
    surfaceContainer = Color(0xFFEEE8F4),
    surfaceContainerHigh = Color(0xFFE7E0EE),
    surfaceContainerHighest = Color(0xFFE0D8E8),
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

private val OneUiDarkColors = darkColorScheme(
    primary = Color(0xFF3E91FF),
    onPrimary = Color(0xFFFFFFFF),
    primaryContainer = Color(0xFF1F3A63),
    onPrimaryContainer = Color(0xFFD6E9FF),
    secondary = Color(0xFF7CC0FF),
    onSecondary = Color(0xFF00244D),
    secondaryContainer = Color(0xFF1F3A63),
    onSecondaryContainer = Color(0xFFD6E9FF),
    tertiary = Color(0xFF5CE1B8),
    onTertiary = Color(0xFF003828),
    tertiaryContainer = Color(0xFF0A4D39),
    onTertiaryContainer = Color(0xFFC2F7E4),
    background = Color(0xFF000000),
    onBackground = Color(0xFFFAFAFA),
    surface = Color(0xFF121212),
    onSurface = Color(0xFFFAFAFA),
    onSurfaceVariant = Color(0xFFA8A8AD),
    outline = Color(0xFF424249),
    outlineVariant = Color(0xFF2A2A2E),
    surfaceContainerLowest = Color(0xFF000000),
    surfaceContainerLow = Color(0xFF121212),
    surfaceContainer = Color(0xFF1C1C1E),
    surfaceContainerHigh = Color(0xFF262629),
    surfaceContainerHighest = Color(0xFF303034),
)

private val OneUiLightColors = lightColorScheme(
    primary = Color(0xFF0381FE),
    onPrimary = Color(0xFFFFFFFF),
    primaryContainer = Color(0xFFD6E9FF),
    onPrimaryContainer = Color(0xFF002C5C),
    secondary = Color(0xFF3A6EA5),
    secondaryContainer = Color(0xFFE3EEFA),
    onSecondaryContainer = Color(0xFF122C4A),
    tertiary = Color(0xFF009688),
    background = Color(0xFFF1F2F6),
    onBackground = Color(0xFF111114),
    surface = Color(0xFFFFFFFF),
    onSurface = Color(0xFF111114),
    onSurfaceVariant = Color(0xFF5D5D66),
    outlineVariant = Color(0xFFD9DBE2),
    surfaceContainerLowest = Color(0xFFFFFFFF),
    surfaceContainerLow = Color(0xFFF9FAFC),
    surfaceContainer = Color(0xFFFFFFFF),
    surfaceContainerHigh = Color(0xFFF0F2F5),
    surfaceContainerHighest = Color(0xFFE4E7EC),
)

private val NothingDarkColors = darkColorScheme(
    primary = Color(0xFFFFFFFF),
    onPrimary = Color(0xFF000000),
    primaryContainer = Color(0xFF1F1F22),
    onPrimaryContainer = Color(0xFFFFFFFF),
    secondary = Color(0xFFD71921),
    onSecondary = Color(0xFFFFFFFF),
    secondaryContainer = Color(0xFF3A0A0D),
    onSecondaryContainer = Color(0xFFFFDAD8),
    tertiary = Color(0xFFD71921),
    onTertiary = Color(0xFFFFFFFF),
    tertiaryContainer = Color(0xFF3A0A0D),
    onTertiaryContainer = Color(0xFFFFDAD8),
    error = Color(0xFFD71921),
    errorContainer = Color(0xFF450B0E),
    onErrorContainer = Color(0xFFFFDAD8),
    background = Color(0xFF000000),
    onBackground = Color(0xFFF4F4F4),
    surface = Color(0xFF0A0A0A),
    onSurface = Color(0xFFF4F4F4),
    onSurfaceVariant = Color(0xFF9A9AA0),
    outline = Color(0xFF444448),
    outlineVariant = Color(0xFF2A2A2E),
    surfaceContainerLowest = Color(0xFF000000),
    surfaceContainerLow = Color(0xFF0D0D0E),
    surfaceContainer = Color(0xFF141416),
    surfaceContainerHigh = Color(0xFF1D1D20),
    surfaceContainerHighest = Color(0xFF27272B),
)

private val NothingLightColors = lightColorScheme(
    primary = Color(0xFF111111),
    onPrimary = Color(0xFFFFFFFF),
    primaryContainer = Color(0xFFE8E8EA),
    onPrimaryContainer = Color(0xFF111111),
    secondary = Color(0xFFD71921),
    onSecondary = Color(0xFFFFFFFF),
    secondaryContainer = Color(0xFFFFDAD8),
    onSecondaryContainer = Color(0xFF410002),
    tertiary = Color(0xFFD71921),
    error = Color(0xFFD71921),
    background = Color(0xFFEEEEF1),
    onBackground = Color(0xFF111111),
    surface = Color(0xFFFFFFFF),
    onSurface = Color(0xFF111111),
    onSurfaceVariant = Color(0xFF5C5C62),
    outlineVariant = Color(0xFFCFCFD6),
    surfaceContainerLowest = Color(0xFFFFFFFF),
    surfaceContainerLow = Color(0xFFF8F8FA),
    surfaceContainer = Color(0xFFFFFFFF),
    surfaceContainerHigh = Color(0xFFECECEF),
    surfaceContainerHighest = Color(0xFFE0E0E5),
)

val NothingTypography = PulseTypography.copy(
    displayLarge = PulseTypography.displayLarge.copy(fontFamily = FontFamily.Monospace),
    displayMedium = PulseTypography.displayMedium.copy(fontFamily = FontFamily.Monospace),
    headlineLarge = PulseTypography.headlineLarge.copy(fontFamily = FontFamily.Monospace, letterSpacing = (-0.8).sp),
    headlineMedium = PulseTypography.headlineMedium.copy(fontFamily = FontFamily.Monospace),
    labelMedium = PulseTypography.labelMedium.copy(fontFamily = FontFamily.Monospace, letterSpacing = 1.4.sp),
    labelSmall = PulseTypography.labelSmall.copy(fontFamily = FontFamily.Monospace, letterSpacing = 1.2.sp),
)

private fun shapesForDesignStyle(style: DesignStyle): Shapes = when (style) {
    DesignStyle.MATERIAL3 -> Shapes(
        small = RoundedCornerShape(14.dp),
        medium = RoundedCornerShape(22.dp),
        large = RoundedCornerShape(28.dp),
        extraLarge = RoundedCornerShape(32.dp),
    )
    DesignStyle.ONE_UI -> Shapes(
        small = RoundedCornerShape(16.dp),
        medium = RoundedCornerShape(22.dp),
        large = RoundedCornerShape(26.dp),
        extraLarge = RoundedCornerShape(30.dp),
    )
    DesignStyle.NOTHING_OS -> Shapes(
        small = RoundedCornerShape(10.dp),
        medium = RoundedCornerShape(14.dp),
        large = RoundedCornerShape(18.dp),
        extraLarge = RoundedCornerShape(22.dp),
    )
}

@Composable
fun VitapPulseTheme(
    themeMode: Int = 1, // 0 = System, 1 = Dark, 2 = Light
    designStyle: Int = 0, // 0 = Material 3, 1 = One UI, 2 = Nothing OS
    content: @Composable () -> Unit,
) {
    val style = DesignStyle.fromId(designStyle)
    val darkTheme = when (themeMode) {
        1 -> true
        2 -> false
        else -> isSystemInDarkTheme()
    }
    val context = LocalContext.current
    val rawScheme = when (style) {
        DesignStyle.MATERIAL3 -> when {
            Build.VERSION.SDK_INT >= Build.VERSION_CODES.S && darkTheme -> dynamicDarkColorScheme(context)
            Build.VERSION.SDK_INT >= Build.VERSION_CODES.S && !darkTheme -> dynamicLightColorScheme(context)
            darkTheme -> FallbackDarkColors
            else -> FallbackLightColors
        }
        DesignStyle.ONE_UI -> if (darkTheme) OneUiDarkColors else OneUiLightColors
        DesignStyle.NOTHING_OS -> if (darkTheme) NothingDarkColors else NothingLightColors
    }
    val colorScheme = if (!darkTheme && style == DesignStyle.MATERIAL3) {
        rawScheme.copy(
            background = lerp(rawScheme.background, rawScheme.surfaceVariant, 0.28f),
            surfaceContainer = lerp(rawScheme.surfaceContainer, Color.White, 0.55f),
            surfaceContainerLow = lerp(rawScheme.surfaceContainerLow, Color.White, 0.35f),
        )
    } else {
        rawScheme
    }

    val view = LocalView.current
    if (!view.isInEditMode) {
        SideEffect {
            val window = (view.context as? Activity)?.window
            if (window != null) {
                val controller = WindowCompat.getInsetsController(window, view)
                controller.isAppearanceLightStatusBars = !darkTheme
                controller.isAppearanceLightNavigationBars = !darkTheme
            }
        }
    }
    val semantic = SemanticColors.fromColorScheme(colorScheme, darkTheme)
    val typography = if (style == DesignStyle.NOTHING_OS) NothingTypography else PulseTypography
    val shapes = shapesForDesignStyle(style)
    val reducedMotion = com.vitap.pulse.vitap_pulse.ui.components.rememberReducedMotion()
    val appTheme = AppTheme.build(
        style = style,
        isDark = darkTheme,
        scheme = colorScheme,
        semantic = semantic,
        reducedMotion = reducedMotion,
    )

    CompositionLocalProvider(
        LocalSemanticColors provides semantic,
        LocalDesignStyle provides style,
        LocalAppTheme provides appTheme,
    ) {
        MaterialTheme(
            colorScheme = colorScheme,
            shapes = shapes,
            typography = typography,
            content = content,
        )
    }
}
