import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'radii.dart';
import 'status_colors.dart';
import 'theme_provider.dart';

abstract final class AppTheme {
  // Base fallback constants retained for static references & status semantics
  static const Color darkCanvas = Color(0xFF111318);
  static const Color darkSurface = Color(0xFF1D2026);
  static const Color darkSurfaceElevated = Color(0xFF282A31);

  static const Color hairline = Color(0x1FFFFFFF);
  static const Color darkBorder = hairline;
  static const Color darkBorderMuted = hairline;

  static const Color textPrimary = Color(0xFFE2E2E9);
  static const Color textSecondary = Color(0xFFC4C6D0);
  static const Color textMeta = Color(0x99C4C6D0);
  static const Color iconGray = Color(0xFFC4C6D0);

  // Semantic accents
  static const Color safeGreen = Color(0xFF22C55E);
  static const Color warningAmber = Color(0xFFF59E0B);
  static const Color dangerRed = Color(0xFFEF4444);
  static const Color infoBlue = Color(0xFF38BDF8);

  // Light fallback constants
  static const Color lightCanvas = Color(0xFFF3F4FA);
  static const Color lightSurface = Color(0xFFFFFFFF);
  static const Color lightHairline = Color(0x1A1B1B1F);

  static const Color lightTextPrimary = Color(0xFF1A1B20);
  static const Color lightTextSecondary = Color(0xFF44474F);
  static const Color lightTextMeta = Color(0xFF74777F);
  static const Color lightIconGray = Color(0xFF44474F);

  static ColorScheme _resolveColorScheme({
    required Brightness brightness,
    Color? dynamicSeed,
    AppSeedPalette palette = AppSeedPalette.indigo,
  }) {
    final seed = (palette == AppSeedPalette.dynamic && dynamicSeed != null)
        ? dynamicSeed
        : palette.seedColor;
    final generated = ColorScheme.fromSeed(
      seedColor: seed,
      brightness: brightness,
      dynamicSchemeVariant: DynamicSchemeVariant.fidelity,
    );

    final hsl = HSLColor.fromColor(seed);

    if (brightness == Brightness.light) {
      final purePrimary = hsl
          .withSaturation((hsl.saturation * 1.05).clamp(0.65, 1.0))
          .withLightness(hsl.lightness.clamp(0.38, 0.50))
          .toColor();
      final purePrimaryContainer = hsl
          .withSaturation((hsl.saturation * 0.85).clamp(0.50, 0.95))
          .withLightness(0.90)
          .toColor();
      final onPurePrimaryContainer = hsl
          .withSaturation(0.85)
          .withLightness(0.18)
          .toColor();

      final pureSecondaryContainer = hsl
          .withSaturation((hsl.saturation * 0.65).clamp(0.35, 0.85))
          .withLightness(0.90)
          .toColor();

      return generated.copyWith(
        primary: purePrimary,
        onPrimary: Colors.white,
        primaryContainer: purePrimaryContainer,
        onPrimaryContainer: onPurePrimaryContainer,
        secondary: purePrimary,
        onSecondary: Colors.white,
        secondaryContainer: pureSecondaryContainer,
        onSecondaryContainer: const Color(0xFF000000),
        surface: const Color(0xFFF8F8FA),
        onSurface: const Color(0xFF000000),
        onSurfaceVariant: const Color(0xFF3A3A44),
        surfaceContainerLowest: const Color(0xFFFFFFFF),
        surfaceContainerLow: const Color(0xFFF2F2F7),
        surfaceContainer: const Color(0xFFEAEAF0),
        surfaceContainerHigh: const Color(0xFFE0E0E8),
        surfaceContainerHighest: const Color(0xFFD6D6E0),
        outline: const Color(0xFF6B6B76),
        outlineVariant: const Color(0xFFC8C8D2),
        tertiary: const Color(0xFF0097A7),
        onTertiary: Colors.white,
        tertiaryContainer: const Color(0xFFCFFAFE),
        onTertiaryContainer: const Color(0xFF083344),
        error: const Color(0xFFD50000),
        onError: Colors.white,
        errorContainer: const Color(0xFFFFE4E6),
        onErrorContainer: const Color(0xFF881337),
      );
    }

    // Pure Black AMOLED dark mode + pure saturated jewel-tone accents
    final pureDarkPrimary = hsl
        .withSaturation((hsl.saturation * 1.05).clamp(0.72, 1.0))
        .withLightness(hsl.lightness.clamp(0.56, 0.66))
        .toColor();
    final pureDarkPrimaryContainer = hsl
        .withSaturation((hsl.saturation * 0.92).clamp(0.65, 1.0))
        .withLightness(0.28)
        .toColor();

    final pureDarkSecondaryContainer = hsl
        .withSaturation((hsl.saturation * 0.72).clamp(0.45, 0.88))
        .withLightness(0.32)
        .toColor();

    return generated.copyWith(
      primary: pureDarkPrimary,
      onPrimary: Colors.white,
      primaryContainer: pureDarkPrimaryContainer,
      onPrimaryContainer: Colors.white,
      secondary: pureDarkPrimary,
      onSecondary: Colors.white,
      secondaryContainer: pureDarkSecondaryContainer,
      onSecondaryContainer: Colors.white,
      surface: const Color(0xFF000000),
      onSurface: const Color(0xFFFFFFFF),
      onSurfaceVariant: const Color(0xFFC7C6C6),
      surfaceContainerLowest: const Color(0xFF0D0E0F),
      surfaceContainerLow: const Color(0xFF1B1C1C),
      surfaceContainer: const Color(0xFF1F2020),
      surfaceContainerHigh: const Color(0xFF292A2A),
      surfaceContainerHighest: const Color(0xFF343535),
      outline: const Color(0xFF919090),
      outlineVariant: const Color(0xFF464747),
      tertiary: const Color(0xFF00E5FF),
      onTertiary: const Color(0xFF002026),
      tertiaryContainer: const Color(0xFF062E38),
      onTertiaryContainer: const Color(0xFF67E8F9),
      error: const Color(0xFFFF1744),
      onError: Colors.white,
      errorContainer: const Color(0xFF3B0712),
      onErrorContainer: const Color(0xFFFFB3C1),
    );
  }

