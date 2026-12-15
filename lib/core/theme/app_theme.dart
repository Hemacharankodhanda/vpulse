import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import '../semantic_colors.dart';
import 'app_shape.dart';
import 'radii.dart';
import 'status_colors.dart';
import 'theme_provider.dart';

/// Single Material 3 / Pixel theme definition for VIT-AP Pulse.
abstract final class AppTheme {
  static const Color seedGreen = Color(0xFF22C55E);

  static ColorScheme _resolveColorScheme({
    required Brightness brightness,
    ColorScheme? dynamicScheme,
    Color? dynamicSeed,
    AppSeedPalette palette = AppSeedPalette.dynamic,
  }) {
    if (palette == AppSeedPalette.dynamic && dynamicScheme != null) {
      return dynamicScheme;
    }
    final seed = (palette == AppSeedPalette.dynamic && dynamicSeed != null)
        ? dynamicSeed
        : (palette == AppSeedPalette.dynamic ? seedGreen : palette.seedColor);
    return ColorScheme.fromSeed(
      seedColor: seed,
      brightness: brightness,
      dynamicSchemeVariant: DynamicSchemeVariant.tonalSpot,
    );
  }

  static ThemeData buildDarkTheme({
    ColorScheme? dynamicScheme,
    Color? dynamicSeed,
    AppSeedPalette palette = AppSeedPalette.dynamic,
  }) {
    final scheme = _resolveColorScheme(
      brightness: Brightness.dark,
      dynamicScheme: dynamicScheme,
      dynamicSeed: dynamicSeed,
      palette: palette,
    );
    return fromColorScheme(scheme);
  }

  static ThemeData buildLightTheme({
    ColorScheme? dynamicScheme,
    Color? dynamicSeed,
    AppSeedPalette palette = AppSeedPalette.dynamic,
  }) {
    final scheme = _resolveColorScheme(
      brightness: Brightness.light,
      dynamicScheme: dynamicScheme,
      dynamicSeed: dynamicSeed,
      palette: palette,
    );
    return fromColorScheme(scheme);
  }

  static ThemeData get darkTheme => buildDarkTheme();
  static ThemeData get lightTheme => buildLightTheme();

