import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vitap_pulse/core/network/vtop_direct_scraper.dart';
import 'package:vitap_pulse/core/providers/core_providers.dart';
import 'package:vitap_pulse/core/services/downloads/downloaded_item.dart';
import 'package:vitap_pulse/core/services/downloads/downloads_service.dart';
import 'package:vitap_pulse/core/theme/tokens.dart';
import 'package:vitap_pulse/features/attendance/model/attendance_item.dart';
import 'package:vitap_pulse/features/auth/viewmodel/semester_viewmodel.dart';
import 'package:vitap_pulse/features/course_page/view/pages/course_page_screen.dart';
import 'package:vitap_pulse/features/dashboard/model/dashboard_data.dart';
import 'package:vitap_pulse/features/dashboard/viewmodel/dashboard_viewmodel.dart';
import 'package:vitap_pulse/features/downloads/view/pages/downloads_page.dart';
import 'package:vitap_pulse/features/academics/model/academic_models.dart';
import 'package:vitap_pulse/core/models/semester_info.dart';
import 'package:vitap_pulse/core/models/student_profile.dart';
import 'package:vitap_pulse/core/models/user_session.dart';
import 'package:vitap_pulse/features/auth/viewmodel/auth_viewmodel.dart';

class _TestAuthViewModel extends AuthViewModel {
  @override
  AsyncValue<AuthState> build() => const AsyncData(
        AuthAuthenticated(
          UserSession(
            registrationNumber: '23BCE0001',
            cookie: 'demo_cookie',
            csrfToken: 'demo_csrf',
            userAgent: 'TestAgent',
          ),
        ),
      );
}

class _TestDownloadsNotifier extends DownloadsNotifier {
  final List<DownloadedItem> _items;
  _TestDownloadsNotifier(this._items);

  @override
  Future<List<DownloadedItem>> build() async => _items;
}

class _TestSelectedSemesterNotifier extends SelectedSemesterNotifier {
  @override
  SemesterInfo? build() => const SemesterInfo(
        id: 'AP2026271',
        name: 'Fall Semester 2026-27',
      );
}

class _TestDashboardNotifier extends DashboardViewModel {
  final DashboardData _data;
  _TestDashboardNotifier(this._data);

