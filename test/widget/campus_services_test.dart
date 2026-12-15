import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vitap_pulse/core/theme/tokens.dart';
import 'package:vitap_pulse/features/campus/model/campus_models.dart';
import 'package:vitap_pulse/features/campus/view/pages/campus_service_detail_page.dart';
import 'package:vitap_pulse/features/campus/view/pages/campus_wallet_page.dart';
import 'package:vitap_pulse/features/campus/viewmodel/campus_viewmodel.dart';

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

  @override
  Future<List<BiometricLog>> getBiometricsForDate(DateTime date, {bool forceRefresh = false}) async {
    return _data.biometrics;
  }

  @override
  Future<bool> applyGeneralOuting({
    required String place,
    required String purpose,
    required String fromDate,
    required String fromTime,
    required String toDate,
    required String toTime,
  }) async {
    return true;
  }

  @override
  Future<bool> applyWeekendOuting({
    required String place,
    required String purpose,
    required String fromDate,
    required String toDate,
    required String contactPerson,
    required String contactPhone,
  }) async {
    return true;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const mockCampusData = CampusHubData(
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
      OutingPass(
        id: 'OUT-002',
        type: 'Weekend',
        placeOfVisit: 'Hyderabad Home',
        purposeOfVisit: 'Family Function',
        fromDate: '2026-11-22',
        toDate: '2026-11-24',
        status: 'Pending',
        hostelBlock: 'MH-1',
        roomNumber: '402',
      ),
    ],
    biometrics: [
      BiometricLog(inTime: '2026-11-19 08:30:15', location: 'Main Gate Turnstile 02'),
      BiometricLog(inTime: '2026-11-19 13:10:02', location: 'Hostel Gate A'),
    ],
    pendingFees: [
      PendingFee(
        feesHeads: 'Semester Supplementary Exam Fee',
        amount: 2500.0,
        endDate: '25-Nov-2026',
        status: 'Pending',
      ),
    ],
    feeReceipts: [
      FeeReceipt(
        receiptNo: 'REC-2026-098234',
        date: '10-Jul-2026',
        amount: 145000.0,
        status: 'Success',
      ),
    ],
    assignments: [
      AssignmentItem(
        courseCode: 'CSE3009',
        courseTitle: 'NoSQL Databases',
        assignmentTitle: 'Assignment 1 - MongoDB Aggregations',
        maxMark: 50.0,
        weightageMark: 10.0,
        dueDate: '25-Nov-2026',
        submissionStatus: 'Submitted',
      ),
      AssignmentItem(
        courseCode: 'CSE4001',
        courseTitle: 'Cloud Computing Architecture',
        assignmentTitle: 'DA 2 - Kubernetes Deployment',
        maxMark: 50.0,
        weightageMark: 15.0,
        dueDate: '30-Nov-2026',
        submissionStatus: 'Pending',
      ),
    ],
    facultyList: [
      FacultyMember(
        id: '100234',
        name: 'Dr. Ramesh Kumar',
        designation: 'Associate Professor',
        school: 'SCOPE',
        cabin: 'AB1-204',
        email: 'ramesh.k@vitap.ac.in',
        openHours: 'Mon-Fri 03:00 PM - 05:00 PM',
      ),
      FacultyMember(
        id: '100567',
        name: 'Dr. Priya Sharma',
        designation: 'Assistant Professor (Sr.)',
        school: 'SENSE',
        cabin: 'AB2-110',
        email: 'priya.s@vitap.ac.in',
        openHours: 'Tue, Thu 02:00 PM - 04:00 PM',
      ),
    ],
    mentor: MentorInfo(
      id: '100099',
      name: 'Dr. Alan Turing',
      designation: 'Professor & Dean',
      school: 'SCOPE',
      cabin: 'AB1 Room 501',
      email: 'dean.scope@vitap.ac.in',
      phone: '+91 86323 99999',
    ),
    calendarDays: [
      AcademicCalendarDay(
        date: '20-Nov-2026',
        dayName: 'Friday',
        eventType: 'Instructional Day',
        description: 'Day order 5 - Friday Timetable',
        isInstructionalDay: true,
      ),
      AcademicCalendarDay(
        date: '25-Dec-2026',
        dayName: 'Friday',
        eventType: 'University Holiday',
        description: 'Christmas Celebration',
        isHoliday: true,
      ),
      AcademicCalendarDay(
        date: '10-Dec-2026',
        dayName: 'Thursday',
        eventType: 'CAT-2 Examination',
        description: 'Continuous Assessment Test 2 Starts',
        isExamDay: true,
      ),
    ],
  );

  Widget createWidgetUnderTest() {
    return ProviderScope(
      overrides: [
        campusViewModelProvider.overrideWith(
          () => _TestCampusViewModel(mockCampusData),
        ),
      ],
      child: MaterialApp(
        theme: AppTheme.darkTheme,
        home: const CampusWalletPage(),
      ),
    );
  }

  testWidgets('renders all 7 service options without inline subview content', (tester) async {
    await tester.binding.setSurfaceSize(const Size(800, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(createWidgetUnderTest());
    await tester.pumpAndSettle();

    expect(find.text('Academics'), findsOneWidget);
    expect(find.text('Course Page'), findsOneWidget);
    expect(find.text('Downloads'), findsOneWidget);
    expect(find.text('Outings'), findsOneWidget);
    expect(find.text('Biometric'), findsOneWidget);
    expect(find.text('Finance'), findsOneWidget);
    expect(find.text('Tasks'), findsOneWidget);
    expect(find.text('Faculty'), findsOneWidget);
    expect(find.text('Mentor'), findsOneWidget);
    expect(find.text('Calendar'), findsOneWidget);

    // Inline details must NOT appear on the hub page
    expect(find.byType(PageView), findsNothing);
    expect(find.text('Vijayawada City'), findsNothing);
    expect(find.text('Apply'), findsNothing);
  });

  testWidgets('tapping Outings opens dedicated Outings page and supports back navigation', (tester) async {
    await tester.binding.setSurfaceSize(const Size(800, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(createWidgetUnderTest());
    await tester.pumpAndSettle();

    await tester.tap(find.text('Outings'));
    await tester.pumpAndSettle();

    expect(find.byType(CampusServiceDetailPage), findsOneWidget);
    expect(find.text('Vijayawada City'), findsOneWidget);
    expect(find.text('Hyderabad Home'), findsOneWidget);
    expect(find.text('Apply'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.arrow_back_rounded));
    await tester.pumpAndSettle();

    expect(find.byType(CampusServiceDetailPage), findsNothing);
    expect(find.text('Campus & Services'), findsOneWidget);
  });

  testWidgets('tapping Biometric opens dedicated Biometric page with punch records', (tester) async {
    await tester.binding.setSurfaceSize(const Size(800, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(createWidgetUnderTest());
    await tester.pumpAndSettle();

    await tester.tap(find.text('Biometric'));
    await tester.pumpAndSettle();

    expect(find.byType(CampusServiceDetailPage), findsOneWidget);
    expect(find.text('Main Gate Turnstile 02'), findsOneWidget);
    expect(find.text('Hostel Gate A'), findsOneWidget);
    expect(find.text("Today's Biometric Activity"), findsOneWidget);
  });

  testWidgets('biometric page supports switching dates with previous day button and returns to Today', (tester) async {
    await tester.binding.setSurfaceSize(const Size(800, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(createWidgetUnderTest());
    await tester.pumpAndSettle();

    await tester.tap(find.text('Biometric'));
    await tester.pumpAndSettle();

    expect(find.byType(CampusServiceDetailPage), findsOneWidget);
    expect(find.byIcon(Icons.chevron_left_rounded), findsOneWidget);

    // Tap previous day
    await tester.tap(find.byIcon(Icons.chevron_left_rounded));
    await tester.pumpAndSettle();

    // Verify "Today" shortcut appears when viewing a past date
    expect(find.text('Today'), findsOneWidget);

    // Tap "Today" shortcut to return
    await tester.tap(find.text('Today'));
    await tester.pumpAndSettle();

    expect(find.text("Today's Biometric Activity"), findsOneWidget);
  });

  testWidgets('tapping Finance opens dedicated Finance page with pending fees and receipts', (tester) async {
    await tester.binding.setSurfaceSize(const Size(800, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(createWidgetUnderTest());
    await tester.pumpAndSettle();

    await tester.tap(find.text('Finance'));
    await tester.pumpAndSettle();

    expect(find.byType(CampusServiceDetailPage), findsOneWidget);
    expect(find.text('Outstanding Dues'), findsOneWidget);
    expect(find.text('Semester Supplementary Exam Fee'), findsOneWidget);
    expect(find.text('Official Payment Receipts'), findsOneWidget);
    expect(find.text('Receipt: REC-2026-098234'), findsOneWidget);
  });

  testWidgets('tapping Tasks opens dedicated Tasks page with digital assignments', (tester) async {
    await tester.binding.setSurfaceSize(const Size(800, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(createWidgetUnderTest());
    await tester.pumpAndSettle();

    await tester.tap(find.text('Tasks'));
    await tester.pumpAndSettle();

    expect(find.byType(CampusServiceDetailPage), findsOneWidget);
    expect(find.text('Assignment 1 - MongoDB Aggregations'), findsOneWidget);
    expect(find.text('DA 2 - Kubernetes Deployment'), findsOneWidget);
  });

  testWidgets('tapping Faculty opens dedicated Faculty page and filters by search query', (tester) async {
    await tester.binding.setSurfaceSize(const Size(800, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(createWidgetUnderTest());
    await tester.pumpAndSettle();

    await tester.tap(find.text('Faculty'));
    await tester.pumpAndSettle();

    expect(find.byType(CampusServiceDetailPage), findsOneWidget);
    expect(find.text('Dr. Ramesh Kumar'), findsOneWidget);
    expect(find.text('Dr. Priya Sharma'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'Ramesh');
    await tester.pumpAndSettle();

    expect(find.text('Dr. Ramesh Kumar'), findsOneWidget);
    expect(find.text('Dr. Priya Sharma'), findsNothing);
  });

  testWidgets('tapping Mentor opens dedicated Mentor page with proctor contact details', (tester) async {
    await tester.binding.setSurfaceSize(const Size(800, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(createWidgetUnderTest());
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Mentor'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mentor'));
    await tester.pumpAndSettle();

    expect(find.byType(CampusServiceDetailPage), findsOneWidget);
    expect(find.text('Dr. Alan Turing'), findsOneWidget);
    expect(find.text('dean.scope@vitap.ac.in'), findsOneWidget);
    expect(find.text('+91 86323 99999'), findsOneWidget);
    expect(find.text('Copy Email'), findsOneWidget);
    expect(find.text('Copy Phone'), findsOneWidget);
  });

  testWidgets('tapping Calendar opens dedicated Calendar page with month grid and filtering', (tester) async {
    await tester.binding.setSurfaceSize(const Size(800, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(createWidgetUnderTest());
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Calendar'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Calendar'));
    await tester.pumpAndSettle();

    expect(find.byType(CampusServiceDetailPage), findsOneWidget);
    expect(find.text('S'), findsAtLeastNWidgets(2));
    expect(find.text('M'), findsOneWidget);
    expect(find.text('Calendar Events'), findsOneWidget);
    // Instructional days are hidden by default under All Events
    expect(find.text('Day order 5 - Friday Timetable'), findsNothing);
    expect(find.text('Continuous Assessment Test 2 Starts'), findsOneWidget);
    expect(find.text('Christmas Celebration'), findsOneWidget);

    await tester.tap(find.text('Instructional Days'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Working day'), findsOneWidget);

    await tester.tap(find.text('Examinations'));
    await tester.pumpAndSettle();
    expect(find.text('Continuous Assessment Test 2 Starts'), findsOneWidget);
    expect(find.text('Christmas Celebration'), findsNothing);
  });

  testWidgets('tapping Apply on Outings page opens modal bottom sheet', (tester) async {
    await tester.binding.setSurfaceSize(const Size(800, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(createWidgetUnderTest());
    await tester.pumpAndSettle();

    await tester.tap(find.text('Outings'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Apply'));
    await tester.pumpAndSettle();

    expect(find.text('Apply for Hostel Outing'), findsOneWidget);
    expect(find.text('General Outing (Day)'), findsOneWidget);
    expect(find.text('Weekend Outing'), findsOneWidget);
    expect(find.text('Place of Visit'), findsOneWidget);
    expect(find.text('Purpose of Visit'), findsOneWidget);
    expect(find.text('Submit General Application'), findsOneWidget);
  });
}
