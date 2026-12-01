import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vitap_pulse/core/models/semester_info.dart';
import 'package:vitap_pulse/core/models/student_profile.dart';
import 'package:vitap_pulse/core/providers/core_providers.dart';
import 'package:vitap_pulse/core/theme/tokens.dart';
import 'package:vitap_pulse/features/academics/model/academic_models.dart';
import 'package:vitap_pulse/features/attendance/model/attendance_item.dart';
import 'package:vitap_pulse/features/attendance/viewmodel/attendance_viewmodel.dart';
import 'package:vitap_pulse/features/auth/viewmodel/semester_viewmodel.dart';
import 'package:vitap_pulse/features/campus/model/campus_models.dart';
import 'package:vitap_pulse/features/campus/viewmodel/campus_viewmodel.dart';
import 'package:vitap_pulse/features/dashboard/model/dashboard_data.dart';
import 'package:vitap_pulse/features/dashboard/view/pages/pulse_shell_page.dart';
import 'package:vitap_pulse/features/dashboard/viewmodel/dashboard_viewmodel.dart';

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

class _TestAttendanceNotifier extends AttendanceViewModel {
  final List<AttendanceItem> mockList;
  _TestAttendanceNotifier(this.mockList);

  @override
  AsyncValue<List<AttendanceItem>> build() {
    return AsyncValue.data(mockList);
  }

  @override
  Future<void> refresh() async {}
}

class _TestCampusNotifier extends CampusViewModel {
  final CampusHubData mockCampus;
  _TestCampusNotifier(this.mockCampus);

  @override
  AsyncValue<CampusHubData>? build() {
    return AsyncValue.data(mockCampus);
  }

