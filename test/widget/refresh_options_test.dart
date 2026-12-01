import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vitap_pulse/core/models/semester_info.dart';
import 'package:vitap_pulse/core/models/student_profile.dart';
import 'package:vitap_pulse/core/providers/core_providers.dart';
import 'package:vitap_pulse/features/academics/model/academic_models.dart';
import 'package:vitap_pulse/features/academics/view/pages/academics_analytics_page.dart';
import 'package:vitap_pulse/features/attendance/model/attendance_item.dart';
import 'package:vitap_pulse/features/attendance/view/pages/attendance_matrix_page.dart';
import 'package:vitap_pulse/features/attendance/viewmodel/attendance_viewmodel.dart';
import 'package:vitap_pulse/features/auth/view/pages/semester_selection_page.dart';
import 'package:vitap_pulse/features/auth/viewmodel/semester_viewmodel.dart';
import 'package:vitap_pulse/features/campus/view/pages/campus_wallet_page.dart';
import 'package:vitap_pulse/features/campus/viewmodel/campus_viewmodel.dart';
import 'package:vitap_pulse/features/dashboard/model/dashboard_data.dart';
import 'package:vitap_pulse/features/dashboard/view/pages/pulse_home_page.dart';
import 'package:vitap_pulse/features/dashboard/viewmodel/dashboard_viewmodel.dart';
import 'package:vitap_pulse/features/profile/view/pages/profile_page.dart';
import 'package:vitap_pulse/features/timetable/view/pages/timetable_schedule_page.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late SharedPreferences prefs;

  setUp(() async {
    SharedPreferences.setMockInitialValues({
      kPrefSelectedSemesterId: 'AP2024254',
      kPrefSelectedSemesterName: 'Winter Semester 2024-25',
    });
    prefs = await SharedPreferences.getInstance();
  });

  const sampleDashboard = DashboardData(
    profile: StudentProfile(
      applicationNumber: '2024001',
      registrationNumber: '24BCE0001',
      studentName: 'Alex Rivera',
      dob: '2004-01-01',
      gender: 'Male',
      bloodGroup: 'O+',
      email: 'alex@vitap.ac.in',
    ),
    gradeHistory: GradeHistory(
      cgpa: 9.15,
      creditsRegistered: 50,
      creditsEarned: 45,
      courses: [],
    ),
    timetable: {},
    attendance: [],
    marks: [],
    examSchedule: [],
  );

  final List<AttendanceItem> sampleAttendance = [
    const AttendanceItem(
      classNumber: '1001',
      courseCode: 'CSE1001',
      courseName: 'Problem Solving and Programming',
      courseType: 'Theory Only',
      courseTypeCode: 'ETH',
      courseSlot: 'A1+TA1',
      faculty: 'Dr. Faculty',
      attendedClasses: 28,
      totalClasses: 32,
      attendancePercentage: 87.5,
      debarStatus: 'Not Debarred',
      courseId: 'CSE1001_ETH',
    ),
  ];

  const sampleCampus = CampusHubData(
    outings: [],
    biometrics: [],
    pendingFees: [],
    feeReceipts: [],
    assignments: [],
    facultyList: [],
    mentor: null,
    calendarDays: [],
  );

  testWidgets('PulseHomePage renders refresh button in header and pull-to-refresh', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          dashboardViewModelProvider.overrideWith(
            () => _MockDashboardNotifier(const AsyncData(sampleDashboard)),
          ),
        ],
        child: MaterialApp(
          home: PulseHomePage(
            onNavigateToAttendance: () {},
            onNavigateToSchedule: () {},
            onNavigateToAcademics: () {},
            onNavigateToCampus: () {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byIcon(Icons.refresh_rounded), findsOneWidget);
    expect(find.byType(RefreshIndicator), findsOneWidget);
  });

  testWidgets('AttendanceMatrixPage renders refresh button in header and pull-to-refresh on categories', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          attendanceViewModelProvider.overrideWith(
            () => _MockAttendanceNotifier(AsyncData(sampleAttendance)),
          ),
        ],
        child: const MaterialApp(
          home: AttendanceMatrixPage(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byIcon(Icons.refresh_rounded), findsOneWidget);
    expect(find.byType(RefreshIndicator), findsWidgets);
  });

  testWidgets('TimetableSchedulePage renders refresh button in header and pull-to-refresh on day view', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          dashboardViewModelProvider.overrideWith(
            () => _MockDashboardNotifier(const AsyncData(sampleDashboard)),
          ),
        ],
        child: const MaterialApp(
          home: TimetableSchedulePage(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byIcon(Icons.refresh_rounded), findsOneWidget);
    expect(find.byType(RefreshIndicator), findsWidgets);
  });

  testWidgets('AcademicsAnalyticsPage renders refresh button and pull-to-refresh', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          dashboardViewModelProvider.overrideWith(
            () => _MockDashboardNotifier(const AsyncData(sampleDashboard)),
          ),
        ],
        child: const MaterialApp(
          home: AcademicsAnalyticsPage(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byIcon(Icons.refresh_rounded), findsOneWidget);
    expect(find.byType(RefreshIndicator), findsWidgets);
  });

  testWidgets('CampusWalletPage renders refresh button in header and pull-to-refresh', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          campusViewModelProvider.overrideWith(
            () => _MockCampusNotifier(const AsyncData(sampleCampus)),
          ),
        ],
        child: const MaterialApp(
          home: CampusWalletPage(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byIcon(Icons.refresh_rounded), findsOneWidget);
    expect(find.byType(RefreshIndicator), findsWidgets);
  });

  testWidgets('ProfilePage renders refresh button and pull-to-refresh', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          dashboardViewModelProvider.overrideWith(
            () => _MockDashboardNotifier(const AsyncData(sampleDashboard)),
          ),
        ],
        child: const MaterialApp(
          home: ProfilePage(data: sampleDashboard),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byIcon(Icons.refresh_rounded), findsOneWidget);
    expect(find.byType(RefreshIndicator), findsOneWidget);
  });

  testWidgets('SemesterSelectionPage renders refresh action button and pull-to-refresh', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          semestersListProvider.overrideWith(
            () => _MockSemestersListNotifier([
              const SemesterInfo(id: 'AP2024254', name: 'Winter Semester 2024-25'),
            ]),
          ),
        ],
        child: const MaterialApp(
          home: SemesterSelectionPage(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byIcon(Icons.refresh_rounded), findsOneWidget);
    expect(find.byType(RefreshIndicator), findsOneWidget);
  });
}

class _MockDashboardNotifier extends DashboardViewModel {
  final AsyncValue<DashboardData> initial;
  _MockDashboardNotifier(this.initial);

  @override
  AsyncValue<DashboardData> build() => initial;

  @override
  Future<void> refresh() async {}
}

class _MockAttendanceNotifier extends AttendanceViewModel {
  final AsyncValue<List<AttendanceItem>> initial;
  _MockAttendanceNotifier(this.initial);

  @override
  AsyncValue<List<AttendanceItem>> build() => initial;

  @override
  Future<void> refresh() async {}
}

class _MockCampusNotifier extends CampusViewModel {
  final AsyncValue<CampusHubData> initial;
  _MockCampusNotifier(this.initial);

  @override
  AsyncValue<CampusHubData>? build() => initial;

  @override
  Future<void> refresh() async {}
}

class _MockSemestersListNotifier extends SemestersListNotifier {
  final List<SemesterInfo> initial;
  _MockSemestersListNotifier(this.initial);

  @override
  Future<List<SemesterInfo>> build() async => initial;

  @override
  Future<void> refresh() async {}
}
