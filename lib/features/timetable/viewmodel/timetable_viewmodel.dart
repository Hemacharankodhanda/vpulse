import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../dashboard/viewmodel/dashboard_viewmodel.dart';
import '../model/timetable_class.dart';
import '../service/timetable_calendar_service.dart';

class TimetableState {
  final int selectedDayIndex; // 0..6
  final Map<String, List<TimetableClass>> weeklyClasses;

  const TimetableState({
    required this.selectedDayIndex,
    required this.weeklyClasses,
  });

  static const List<String> dayNames = [
    'Monday',
    'Tuesday',
    'Wednesday',
    'Thursday',
    'Friday',
    'Saturday',
    'Sunday',
  ];

  String get currentDayName => dayNames[selectedDayIndex];

  List<TimetableClass> get currentDayClasses {
    final list = weeklyClasses[currentDayName] ?? [];
    return List<TimetableClass>.from(list)
      ..sort((a, b) => a.startMinutes.compareTo(b.startMinutes));
  }
}

class TimetableNotifier extends Notifier<TimetableState> {
  @override
  TimetableState build() {
    final dashboard = ref.watch(dashboardViewModelProvider);
    final weekly = switch (dashboard) {
      AsyncData(:final value) => value.timetable,
      _ => <String, List<TimetableClass>>{},
    };
    final preservedIndex = stateOrNull?.selectedDayIndex ??
        (DateTime.now().weekday - 1).clamp(0, 6);
    return TimetableState(
      selectedDayIndex: preservedIndex,
      weeklyClasses: weekly,
    );
  }

  void selectDay(int index) {
    if (index >= 0 && index < 7) {
      state = TimetableState(
        selectedDayIndex: index,
        weeklyClasses: state.weeklyClasses,
      );
    }
  }

  void updateWeeklyClasses(Map<String, List<TimetableClass>> classes) {
    state = TimetableState(
      selectedDayIndex: state.selectedDayIndex,
      weeklyClasses: classes,
    );
  }
}

final timetableProvider =
    NotifierProvider<TimetableNotifier, TimetableState>(TimetableNotifier.new);

final timetableCalendarServiceProvider = Provider<TimetableCalendarService>((ref) {
  return TimetableCalendarService();
});
