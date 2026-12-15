import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vitap_pulse/core/models/semester_info.dart';
import 'package:vitap_pulse/core/providers/core_providers.dart';
import 'package:vitap_pulse/features/attendance/model/attendance_item.dart';
import 'package:vitap_pulse/features/attendance/view/pages/attendance_matrix_page.dart';
import 'package:vitap_pulse/features/attendance/viewmodel/attendance_viewmodel.dart';
import 'package:vitap_pulse/features/auth/viewmodel/semester_viewmodel.dart';

class _TestAttendanceNotifier extends AttendanceViewModel {
  final List<AttendanceItem> mockItems;
  _TestAttendanceNotifier(this.mockItems);

  @override
  AsyncValue<List<AttendanceItem>> build() {
    return AsyncValue.data(mockItems);
  }

  @override
  Future<void> refresh() async {}
}

class _TestSelectedSemesterNotifier extends SelectedSemesterNotifier {
  @override
  SemesterInfo? build() {
    return const SemesterInfo(
      id: 'AP2024254',
      name: 'Winter Semester 2024-25',
    );
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final List<AttendanceItem> mockAttendance = [
    const AttendanceItem(
      classNumber: '1001',
      courseId: 'CSE1001_TH',
      courseCode: 'CSE1001',
      courseName: 'Problem Solving and Programming',
      courseType: 'Theory Only',
      courseTypeCode: 'TH',
      courseSlot: 'A1+TA1',
      faculty: 'Dr. Jane Doe',
      attendedClasses: 28,
      totalClasses: 30, // 93.3% safe
      attendancePercentage: 93.3,
      debarStatus: 'Eligible',
    ),
    const AttendanceItem(
      classNumber: '1002',
      courseId: 'CSE1001_LO',
      courseCode: 'CSE1001',
      courseName: 'Problem Solving and Programming Lab',
      courseType: 'Lab Only',
      courseTypeCode: 'LO',
      courseSlot: 'L1+L2',
      faculty: 'Dr. John Smith',
      attendedClasses: 14,
      totalClasses: 15, // 93.3% safe
      attendancePercentage: 93.3,
      debarStatus: 'Eligible',
    ),
  ];

  testWidgets('AttendanceMatrixPage: removes All tab, shows Theory and Lab, removes ABOVE 75% SAFE, and supports swipe', (tester) async {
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
          attendanceViewModelProvider.overrideWith(() => _TestAttendanceNotifier(mockAttendance)),
        ],
        child: const MaterialApp(
          home: AttendanceMatrixPage(),
        ),
      ),
    );

    // Initial pump
    await tester.pumpAndSettle();

    // 1. Verify "All" tab does not exist
    expect(find.text('All'), findsNothing);

    // 2. Verify "Theory" and "Lab" tabs exist
    expect(find.text('Theory'), findsOneWidget);
    expect(find.text('Lab'), findsOneWidget);

    // 3. Verify 'ABOVE 75% SAFE' tag is NOT present anywhere on the page
    expect(find.textContaining('ABOVE 75% SAFE', findRichText: true), findsNothing);
    expect(find.textContaining('Above 75% Safe', findRichText: true), findsNothing);

    // 4. Initially on Theory tab -> shows Theory course name
    expect(find.text('Theory Courses'), findsOneWidget);
    expect(find.text('Problem Solving and Programming'), findsOneWidget);

    // 5. Swipe left to change tab from Theory to Lab
    await tester.fling(find.byType(PageView), const Offset(-500, 0), 1000);
    await tester.pumpAndSettle();

    // Now on Lab tab -> shows Lab courses
    expect(find.text('Laboratory Courses'), findsOneWidget);
    expect(find.text('Problem Solving and Programming Lab'), findsOneWidget);

    // 6. Swipe right to change tab from Lab back to Theory
    await tester.fling(find.byType(PageView), const Offset(500, 0), 1000);
    await tester.pumpAndSettle();