  @override
  AsyncValue<DashboardData> build() => AsyncData(_data);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('VTOP Scrapers for Outpass & Course Page', () {
    test('parseGeneralOutingsHtml extracts downloadUrl from anchor', () {
      const html = '''
      <table id="BookingRequests">
        <tr>
          <th>S.No</th><th>Reg</th><th>Place</th><th>Purpose</th>
          <th>FromDate</th><th>FromTime</th><th>ToDate</th><th>ToTime</th>
          <th>Extra</th><th>Status</th><th>Action</th>
        </tr>
        <tr>
          <td>1</td><td>23BCE0001</td><td>Vijayawada</td><td>Bank</td>
          <td>20-Nov-2026</td><td>09:00 AM</td><td>20-Nov-2026</td><td>06:00 PM</td>
          <td>-</td><td>Approved</td>
          <td><a data-url="/vtop/hostel/downloadOutingPass/OUT123">Download</a></td>
        </tr>
      </table>
      ''';

      final passes = VtopDirectScraper.parseGeneralOutingsHtml(html);
      expect(passes.length, 1);
      expect(passes.first.id, 'OUT123');
      expect(passes.first.downloadUrl, '/vtop/hostel/downloadOutingPass/OUT123');
      expect(passes.first.isApproved, isTrue);
    });

    test('parseCoursePageCoursesHtml and parseCourseMaterialsHtml parse links', () {
      const coursesHtml = '''
      <select id="courseCode">
        <option value="">-- Choose Course --</option>
        <option value="CSE2001_ETH">CSE2001 - Object Oriented Programming</option>
      </select>
      ''';
      final courses = VtopDirectScraper.parseCoursePageCoursesHtml(coursesHtml);
      expect(courses.length, 1);
      expect(courses.first.courseCode, 'CSE2001');
      expect(courses.first.courseTitle, 'Object Oriented Programming');
      expect(courses.first.classId, 'CSE2001_ETH');

      const materialsHtml = '''
      <table>
        <tr><th>S.No</th><th>Date</th><th>Topic</th><th>Material</th></tr>
        <tr>
          <td>1</td><td>12-Aug-2026</td><td>Inheritance & Polymorphism</td>
          <td><a href="/vtop/academics/common/downloadCourseMaterial/101">Module 1 Slides</a></td>
        </tr>
      </table>
      ''';
      final mats = VtopDirectScraper.parseCourseMaterialsHtml(
        materialsHtml,
        'CSE2001',
        'Object Oriented Programming',
      );
      expect(mats.length, 1);
      expect(mats.first.title, 'Module 1 Slides');
      expect(mats.first.topic, 'Inheritance & Polymorphism');
      expect(
        mats.first.downloadUrl,
        '/vtop/academics/common/downloadCourseMaterial/101',
      );
    });

    test('parseCourseTeachersHtml ignores semester dropdown and parses faculty rows', () {
      const tableHtml = '''
      <select id="semesterSubId" name="semesterSubId">
        <option value="AP2026271">Fall Semester 2026-27</option>
        <option value="AP2025262">Winter Semester 2025-26</option>
      </select>
      <table>
        <tr>
          <th>Sl.No</th><th>Class ID</th><th>Slot</th><th>Faculty</th><th>Action</th>
        </tr>
        <tr>
          <td>1</td><td>AP2026271001</td><td>A1+TA1</td><td>Dr. Arvind Kumar</td>
          <td><button onclick="processViewStudentCourseDetail('EMP101', 'AP2026271001')">View</button></td>
        </tr>
      </table>
      ''';

      final teachers = VtopDirectScraper.parseCourseTeachersHtml(tableHtml);
      expect(teachers.length, 1);
      expect(teachers.first.facultyName, 'Dr. Arvind Kumar');
      expect(teachers.first.slot, 'A1+TA1');
      expect(teachers.first.classId, 'AP2026271001');
      expect(teachers.first.erpId, 'EMP101');
    });

    test('parses real VTOP Course Page courses, 9-col teachers & vtopDownload materials', () {
      const coursesHtml = '''
      <select id="courseCode" name="courseCode">
        <option value="">-- Choose Course --</option>
        <option value="AP2025264000388">CSE1008 - Theory of Computation - TH</option>
        <option value="AP2025264000421">CSE4004 - Web Technologies - ELA</option>
      </select>
      ''';
      final courses = VtopDirectScraper.parseCoursePageCoursesHtml(coursesHtml);
      expect(courses.length, 2);
      expect(courses[0].courseCode, 'CSE1008');
      expect(courses[0].courseTitle, 'Theory of Computation');
      expect(courses[0].courseType, 'TH');
      expect(courses[0].classId, 'AP2025264000388');
      expect(courses[1].courseType, 'ELA');

      const slotsHtml = '''
      <table>
        <tr>
          <th>Sl.No.</th><th>Class Group</th><th>Course Code</th><th>Course Title</th>
          <th>Course Type</th><th>Class Id</th><th>Slot</th><th>Faculty</th><th>View</th>
        </tr>
        <tr>
          <td>1</td><td>ALL</td><td>CSE1008</td><td>Theory of Computation</td>
          <td>TH</td><td>AP2025264000449</td><td>A1/TA1/TAA1</td>
          <td>70001 - Test Faculty - SCOPE</td>
          <td>
            <button onclick="javascript: processViewStudentCourseDetail('AP2025264','70001','AP2025264000449');">View</button>
          </td>
        </tr>
      </table>
      ''';
      final teachers = VtopDirectScraper.parseCourseTeachersHtml(slotsHtml);
      expect(teachers.length, 1);
      expect(teachers.first.erpId, '70001');
      expect(teachers.first.classId, 'AP2025264000449');
      expect(teachers.first.slot, 'A1/TA1/TAA1');
      expect(teachers.first.courseType, 'TH');
      expect(teachers.first.facultyName, 'Test Faculty - SCOPE');

      const detailHtml = '''
      <div>
        <a href="javascript:vtopDownload('academics/common/allCourseMeterialDownload/1/1/AP2025264/AP2025264000421')">Download All</a>
        <a href="javascript:vtopDownload('courseSyllabusDownload/AM_CSE1008_00200/TH')">Course Syllabus</a>
      </div>
      <table>
        <tr>
          <th>Sl.No.</th><th>Lecture Date</th><th>Lecture Day</th><th>Lecture Topic</th><th>Reference Material</th>
        </tr>
        <tr>
          <td>1</td>
          <td><span>10-Dec-2025</span><span>[10-12-2025]</span></td>
          <td>Wednesday</td>
          <td>Finite Automata Introduction</td>
          <td>
            <a href="javascript:vtopDownload('downloadPdf/AP2025264/AP2025264000421/19/10-12-2025')">Lecture 1 Notes</a>
          </td>
        </tr>
      </table>
      ''';
      final materials = VtopDirectScraper.parseCourseMaterialsHtml(
        detailHtml,
        'CSE1008',
        'Theory of Computation',
      );
      expect(materials.length, 2);
      expect(materials[0].title, 'Lecture 1 Notes');
      expect(materials[0].topic, 'Finite Automata Introduction');
      expect(materials[0].date, '10-Dec-2025');
      expect(
        materials[0].downloadUrl,
        '/vtop/downloadPdf/AP2025264/AP2025264000421/19/10-12-2025',
      );
      expect(materials[1].title, 'Course Syllabus');
      expect(
        materials[1].downloadUrl,
        '/vtop/courseSyllabusDownload/AM_CSE1008_00200/TH',
      );
    });
  });

