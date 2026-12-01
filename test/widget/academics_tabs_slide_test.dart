import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vitap_pulse/core/models/semester_info.dart';
import 'package:vitap_pulse/core/models/student_profile.dart';
import 'package:vitap_pulse/core/providers/core_providers.dart';
import 'package:vitap_pulse/core/services/vtop/vtop_client.dart';
import 'package:vitap_pulse/features/academics/view/pages/academics_analytics_page.dart';
import 'package:vitap_pulse/features/auth/viewmodel/semester_viewmodel.dart';
import 'package:vitap_pulse/features/dashboard/model/dashboard_data.dart';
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

  const marksHtml = '''
<div id="main-section">
  <table class="customTable">
    <tr class="tableHeader">
      <td>Sl.No.</td><td>ClassNbr</td><td>Course Code</td><td>Course Title</td>
      <td>Course Type</td><td>Course System</td><td>Faculty</td><td>Slot</td><td>Course Mode</td>
    </tr>
    <tr class="tableContent">
      <td>1</td><td>AP2026272000101</td><td>CSE3009</td><td>NoSQL Databases</td>
      <td>Embedded Theory</td><td>FFCS</td><td>Dr. Smith</td><td>C1+TCC1</td><td>CBL</td>
    </tr>
    <tr class="tableContent">
      <td colspan="9">
        <table class="customTable-level1">
          <tr class="tableHeader-level1">
            <td>Sl.No.</td><td>Mark Title</td><td>Max. Mark</td><td>Weightage %</td>
            <td>Status</td><td>Scored Mark</td><td>Weightage Mark</td><td>Remark</td>
          </tr>
          <tr class="tableContent-level1">
            <td>1</td><td>CAT1</td><td>50</td><td>15</td><td>Present</td><td>40.0</td><td>12.0</td><td>Good</td>
          </tr>
        </table>
      </td>
    </tr>
  </table>
</div>
''';

  const scheduleHtml = '''
<div class="fixedTableContainer">
  <table class="customTable">
    <tr class="tableHeader"><td colspan="13">Fall 2026</td></tr>
    <tr class="tableHeader">
      <td>S.No.</td><td>Course Code</td><td>Course Title</td><td>Course Type</td>
      <td>Class ID</td><td>Slot</td><td>Exam Date</td><td>Exam Session</td>
      <td>Reporting Time</td><td>Exam Time</td><td>Venue</td><td>Seat Location</td><td>Seat No.</td>
    </tr>
    <tr class="tableContent">
      <td colspan="13" class="panelHead-secondary">CAT1</td>
    </tr>
    <tr class="tableContent">
      <td>1</td><td>CSE3009</td><td>NoSQL Databases</td><td>ETH</td>
      <td>AP2026272000101</td><td>C1+TCC1</td><td>19-Aug-2026</td><td>FN1</td>
      <td>09:30 AM</td><td>10:00 AM - 11:30 AM</td><td>AB2-101</td><td>R1C1</td><td>12</td>
    </tr>
  </table>
</div>
''';

  const gradeHtml = '''
<div>
  <table class="table table-hover table-bordered">
    <tbody>
      <tr><td>84</td><td>84</td><td>9.12</td></tr>
    </tbody>
  </table>
  <table class="customTable">
    <tr class="tableContent">
      <td>1</td><td>AP2024254</td><td>CSE3009</td><td>NoSQL Databases</td>
      <td>Embedded Theory</td><td>4</td><td>Regular</td><td>S</td><td>Nov-2024</td><td>Pass</td>
    </tr>
  </table>
</div>
''';

  final mockDashboard = DashboardData(
    profile: mockProfile,
    attendance: const [],
    timetable: const {},
    gradeHistory: VtopClient.parseGradeHistoryHtml(gradeHtml),
    marks: VtopClient.parseMarksHtml(marksHtml),
    examSchedule: VtopClient.parseExamScheduleHtml(scheduleHtml),
  );

  testWidgets('AcademicsAnalyticsPage: slides smoothly between Grades, Marks, and Exams tabs on swipe and tap', (tester) async {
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

    // 1. Initial tab is 0: Grades & CGPA
    expect(find.text('Cumulative GPA'), findsOneWidget);
    expect(find.text('9.12'), findsOneWidget);

    // 2. Swipe left to slide smoothly to Marks tab (Page 1)
    await tester.fling(find.byType(PageView), const Offset(-500, 0), 1000);
    await tester.pumpAndSettle();

    // Now on Marks tab
    expect(find.text('NoSQL Databases'), findsOneWidget);
    // Click on subject to show detailed marks
    await tester.tap(find.text('NoSQL Databases'));
    await tester.pumpAndSettle();
    expect(find.text('CAT1'), findsOneWidget);

    // 3. Swipe left again to slide smoothly to Exams tab (Page 2)
    await tester.fling(find.byType(PageView), const Offset(-500, 0), 1000);
    await tester.pumpAndSettle();

    // Now on Exams tab
    expect(find.text('CAT1'), findsOneWidget);
    expect(find.text('AB2-101'), findsOneWidget);

    // 4. Swipe right to slide back to Marks tab
    await tester.fling(find.byType(PageView), const Offset(500, 0), 1000);
    await tester.pumpAndSettle();

    expect(find.text('NoSQL Databases'), findsOneWidget);

    // 5. Tap 'Grades & CGPA' to smoothly slide directly to tab 0
    await tester.tap(find.text('Grades & CGPA'));
    await tester.pumpAndSettle();

    expect(find.text('Cumulative GPA'), findsOneWidget);
  });
}
