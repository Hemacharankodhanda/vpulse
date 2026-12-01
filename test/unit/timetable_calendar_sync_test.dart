import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vitap_pulse/core/models/semester_info.dart';
import 'package:vitap_pulse/core/models/student_profile.dart';
import 'package:vitap_pulse/core/providers/core_providers.dart';
import 'package:vitap_pulse/features/academics/model/academic_models.dart';
import 'package:vitap_pulse/features/auth/viewmodel/semester_viewmodel.dart';
import 'package:vitap_pulse/features/campus/view/pages/campus_wallet_page.dart';
import 'package:vitap_pulse/features/campus/viewmodel/campus_viewmodel.dart';
import 'package:vitap_pulse/features/dashboard/model/dashboard_data.dart';
import 'package:vitap_pulse/features/dashboard/viewmodel/dashboard_viewmodel.dart';
import 'package:vitap_pulse/features/timetable/model/timetable_class.dart';
import 'package:vitap_pulse/features/timetable/service/timetable_calendar_service.dart';
import 'package:vitap_pulse/features/timetable/view/pages/timetable_schedule_page.dart';
import 'package:vitap_pulse/features/timetable/view/widgets/calendar_sync_sheet.dart';

class _TestSelectedSemesterNotifier extends SelectedSemesterNotifier {
  @override
  SemesterInfo? build() {
    return const SemesterInfo(
      id: 'AP2024254',
      name: 'Winter Semester 2024-25',
    );
  }
}

class _TestDashboardNotifier extends DashboardViewModel {
  final DashboardData mockData;
  _TestDashboardNotifier(this.mockData);

  @override
  AsyncValue<DashboardData> build() {
    return AsyncValue.data(mockData);
  }

  @override
  Future<void> refresh() async {}
}

class _TestCampusViewModel extends CampusViewModel {
  final CampusHubData _data;
  _TestCampusViewModel(this._data);

  @override
  AsyncValue<CampusHubData>? build() {
    return AsyncValue.data(_data);
  }

  @override
  Future<void> loadCampusData() async {}

  @override
  Future<void> refresh() async {}
}