  static ThemeData fromColorScheme(ColorScheme scheme) {
    final isDark = scheme.brightness == Brightness.dark;
    final baseTheme = isDark ? ThemeData.dark() : ThemeData.light();
    final baseTextTheme = GoogleFonts.robotoFlexTextTheme(baseTheme.textTheme);

    final primaryText = scheme.onSurface;
    final secondaryText = scheme.onSurfaceVariant;

    final textTheme = baseTextTheme.copyWith(
      displayLarge: baseTextTheme.displayLarge?.copyWith(
        fontSize: 40,
        height: 1.08,
        fontFeatures: const [FontFeature.tabularFigures()],
        letterSpacing: -0.8,
        fontWeight: FontWeight.w500,
        color: primaryText,
      ),
      displayMedium: baseTextTheme.displayMedium?.copyWith(
        fontSize: 36,
        fontFeatures: const [FontFeature.tabularFigures()],
        letterSpacing: -0.6,
        fontWeight: FontWeight.w500,
        color: primaryText,
      ),
      displaySmall: baseTextTheme.displaySmall?.copyWith(
        fontSize: 32,
        height: 1.15,
        fontFeatures: const [FontFeature.tabularFigures()],
        letterSpacing: -0.4,
        fontWeight: FontWeight.w500,
        color: primaryText,
      ),
      headlineLarge: baseTextTheme.headlineLarge?.copyWith(
        fontSize: 30,
        height: 1.16,
        fontFeatures: const [FontFeature.tabularFigures()],
        fontWeight: FontWeight.w500,
        letterSpacing: -0.4,
        color: primaryText,
      ),
      headlineMedium: baseTextTheme.headlineMedium?.copyWith(
        fontSize: 26,
        fontFeatures: const [FontFeature.tabularFigures()],
        fontWeight: FontWeight.w500,
        letterSpacing: -0.3,
        color: primaryText,
      ),
      titleLarge: baseTextTheme.titleLarge?.copyWith(
        fontSize: 21,
        fontFeatures: const [FontFeature.tabularFigures()],
        fontWeight: FontWeight.w500,
        letterSpacing: -0.2,
        color: primaryText,
      ),
      titleMedium: baseTextTheme.titleMedium?.copyWith(
        fontSize: 16,
        fontFeatures: const [FontFeature.tabularFigures()],
        fontWeight: FontWeight.w500,
        letterSpacing: -0.1,
        color: primaryText,
      ),
      titleSmall: baseTextTheme.titleSmall?.copyWith(
        fontSize: 14,
        fontFeatures: const [FontFeature.tabularFigures()],
        fontWeight: FontWeight.w500,
        color: primaryText,
      ),
      bodyLarge: baseTextTheme.bodyLarge?.copyWith(
        fontSize: 15,
        fontFeatures: const [FontFeature.tabularFigures()],
        fontWeight: FontWeight.w400,
        color: primaryText,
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
        fontWeight: FontWeight.w400,
        color: secondaryText,
      ),
      labelLarge: baseTextTheme.labelLarge?.copyWith(
        fontSize: 14,
        fontFeatures: const [FontFeature.tabularFigures()],
        fontWeight: FontWeight.w500,
        color: primaryText,
      ),
      labelMedium: baseTextTheme.labelMedium?.copyWith(
        fontSize: 11.5,
        fontFeatures: const [FontFeature.tabularFigures()],
        fontWeight: FontWeight.w600,
        letterSpacing: 1.2,
        color: secondaryText,
      ),
      labelSmall: baseTextTheme.labelSmall?.copyWith(
        fontSize: 11,
        fontFeatures: const [FontFeature.tabularFigures()],
        fontWeight: FontWeight.w600,
        letterSpacing: 0.6,
        color: scheme.primary,
      ),
    );

    final statusColors = StatusColors.fromColorScheme(scheme);
    final semanticColors = SemanticColors.fromColorScheme(scheme);
    final scaffoldBg = isDark ? scheme.surface : scheme.surfaceContainerLowest;
    final cardBg = isDark ? scheme.surfaceContainer : scheme.surfaceContainerLowest;

    return ThemeData(
      useMaterial3: true,
      brightness: scheme.brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor: scaffoldBg,
      textTheme: textTheme,
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: PredictiveBackPageTransitionsBuilder(),
        },
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: scaffoldBg,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        foregroundColor: scheme.onSurface,
        titleTextStyle: textTheme.titleLarge,
        systemOverlayStyle: (isDark
                ? SystemUiOverlayStyle.light
                : SystemUiOverlayStyle.dark)
            .copyWith(
          statusBarColor: Colors.transparent,
          systemNavigationBarColor: Colors.transparent,
        ),
      ),
      cardTheme: CardThemeData(
        color: cardBg,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: AppShape.card(),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: isDark ? scheme.surfaceContainer : scheme.surfaceContainerLow,
        indicatorColor: scheme.secondaryContainer,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        height: 76,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        iconTheme: WidgetStateProperty.resolveWith<IconThemeData>((states) {
          if (states.contains(WidgetState.selected)) {
            return IconThemeData(color: scheme.onSecondaryContainer, size: 22);
          }
          return IconThemeData(color: scheme.onSurfaceVariant, size: 22);
        }),
        labelTextStyle: WidgetStateProperty.resolveWith<TextStyle>((states) {
          final isSelected = states.contains(WidgetState.selected);
          return GoogleFonts.outfit(
            fontSize: 12,
            fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
            color: isSelected ? scheme.onSurface : scheme.onSurfaceVariant,
          );
        }),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          shape: const WidgetStatePropertyAll<OutlinedBorder>(StadiumBorder()),
          backgroundColor: WidgetStateProperty.resolveWith<Color?>((states) {
            if (states.contains(WidgetState.selected)) {
              return scheme.secondaryContainer;
            }
            return scheme.surfaceContainer;
          }),
          foregroundColor: WidgetStateProperty.resolveWith<Color?>((states) {
            if (states.contains(WidgetState.selected)) {
              return scheme.onSecondaryContainer;
            }
            return scheme.onSurfaceVariant;
          }),
          side: WidgetStatePropertyAll<BorderSide>(
            BorderSide(color: scheme.outlineVariant.withValues(alpha: 0.6)),
          ),
          textStyle: WidgetStatePropertyAll<TextStyle>(
            GoogleFonts.outfit(fontSize: 13.5, fontWeight: FontWeight.w500),
          ),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          shape: const StadiumBorder(),
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
          textStyle: GoogleFonts.outfit(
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
          textStyle: GoogleFonts.outfit(
            fontWeight: FontWeight.w500,
            fontSize: 14,
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          shape: const StadiumBorder(),
          textStyle: GoogleFonts.outfit(
            fontWeight: FontWeight.w500,
            fontSize: 14,
          ),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: scheme.inverseSurface,
        contentTextStyle: GoogleFonts.outfit(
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
        shape: const StadiumBorder(),
        side: BorderSide.none,
        backgroundColor: scheme.surfaceContainerHighest,
        labelStyle: textTheme.labelMedium,
      ),
      extensions: <ThemeExtension<dynamic>>[
        statusColors,
        semanticColors,
      ],
    );
  }
}

extension AppTypography on BuildContext {
  ThemeData get themeData => Theme.of(this);
  ColorScheme get colors => themeData.colorScheme;
  bool get isDark => themeData.brightness == Brightness.dark;

  /// Surface layering instead of shadows/borders.
  List<BoxShadow> get cardShadow => const <BoxShadow>[];