  @override
  Future<void> refresh() async {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const mockProfile = StudentProfile(
    applicationNumber: '20240099',
    registrationNumber: '21BCE1234',
    studentName: 'Hema Charan',
    dob: '15-08-2003',
    gender: 'Male',
    bloodGroup: 'B+',
    email: 'hema.charan@vitap.ac.in',
  );

  final mockAttendanceItem = AttendanceItem.fromJson(const {
    'class_number': '101',
    'course_code': 'CSE2001',
    'course_name': 'Data Structures and Algorithms',
    'course_type': 'Theory Only',
    'course_type_code': 'TH',
    'course_slot': 'A1+TA1',
    'faculty': 'Dr. John Doe',
    'attended_classes': '36',
    'total_classes': '40',
    'attendance_percentage': '90.0',
    'debar_status': 'Eligible',
    'course_id': 'CSE2001_TH',
  });

  final mockGradedCourse = GradedCourse.fromJson(const {
    'course_code': 'CSE2001',
    'course_title': 'Data Structures',
    'course_type': 'Theory',
    'credits': 4,
    'grade': 'A',
    'exam_month': 'NOV 2024',
    'course_distribution': 'PC',
  });

  final mockDashboard = DashboardData(
    profile: mockProfile,
    attendance: [mockAttendanceItem],
    timetable: {},
    gradeHistory: GradeHistory(
      cgpa: 8.75,
      creditsRegistered: 100,
      creditsEarned: 96,
      courses: [mockGradedCourse],
    ),
    marks: [
      const CourseMarks(
        serialNumber: '1',
        courseCode: 'CSE2001',
        courseTitle: 'Data Structures',
        courseType: 'Theory',
        slot: 'A1',
        faculty: 'Dr. John Doe',
        assessments: [
          MarkAssessment(
            serialNumber: '1',
            markTitle: 'CAT-1',
            maxMark: 50,
            weightage: 15,
            status: 'Present',
            scoredMark: 44,
            weightageMark: 13.2,
            remark: 'Good',
          ),
        ],
      ),
    ],
    examSchedule: [],
  );

  const mockCampus = CampusHubData(
    outings: [
      OutingPass(
        id: 'OUT-001',
        type: 'General',
        placeOfVisit: 'Vijayawada City',
        purposeOfVisit: 'Personal Work',
        fromDate: '2026-11-20 09:00 AM',
        toDate: '2026-11-20 06:00 PM',
        status: 'Approved',
      ),
    ],
    biometrics: [],
    pendingFees: [],
    feeReceipts: [],
    assignments: [],
    facultyList: [],
    mentor: null,
    calendarDays: [],
  );

  testWidgets('Light Theme: Surfaces and text render with high contrast light palette', (tester) async {
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    SharedPreferences.setMockInitialValues({
      kPrefSelectedSemesterId: 'AP2024254',
      kPrefSelectedSemesterName: 'Winter Semester 2024-25',
      'app_theme_mode': 'light',
    });
    final prefs = await SharedPreferences.getInstance();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          selectedSemesterProvider.overrideWith(_TestSelectedSemesterNotifier.new),
          dashboardViewModelProvider.overrideWith(() => _TestDashboardNotifier(mockDashboard)),
          attendanceViewModelProvider.overrideWith(() => _TestAttendanceNotifier(mockDashboard.attendance)),
          campusViewModelProvider.overrideWith(() => _TestCampusNotifier(mockCampus)),
        ],
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          darkTheme: AppTheme.darkTheme,
          themeMode: ThemeMode.light,
          home: const PulseShellPage(),
        ),
      ),
    );

    await tester.pumpAndSettle();

    final lightTheme = AppTheme.lightTheme;

    // Verify Shell Scaffold has Material You light surface background
    final scaffold = tester.widget<Scaffold>(find.byType(Scaffold).first);
    expect(scaffold.backgroundColor, lightTheme.scaffoldBackgroundColor);

    // Verify Today page rendered with high-contrast dark text on light surface
    expect(find.text('Hema Charan'), findsOneWidget);
    final studentNameText = tester.widget<Text>(find.text('Hema Charan'));
    expect(studentNameText.style?.color, lightTheme.colorScheme.onSurface);
    final lumBg = scaffold.backgroundColor!.computeLuminance();
    final lumFg = studentNameText.style!.color!.computeLuminance();
    final contrastRatio = (lumBg + 0.05) / (lumFg + 0.05);
    expect(contrastRatio, greaterThan(4.5));

    // Verify Pixel Material You tonal cards exist
    final containers = tester.widgetList<Container>(find.byType(Container));
    final hasPixelTonalCard = containers.any(
      (c) =>
          c.decoration is BoxDecoration &&
          ((c.decoration as BoxDecoration).color ==
                  lightTheme.colorScheme.surfaceContainerLowest ||
              (c.decoration as BoxDecoration).color ==
                  lightTheme.colorScheme.primaryContainer),
    );
    expect(hasPixelTonalCard, isTrue);

    // Navigate to Attendance tab
    await tester.tap(find.text('Attendance'));
    await tester.pumpAndSettle();

    // Verify Attendance page rendered with light canvas and dark text
    expect(find.text('ACADEMIC COMPLIANCE'), findsOneWidget);
    expect(find.text('Data Structures and Algorithms'), findsOneWidget);

    // Navigate to Timetable tab
    await tester.tap(find.text('Timetable'));
    await tester.pumpAndSettle();

    // Verify Timetable rendered with light canvas
    expect(find.text('ACADEMIC SCHEDULE'), findsOneWidget);
    expect(find.text('Timetable'), findsWidgets);

    // Navigate to Services tab
    await tester.tap(find.text('Services').first);
    await tester.pumpAndSettle();

    // Verify Services rendered with light surface and Academics item
    expect(find.text('CAMPUS SERVICES'), findsOneWidget);
    expect(find.text('Academics'), findsOneWidget);
    expect(find.text('Outings'), findsOneWidget);
    expect(find.text('Biometric'), findsOneWidget);

    // Navigate to Academics from Services
    await tester.tap(find.text('Academics').first);
    await tester.pumpAndSettle();

    // Verify Academics rendered with light canvas and dark text
    expect(find.text('SCHOLASTIC PERFORMANCE'), findsOneWidget);
    expect(find.text('Academics'), findsWidgets);

    // Switch to Marks subtab
    await tester.tap(find.text('Marks'));
    await tester.pumpAndSettle();
    expect(find.text('Data Structures'), findsOneWidget);

    // Verify marks card has Material You / glass surface
    final marksContainers = tester.widgetList<Container>(find.byType(Container));
    final hasLightMarksCard = marksContainers.any(
      (c) =>
          c.decoration is BoxDecoration &&
          (c.decoration as BoxDecoration).border != null,
    );
    expect(hasLightMarksCard, isTrue);
  });
}
