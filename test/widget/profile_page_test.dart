import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vitap_pulse/core/models/semester_info.dart';
import 'package:vitap_pulse/core/models/student_profile.dart';
import 'package:vitap_pulse/core/providers/core_providers.dart';
import 'package:vitap_pulse/core/theme/theme_provider.dart';
import 'package:vitap_pulse/features/academics/model/academic_models.dart';
import 'package:vitap_pulse/features/auth/viewmodel/semester_viewmodel.dart';
import 'package:vitap_pulse/features/dashboard/model/dashboard_data.dart';
import 'package:vitap_pulse/features/dashboard/view/pages/pulse_home_page.dart';
import 'package:vitap_pulse/features/dashboard/viewmodel/dashboard_viewmodel.dart';
import 'package:vitap_pulse/features/profile/view/pages/profile_page.dart';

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

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const mockMentor = MentorDetails(
    facultyId: 'EMP1001',
    facultyName: 'Dr. Alan Turing',
    facultyDesignation: 'Professor',
    school: 'SCOPE',
    cabin: 'AB2-410',
    facultyDepartment: 'Computer Science',
    facultyEmail: 'alan.turing@vitap.ac.in',
    facultyIntercom: '4101',
    facultyMobileNumber: '9876543210',
  );

  const mockProfile = StudentProfile(
    applicationNumber: '20240099',
    registrationNumber: '21BCE1234',
    studentName: 'Hema Charan',
    dob: '15-08-2003',
    gender: 'Male',
    bloodGroup: 'B+',
    email: 'hema.charan@vitap.ac.in',
    mentorDetails: mockMentor,
  );

  const mockDashboard = DashboardData(
    profile: mockProfile,
    attendance: [],
    timetable: {},
    gradeHistory: GradeHistory(
      cgpa: 9.25,
      creditsRegistered: 120,
      creditsEarned: 110,
      courses: [],
    ),
    marks: [],
    examSchedule: [],
  );

  testWidgets('PulseHomePage: clicking profile button navigates to ProfilePage instead of showing popup', (tester) async {
    tester.view.physicalSize = const Size(800, 2000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    SharedPreferences.setMockInitialValues({
      kPrefSelectedSemesterId: 'AP2024254',
      kPrefSelectedSemesterName: 'Winter Semester 2024-25',
    });
    final prefs = await SharedPreferences.getInstance();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          selectedSemesterProvider.overrideWith(_TestSelectedSemesterNotifier.new),
          dashboardViewModelProvider.overrideWith(() => _TestDashboardNotifier(mockDashboard)),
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

    // Verify profile icon button exists on Today header
    final profileButtonFinder = find.byIcon(Icons.person_outline_rounded);
    expect(profileButtonFinder, findsOneWidget);

    // Tap profile button
    await tester.tap(profileButtonFinder);
    await tester.pumpAndSettle();

    // Verify ProfilePage is pushed and displayed (NOT a modal bottom sheet)
    expect(find.byType(ProfilePage), findsOneWidget);
    expect(find.byType(ModalBottomSheetRoute), findsNothing);

    // Verify ProfilePage elements
    expect(find.text('STUDENT ACCOUNT'), findsOneWidget);
    expect(find.text('Profile'), findsOneWidget);
    expect(find.text('Hema Charan'), findsOneWidget);
    expect(find.text('21BCE1234'), findsOneWidget);
    expect(find.text('hema.charan@vitap.ac.in'), findsOneWidget);

    // Verify Initials Avatar
    expect(find.text('HC'), findsOneWidget);

    // Verify Academic Overview
    expect(find.text('ACADEMIC OVERVIEW'), findsOneWidget);
    expect(find.text('Cumulative GPA'), findsOneWidget);
    expect(find.text('9.25'), findsOneWidget);
    expect(find.text('110 credits earned'), findsOneWidget);
    expect(find.text('Active Semester'), findsOneWidget);
    expect(find.text('Winter Semester 2024-25'), findsOneWidget);

    // Verify Student Details
    expect(find.text('STUDENT DETAILS'), findsOneWidget);
    expect(find.text('Application No.'), findsOneWidget);
    expect(find.text('20240099'), findsOneWidget);

    // Verify Faculty Mentor section
    expect(find.text('FACULTY MENTOR'), findsOneWidget);
    expect(find.text('Dr. Alan Turing'), findsOneWidget);
    expect(find.text('Professor · SCOPE'), findsOneWidget);
    expect(find.text('AB2-410'), findsOneWidget);
    expect(find.text('alan.turing@vitap.ac.in'), findsOneWidget);
    expect(find.text('9876543210'), findsOneWidget);

    // Verify Session Actions
    expect(find.text('SESSION'), findsOneWidget);
    expect(find.text('Sync Records'), findsOneWidget);
    expect(find.text('Sign Out'), findsOneWidget);

    // Tap back button to navigate back to PulseHomePage
    await tester.tap(find.byIcon(Icons.arrow_back_rounded));
    await tester.pumpAndSettle();

    // Verify we popped back to PulseHomePage
    expect(find.byType(ProfilePage), findsNothing);
    expect(find.byType(PulseHomePage), findsOneWidget);
  });

  testWidgets('ProfilePage: Sign out button prompts confirmation dialog and can be cancelled', (tester) async {
    tester.view.physicalSize = const Size(800, 1400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    SharedPreferences.setMockInitialValues({
      kPrefSelectedSemesterId: 'AP2024254',
      kPrefSelectedSemesterName: 'Winter Semester 2024-25',
    });
    final prefs = await SharedPreferences.getInstance();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          selectedSemesterProvider.overrideWith(_TestSelectedSemesterNotifier.new),
          dashboardViewModelProvider.overrideWith(() => _TestDashboardNotifier(mockDashboard)),
        ],
        child: const MaterialApp(
          home: ProfilePage(data: mockDashboard),
        ),
      ),
    );

    await tester.pumpAndSettle();

    // Tap Sign Out
    await tester.ensureVisible(find.text('Sign Out'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sign Out'));
    await tester.pumpAndSettle();

    // Verify confirmation dialog
    expect(find.text('Are you sure you want to sign out of your VTOP account?'), findsOneWidget);
    expect(find.text('Cancel'), findsOneWidget);

    // Tap Cancel
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    // Verify dialog dismissed and still on ProfilePage
    expect(find.text('Are you sure you want to sign out of your VTOP account?'), findsNothing);
    expect(find.byType(ProfilePage), findsOneWidget);
  });

  testWidgets('ProfilePage: Appearance section displays theme switcher and switching themes updates themeModeProvider and SharedPreferences', (tester) async {
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    SharedPreferences.setMockInitialValues({
      kPrefSelectedSemesterId: 'AP2024254',
      kPrefSelectedSemesterName: 'Winter Semester 2024-25',
    });
    final prefs = await SharedPreferences.getInstance();

    late ProviderContainer container;

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container = ProviderContainer(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            selectedSemesterProvider.overrideWith(_TestSelectedSemesterNotifier.new),
            dashboardViewModelProvider.overrideWith(() => _TestDashboardNotifier(mockDashboard)),
          ],
        ),
        child: const MaterialApp(
          home: ProfilePage(data: mockDashboard),
        ),
      ),
    );

    await tester.pumpAndSettle();

    // Verify APPEARANCE section exists
    expect(find.text('APPEARANCE'), findsOneWidget);
    expect(find.text('Theme'), findsOneWidget);

    // Initial theme is Dark (default)
    expect(container.read(themeModeProvider), ThemeMode.dark);

    // Tap the Theme row to open bottom sheet
    await tester.tap(find.text('Theme'));
    await tester.pumpAndSettle();

    // Verify bottom sheet title and options
    expect(find.text('Choose how VIT-AP Pulse looks on your device'), findsOneWidget);
    expect(find.text('Dark'), findsWidgets); // on row and in sheet
    expect(find.text('Calm, deep monochrome dark theme'), findsOneWidget);
    expect(find.text('Light'), findsOneWidget);
    expect(find.text('Clean, high-contrast light theme'), findsOneWidget);
    expect(find.text('System default'), findsOneWidget);
    expect(find.text('Match system device settings'), findsOneWidget);

    // Tap Light option
    await tester.tap(find.text('Light'));
    await tester.pumpAndSettle();

    // Verify bottom sheet is dismissed and themeModeProvider is updated to Light
    expect(find.text('Choose how VIT-AP Pulse looks on your device'), findsNothing);
    expect(container.read(themeModeProvider), ThemeMode.light);
    expect(prefs.getString('app_theme_mode'), 'light');

    // Tap Theme again to switch back to Dark
    await tester.tap(find.text('Theme'));
    await tester.pumpAndSettle();

    // Tap Dark option
    await tester.tap(find.text('Dark').last);
    await tester.pumpAndSettle();

    // Verify themeModeProvider is updated back to Dark
    expect(container.read(themeModeProvider), ThemeMode.dark);
    expect(prefs.getString('app_theme_mode'), 'dark');
  });
}