  group('DownloadsPage & CoursePageScreen', () {
    testWidgets('DownloadsPage swipes and taps between Materials and Passes',
        (tester) async {
      final tempDir = Directory.systemTemp.createTempSync('pulse_dl_test_');
      addTearDown(() => tempDir.deleteSync(recursive: true));

      final matFile = File('${tempDir.path}/CSE2001_Mod1.pdf')
        ..writeAsBytesSync([1, 2, 3, 4]);
      final matFile2 = File('${tempDir.path}/CSE2001_Mod2.pdf')
        ..writeAsBytesSync([1, 2, 3, 4]);
      final matFile3 = File('${tempDir.path}/CSE1008_Mod1.pdf')
        ..writeAsBytesSync([1, 2, 3, 4]);
      final passFile = File('${tempDir.path}/General_Outpass.pdf')
        ..writeAsBytesSync([5, 6, 7, 8, 9]);

      final mockItems = [
        DownloadedItem(
          id: 'mat_1',
          title: 'Module 1 - Lecture Notes',
          subtitle: 'CSE2001 · Core Foundations',
          courseName: 'CSE2001 · Object Oriented Programming',
          fileName: 'CSE2001_Mod1.pdf',
          filePath: matFile.path,
          category: DownloadCategory.materials,
          sizeBytes: 2048,
          downloadedAt: DateTime(2026, 11, 20),
        ),
        DownloadedItem(
          id: 'mat_2',
          title: 'Module 2 - Inheritance',
          subtitle: 'CSE2001 · OOP',
          courseName: 'CSE2001 · Object Oriented Programming',
          fileName: 'CSE2001_Mod2.pdf',
          filePath: matFile2.path,
          category: DownloadCategory.materials,
          sizeBytes: 3072,
          downloadedAt: DateTime(2026, 11, 20),
        ),
        DownloadedItem(
          id: 'mat_3',
          title: 'Finite Automata',
          subtitle: 'CSE1008 · Intro',
          courseName: 'CSE1008 · Theory of Computation',
          fileName: 'CSE1008_Mod1.pdf',
          filePath: matFile3.path,
          category: DownloadCategory.materials,
          sizeBytes: 1024,
          downloadedAt: DateTime(2026, 11, 19),
        ),
        DownloadedItem(
          id: 'pass_1',
          title: 'Vijayawada (General)',
          subtitle: 'General · 20-Nov-2026 · Approved',
          fileName: 'General_Outpass.pdf',
          filePath: passFile.path,
          category: DownloadCategory.passes,
          sizeBytes: 4096,
          downloadedAt: DateTime(2026, 11, 21),
        ),
      ];

      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            downloadsProvider.overrideWith(() => _TestDownloadsNotifier(mockItems)),
          ],
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            home: const DownloadsPage(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Materials'), findsOneWidget);
      expect(find.text('Passes'), findsOneWidget);
      expect(
        find.text('CSE2001 · Object Oriented Programming'),
        findsOneWidget,
      );
      expect(find.text('CSE1008 · Theory of Computation'), findsOneWidget);
      expect(find.text('Module 1 - Lecture Notes'), findsOneWidget);
      expect(find.text('Module 2 - Inheritance'), findsOneWidget);
      expect(find.text('Finite Automata'), findsOneWidget);

      // Tapping a subject section header collapses and re-expands only that subject's files
      await tester.tap(find.text('CSE2001 · Object Oriented Programming'));
      await tester.pumpAndSettle();
      expect(find.text('Module 1 - Lecture Notes'), findsNothing);
      expect(find.text('Finite Automata'), findsOneWidget);

      await tester.tap(find.text('CSE2001 · Object Oriented Programming'));
      await tester.pumpAndSettle();
      expect(find.text('Module 1 - Lecture Notes'), findsOneWidget);

      // Swipe left to Passes tab
      await tester.fling(find.byType(PageView), const Offset(-400, 0), 1000);
      await tester.pumpAndSettle();
      expect(find.text('Vijayawada (General)'), findsOneWidget);

      // Tap back to Materials tab
      await tester.tap(find.text('Materials'));
      await tester.pumpAndSettle();
      expect(find.text('Module 1 - Lecture Notes'), findsOneWidget);
    });

    testWidgets('CoursePageScreen displays semester courses and batch download',
        (tester) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();

      const dashboard = DashboardData(
        profile: StudentProfile(
          applicationNumber: 'APP1',
          registrationNumber: '23BCE0001',
          studentName: 'Test Student',
          dob: '01-01-2005',
          gender: 'M',
          bloodGroup: 'O+',
          email: 'test@vitapstudent.ac.in',
        ),
        attendance: [
          AttendanceItem(
            classNumber: 'AP2026271001',
            courseId: 'C1',
            courseCode: 'CSE2001',
            courseName: 'Object Oriented Programming',
            courseType: 'Theory',
            courseTypeCode: 'ETH',
            courseSlot: 'A1+TA1',
            faculty: 'Dr. Smith',
            attendedClasses: 18,
            totalClasses: 20,
            attendancePercentage: 90.0,
            debarStatus: 'Allowed',
          ),
          AttendanceItem(
            courseId: 'C2',
            classNumber: 'AP2026271002',
            courseCode: 'CSE2001',
            courseName: 'Object Oriented Programming Lab',
            courseType: 'Lab',
            courseTypeCode: 'ELA',
            courseSlot: 'L1+L2',
            faculty: 'Dr. Lab Faculty',
            attendedClasses: 10,
            totalClasses: 10,
            attendancePercentage: 100.0,
            debarStatus: 'Allowed',
          ),
        ],
        timetable: {},
        gradeHistory: GradeHistory(
          cgpa: 9.0,
          creditsRegistered: 20,
          creditsEarned: 20,
          courses: [],
        ),
        marks: [],
        examSchedule: [],
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            authViewModelProvider.overrideWith(_TestAuthViewModel.new),
            selectedSemesterProvider.overrideWith(
              _TestSelectedSemesterNotifier.new,
            ),
            dashboardViewModelProvider.overrideWith(
              () => _TestDashboardNotifier(dashboard),
            ),
            downloadsProvider.overrideWith(() => _TestDownloadsNotifier(const [])),
          ],
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            home: const CoursePageScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Course Page'), findsOneWidget);
      expect(find.text('Download All Semester Materials'), findsOneWidget);
      expect(find.text('Object Oriented Programming'), findsOneWidget);

      // Expand grouped CSE2001 card -> shows Theory and Lab sections with faculties
      await tester.tap(find.text('Object Oriented Programming'));
      await tester.pumpAndSettle();
      expect(find.text('Theory'), findsAtLeastNWidgets(1));
      expect(find.text('Lab'), findsAtLeastNWidgets(1));
      expect(find.text('Dr. Arvind Kumar'), findsAtLeastNWidgets(1));

      await tester.tap(find.text('Dr. Arvind Kumar').first);
      await tester.pumpAndSettle();
      expect(find.text('FACULTY MATERIALS'), findsOneWidget);
      expect(find.text('Download All Materials'), findsOneWidget);
      expect(find.text('Course Syllabus & Outcomes'), findsOneWidget);
    });
  });
}
