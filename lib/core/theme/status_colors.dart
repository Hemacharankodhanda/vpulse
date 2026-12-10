import 'package:flutter/material.dart';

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

  static const dark = StatusColors(
    healthy: Color(0xFF34D399),
    healthyContainer: Color(0x2634D399),
    onHealthyContainer: Color(0xFF6EE7B7),
    warning: Color(0xFFFBBF24),
    warningContainer: Color(0x26FBBF24),
    onWarningContainer: Color(0xFFFDE68A),
    destructive: Color(0xFFF87171),
    destructiveContainer: Color(0x26F87171),
    onDestructiveContainer: Color(0xFFFCA5A5),
    info: Color(0xFF93C5FD),
    infoContainer: Color(0x2293C5FD),
    onInfoContainer: Color(0xFFDBEAFE),
    accent: Color(0xFF818CF8),
    accentContainer: Color(0x26818CF8),
    onAccentContainer: Color(0xFFE0E7FF),
  );

  static const light = StatusColors(
    healthy: Color(0xFF16A34A),
    healthyContainer: Color(0x1F16A34A),
    onHealthyContainer: Color(0xFF15803D),
    warning: Color(0xFFD97706),
    warningContainer: Color(0x1FD97706),
    onWarningContainer: Color(0xFFB45309),
    destructive: Color(0xFFDC2626),
    destructiveContainer: Color(0x1FDC2626),
    onDestructiveContainer: Color(0xFFB91C1C),
    info: Color(0xFF2563EB),
    infoContainer: Color(0x1A2563EB),
    onInfoContainer: Color(0xFF1D4ED8),
    accent: Color(0xFF4F46E5),
    accentContainer: Color(0x1F4F46E5),
    onAccentContainer: Color(0xFF3730A3),
  );

  factory StatusColors.fromColorScheme(ColorScheme scheme) {
    final isDark = scheme.brightness == Brightness.dark;
    final base = isDark ? dark : light;
    return base.copyWith(
      info: scheme.secondary,
      infoContainer: scheme.secondaryContainer.withValues(alpha: isDark ? 0.5 : 0.7),
      onInfoContainer: scheme.onSecondaryContainer,
      accent: scheme.primary,
      accentContainer: scheme.primaryContainer.withValues(alpha: isDark ? 0.65 : 0.8),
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
      onDestructiveContainer: onDestructiveContainer ?? this.onDestructiveContainer,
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
      healthyContainer: Color.lerp(healthyContainer, other.healthyContainer, t) ?? healthyContainer,
      onHealthyContainer: Color.lerp(onHealthyContainer, other.onHealthyContainer, t) ?? onHealthyContainer,
      warning: Color.lerp(warning, other.warning, t) ?? warning,
      warningContainer: Color.lerp(warningContainer, other.warningContainer, t) ?? warningContainer,
      onWarningContainer: Color.lerp(onWarningContainer, other.onWarningContainer, t) ?? onWarningContainer,
      destructive: Color.lerp(destructive, other.destructive, t) ?? destructive,
      destructiveContainer: Color.lerp(destructiveContainer, other.destructiveContainer, t) ?? destructiveContainer,
      onDestructiveContainer: Color.lerp(onDestructiveContainer, other.onDestructiveContainer, t) ?? onDestructiveContainer,
      info: Color.lerp(info, other.info, t) ?? info,
      infoContainer: Color.lerp(infoContainer, other.infoContainer, t) ?? infoContainer,
      onInfoContainer: Color.lerp(onInfoContainer, other.onInfoContainer, t) ?? onInfoContainer,
      accent: Color.lerp(accent, other.accent, t) ?? accent,
      accentContainer: Color.lerp(accentContainer, other.accentContainer, t) ?? accentContainer,
      onAccentContainer: Color.lerp(onAccentContainer, other.onAccentContainer, t) ?? onAccentContainer,
    );
  }
}

extension StatusColorsContext on BuildContext {
  StatusColors get statusColors =>
      Theme.of(this).extension<StatusColors>() ?? StatusColors.dark;
}

/// CourseColors: Material You harmonious pastel/tonal course accent tags.
abstract final class CourseColors {
  static const List<Color> palette = [
    Color(0xFF6366F1),
    Color(0xFF14B8A6),
    Color(0xFFF43F5E),
    Color(0xFF8B5CF6),
    Color(0xFF0EA5E9),
    Color(0xFFF59E0B),
    Color(0xFF10B981),
  ];

  static Color forCourse(String courseCode) {
    if (courseCode.isEmpty) return palette.first;
    final hash = courseCode.codeUnits.fold<int>(0, (acc, c) => acc + c);
    return palette[hash % palette.length];
  }
}