void main() {
  group('TimetableCalendarService Unit Tests', () {
    test('dayNameToWeekday maps all 7 days correctly and handles case-insensitivity', () {
      expect(TimetableCalendarService.dayNameToWeekday('Monday'), equals(DateTime.monday));
      expect(TimetableCalendarService.dayNameToWeekday('monday'), equals(DateTime.monday));
      expect(TimetableCalendarService.dayNameToWeekday('Wednesday'), equals(DateTime.wednesday));
      expect(TimetableCalendarService.dayNameToWeekday('FRIDAY'), equals(DateTime.friday));
      expect(TimetableCalendarService.dayNameToWeekday('Sunday'), equals(DateTime.sunday));
      expect(TimetableCalendarService.dayNameToWeekday('InvalidDay'), isNull);
    });

    test('getFirstOccurrence finds next weekday correctly within range', () {
      final start = DateTime(2026, 12, 1); // Tuesday (weekday 2)
      final end = DateTime(2026, 12, 31);

      // Tuesday itself:
      final tuesday = TimetableCalendarService.getFirstOccurrence(
        targetWeekday: DateTime.tuesday,
        rangeStart: start,
        rangeEnd: end,
        timeStr: '08:30',
      );
      expect(tuesday, isNotNull);
      expect(tuesday!.day, equals(1));
      expect(tuesday.hour, equals(8));
      expect(tuesday.minute, equals(30));

      // Wednesday (next day):
      final wednesday = TimetableCalendarService.getFirstOccurrence(
        targetWeekday: DateTime.wednesday,
        rangeStart: start,
        rangeEnd: end,
        timeStr: '14:00',
      );
      expect(wednesday, isNotNull);
      expect(wednesday!.day, equals(2));
      expect(wednesday.hour, equals(14));
      expect(wednesday.minute, equals(0));

      // Past rangeEnd returns null:
      final outOfRange = TimetableCalendarService.getFirstOccurrence(
        targetWeekday: DateTime.monday,
        rangeStart: DateTime(2026, 12, 30),
        rangeEnd: DateTime(2026, 12, 31),
        timeStr: '09:00',
      );
      expect(outOfRange, isNull);
    });

    test('getClassEndTime computes correct duration', () {
      final start = DateTime(2026, 12, 1, 8, 30);
      final end = TimetableCalendarService.getClassEndTime(start, '09:20');
      expect(end.hour, equals(9));
      expect(end.minute, equals(20));

      // Fallback for invalid or before start
      final fallback = TimetableCalendarService.getClassEndTime(start, '08:00');
      expect(fallback.difference(start).inMinutes, equals(50));
    });

    test('buildIcsString generates valid RFC 5545 iCalendar content', () {
      final service = TimetableCalendarService();
      const mockClass = TimetableClass(
        day: 'Monday',
        startTime: '08:30',
        endTime: '09:20',
        courseName: 'Data Structures and Algorithms',
        slot: 'A1',
        venue: 'CB-G04',
        faculty: 'Dr. John Doe',
        courseCode: 'CSE2001',
        courseType: 'Theory',
      );

      final weekly = <String, List<TimetableClass>>{
        'Monday': [mockClass],
      };

      final start = DateTime(2026, 12, 1);
      final end = DateTime(2026, 12, 31);

      final ics = service.buildIcsString(
        weeklyClasses: weekly,
        rangeStart: start,
        rangeEnd: end,
        addAlarm: true,
      );

      expect(ics, contains('BEGIN:VCALENDAR'));
      expect(ics, contains('VERSION:2.0'));
      expect(ics, contains('BEGIN:VEVENT'));
      expect(ics, contains('SUMMARY:Data Structures and Algorithms (CSE2001)'));
      expect(ics, contains('LOCATION:CB-G04'));
      expect(ics, contains('RRULE:FREQ=WEEKLY'));
      expect(ics, contains('BEGIN:VALARM'));
      expect(ics, contains('TRIGGER:-PT10M'));
      expect(ics, contains('END:VEVENT'));
      expect(ics, contains('END:VCALENDAR'));
    });
  });

  group('Timetable Calendar Sync UI Widget Tests', () {
    const mockMondayClass = TimetableClass(
      day: 'Monday',
      startTime: '09:00',
      endTime: '09:50',
      courseName: 'Operating Systems',
      slot: 'B1',
      venue: 'AB1-201',
      faculty: 'Dr. Jane Smith',
      courseCode: 'CSE3001',
      courseType: 'Theory',
    );

    const mockProfile = StudentProfile(
      applicationNumber: '20240001',
      registrationNumber: '21BCE0001',
      studentName: 'Test Student',
      dob: '01-01-2003',
      gender: 'M',
      bloodGroup: 'O+',
      email: 'test@vitap.ac.in',
    );

    const mockCampusHubData = CampusHubData(
      outings: [],
      biometrics: [],
      pendingFees: [],
      feeReceipts: [],
      assignments: [],
      facultyList: [],
      calendarDays: [],
    );

    const mockDashboardData = DashboardData(
      profile: mockProfile,
      attendance: [],
      timetable: {
        'Monday': [mockMondayClass],
      },
      gradeHistory: GradeHistory(
        cgpa: 9.12,
        creditsRegistered: 90,
        creditsEarned: 84,
        courses: [],
      ),
      marks: [],
      examSchedule: [],
    );

    testWidgets('TimetableSchedulePage does not have calendar sync button', (tester) async {
      await tester.binding.setSurfaceSize(const Size(430, 932));

      SharedPreferences.setMockInitialValues({
        kPrefSelectedSemesterId: 'AP2024254',
        kPrefSelectedSemesterName: 'Winter Semester 2024-25',
      });
      final prefs = await SharedPreferences.getInstance();

      final container = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          selectedSemesterProvider.overrideWith(_TestSelectedSemesterNotifier.new),
          dashboardViewModelProvider.overrideWith(() => _TestDashboardNotifier(mockDashboardData)),
          campusViewModelProvider.overrideWith(() => _TestCampusViewModel(mockCampusHubData)),
        ],
      );

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MaterialApp(
            home: TimetableSchedulePage(),
          ),
        ),
      );

      await tester.pumpAndSettle();

      // Verify the calendar sync button was removed from Timetable header
      expect(find.byIcon(Icons.calendar_month_rounded), findsNothing);
    });

    testWidgets('CampusWalletPage renders Google Calendar Sync card at top of everything in services', (tester) async {
      await tester.binding.setSurfaceSize(const Size(430, 932));

      SharedPreferences.setMockInitialValues({
        kPrefSelectedSemesterId: 'AP2024254',
        kPrefSelectedSemesterName: 'Winter Semester 2024-25',
      });
      final prefs = await SharedPreferences.getInstance();

      final container = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          selectedSemesterProvider.overrideWith(_TestSelectedSemesterNotifier.new),
          dashboardViewModelProvider.overrideWith(() => _TestDashboardNotifier(mockDashboardData)),
          campusViewModelProvider.overrideWith(() => _TestCampusViewModel(mockCampusHubData)),
        ],
      );

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MaterialApp(
            home: CampusWalletPage(),
          ),
        ),
      );

      await tester.pumpAndSettle();

      // Verify the Google Calendar Sync card exists at the top of services
      expect(find.text('Google Calendar Sync'), findsOneWidget);
      expect(find.text('SYNC'), findsOneWidget);
      expect(find.text('Sync daily timetable & classes to your calendar'), findsOneWidget);

      // Tap Google Calendar Sync card
      await tester.tap(find.text('Google Calendar Sync'));
      await tester.pumpAndSettle();

      // Verify bottom sheet opened
      expect(find.byType(CalendarSyncSheet), findsOneWidget);
      expect(find.text('Sync Timetable'), findsOneWidget);
      expect(find.text('TIME PERIOD'), findsOneWidget);
      expect(find.text('This Week'), findsOneWidget);
      expect(find.text('Next 30 Days'), findsOneWidget);
      expect(find.text('Semester'), findsOneWidget);
      expect(find.text('Custom Range...'), findsOneWidget);
      expect(find.text('Google / Device'), findsOneWidget);
      expect(find.text('Export .ics'), findsOneWidget);
      expect(find.text('10-minute class reminder'), findsOneWidget);

      // Tap preset pill 'Next 30 Days'
      await tester.tap(find.text('Next 30 Days'));
      await tester.pumpAndSettle();

      // Tap Export .ics mode card
      await tester.tap(find.text('Export .ics'));
      await tester.pumpAndSettle();

      expect(find.text('Export & Open Calendar'), findsOneWidget);

      // Close bottom sheet
      await tester.tap(find.byIcon(Icons.close_rounded));
      await tester.pumpAndSettle();

      expect(find.byType(CalendarSyncSheet), findsNothing);
    });
  });
}
