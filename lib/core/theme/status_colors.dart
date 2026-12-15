import 'package:flutter/material.dart';
import 'package:material_color_utilities/material_color_utilities.dart';

@immutable
class StatusColors extends ThemeExtension<StatusColors> {
  final Color healthy;
  final Color healthyContainer;
  final Color onHealthyContainer;

  final Color warning;
  final Color warningContainer;
  final Color onWarningContainer;

  final Color destructive;
  final Color destructiveContainer;
  final Color onDestructiveContainer;

  final Color info;
  final Color infoContainer;
  final Color onInfoContainer;

  final Color accent;
  final Color accentContainer;
  final Color onAccentContainer;

  const StatusColors({
    required this.healthy,
    required this.healthyContainer,
    required this.onHealthyContainer,
    required this.warning,
    required this.warningContainer,
    required this.onWarningContainer,
    required this.destructive,
    required this.destructiveContainer,
    required this.onDestructiveContainer,
    required this.info,
    required this.infoContainer,
    required this.onInfoContainer,
    required this.accent,
    required this.accentContainer,
    required this.onAccentContainer,
  });

  static const Color _fallbackSeedGreen = Color(0xFF22C55E);

  static final StatusColors dark = StatusColors.fromColorScheme(
    ColorScheme.fromSeed(
      seedColor: _fallbackSeedGreen,
      brightness: Brightness.dark,
    ),
  );

  static final StatusColors light = StatusColors.fromColorScheme(
    ColorScheme.fromSeed(
      seedColor: _fallbackSeedGreen,
      brightness: Brightness.light,
    ),
  );

  /// Derives all semantic status tones directly from the active [ColorScheme].
  factory StatusColors.fromColorScheme(ColorScheme scheme) {
    return StatusColors(
      healthy: scheme.primary,
      healthyContainer: scheme.primaryContainer,
      onHealthyContainer: scheme.onPrimaryContainer,
      warning: scheme.tertiary,
      warningContainer: scheme.tertiaryContainer,
      onWarningContainer: scheme.onTertiaryContainer,
      destructive: scheme.error,
      destructiveContainer: scheme.errorContainer,
      onDestructiveContainer: scheme.onErrorContainer,
      info: scheme.secondary,
      infoContainer: scheme.secondaryContainer,
      onInfoContainer: scheme.onSecondaryContainer,
      accent: scheme.primary,
      accentContainer: scheme.primaryContainer,
      onAccentContainer: scheme.onPrimaryContainer,
    );
  }

  @override
  StatusColors copyWith({
    Color? healthy,
    Color? healthyContainer,
    Color? onHealthyContainer,
    Color? warning,
    Color? warningContainer,
    Color? onWarningContainer,
    Color? destructive,
    Color? destructiveContainer,
    Color? onDestructiveContainer,
    Color? info,
    Color? infoContainer,
    Color? onInfoContainer,
    Color? accent,
    Color? accentContainer,
    Color? onAccentContainer,
  }) {
    return StatusColors(
      healthy: healthy ?? this.healthy,
      healthyContainer: healthyContainer ?? this.healthyContainer,
      onHealthyContainer: onHealthyContainer ?? this.onHealthyContainer,
      warning: warning ?? this.warning,
      warningContainer: warningContainer ?? this.warningContainer,
      onWarningContainer: onWarningContainer ?? this.onWarningContainer,
      destructive: destructive ?? this.destructive,
      destructiveContainer: destructiveContainer ?? this.destructiveContainer,
      onDestructiveContainer:
          onDestructiveContainer ?? this.onDestructiveContainer,
      info: info ?? this.info,
      infoContainer: infoContainer ?? this.infoContainer,
      onInfoContainer: onInfoContainer ?? this.onInfoContainer,
      accent: accent ?? this.accent,
      accentContainer: accentContainer ?? this.accentContainer,
      onAccentContainer: onAccentContainer ?? this.onAccentContainer,
    );
  }

  @override
  StatusColors lerp(ThemeExtension<StatusColors>? other, double t) {
    if (other is! StatusColors) return this;
    return StatusColors(
      healthy: Color.lerp(healthy, other.healthy, t) ?? healthy,
      healthyContainer:
          Color.lerp(healthyContainer, other.healthyContainer, t) ??
              healthyContainer,
      onHealthyContainer:
          Color.lerp(onHealthyContainer, other.onHealthyContainer, t) ??
              onHealthyContainer,
      warning: Color.lerp(warning, other.warning, t) ?? warning,
      warningContainer:
          Color.lerp(warningContainer, other.warningContainer, t) ??
              warningContainer,
      onWarningContainer:
          Color.lerp(onWarningContainer, other.onWarningContainer, t) ??
              onWarningContainer,
      destructive: Color.lerp(destructive, other.destructive, t) ?? destructive,
      destructiveContainer:
          Color.lerp(destructiveContainer, other.destructiveContainer, t) ??
              destructiveContainer,
      onDestructiveContainer:
          Color.lerp(onDestructiveContainer, other.onDestructiveContainer, t) ??
              onDestructiveContainer,
      info: Color.lerp(info, other.info, t) ?? info,
      infoContainer:
          Color.lerp(infoContainer, other.infoContainer, t) ?? infoContainer,
      onInfoContainer:
          Color.lerp(onInfoContainer, other.onInfoContainer, t) ??
              onInfoContainer,
      accent: Color.lerp(accent, other.accent, t) ?? accent,
      accentContainer:
          Color.lerp(accentContainer, other.accentContainer, t) ??
              accentContainer,
      onAccentContainer:
          Color.lerp(onAccentContainer, other.onAccentContainer, t) ??
              onAccentContainer,
    );
  }
}

extension StatusColorsContext on BuildContext {
  StatusColors get statusColors =>
      Theme.of(this).extension<StatusColors>() ??
      StatusColors.fromColorScheme(Theme.of(this).colorScheme);
}

/// Derives consistent per-course tonal colors from the active [ColorScheme]
/// using HCT (Hue, Chroma, Tone) and dynamic-scheme harmonization.
abstract final class CourseColors {
  static Color forCourse(String courseCode, ColorScheme scheme) {
    if (courseCode.isEmpty) return scheme.primary;

    // FNV-1a 32-bit hash for well-distributed hue across similar course codes
    // (e.g. ECE2003 vs ECE2006).
    int hash = 0x811c9dc5;
    for (final unit in courseCode.codeUnits) {
      hash ^= unit;
      hash = (hash * 0x01000193) & 0x7fffffff;
    }
    final hue = (hash % 360).toDouble();
    final isDark = scheme.brightness == Brightness.dark;
    final hct = Hct.from(hue, 44.0, isDark ? 80.0 : 40.0);
    final harmonized = Blend.harmonize(hct.toInt(), scheme.primary.toARGB32());
    return Color(harmonized);
  }
}
