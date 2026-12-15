import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:quick_actions/quick_actions.dart';

class ShellTabNotifier extends Notifier<int> {
  @override
  int build() => 0;

  void select(int index) {
    if (index < 0 || index > 2) return;
    state = index;
  }
}

final shellTabProvider = NotifierProvider<ShellTabNotifier, int>(
  ShellTabNotifier.new,
);

abstract final class QuickActionsService {
  static bool _initialized = false;

  static void init(void Function(int tabIndex) onSelectTab) {
    if (_initialized ||
        kIsWeb ||
        (defaultTargetPlatform != TargetPlatform.android &&
            defaultTargetPlatform != TargetPlatform.iOS)) {
      return;
    }
    _initialized = true;
    try {
      const quickActions = QuickActions();
      quickActions.initialize((shortcutType) {
        if (shortcutType == 'today') {
          onSelectTab(0);
        } else if (shortcutType == 'attendance') {
          onSelectTab(1);
        }
      });
      quickActions.setShortcutItems(const <ShortcutItem>[
        ShortcutItem(
          type: 'today',
          localizedTitle: 'Today',
          icon: 'ic_launcher',
        ),
        ShortcutItem(
          type: 'attendance',
          localizedTitle: 'Attendance',
          icon: 'ic_launcher',
        ),
      ]);
    } catch (_) {
      // Safe no-op in tests or unsupported environments.
    }
  }
}