  static ThemeData buildDarkTheme({
    Color? dynamicSeed,
    AppSeedPalette palette = AppSeedPalette.indigo,
  }) {
    final scheme = _resolveColorScheme(
      brightness: Brightness.dark,
      dynamicSeed: dynamicSeed,
      palette: palette,
    );
    return _buildThemeFromScheme(scheme);
  }

  static ThemeData buildLightTheme({
    Color? dynamicSeed,
    AppSeedPalette palette = AppSeedPalette.indigo,
  }) {
    final scheme = _resolveColorScheme(
      brightness: Brightness.light,
      dynamicSeed: dynamicSeed,
      palette: palette,
    );
    return _buildThemeFromScheme(scheme);
  }

  static ThemeData get darkTheme => buildDarkTheme();
  static ThemeData get lightTheme => buildLightTheme();

  static ThemeData _buildThemeFromScheme(ColorScheme scheme) {
    final isDark = scheme.brightness == Brightness.dark;
    final baseTheme = isDark ? ThemeData.dark() : ThemeData.light();
    final baseTextTheme =
        GoogleFonts.plusJakartaSansTextTheme(baseTheme.textTheme);

    final primaryText = scheme.onSurface;
    final secondaryText = scheme.onSurfaceVariant;
    final metaText = scheme.onSurfaceVariant.withValues(alpha: 0.82);

    final textTheme = baseTextTheme.copyWith(
      displayLarge: baseTextTheme.displayLarge?.copyWith(
        fontSize: 40,
        height: 1.08,
        fontFeatures: const [FontFeature.tabularFigures()],
        letterSpacing: -0.9,
        fontWeight: FontWeight.w700,
        color: primaryText,
      ),
      displayMedium: baseTextTheme.displayMedium?.copyWith(
        fontSize: 36,
        fontFeatures: const [FontFeature.tabularFigures()],
        letterSpacing: -0.7,
        fontWeight: FontWeight.w700,
        color: primaryText,
      ),
      headlineLarge: baseTextTheme.headlineLarge?.copyWith(
        fontSize: 30,
        fontFeatures: const [FontFeature.tabularFigures()],
        fontWeight: FontWeight.w700,
        letterSpacing: -0.5,
        color: primaryText,
      ),
      headlineMedium: baseTextTheme.headlineMedium?.copyWith(
        fontSize: 28,
        fontFeatures: const [FontFeature.tabularFigures()],
        fontWeight: FontWeight.w700,
        letterSpacing: -0.4,
        color: primaryText,
      ),
      titleLarge: baseTextTheme.titleLarge?.copyWith(
        fontSize: 21,
        fontFeatures: const [FontFeature.tabularFigures()],
        fontWeight: FontWeight.w600,
        letterSpacing: -0.25,
        color: primaryText,
      ),
      titleMedium: baseTextTheme.titleMedium?.copyWith(
        fontSize: 16.5,
        fontFeatures: const [FontFeature.tabularFigures()],
        fontWeight: FontWeight.w600,
        letterSpacing: -0.1,
        color: primaryText,
      ),
      bodyLarge: baseTextTheme.bodyLarge?.copyWith(
        fontSize: 14,
        fontFeatures: const [FontFeature.tabularFigures()],
        letterSpacing: 0,
        fontWeight: FontWeight.w400,
        color: secondaryText,
      ),
      bodyMedium: baseTextTheme.bodyMedium?.copyWith(
        fontSize: 14,
        fontFeatures: const [FontFeature.tabularFigures()],
        fontWeight: FontWeight.w400,
        color: secondaryText,
      ),
      bodySmall: baseTextTheme.bodySmall?.copyWith(
        fontSize: 12,
        fontFeatures: const [FontFeature.tabularFigures()],
        fontWeight: FontWeight.w500,
        color: metaText,
      ),
      labelLarge: baseTextTheme.labelLarge?.copyWith(
        fontSize: 14,
        fontFeatures: const [FontFeature.tabularFigures()],
        fontWeight: FontWeight.w600,
        color: primaryText,
      ),
      labelSmall: baseTextTheme.labelSmall?.copyWith(
        fontSize: 12,
        fontFeatures: const [FontFeature.tabularFigures()],
        fontWeight: FontWeight.w600,
        letterSpacing: 0.4,
        color: scheme.primary,
      ),
    );

    final statusColors = StatusColors.fromColorScheme(scheme);
    final scaffoldBg = scheme.surface;

    return ThemeData(
      useMaterial3: true,
      brightness: scheme.brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor: scaffoldBg,
      textTheme: textTheme,
      appBarTheme: AppBarTheme(
        backgroundColor: scaffoldBg,
        elevation: 0,
        scrolledUnderElevation: 0,
        foregroundColor: scheme.onSurface,
      ),
      cardTheme: CardThemeData(
        color: isDark ? scheme.surfaceContainerLow : scheme.surfaceContainerLowest,
        elevation: 0,
        shape: const RoundedRectangleBorder(
          borderRadius: AppRadii.cardBorder,
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          shape: const StadiumBorder(),
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
          textStyle: GoogleFonts.plusJakartaSans(
            fontWeight: FontWeight.w600,
            fontSize: 14,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          shape: const StadiumBorder(),
          side: BorderSide(color: scheme.outlineVariant),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: scheme.inverseSurface,
        contentTextStyle: GoogleFonts.plusJakartaSans(
          color: scheme.onInverseSurface,
          fontSize: 13.5,
          fontWeight: FontWeight.w500,
        ),
        shape: const RoundedRectangleBorder(
          borderRadius: AppRadii.innerBorder,
        ),
      ),
      dividerColor: scheme.outlineVariant.withValues(alpha: isDark ? 0.32 : 0.42),
      dividerTheme: DividerThemeData(
        color: scheme.outlineVariant.withValues(alpha: isDark ? 0.32 : 0.42),
        thickness: 1,
        space: 1,
      ),
      switchTheme: SwitchThemeData(
        thumbIcon: WidgetStateProperty.resolveWith<Icon?>((states) {
          if (states.contains(WidgetState.selected)) {
            return Icon(Icons.check_rounded, size: 14, color: scheme.primary);
          }
          return null;
        }),
        thumbColor: WidgetStateProperty.resolveWith<Color?>((states) {
          if (states.contains(WidgetState.selected)) return scheme.onPrimary;
          return scheme.outline;
        }),
        trackColor: WidgetStateProperty.resolveWith<Color?>((states) {
          if (states.contains(WidgetState.selected)) return scheme.primary;
          return scheme.surfaceContainerHighest;
        }),
        trackOutlineColor: WidgetStateProperty.resolveWith<Color?>((states) {
          if (states.contains(WidgetState.selected)) return Colors.transparent;
          return scheme.outline;
        }),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: scheme.primary,
        linearTrackColor: scheme.secondaryContainer,
        circularTrackColor: scheme.secondaryContainer,
        borderRadius: AppRadii.pillBorder,
        trackGap: 4.0,
        stopIndicatorColor: scheme.primary,
        stopIndicatorRadius: 2.0,
        strokeCap: StrokeCap.round,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: scheme.surfaceContainerHigh,
        shape: const RoundedRectangleBorder(borderRadius: AppRadii.heroBorder),
        elevation: 0,
      ),
      datePickerTheme: DatePickerThemeData(
        backgroundColor: scheme.surfaceContainerHigh,
        headerBackgroundColor: scheme.surfaceContainerHigh,
        shape: const RoundedRectangleBorder(borderRadius: AppRadii.heroBorder),
      ),
      chipTheme: ChipThemeData(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        side: BorderSide(color: scheme.outlineVariant),
      ),
      extensions: <ThemeExtension<dynamic>>[
        statusColors,
      ],
    );
  }
}

extension AppTypography on BuildContext {
  ThemeData get themeData => Theme.of(this);
  ColorScheme get colors => themeData.colorScheme;
  bool get isDark => themeData.brightness == Brightness.dark;

  // Elevated physical card depth matching vitap-mate (soft shadow in light, hairline border in dark)
  List<BoxShadow> get cardShadow => isDark
      ? const <BoxShadow>[]
      : <BoxShadow>[
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.045),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ];

  BoxBorder get cardBorder => Border.all(
        color: colors.outlineVariant.withValues(alpha: isDark ? 0.65 : 0.28),
        width: isDark ? 0.9 : 0.6,
      );

  // Neutral crisp surface hierarchy matching vitap-mate
  Color get canvasColor => colors.surface;
  Color get surfaceColor =>
      isDark ? colors.surfaceContainerLow : colors.surfaceContainerLowest;
  Color get surfaceElevatedColor =>
      isDark ? colors.surfaceContainer : colors.surfaceContainerLow;
  Color get surfaceWellColor =>
      isDark ? colors.surfaceContainerHigh : colors.surfaceContainer;

  // High-contrast M3 Text & Icon Tokens
  Color get textPrimaryColor => colors.onSurface;
  Color get textSecondaryColor => colors.onSurfaceVariant;
  Color get textMetaColor => colors.onSurfaceVariant.withValues(alpha: 0.80);
  Color get iconGrayColor => colors.onSurfaceVariant;
  Color get hairlineColor =>
      colors.outlineVariant.withValues(alpha: isDark ? 0.35 : 0.45);

  // Material You Accent Tokens
  Color get accentColor => colors.primary;
  Color get accentContainerColor => colors.primaryContainer;
  Color get onAccentContainerColor => colors.onPrimaryContainer;
  Color get secondaryAccentColor => colors.tertiary;
  Color get secondaryAccentContainerColor => colors.tertiaryContainer;

  // Retained for FloatingCapsuleNav (liquid glass dock)
  Color get glassFillColor => isDark
      ? colors.surfaceContainerHigh.withValues(alpha: 0.62)
      : colors.surfaceContainerLowest.withValues(alpha: 0.78);

  Color get glassTintedFillColor => isDark
      ? Color.alphaBlend(
          colors.primaryContainer.withValues(alpha: 0.16),
          colors.surfaceContainerHigh.withValues(alpha: 0.66),
        )
      : Color.alphaBlend(
          colors.primaryContainer.withValues(alpha: 0.22),
          colors.surfaceContainerLowest.withValues(alpha: 0.80),
        );

  Color get glassSpecularTop => isDark
      ? Colors.white.withValues(alpha: 0.22)
      : Colors.white.withValues(alpha: 0.90);

  Color get glassSpecularBottom => isDark
      ? colors.primary.withValues(alpha: 0.14)
      : colors.outlineVariant.withValues(alpha: 0.35);

  Color get glassShadowColor => isDark
      ? Colors.black.withValues(alpha: 0.36)
      : colors.primary.withValues(alpha: 0.08);

  String? get _pixelFontFamily => GoogleFonts.plusJakartaSans().fontFamily;

  /// Key numbers: 40 bold, tabular figures
  TextStyle get keyNumber => TextStyle(
        fontFamily: _pixelFontFamily,
        fontSize: 40,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.9,
        color: textPrimaryColor,
        fontFeatures: const [FontFeature.tabularFigures()],
      );

  /// Page title: 28 bold Pixel display heading
  TextStyle get pageTitle => TextStyle(
        fontFamily: _pixelFontFamily,
        fontSize: 28,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.45,
        color: textPrimaryColor,
        fontFeatures: const [FontFeature.tabularFigures()],
      );

  /// Row title: 16.5 semibold
  TextStyle get rowTitle => TextStyle(
        fontFamily: _pixelFontFamily,
        fontSize: 16.5,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.1,
        color: textPrimaryColor,
        fontFeatures: const [FontFeature.tabularFigures()],
      );

  /// Secondary text: 14 regular
  TextStyle get secondary => TextStyle(
        fontFamily: _pixelFontFamily,
        fontSize: 14,
        fontWeight: FontWeight.w400,
        color: textSecondaryColor,
        fontFeatures: const [FontFeature.tabularFigures()],
      );

  /// Meta text: 12 medium
  TextStyle get meta => TextStyle(
        fontFamily: _pixelFontFamily,
        fontSize: 12,
        fontWeight: FontWeight.w500,
        color: textMetaColor,
        fontFeatures: const [FontFeature.tabularFigures()],
      );

  /// Pixel Material You section header
  TextStyle get eyebrow => TextStyle(
        fontFamily: _pixelFontFamily,
        fontSize: 12,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.4,
        color: colors.primary,
      );

  TextStyle get hugeStat => keyNumber;
}
