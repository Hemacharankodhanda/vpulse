import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'providers/core_providers.dart';

const String kPrefHapticsEnabled = 'app_haptics_enabled';

/// Centralized haptics service respecting the user's Haptics preference.
abstract final class Haptics {
  static bool enabled = true;

  static Future<void> selectionClick() async {
    if (!enabled) return;
    await HapticFeedback.selectionClick();
  }

  static Future<void> lightImpact() async {
    if (!enabled) return;
    await HapticFeedback.lightImpact();
  }

  static Future<void> mediumImpact() async {
    if (!enabled) return;
    await HapticFeedback.mediumImpact();
  }
}

class HapticsEnabledNotifier extends Notifier<bool> {
  SharedPreferences? _prefs;

  @override
  bool build() {
    try {
      _prefs = ref.watch(sharedPreferencesProvider);
      final saved = _prefs?.getBool(kPrefHapticsEnabled) ?? true;
      Haptics.enabled = saved;
      return saved;
    } catch (_) {
      Haptics.enabled = true;
      return true;
    }
  }

  Future<void> setEnabled(bool value) async {
    state = value;
    Haptics.enabled = value;
    await _prefs?.setBool(kPrefHapticsEnabled, value);
    if (value) {
      await HapticFeedback.selectionClick();
    }
  }
}

final hapticsEnabledProvider =
    NotifierProvider<HapticsEnabledNotifier, bool>(HapticsEnabledNotifier.new);
