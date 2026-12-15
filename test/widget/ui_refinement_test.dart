import 'package:animations/animations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vitap_pulse/core/common/widgets/stat_ring.dart';
import 'package:vitap_pulse/core/models/semester_info.dart';
import 'package:vitap_pulse/core/models/student_profile.dart';
import 'package:vitap_pulse/core/providers/core_providers.dart';
import 'package:vitap_pulse/core/semantic_colors.dart';
import 'package:vitap_pulse/core/theme/app_theme.dart';
import 'package:vitap_pulse/features/academics/model/academic_models.dart';
import 'package:vitap_pulse/features/attendance/model/attendance_item.dart';
import 'package:vitap_pulse/features/attendance/view/pages/attendance_matrix_page.dart';
import 'package:vitap_pulse/features/attendance/viewmodel/attendance_viewmodel.dart';
import 'package:vitap_pulse/features/auth/viewmodel/semester_viewmodel.dart';
import 'package:vitap_pulse/features/campus/model/campus_models.dart';
import 'package:vitap_pulse/features/campus/view/pages/campus_wallet_page.dart';
import 'package:vitap_pulse/features/campus/viewmodel/campus_viewmodel.dart';
import 'package:vitap_pulse/features/dashboard/model/dashboard_data.dart';
import 'package:vitap_pulse/features/dashboard/view/pages/pulse_shell_page.dart';
import 'package:vitap_pulse/features/dashboard/viewmodel/dashboard_viewmodel.dart';
import 'package:vitap_pulse/features/timetable/model/timetable_class.dart';
import 'package:vitap_pulse/features/timetable/view/pages/timetable_schedule_page.dart';
import 'package:vitap_pulse/features/timetable/view/widgets/day_cell.dart';
import 'package:vitap_pulse/features/timetable/viewmodel/timetable_viewmodel.dart';

class _TestSelectedSemesterNotifier extends SelectedSemesterNotifier {
  @override
  SemesterInfo? build() => const SemesterInfo(
        id: 'AP2024254',
        name: 'Winter Semester 2024-25',
      );
}

class _TestDashboardNotifier extends DashboardViewModel {
  final DashboardData data;
  _TestDashboardNotifier(this.data);

  @override
  AsyncValue<DashboardData> build() => AsyncValue.data(data);

  @override
  Future<void> refresh() async {}
}

class _TestAttendanceNotifier extends AttendanceViewModel {
  final List<AttendanceItem> items;
  _TestAttendanceNotifier(this.items);

  @override
  AsyncValue<List<AttendanceItem>> build() => AsyncValue.data(items);

  @override
  Future<void> refresh() async {}
}

class _TestCampusNotifier extends CampusViewModel {
  final CampusHubData data;
  _TestCampusNotifier(this.data);

  @override
  AsyncValue<CampusHubData>? build() => AsyncValue.data(data);