  BoxBorder? get cardBorder => null;

  // Material 3 Surface Hierarchy
  Color get canvasColor => isDark ? colors.surface : colors.surfaceContainerLowest;
  Color get surfaceColor =>
      isDark ? colors.surfaceContainer : colors.surfaceContainerLowest;
  Color get surfaceElevatedColor => colors.surfaceContainerHigh;
  Color get surfaceWellColor =>
      isDark ? colors.surfaceContainerHigh : colors.surfaceContainer;

  // M3 Text & Icon Tokens
  Color get textPrimaryColor => colors.onSurface;
  Color get textSecondaryColor => colors.onSurfaceVariant;
  Color get textMetaColor => colors.onSurfaceVariant;
  Color get iconGrayColor => colors.onSurfaceVariant;
  Color get hairlineColor =>
      colors.outlineVariant.withValues(alpha: isDark ? 0.35 : 0.45);

  // Material You Accent Tokens
  Color get accentColor => colors.primary;
  Color get accentContainerColor => colors.primaryContainer;
  Color get onAccentContainerColor => colors.onPrimaryContainer;
  Color get secondaryAccentColor => colors.tertiary;
  Color get secondaryAccentContainerColor => colors.tertiaryContainer;

  // Retained for modal/sheet glass compatibility using ColorScheme roles only
  Color get glassFillColor => isDark
      ? colors.surfaceContainerHigh.withValues(alpha: 0.72)
      : colors.surfaceContainerLowest.withValues(alpha: 0.85);

  Color get glassTintedFillColor => isDark
      ? Color.alphaBlend(
          colors.primaryContainer.withValues(alpha: 0.16),
          colors.surfaceContainerHigh.withValues(alpha: 0.72),
        )
      : Color.alphaBlend(
          colors.primaryContainer.withValues(alpha: 0.22),
          colors.surfaceContainerLowest.withValues(alpha: 0.85),
        );

  Color get glassSpecularTop =>
      colors.outlineVariant.withValues(alpha: isDark ? 0.35 : 0.55);

  Color get glassSpecularBottom =>
      colors.primary.withValues(alpha: isDark ? 0.16 : 0.24);

  Color get glassShadowColor =>
      colors.scrim.withValues(alpha: isDark ? 0.32 : 0.08);

  String? get _fontFamily => themeData.textTheme.bodyMedium?.fontFamily ??
      GoogleFonts.outfit().fontFamily;

  /// Key numbers: 40 medium, tabular figures
  TextStyle get keyNumber => (themeData.textTheme.displayLarge ??
          TextStyle(
            fontFamily: _fontFamily,
            fontSize: 40,
            fontWeight: FontWeight.w500,
            letterSpacing: -0.8,
            fontFeatures: const [FontFeature.tabularFigures()],
          ))
      .copyWith(color: textPrimaryColor);

  /// Screen title: displaySmall / headlineLarge, weight 500
  TextStyle get pageTitle => (themeData.textTheme.headlineLarge ??
          TextStyle(
            fontFamily: _fontFamily,
            fontSize: 30,
            fontWeight: FontWeight.w500,
            letterSpacing: -0.4,
            fontFeatures: const [FontFeature.tabularFigures()],
          ))
      .copyWith(color: textPrimaryColor);

  /// Card title: titleMedium (w500)
  TextStyle get rowTitle => (themeData.textTheme.titleMedium ??
          TextStyle(
            fontFamily: _fontFamily,
            fontSize: 16,
            fontWeight: FontWeight.w500,
            letterSpacing: -0.1,
            fontFeatures: const [FontFeature.tabularFigures()],
          ))
      .copyWith(color: textPrimaryColor);

  /// Secondary text: bodyMedium (14 regular)
  TextStyle get secondary => (themeData.textTheme.bodyMedium ??
          TextStyle(
            fontFamily: _fontFamily,
            fontSize: 14,
            fontWeight: FontWeight.w400,
            fontFeatures: const [FontFeature.tabularFigures()],
          ))
      .copyWith(color: textSecondaryColor);

  /// Meta text: bodySmall in onSurfaceVariant
  TextStyle get meta => (themeData.textTheme.bodySmall ??
          TextStyle(
            fontFamily: _fontFamily,
            fontSize: 12,
            fontWeight: FontWeight.w400,
            fontFeatures: const [FontFeature.tabularFigures()],
          ))
      .copyWith(color: colors.onSurfaceVariant);

  /// Overline label: labelMedium, letterSpacing 1.2
  TextStyle get eyebrow => (themeData.textTheme.labelMedium ??
          TextStyle(
            fontFamily: _fontFamily,
            fontSize: 11.5,
            fontWeight: FontWeight.w600,
            letterSpacing: 1.2,
          ))
      .copyWith(color: colors.onSurfaceVariant);

  TextStyle get hugeStat => keyNumber;
}
