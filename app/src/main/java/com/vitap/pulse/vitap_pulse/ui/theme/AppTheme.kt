package com.vitap.pulse.vitap_pulse.ui.theme

import androidx.compose.animation.core.Spring
import androidx.compose.animation.core.spring
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.ColorScheme
import androidx.compose.runtime.Composable
import androidx.compose.runtime.Immutable
import androidx.compose.runtime.ReadOnlyComposable
import androidx.compose.runtime.staticCompositionLocalOf
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Shape
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.TextUnit
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.vitap.pulse.vitap_pulse.ui.components.ScallopShape

@Immutable
data class AppThemeColors(
    val primary: Color,
    val onPrimary: Color,
    val primaryContainer: Color,
    val onPrimaryContainer: Color,
    val secondary: Color,
    val secondaryContainer: Color,
    val onSecondaryContainer: Color,
    val background: Color,
    val surface: Color,
    val surfaceContainerLow: Color,
    val surfaceContainer: Color,
    val surfaceContainerHigh: Color,
    val surfaceContainerHighest: Color,
    val onSurface: Color,
    val onSurfaceVariant: Color,
    val outlineVariant: Color,
    val safe: Color,
    val safeContainer: Color,
    val onSafeContainer: Color,
    val caution: Color,
    val cautionContainer: Color,
    val onCautionContainer: Color,
    val danger: Color,
    val dangerContainer: Color,
    val onDangerContainer: Color,
    val live: Color,
    val onLive: Color,
    val next: Color,
    val onNext: Color,
    val glanceContainer: Color,
    val onGlanceContainer: Color,
    val chipSurface: Color,
    val navSelectedPill: Color,
)

@Immutable
data class AppThemeShapes(
    val card: Shape,
    val group: Shape,
    val chip: Shape,
    val badge: Shape,
    val button: Shape,
    val sheet: Shape,
    val dialog: Shape,
    val iconContainer: Shape,
)

@Immutable
data class AppThemeTypography(
    val displayFont: FontFamily,
    val bodyFont: FontFamily,
    val monoFont: FontFamily,
    val overlineTracking: TextUnit,
    val navLabelTracking: TextUnit,
    val bodyTracking: TextUnit,
)

@Immutable
data class AppThemeBorders(
    val cardWidth: Dp,
    val cardColor: Color,
    val highlightedWidth: Dp,
    val highlightedColor: Color,
    val useOutlinesOnTiles: Boolean,
)

@Immutable
data class AppThemeNav(
    val isDocked: Boolean,
    val sideMargin: Dp,
    val innerHorizontalPadding: Dp,
    val height: Dp,
    val bottomMargin: Dp,
    val shape: Shape,
    val showRedDot: Boolean,
)

@Immutable
data class AppThemeSpacing(
    val screenHorizontal: Dp,
    val sectionGap: Dp,
    val itemGap: Dp,
    val cardPadding: Dp,
    val groupRowPaddingH: Dp,
    val groupRowPaddingV: Dp,
    val dividerInsetStart: Dp,
    val sheetHorizontal: Dp,
    val sheetBottom: Dp,
)

@Immutable
data class AppThemeMotion(
    val reducedMotion: Boolean,
) {
    fun <T> pressSpring() = spring<T>(
        dampingRatio = Spring.DampingRatioMediumBouncy,
        stiffness = Spring.StiffnessMediumLow,
    )

    fun <T> pillSpring() = spring<T>(
        dampingRatio = 0.85f,
        stiffness = 650f,
    )

    fun duration(ms: Int): Int = if (reducedMotion) 0 else ms
}

fun AppTheme.courseSpineColor(courseCode: String): Color {
    if (style == DesignStyle.NOTHING_OS) {
        return colors.onSurfaceVariant
    }
    if (courseCode.isBlank()) return colors.primary
    var hash = -0x7ee3623b
    for (ch in courseCode.uppercase()) {
        hash = (hash xor ch.code) * 0x01000193
    }
    val hue = (kotlin.math.abs(hash) % 360).toFloat()
    return when (style) {
        DesignStyle.ONE_UI -> {
            val sat = if (isDark) 0.28f else 0.40f
            val lit = if (isDark) 0.60f else 0.44f
            Color.hsl(hue, sat, lit)
        }
        DesignStyle.MATERIAL3 -> {
            val sat = if (isDark) 0.54f else 0.62f
            val lit = if (isDark) 0.74f else 0.42f
            Color.hsl(hue, sat, lit)
        }
        DesignStyle.NOTHING_OS -> colors.onSurfaceVariant
    }
}