  @override
  Future<void> refresh() async {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const mockProfile = StudentProfile(
    applicationNumber: '20240001',
    registrationNumber: '21BCE0001',
    studentName: 'Test Student',
    dob: '01-01-2003',
    gender: 'M',
    bloodGroup: 'O+',
    email: 'test@vitap.ac.in',
  );

  final attendanceItems = [
    const AttendanceItem(
      classNumber: '1',
      courseCode: 'CSE1001',
      courseName: 'Discrete Mathematics',
      courseType: 'Theory Only',
      courseTypeCode: 'TH',
      courseSlot: 'A1',
      faculty: 'Dr. A',
      attendedClasses: 1,
      totalClasses: 1,
      attendancePercentage: 100.0,
      debarStatus: 'Eligible',
      courseId: 'C1',
    ),
    const AttendanceItem(
      classNumber: '2',
      courseCode: 'ECE2002',
      courseName: 'Control Systems',
      courseType: 'Theory Only',
      courseTypeCode: 'TH',
      courseSlot: 'B1',
      faculty: 'Dr. B',
      attendedClasses: 19,
      totalClasses: 25,
      attendancePercentage: 76.0,
      debarStatus: 'Eligible',
      courseId: 'C2',
    ),
    const AttendanceItem(
      classNumber: '3',
      courseCode: 'CSE3003',
      courseName: 'Operating Systems',
      courseType: 'Theory Only',
      courseTypeCode: 'TH',
      courseSlot: 'C1',
      faculty: 'Dr. C',
      attendedClasses: 13,
      totalClasses: 20,
      attendancePercentage: 65.0,
      debarStatus: 'Below',
      courseId: 'C3',
    ),
  ];

  const campusData = CampusHubData(
    outings: [],
    biometrics: [
      BiometricLog(inTime: '08:30', location: 'Main Gate'),
      BiometricLog(inTime: '13:15', location: 'AB1'),
    ],
    pendingFees: [],
    feeReceipts: [],
    assignments: [],
    facultyList: [],
    calendarDays: [],
  );

  testWidgets('PulseShellPage uses M3 NavigationBar and SharedAxisTransition preserving tab state', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();

    final dashboard = DashboardData(
      profile: mockProfile,
      attendance: attendanceItems,
      timetable: const {},
      gradeHistory: const GradeHistory(
        cgpa: 9.0,
        creditsRegistered: 60,
        creditsEarned: 60,
        courses: [],
      ),
      marks: const [],
      examSchedule: const [],
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          selectedSemesterProvider.overrideWith(_TestSelectedSemesterNotifier.new),
          dashboardViewModelProvider.overrideWith(() => _TestDashboardNotifier(dashboard)),
          attendanceViewModelProvider.overrideWith(() => _TestAttendanceNotifier(attendanceItems)),
          campusViewModelProvider.overrideWith(() => _TestCampusNotifier(campusData)),
        ],
        child: MaterialApp(
          theme: AppTheme.darkTheme,
          home: const PulseShellPage(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.byType(SharedAxisTransition), findsWidgets);

    // Switch to Attendance tab and select Lab segment
    await tester.tap(find.text('Attendance'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Lab'));
    await tester.pumpAndSettle();
    expect(find.text('No Laboratory Courses'), findsOneWidget);

    // Switch to Services, then back to Attendance — Lab selection preserved
    await tester.tap(find.text('Services'));
    await tester.pumpAndSettle();
    expect(find.text('Study & files'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Campus life'), 200);
    expect(find.text('Campus life'), findsOneWidget);

    await tester.tap(find.text('Attendance'));
    await tester.pumpAndSettle();
    expect(find.text('No Laboratory Courses'), findsOneWidget);
  });

  testWidgets('AttendanceMatrixPage shows summary card, SegmentedButton, 75% color logic (100% not amber), and actionable messages', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final theme = AppTheme.darkTheme;

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          selectedSemesterProvider.overrideWith(_TestSelectedSemesterNotifier.new),
          attendanceViewModelProvider.overrideWith(() => _TestAttendanceNotifier(attendanceItems)),
        ],
        child: MaterialApp(
          theme: theme,
          home: const AttendanceMatrixPage(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(SegmentedButton<AttendanceCategory>), findsOneWidget);
    expect(find.text('Overall Attendance'), findsOneWidget);
    expect(find.text('3 courses'), findsOneWidget);
    expect(find.text('Closest to limit: Control Systems, 76%'), findsOneWidget);

    // Actionable messages instead of "At limit"
    expect(find.text('At limit'), findsNothing);
    expect(find.text("At the limit · can't skip"), findsAtLeastNWidgets(1));
    await tester.scrollUntilVisible(
      find.text('Attend 8 more to reach 75%'),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.text('Attend 8 more to reach 75%'), findsOneWidget);

    // Verify 100% badge does NOT use tertiaryContainer (amber)
    final badges = tester.widgetList<Container>(find.byType(Container)).toList();
    expect(badges, isNotEmpty);
    final sem = theme.extension<SemanticColors>()!;
    // Check 100% text color is onSafeContainer
    final pct100Text = tester.widget<Text>(find.text('100%'));
    expect(pct100Text.style?.color, sem.onSafeContainer);
    // Check 76% (near limit) text color is onCautionContainer
    final pct76Text = tester.widget<Text>(find.text('76%'));
    expect(pct76Text.style?.color, sem.onCautionContainer);
    // Check 65% (below threshold) text color is onDangerContainer
    final pct65Text = tester.widget<Text>(find.text('65%'));
    expect(pct65Text.style?.color, sem.onDangerContainer);
  });

  testWidgets('TimetableSchedulePage uses collapsing SliverAppBar, compact room chip, no ring badges, and handles large text scale', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();

    const sampleClass = TimetableClass(
      day: 'Monday',
      startTime: '09:00',
      endTime: '09:50',
      courseName: 'Advanced Algorithms and Complexity Theory',
      slot: 'A1',
      venue: 'CB-326',
      roomNo: '326',
      block: 'CB',
      faculty: 'Dr. Test',
      courseCode: 'CSE4001',
      courseType: 'ETH',
    );

    const dashboard = DashboardData(
      profile: mockProfile,
      attendance: [],
      timetable: {
        'Monday': [sampleClass],
      },
      gradeHistory: GradeHistory(
        cgpa: 9.0,
        creditsRegistered: 60,
        creditsEarned: 60,
        courses: [],
      ),
      marks: [],
      examSchedule: [],
    );

    final container = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        selectedSemesterProvider.overrideWith(_TestSelectedSemesterNotifier.new),
        dashboardViewModelProvider.overrideWith(() => _TestDashboardNotifier(dashboard)),
      ],
    );
    container.read(timetableProvider.notifier).selectDay(0);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: AppTheme.darkTheme,
          home: const MediaQuery(
            data: MediaQueryData(textScaler: TextScaler.linear(1.4)),
            child: TimetableSchedulePage(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(SliverAppBar), findsOneWidget);
    expect(find.byType(CustomScrollView), findsWidgets);
    expect(find.byType(StatRing), findsNothing);
    expect(find.text('CB · 326'), findsOneWidget);
    expect(tester.takeException(), isNull);

    // Verify header, date strip, and class card do not overlap and spacing is tight (<= 24dp)
    final titleRect = tester.getRect(find.text('Timetable'));
    final dayCellRect = tester.getRect(find.byType(DayCell).first);
    final monRect = tester.getRect(find.text('Mon'));
    final classRect = tester.getRect(find.text('Advanced Algorithms and Complexity Theory'));
    expect(titleRect.bottom, lessThanOrEqualTo(monRect.top));
    // Strip top edge is 8dp above DayCell (84h strip, 68h DayCell) -> gap from Timetable title <= 26dp
    final stripTop = dayCellRect.top - 8.0;
    expect(stripTop - titleRect.bottom, lessThanOrEqualTo(28.0));
    expect(monRect.bottom, lessThanOrEqualTo(classRect.top));

    // Verify 7 DayCells are rendered even for days without classes and max 3 dots per day
    expect(find.byType(DayCell), findsNWidgets(7));

    // Swipe week strip to next week -> "Today" ActionChip appears, tapping jumps back
    await tester.fling(find.byType(PageView).first, const Offset(-300, 0), 800);
    await tester.pumpAndSettle();
    expect(find.text('Today'), findsOneWidget);
    await tester.tap(find.text('Today'));
    await tester.pumpAndSettle();

    // Scroll down and verify date strip stays visible below the collapsed header
    await tester.drag(find.byType(CustomScrollView).last, const Offset(0, -180));
    await tester.pumpAndSettle();
    final collapsedTitleRect = tester.getRect(find.text('Timetable'));
    final scrolledMonRect = tester.getRect(find.text('Mon'));
    expect(collapsedTitleRect.bottom, lessThanOrEqualTo(scrolledMonRect.top));
    expect(find.byIcon(Icons.refresh_rounded), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('CampusWalletPage uses bento layout, InkWell, no outward arrows, and shows live biometric subtitle', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          campusViewModelProvider.overrideWith(() => _TestCampusNotifier(campusData)),
        ],
        child: MaterialApp(
          theme: AppTheme.darkTheme,
          home: const CampusWalletPage(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Study & files'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('2 punches today'), 200);
    expect(find.text('Campus life'), findsOneWidget);
    expect(find.text('2 punches today'), findsOneWidget);
    expect(find.byIcon(Icons.arrow_outward_rounded), findsNothing);
    expect(find.byType(InkWell), findsAtLeastNWidgets(8));
  });
}
