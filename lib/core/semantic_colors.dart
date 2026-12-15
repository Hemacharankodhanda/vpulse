import 'package:dynamic_color/dynamic_color.dart';
import 'package:flutter/material.dart';

/// Material 3 semantic status colors harmonized with the active [ColorScheme.primary].
///
/// Use [SemanticColors] for attendance standing (`safe`, `caution`, `danger`),
/// "Present"/"Absent" markers, and status progress bars so `colorScheme.primary`
/// remains reserved for brand and selection states.
@immutable
class SemanticColors extends ThemeExtension<SemanticColors> {
  final Color safe;
  final Color safeContainer;
  final Color onSafeContainer;

  final Color caution;
  final Color cautionContainer;
  final Color onCautionContainer;

  final Color danger;
  final Color dangerContainer;
  final Color onDangerContainer;

  const SemanticColors({
    required this.safe,
    required this.safeContainer,
    required this.onSafeContainer,
    required this.caution,
    required this.cautionContainer,
    required this.onCautionContainer,
    required this.danger,
    required this.dangerContainer,
    required this.onDangerContainer,
  });

  static const Color _safeHue = Color(0xFF2E7D32);
  static const Color _cautionHue = Color(0xFFED6C02);
  static const Color _dangerHue = Color(0xFFD32F2F);

  factory SemanticColors.fromColorScheme(ColorScheme scheme) {
    final brightness = scheme.brightness;
    final primary = scheme.primary;

    final safeSeed = _safeHue.harmonizeWith(primary);
    final cautionSeed = _cautionHue.harmonizeWith(primary);
    final dangerSeed = _dangerHue.harmonizeWith(primary);

    final safeScheme = ColorScheme.fromSeed(
      seedColor: safeSeed,
      brightness: brightness,
      dynamicSchemeVariant: DynamicSchemeVariant.fidelity,
    );
    final cautionScheme = ColorScheme.fromSeed(
      seedColor: cautionSeed,
      brightness: brightness,
      dynamicSchemeVariant: DynamicSchemeVariant.fidelity,
    );
    final dangerScheme = ColorScheme.fromSeed(
      seedColor: dangerSeed,
      brightness: brightness,
      dynamicSchemeVariant: DynamicSchemeVariant.fidelity,
    );

    return SemanticColors(
      safe: safeScheme.primary,
      safeContainer: safeScheme.primaryContainer,
      onSafeContainer: safeScheme.onPrimaryContainer,
      caution: cautionScheme.primary,
      cautionContainer: cautionScheme.primaryContainer,
      onCautionContainer: cautionScheme.onPrimaryContainer,
      danger: dangerScheme.primary,
      dangerContainer: dangerScheme.primaryContainer,
      onDangerContainer: dangerScheme.onPrimaryContainer,
    );
  }

  /// Resolves the semantic color triple for an attendance percentage against
  /// [threshold] (default 75%).
  ///
  /// - `safe`: `percentage >= threshold + 3.0`
  /// - `caution`: `percentage >= threshold` and within 3% (`< threshold + 3.0`),
  ///   or `percentage >= threshold - 3.0`? Wait: within ~3% of threshold above
  ///   or at limit (`>= threshold && < threshold + 3.0`)
  /// - `danger`: below `threshold`
  ({Color color, Color container, Color onContainer}) forAttendance(
    double percentage, {
    double threshold = 75.0,
    double cautionBuffer = 3.0,
  }) {
    if (percentage < threshold) {
      return (
        color: danger,
        container: dangerContainer,
        onContainer: onDangerContainer,
      );
    }
    if (percentage < threshold + cautionBuffer) {
      return (
        color: caution,
        container: cautionContainer,
        onContainer: onCautionContainer,
      );
    }
    return (
      color: safe,
      container: safeContainer,
      onContainer: onSafeContainer,
    );
  }

  @override
  SemanticColors copyWith({
    Color? safe,
    Color? safeContainer,
    Color? onSafeContainer,
    Color? caution,
    Color? cautionContainer,
    Color? onCautionContainer,
    Color? danger,
    Color? dangerContainer,
    Color? onDangerContainer,
  }) {
    return SemanticColors(
      safe: safe ?? this.safe,
      safeContainer: safeContainer ?? this.safeContainer,
      onSafeContainer: onSafeContainer ?? this.onSafeContainer,
      caution: caution ?? this.caution,
      cautionContainer: cautionContainer ?? this.cautionContainer,
      onCautionContainer: onCautionContainer ?? this.onCautionContainer,
      danger: danger ?? this.danger,
      dangerContainer: dangerContainer ?? this.dangerContainer,
      onDangerContainer: onDangerContainer ?? this.onDangerContainer,
    );
  }

  @override
  SemanticColors lerp(covariant ThemeExtension<SemanticColors>? other, double t) {
    if (other is! SemanticColors) return this;
    return SemanticColors(
      safe: Color.lerp(safe, other.safe, t)!,
      safeContainer: Color.lerp(safeContainer, other.safeContainer, t)!,
      onSafeContainer: Color.lerp(onSafeContainer, other.onSafeContainer, t)!,
      caution: Color.lerp(caution, other.caution, t)!,
      cautionContainer: Color.lerp(cautionContainer, other.cautionContainer, t)!,
      onCautionContainer:
          Color.lerp(onCautionContainer, other.onCautionContainer, t)!,
      danger: Color.lerp(danger, other.danger, t)!,
      dangerContainer: Color.lerp(dangerContainer, other.dangerContainer, t)!,
      onDangerContainer:
          Color.lerp(onDangerContainer, other.onDangerContainer, t)!,
    );
  }
}

extension SemanticColorsContext on BuildContext {
  SemanticColors get semanticColors {
    final theme = Theme.of(this);
    return theme.extension<SemanticColors>() ??
        SemanticColors.fromColorScheme(theme.colorScheme);
  }
}