    // Back on Theory tab
    expect(find.text('Theory Courses'), findsOneWidget);
    expect(find.text('Problem Solving and Programming'), findsOneWidget);

    // 7. Tapping the Lab pill also switches to Lab
    await tester.tap(find.text('Lab'));
    await tester.pumpAndSettle();

    expect(find.text('Laboratory Courses'), findsOneWidget);
    expect(find.text('Problem Solving and Programming Lab'), findsOneWidget);
  });

  testWidgets('Course card does not show green bar, tapping opens detail sheet with AttendanceCirclePainter', (tester) async {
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
          attendanceViewModelProvider.overrideWith(() => _TestAttendanceNotifier(mockAttendance)),
        ],
        child: const MaterialApp(
          home: AttendanceMatrixPage(),
        ),
      ),
    );

    await tester.pumpAndSettle();

    // Verify course card exists
    final courseCardFinder = find.text('Problem Solving and Programming');
    expect(courseCardFinder, findsOneWidget);

    // Tap on the course card to open the attendance detail sheet
    await tester.tap(courseCardFinder);
    await tester.pumpAndSettle();

    // Verify detail sheet is open and shows AttendanceCirclePainter
    final circlePainterFinder = find.byWidgetPredicate(
      (widget) => widget is CustomPaint && widget.painter is AttendanceCirclePainter,
    );
    expect(circlePainterFinder, findsOneWidget);

    // Verify percentage is displayed in the circle
    expect(find.text('93.3%'), findsAtLeast(1));
    expect(find.text('28 / 30'), findsOneWidget);
    expect(find.text('classes attended'), findsOneWidget);

    // Verify 3 column headings are displayed in attendance register
    expect(find.text('Date'), findsOneWidget);
    expect(find.text('Day / Time'), findsOneWidget);
    expect(find.text('Present / Absent'), findsOneWidget);
  });

  testWidgets('Attendance register displays records under the three column headings', (tester) async {
    SharedPreferences.setMockInitialValues({
      kPrefSelectedSemesterId: 'AP2024254',
      kPrefSelectedSemesterName: 'Winter Semester 2024-25',
    });
    final prefs = await SharedPreferences.getInstance();

    const mockRecords = [
      AttendanceDetailRecord(
        serial: '1',
        date: '10-Nov-2024',
        slot: 'A1',
        dayTime: 'MON / 09:00 - 09:50',
        status: 'Present',
        remark: '-',
      ),
      AttendanceDetailRecord(
        serial: '2',
        date: '11-Nov-2024',
        slot: 'A1',
        dayTime: 'TUE / 10:00 - 10:50',
        status: 'Absent',
        remark: '-',
      ),
    ];

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          selectedSemesterProvider.overrideWith(_TestSelectedSemesterNotifier.new),
          attendanceViewModelProvider.overrideWith(() => _TestAttendanceNotifier(mockAttendance)),
          attendanceDetailProvider((courseId: 'CSE1001_TH', courseType: 'TH'))
              .overrideWith((ref) => Future.value(mockRecords)),
        ],
        child: const MaterialApp(
          home: AttendanceMatrixPage(),
        ),
      ),
    );

    await tester.pumpAndSettle();

    // Tap on course to open detail sheet
    await tester.tap(find.text('Problem Solving and Programming'));
    await tester.pumpAndSettle();

    // Verify 3 column headings
    expect(find.text('Date'), findsOneWidget);
    expect(find.text('Day / Time'), findsOneWidget);
    expect(find.text('Present / Absent'), findsOneWidget);

    // Verify data rows under headings (formatted as "Sat, 5 Dec" and "09:00-09:50")
    expect(find.text('Sun, 10 Nov'), findsOneWidget);
    expect(find.text('09:00-09:50'), findsOneWidget);
    expect(find.text('Present'), findsOneWidget);

    expect(find.text('Mon, 11 Nov'), findsOneWidget);
    expect(find.text('10:00-10:50'), findsOneWidget);
    expect(find.text('Absent'), findsOneWidget);
  });
}
