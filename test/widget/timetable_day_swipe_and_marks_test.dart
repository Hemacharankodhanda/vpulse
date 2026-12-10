import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vitap_pulse/core/models/semester_info.dart';
import 'package:vitap_pulse/core/models/student_profile.dart';
import 'package:vitap_pulse/core/providers/core_providers.dart';
import 'package:vitap_pulse/features/academics/model/academic_models.dart';
import 'package:vitap_pulse/features/academics/view/pages/academics_analytics_page.dart';
import 'package:vitap_pulse/features/auth/viewmodel/semester_viewmodel.dart';
import 'package:vitap_pulse/features/dashboard/model/dashboard_data.dart';
import 'package:vitap_pulse/features/dashboard/viewmodel/dashboard_viewmodel.dart';
import 'package:vitap_pulse/features/timetable/model/timetable_class.dart';
import 'package:vitap_pulse/features/timetable/view/pages/timetable_schedule_page.dart';
import 'package:vitap_pulse/features/timetable/viewmodel/timetable_viewmodel.dart';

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

  const mockProfile = StudentProfile(
    applicationNumber: '20240001',
    registrationNumber: '21BCE0001',
    studentName: 'Test Student',
    dob: '01-01-2003',
    gender: 'M',
    bloodGroup: 'O+',
    email: 'test@vitap.ac.in',
  );

  const mondayClass = TimetableClass(
    courseCode: 'CSE3009',
    courseName: 'NoSQL Databases',
    courseType: 'ETH',
    slot: 'C1+TCC1',
    venue: 'AB2-101',
    faculty: 'Dr. Smith',
    startTime: '09:00',
    endTime: '09:50',
    day: 'Monday',
  );

  const tuesdayClass = TimetableClass(
    courseCode: 'ECE2014',
    courseName: 'Microprocessors Lab',
    courseType: 'ELA',
    slot: 'L31+L32',
    venue: 'CB-412',
    faculty: 'Prof. Johnson',
    startTime: '10:00',
    endTime: '11:40',
    day: 'Tuesday',
  );

  const theoryCourseMarks = CourseMarks(
    serialNumber: '1',
    courseCode: 'CSE3009',
    courseTitle: 'NoSQL Databases',
    courseType: 'Embedded Theory',
    faculty: 'Dr. Smith',
    slot: 'C1+TCC1',
    assessments: [
      MarkAssessment(
        serialNumber: '1',
        markTitle: 'CAT1',
        maxMark: 50,
        weightage: 15,
        status: 'Present',
        scoredMark: 42,
        weightageMark: 12.6,
        remark: 'Good',
      ),
    ],
  );

  const labCourseMarks = CourseMarks(
    serialNumber: '2',
    courseCode: 'ECE2014',
    courseTitle: 'Microprocessors Lab',
    courseType: 'Embedded Lab',
    faculty: 'Prof. Johnson',
    slot: 'L31+L32',
    assessments: [
      MarkAssessment(
        serialNumber: '1',
        markTitle: 'Lab Assessment 1',
        maxMark: 50,
        weightage: 20,
        status: 'Present',
        scoredMark: 45,
        weightageMark: 18.0,
        remark: 'Excellent',
      ),
    ],
  );

  const projectCourseMarks = CourseMarks(
    serialNumber: '3',
    courseCode: 'CSE3999',
    courseTitle: 'Design Project',
    courseType: 'EPJ',
    faculty: 'Dr. Davis',
    slot: 'PJ1',
    assessments: [
      MarkAssessment(
        serialNumber: '1',
        markTitle: 'Review 1',
        maxMark: 100,
        weightage: 30,
        status: 'Present',
        scoredMark: 88,
        weightageMark: 26.4,
        remark: 'On track',
      ),
    ],
  );

  const mockExamSubject = ExamSubject(
    serialNumber: '1',
    courseCode: 'CSE3009',
    courseName: 'NoSQL Databases',
    courseType: 'ETH',
    courseId: 'AP2026272000101',
    slot: 'C1+TCC1',
    examDate: '19-Aug-2026',
    examSession: 'FN1',
    reportingTime: '09:30 AM',
    examTime: '10:00 AM - 11:30 AM',
    venue: 'AB2-101',
    seatLocation: 'R1C1',
    seatNumber: '12',
  );

  const mockDashboard = DashboardData(
    profile: mockProfile,
    attendance: [],
    timetable: {
      'Monday': [mondayClass],
      'Tuesday': [tuesdayClass],
    },
    gradeHistory: GradeHistory(
      cgpa: 9.12,
      creditsRegistered: 90,
      creditsEarned: 84,
      courses: [],
    ),
    marks: [theoryCourseMarks, labCourseMarks, projectCourseMarks],
    examSchedule: [
      ExamScheduleGroup(
        examType: 'CAT1',
        subjects: [mockExamSubject],
      ),
    ],
  );

  testWidgets('TimetableSchedulePage: allows swiping horizontally between days', (tester) async {
    SharedPreferences.setMockInitialValues({
      kPrefSelectedSemesterId: 'AP2024254',
      kPrefSelectedSemesterName: 'Winter Semester 2024-25',
    });
    final prefs = await SharedPreferences.getInstance();

    final container = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        selectedSemesterProvider.overrideWith(_TestSelectedSemesterNotifier.new),
        dashboardViewModelProvider.overrideWith(() => _TestDashboardNotifier(mockDashboard)),
      ],
    );

    // Initial timetable state: start on Monday (index 0)
    container.read(timetableProvider.notifier).selectDay(0);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(
          home: TimetableSchedulePage(),
        ),
      ),
    );

    await tester.pumpAndSettle();

    // Monday class should be visible (subject, course code, room, without faculty on card)
    expect(find.text('NoSQL Databases'), findsOneWidget);
    expect(find.text('CSE3009'), findsOneWidget);
    expect(find.text('Dr. Smith'), findsNothing);
    expect(find.text('AB2'), findsOneWidget);
    expect(find.text('101'), findsOneWidget);

    // Swipe horizontally to Tuesday (Page 1)
    await tester.fling(find.byType(PageView), const Offset(-500, 0), 1000);
    await tester.pumpAndSettle();

    // Now Tuesday class should be visible
    expect(find.text('Microprocessors Lab'), findsOneWidget);
    expect(find.text('ECE2014'), findsOneWidget);
    expect(find.text('Prof. Johnson'), findsNothing);
    expect(find.text('CB'), findsOneWidget);
    expect(find.text('412'), findsOneWidget);

    // Tapping a class opens the detail bottom sheet with faculty and remaining details
    await tester.tap(find.text('Microprocessors Lab'));
    await tester.pumpAndSettle();
    expect(find.text('Venue'), findsOneWidget);
    expect(find.text('Faculty'), findsOneWidget);
    expect(find.text('Prof. Johnson'), findsOneWidget);
    Navigator.of(tester.element(find.text('Venue'))).pop();
    await tester.pumpAndSettle();

    // Swipe back to Monday (Page 0)
    await tester.fling(find.byType(PageView), const Offset(500, 0), 1000);
    await tester.pumpAndSettle();

    expect(find.text('NoSQL Databases'), findsOneWidget);
  });

  testWidgets('AcademicsAnalyticsPage Marks tab: separates Theory, Lab, Project and renders bordered cards', (tester) async {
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
        child: const MaterialApp(
          home: AcademicsAnalyticsPage(),
        ),
      ),
    );

    await tester.pumpAndSettle();

    // Swipe left to slide smoothly to Marks tab (Page 1)
    await tester.fling(find.byType(PageView), const Offset(-500, 0), 1000);
    await tester.pumpAndSettle();

    // Verify category filter tabs
    expect(find.text('All (3)'), findsOneWidget);
    expect(find.text('Theory (1)'), findsOneWidget);
    expect(find.text('Lab (1)'), findsOneWidget);
    expect(find.text('Project (1)'), findsOneWidget);

    // Verify section headers when All is selected
    expect(find.text('THEORY COURSES (1)'), findsOneWidget);
    expect(find.text('LABORATORY COURSES (1)'), findsOneWidget);
    expect(find.text('PROJECT COURSES (1)'), findsOneWidget);

    // Verify category badges inside subject cards
    expect(find.text('THEORY'), findsOneWidget);
    expect(find.text('LAB'), findsOneWidget);
    expect(find.text('PROJECT'), findsOneWidget);

    // Verify detailed marks (CAT1, etc.) are NOT shown directly before clicking
    expect(find.text('CAT1'), findsNothing);
    expect(find.text('Lab Assessment 1'), findsNothing);

    // Click on subject to reveal detailed marks
    await tester.tap(find.text('NoSQL Databases'));
    await tester.pumpAndSettle();

    expect(find.text('CAT1'), findsOneWidget);

    // Click again to collapse detailed marks
    await tester.tap(find.text('NoSQL Databases'));
    await tester.pumpAndSettle();

    expect(find.text('CAT1'), findsNothing);

    // Verify subject cards have 1px borders
    final containerFinders = find.byType(Container);
    bool foundCardBorder = false;
    for (final element in containerFinders.evaluate()) {
      final widget = element.widget as Container;
      final decor = widget.decoration;
      if (decor is BoxDecoration && decor.border != null) {
        final border = decor.border!;
        if (border.top.width == 1.0 && decor.borderRadius != null) {
          foundCardBorder = true;
          break;
        }
      }
    }
    expect(foundCardBorder, isTrue);

    // Tap 'Theory (1)' filter
    await tester.tap(find.text('Theory (1)'));
    await tester.pumpAndSettle();

    expect(find.text('THEORY COURSES (1)'), findsOneWidget);
    expect(find.text('NoSQL Databases'), findsOneWidget);
    expect(find.text('Microprocessors Lab'), findsNothing);
    expect(find.text('Design Project'), findsNothing);

    // Tap 'Lab (1)' filter
    await tester.tap(find.text('Lab (1)'));
    await tester.pumpAndSettle();

    expect(find.text('LABORATORY COURSES (1)'), findsOneWidget);
    expect(find.text('Microprocessors Lab'), findsOneWidget);
    expect(find.text('NoSQL Databases'), findsNothing);

    // Tap 'Project (1)' filter
    await tester.tap(find.text('Project (1)'));
    await tester.pumpAndSettle();

    expect(find.text('PROJECT COURSES (1)'), findsOneWidget);
    expect(find.text('Design Project'), findsOneWidget);
    expect(find.text('Microprocessors Lab'), findsNothing);
  });

  testWidgets('AcademicsAnalyticsPage Exams tab: shows seat number along with RxCx location and detail sheet', (tester) async {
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
          home: AcademicsAnalyticsPage(),
        ),
      ),
    );

    await tester.pumpAndSettle();

    // Tap 'Exams' tab directly
    await tester.tap(find.text('Exams'));
    await tester.pumpAndSettle();

    // Verify exam group header and venue
    expect(find.text('CAT1'), findsOneWidget);
    expect(find.text('AB2-101'), findsOneWidget);

    // Verify seat number along with RxCx row and column format: "Seat 12 · R1C1"
    expect(find.text('Seat 12 · R1C1'), findsOneWidget);

    // Tap the exam row to open the exam detail sheet
    await tester.tap(find.text('NoSQL Databases'));
    await tester.pumpAndSettle();

    // Verify bottom sheet contents
    expect(find.text('Seat Number'), findsOneWidget);
    expect(find.text('12'), findsOneWidget);
    expect(find.text('Seat Location (RxCx)'), findsOneWidget);
    expect(find.text('R1C1 (Row 1, Column 1)'), findsOneWidget);
    expect(find.text('Reporting Time'), findsOneWidget);
    expect(find.text('09:30 AM'), findsOneWidget);
  });

  testWidgets('AcademicsAnalyticsPage Marks tab: does not overflow on narrow screens with long titles and slots', (tester) async {
    tester.view.physicalSize = const Size(320, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    const longTitleCourse = CourseMarks(
      serialNumber: '1',
      courseCode: 'CSE2001',
      courseTitle: 'Advanced Object Oriented Programming with Software Architecture Principles',
      courseType: 'Embedded Theory',
      faculty: 'Dr. John Doe With Long Name',
      slot: 'D2+TDD2+L21+L22',
      assessments: [
        MarkAssessment(
          serialNumber: '1',
          markTitle: 'Continuous Assessment Test - 1 (Theory Examination)',
          maxMark: 100,
          weightage: 50,
          status: 'Present',
          scoredMark: 95,
          weightageMark: 47.5,
          remark: 'Excellent performance throughout',
        ),
      ],
    );

    const narrowDashboard = DashboardData(
      profile: mockProfile,
      attendance: [],
      timetable: {},
      gradeHistory: GradeHistory(
        cgpa: 9.0,
        creditsRegistered: 90,
        creditsEarned: 84,
        courses: [],
      ),
      marks: [longTitleCourse],
      examSchedule: [],
    );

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
          dashboardViewModelProvider.overrideWith(() => _TestDashboardNotifier(narrowDashboard)),
        ],
        child: const MaterialApp(
          home: AcademicsAnalyticsPage(),
        ),
      ),
    );

    await tester.pumpAndSettle();

    // Tap 'Marks' tab directly
    await tester.tap(find.text('Marks'));
    await tester.pumpAndSettle();

    // Tap to expand detailed marks on narrow screen
    await tester.tap(find.textContaining('Advanced Object Oriented'));
    await tester.pumpAndSettle();

    // Verify marks assessment details are displayed with zero RenderFlex overflow
    expect(find.text('Continuous Assessment Test - 1 (Theory Examination)'), findsOneWidget);
    expect(find.text('95 / 100'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('AcademicsAnalyticsPage Marks tab: animates smoothly when expanding and collapsing subject card', (tester) async {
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
          home: AcademicsAnalyticsPage(),
        ),
      ),
    );

    await tester.pumpAndSettle();

    // Switch to Marks tab
    await tester.tap(find.text('Marks'));
    await tester.pumpAndSettle();

    // Verify initial rotation is 0.0 (chevron down)
    final initialRotation = tester.widget<RotationTransition>(find.byType(RotationTransition).first);
    expect(initialRotation.turns.value, 0.0);

    // Tap to expand
    await tester.tap(find.text('NoSQL Databases'));
    await tester.pump(); // trigger rebuild and start animation
    await tester.pump(const Duration(milliseconds: 120)); // halfway through 240ms animation

    // Mid-animation check: chevron is rotating and content is expanding
    final midRotation = tester.widget<RotationTransition>(find.byType(RotationTransition).first);
    expect(midRotation.turns.value, greaterThan(0.0));
    expect(midRotation.turns.value, lessThan(0.5));

    // Finish expand animation
    await tester.pumpAndSettle();
    final expandedRotation = tester.widget<RotationTransition>(find.byType(RotationTransition).first);
    expect(expandedRotation.turns.value, 0.5);
    expect(find.text('CAT1'), findsOneWidget);

    // Tap to collapse
    await tester.tap(find.text('NoSQL Databases'));
    await tester.pump(); // trigger rebuild and start collapse animation
    await tester.pump(const Duration(milliseconds: 120)); // halfway through collapse

    final collapsingRotation = tester.widget<RotationTransition>(find.byType(RotationTransition).first);
    expect(collapsingRotation.turns.value, lessThan(0.5));
    expect(collapsingRotation.turns.value, greaterThan(0.0));

    // Finish collapse animation
    await tester.pumpAndSettle();
    final collapsedRotation = tester.widget<RotationTransition>(find.byType(RotationTransition).first);
    expect(collapsedRotation.turns.value, 0.0);
    expect(find.text('CAT1'), findsNothing);
  });
}