@Immutable
data class AppTheme(
    val style: DesignStyle,
    val isDark: Boolean,
    val colors: AppThemeColors,
    val shapes: AppThemeShapes,
    val typography: AppThemeTypography,
    val borders: AppThemeBorders,
    val nav: AppThemeNav,
    val spacing: AppThemeSpacing,
    val motion: AppThemeMotion,
) {
    companion object {
        val current: AppTheme
            @Composable
            @ReadOnlyComposable
            get() = LocalAppTheme.current

        fun build(
            style: DesignStyle,
            isDark: Boolean,
            scheme: ColorScheme,
            semantic: SemanticColors,
            reducedMotion: Boolean,
            palette: ColorPalette = ColorPalette.DYNAMIC,
        ): AppTheme {
            val colors = when (style) {
                DesignStyle.NOTHING_OS -> {
                    val ledAccent = if (palette == ColorPalette.DYNAMIC) {
                        Color(0xFFD71921)
                    } else if (isDark) {
                        palette.darkPrimary
                    } else {
                        palette.lightPrimary
                    }
                    val white = if (isDark) Color(0xFFFFFFFF) else Color(0xFF111111)
                    val onWhite = if (isDark) Color(0xFF000000) else Color(0xFFFFFFFF)
                    AppThemeColors(
                        primary = scheme.primary,
                        onPrimary = scheme.onPrimary,
                        primaryContainer = scheme.primaryContainer,
                        onPrimaryContainer = scheme.onPrimaryContainer,
                        secondary = ledAccent,
                        secondaryContainer = scheme.secondaryContainer,
                        onSecondaryContainer = scheme.onSecondaryContainer,
                        background = scheme.background,
                        surface = scheme.surface,
                        surfaceContainerLow = scheme.surfaceContainerLow,
                        surfaceContainer = scheme.surfaceContainer,
                        surfaceContainerHigh = scheme.surfaceContainerHigh,
                        surfaceContainerHighest = scheme.surfaceContainerHighest,
                        onSurface = scheme.onSurface,
                        onSurfaceVariant = scheme.onSurfaceVariant,
                        outlineVariant = if (isDark) Color(0xFF2A2A2E) else scheme.outlineVariant,
                        // Nothing OS: safe = white, caution = white outlined + LED tick, danger = LED accent
                        safe = white,
                        safeContainer = if (isDark) Color(0xFF1F1F22) else Color(0xFFEAEAEF),
                        onSafeContainer = white,
                        caution = white,
                        cautionContainer = if (isDark) Color(0xFF1F1F22) else Color(0xFFEAEAEF),
                        onCautionContainer = white,
                        danger = ledAccent,
                        dangerContainer = scheme.errorContainer,
                        onDangerContainer = scheme.onErrorContainer,
                        live = ledAccent,
                        onLive = Color.White,
                        next = white,
                        onNext = onWhite,
                        glanceContainer = scheme.surfaceContainer,
                        onGlanceContainer = scheme.onSurface,
                        chipSurface = scheme.surfaceContainerHigh,
                        navSelectedPill = Color.Transparent,
                    )
                }
                DesignStyle.ONE_UI -> AppThemeColors(
                    primary = scheme.primary,
                    onPrimary = scheme.onPrimary,
                    primaryContainer = scheme.primaryContainer,
                    onPrimaryContainer = scheme.onPrimaryContainer,
                    secondary = scheme.secondary,
                    secondaryContainer = scheme.secondaryContainer,
                    onSecondaryContainer = scheme.onSecondaryContainer,
                    background = scheme.background,
                    surface = scheme.surface,
                    surfaceContainerLow = scheme.surfaceContainerLow,
                    surfaceContainer = scheme.surfaceContainer,
                    surfaceContainerHigh = scheme.surfaceContainerHigh,
                    surfaceContainerHighest = scheme.surfaceContainerHighest,
                    onSurface = scheme.onSurface,
                    onSurfaceVariant = scheme.onSurfaceVariant,
                    outlineVariant = scheme.outlineVariant,
                    safe = semantic.safe,
                    safeContainer = semantic.safeContainer,
                    onSafeContainer = semantic.onSafeContainer,
                    caution = semantic.caution,
                    cautionContainer = semantic.cautionContainer,
                    onCautionContainer = semantic.onCautionContainer,
                    danger = semantic.danger,
                    dangerContainer = semantic.dangerContainer,
                    onDangerContainer = semantic.onDangerContainer,
                    live = scheme.primary,
                    onLive = scheme.onPrimary,
                    next = scheme.primary,
                    onNext = scheme.onPrimary,
                    glanceContainer = scheme.surfaceContainer,
                    onGlanceContainer = scheme.onSurface,
                    chipSurface = scheme.surfaceContainerHigh,
                    navSelectedPill = scheme.primaryContainer,
                )
                DesignStyle.MATERIAL3 -> AppThemeColors(
                    primary = scheme.primary,
                    onPrimary = scheme.onPrimary,
                    primaryContainer = scheme.primaryContainer,
                    onPrimaryContainer = scheme.onPrimaryContainer,
                    secondary = scheme.secondary,
                    secondaryContainer = scheme.secondaryContainer,
                    onSecondaryContainer = scheme.onSecondaryContainer,
                    background = scheme.background,
                    surface = scheme.surface,
                    surfaceContainerLow = scheme.surfaceContainerLow,
                    surfaceContainer = scheme.surfaceContainer,
                    surfaceContainerHigh = scheme.surfaceContainerHigh,
                    surfaceContainerHighest = scheme.surfaceContainerHighest,
                    onSurface = scheme.onSurface,
                    onSurfaceVariant = scheme.onSurfaceVariant,
                    outlineVariant = scheme.outlineVariant,
                    safe = semantic.safe,
                    safeContainer = semantic.safeContainer,
                    onSafeContainer = semantic.onSafeContainer,
                    caution = semantic.caution,
                    cautionContainer = semantic.cautionContainer,
                    onCautionContainer = semantic.onCautionContainer,
                    danger = semantic.danger,
                    dangerContainer = semantic.dangerContainer,
                    onDangerContainer = semantic.onDangerContainer,
                    live = scheme.primary,
                    onLive = scheme.onPrimary,
                    next = semantic.safe,
                    onNext = semantic.onSafeContainer,
                    glanceContainer = scheme.primaryContainer,
                    onGlanceContainer = scheme.onPrimaryContainer,
                    chipSurface = scheme.surfaceContainerHigh,
                    navSelectedPill = scheme.secondaryContainer,
                )
            }

            val shapes = when (style) {
                DesignStyle.MATERIAL3 -> AppThemeShapes(
                    card = RoundedCornerShape(28.dp),
                    group = RoundedCornerShape(26.dp),
                    chip = RoundedCornerShape(50),
                    badge = ScallopShape(lobes = 10, depthFraction = 0.11f),
                    button = RoundedCornerShape(50),
                    sheet = RoundedCornerShape(topStart = 32.dp, topEnd = 32.dp),
                    dialog = RoundedCornerShape(28.dp),
                    iconContainer = ScallopShape(lobes = 9, depthFraction = 0.10f),
                )
                DesignStyle.ONE_UI -> AppThemeShapes(
                    card = RoundedCornerShape(26.dp),
                    group = RoundedCornerShape(26.dp),
                    chip = RoundedCornerShape(50),
                    badge = CircleShape,
                    button = RoundedCornerShape(50),
                    sheet = RoundedCornerShape(topStart = 30.dp, topEnd = 30.dp),
                    dialog = RoundedCornerShape(28.dp),
                    iconContainer = RoundedCornerShape(13.dp),
                )
                DesignStyle.NOTHING_OS -> AppThemeShapes(
                    card = RoundedCornerShape(18.dp),
                    group = RoundedCornerShape(18.dp),
                    chip = RoundedCornerShape(50),
                    badge = CircleShape,
                    button = RoundedCornerShape(50),
                    sheet = RoundedCornerShape(topStart = 22.dp, topEnd = 22.dp),
                    dialog = RoundedCornerShape(18.dp),
                    iconContainer = RoundedCornerShape(12.dp),
                )
            }

            val typography = when (style) {
                DesignStyle.NOTHING_OS -> AppThemeTypography(
                    displayFont = FontFamily.Monospace,
                    bodyFont = FontFamily.SansSerif,
                    monoFont = FontFamily.Monospace,
                    overlineTracking = 1.4.sp,
                    navLabelTracking = 1.0.sp,
                    bodyTracking = 0.sp,
                )
                DesignStyle.ONE_UI -> AppThemeTypography(
                    displayFont = FontFamily.SansSerif,
                    bodyFont = FontFamily.SansSerif,
                    monoFont = FontFamily.SansSerif,
                    overlineTracking = 0.8.sp,
                    navLabelTracking = 0.sp,
                    bodyTracking = 0.sp,
                )
                DesignStyle.MATERIAL3 -> AppThemeTypography(
                    displayFont = FontFamily.SansSerif,
                    bodyFont = FontFamily.SansSerif,
                    monoFont = FontFamily.SansSerif,
                    overlineTracking = 1.1.sp,
                    navLabelTracking = 0.sp,
                    bodyTracking = 0.sp,
                )
            }

            val borders = when (style) {
                DesignStyle.NOTHING_OS -> AppThemeBorders(
                    cardWidth = 1.dp,
                    cardColor = colors.outlineVariant,
                    highlightedWidth = 1.4.dp,
                    highlightedColor = colors.live,
                    useOutlinesOnTiles = true,
                )
                DesignStyle.ONE_UI -> AppThemeBorders(
                    cardWidth = if (isDark) 0.dp else 0.75.dp,
                    cardColor = colors.outlineVariant.copy(alpha = 0.45f),
                    highlightedWidth = 1.2.dp,
                    highlightedColor = colors.primary,
                    useOutlinesOnTiles = false,
                )
                DesignStyle.MATERIAL3 -> AppThemeBorders(
                    cardWidth = if (isDark) 0.dp else 0.75.dp,
                    cardColor = colors.outlineVariant.copy(alpha = 0.45f),
                    highlightedWidth = 1.2.dp,
                    highlightedColor = colors.primary.copy(alpha = 0.55f),
                    useOutlinesOnTiles = false,
                )
            }

            val nav = when (style) {
                DesignStyle.ONE_UI -> AppThemeNav(
                    isDocked = true,
                    sideMargin = 0.dp,
                    innerHorizontalPadding = 12.dp,
                    height = 64.dp,
                    bottomMargin = 0.dp,
                    shape = RoundedCornerShape(topStart = 26.dp, topEnd = 26.dp),
                    showRedDot = false,
                )
                DesignStyle.NOTHING_OS -> AppThemeNav(
                    isDocked = false,
                    sideMargin = 16.dp,
                    innerHorizontalPadding = 8.dp,
                    height = 62.dp,
                    bottomMargin = 10.dp,
                    shape = RoundedCornerShape(18.dp),
                    showRedDot = true,
                )
                DesignStyle.MATERIAL3 -> AppThemeNav(
                    isDocked = false,
                    sideMargin = 16.dp,
                    innerHorizontalPadding = 8.dp,
                    height = 62.dp,
                    bottomMargin = 10.dp,
                    shape = RoundedCornerShape(50),
                    showRedDot = false,
                )
            }

            val spacing = when (style) {
                DesignStyle.ONE_UI -> AppThemeSpacing(
                    screenHorizontal = 20.dp,
                    sectionGap = 22.dp,
                    itemGap = 10.dp,
                    cardPadding = 18.dp,
                    groupRowPaddingH = 18.dp,
                    groupRowPaddingV = 15.dp,
                    dividerInsetStart = 70.dp,
                    sheetHorizontal = 20.dp,
                    sheetBottom = 28.dp,
                )
                DesignStyle.NOTHING_OS -> AppThemeSpacing(
                    screenHorizontal = 20.dp,
                    sectionGap = 20.dp,
                    itemGap = 10.dp,
                    cardPadding = 16.dp,
                    groupRowPaddingH = 16.dp,
                    groupRowPaddingV = 14.dp,
                    dividerInsetStart = 68.dp,
                    sheetHorizontal = 20.dp,
                    sheetBottom = 28.dp,
                )
                DesignStyle.MATERIAL3 -> AppThemeSpacing(
                    screenHorizontal = 20.dp,
                    sectionGap = 20.dp,
                    itemGap = 10.dp,
                    cardPadding = 18.dp,
                    groupRowPaddingH = 16.dp,
                    groupRowPaddingV = 14.dp,
                    dividerInsetStart = 68.dp,
                    sheetHorizontal = 20.dp,
                    sheetBottom = 28.dp,
                )
            }

            return AppTheme(
                style = style,
                isDark = isDark,
                colors = colors,
                shapes = shapes,
                typography = typography,
                borders = borders,
                nav = nav,
                spacing = spacing,
                motion = AppThemeMotion(reducedMotion = reducedMotion),
            )
        }
    }
}

val LocalAppTheme = staticCompositionLocalOf<AppTheme> {
    error("LocalAppTheme not provided")
}
