import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../providers/core_providers.dart';

const String kPrefThemeMode = 'app_theme_mode';
const String kPrefSeedPalette = 'app_seed_palette';

enum AppSeedPalette {
  dynamic(
    id: 'dynamic',
    label: 'Wallpaper Dynamic',
    subtitle: 'Adapts to your device wallpaper',
    seedColor: Color(0xFF4F46E5),
  ),
  indigo(
    id: 'indigo',
    label: 'Pulse Indigo',
    subtitle: 'Crisp electric violet-blue',
    seedColor: Color(0xFF5B5CE6),
  ),
  teal(
    id: 'teal',
    label: 'Ocean Teal',
    subtitle: 'Calm seafoam & cyan tones',
    seedColor: Color(0xFF0D9488),
  ),
  emerald(
    id: 'emerald',
    label: 'Sage Mint',
    subtitle: 'Fresh botanical green',
    seedColor: Color(0xFF10B981),
  ),
  violet(
    id: 'violet',
    label: 'Cosmic Violet',
    subtitle: 'Luminous amethyst & plum',
    seedColor: Color(0xFF8B5CF6),
  ),
  coral(
    id: 'coral',
    label: 'Coral Rose',
    subtitle: 'Warm crimson & blush',
    seedColor: Color(0xFFF43F5E),
  ),
  amber(
    id: 'amber',
    label: 'Solar Amber',
    subtitle: 'Golden ochre & warm sand',
    seedColor: Color(0xFFEAB308),
  );

  final String id;
  final String label;
  final String subtitle;
  final Color seedColor;

  const AppSeedPalette({
    required this.id,
    required this.label,
    required this.subtitle,
    required this.seedColor,
  });

  static AppSeedPalette fromId(String? id) {
    return AppSeedPalette.values.firstWhere(
      (p) => p.id == id,
      orElse: () => AppSeedPalette.dynamic,
    );
  }
}

class ThemeModeNotifier extends Notifier<ThemeMode> {
  late SharedPreferences _prefs;

  @override
  ThemeMode build() {
    _prefs = ref.watch(sharedPreferencesProvider);
    final savedMode = _prefs.getString(kPrefThemeMode);
    switch (savedMode) {
      case 'light':
        return ThemeMode.light;
      case 'system':
        return ThemeMode.system;
      case 'dark':
      default:
        return ThemeMode.dark;
    }
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    state = mode;
    final modeString = switch (mode) {
      ThemeMode.light => 'light',
      ThemeMode.system => 'system',
      ThemeMode.dark => 'dark',
    };
    await _prefs.setString(kPrefThemeMode, modeString);
  }
}

class SeedPaletteNotifier extends Notifier<AppSeedPalette> {
  late SharedPreferences _prefs;

  @override
  AppSeedPalette build() {
    _prefs = ref.watch(sharedPreferencesProvider);
    return AppSeedPalette.fromId(_prefs.getString(kPrefSeedPalette));
  }

  Future<void> setPalette(AppSeedPalette palette) async {
    state = palette;
    await _prefs.setString(kPrefSeedPalette, palette.id);
  }
}

final themeModeProvider = NotifierProvider<ThemeModeNotifier, ThemeMode>(
  ThemeModeNotifier.new,
);

final seedPaletteProvider = NotifierProvider<SeedPaletteNotifier, AppSeedPalette>(
  SeedPaletteNotifier.new,
);
