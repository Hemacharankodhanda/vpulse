import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vitap_pulse/core/models/student_profile.dart';
import 'package:vitap_pulse/core/models/user_session.dart';
import 'package:vitap_pulse/core/network/api_client.dart';
import 'package:vitap_pulse/core/services/vtop/vtop_service.dart';
import 'package:vitap_pulse/features/academics/model/academic_models.dart';
import 'package:vitap_pulse/features/attendance/model/attendance_item.dart';
import 'package:vitap_pulse/features/dashboard/repository/dashboard_repository.dart';
import 'package:vitap_pulse/features/timetable/model/timetable_class.dart';

class MockApiClient extends Mock implements ApiClient {}
class MockVtopClientService extends Mock implements VtopClientService {}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late SharedPreferences prefs;
  late MockApiClient mockApi;
  late MockVtopClientService mockVtop;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    mockApi = MockApiClient();
    mockVtop = MockVtopClientService();
  });

  test('RemoteDashboardRepository preserves cached attendance and timetable when live fetch fails/returns empty', () async {
    final repo = RemoteDashboardRepository(
      mockApi,
      null,
      prefs,
      mockVtop,
    );

    const session = UserSession(
      registrationNumber: '21BCE1234',
      cookie: 'test_cookie',
      csrfToken: 'test_csrf',
      userAgent: 'TestUserAgent',
    );

    // Pre-populate preferences with valid cached data
    await prefs.setString(
      'cached_dashboard_data_v1',
      '''
      {
        "profile": {
          "application_number": "APP123",
          "registration_number": "21BCE1234",
          "student_name": "STUDENT NAME",
          "dob": "01/01/2003",
          "gender": "M",
          "blood_group": "O+",
          "email": "student@vitap.ac.in"
        },
        "attendance": [
          {
            "class_number": "1001",
            "course_code": "CSE1001",
            "course_name": "Problem Solving and Programming",
            "course_type": "Embedded Theory",
            "course_type_code": "ETH",
            "course_slot": "A1",
            "faculty": "Dr. Faculty",
            "total_classes": 30,
            "attended_classes": 27,
            "attendance_percentage": 90.0,
            "debar_status": "Eligible",
            "course_id": "CSE1001_A1"
          }
        ],
        "timetable": {
          "Monday": [
            {
              "course_code": "CSE1001",
              "course_name": "Problem Solving",
              "course_type": "Theory",
              "slot": "A1",
              "venue": "AB1-101",
              "faculty": "Dr. Faculty",
              "day": "Monday",
              "start_time": "09:00",
              "end_time": "09:50"
            }
          ]
        },
        "gradeHistory": {
          "cgpa": 9.2,
          "creditsEarned": 80,
          "creditsRegistered": 80,
          "courses": []
        },
        "marks": [],
        "examSchedule": []
      }
      ''',
    );

    // Mock live calls failing or returning empty
    when(() => mockVtop.fetchProfile(username: any(named: 'username'), password: any(named: 'password')))
        .thenAnswer((_) async => const StudentProfile(
              applicationNumber: '',
              registrationNumber: '21BCE1234',
              studentName: '21BCE1234',
              dob: '',
              gender: '',
              bloodGroup: '',
              email: '',
            ));
    when(() => mockVtop.fetchAttendance(any(), username: any(named: 'username'), password: any(named: 'password')))
        .thenAnswer((_) async => <AttendanceItem>[]);
    when(() => mockVtop.fetchTimetable(any(), username: any(named: 'username'), password: any(named: 'password')))
        .thenAnswer((_) async => <String, List<TimetableClass>>{
              'Monday': [],
              'Tuesday': [],
              'Wednesday': [],
              'Thursday': [],
              'Friday': [],
              'Saturday': [],
              'Sunday': [],
            });
    when(() => mockVtop.fetchGradeHistory(username: any(named: 'username'), password: any(named: 'password')))
        .thenAnswer((_) async => const GradeHistory(cgpa: 0.0, creditsEarned: 0, creditsRegistered: 0, courses: []));
    when(() => mockVtop.fetchMarks(any(), username: any(named: 'username'), password: any(named: 'password')))
        .thenAnswer((_) async => <CourseMarks>[]);
    when(() => mockVtop.fetchExamSchedule(any(), username: any(named: 'username'), password: any(named: 'password')))
        .thenAnswer((_) async => <ExamScheduleGroup>[]);

    final result = await repo.fetchDashboardData(session: session, semesterSubId: 'AP2025261');

    expect(result.isRight(), isTrue);
    result.match(
      (failure) => fail('Expected Right but got Left: $failure'),
      (dashboard) {
        // Attendance and timetable must NOT be wiped with empty lists!
        expect(dashboard.attendance.isNotEmpty, isTrue);
        expect(dashboard.attendance.first.courseCode, 'CSE1001');
        expect(dashboard.attendance.first.attendancePercentage, 90.0);
        expect(dashboard.timetable['Monday']?.isNotEmpty, isTrue);
        expect(dashboard.profile.studentName, 'STUDENT NAME');
      },
    );
  });

  test('RemoteDashboardRepository returns cached semester data when session is null', () async {
    final repo = RemoteDashboardRepository(
      mockApi,
      null,
      prefs,
      mockVtop,
    );

    // Save under semester-specific cache key
    await prefs.setString(
      'cached_dashboard_data_v1_AP2025261',
      '''
      {
        "profile": {
          "application_number": "APP123",
          "registration_number": "21BCE1234",
          "student_name": "STUDENT NAME",
          "dob": "01/01/2003",
          "gender": "M",
          "blood_group": "O+",
          "email": "student@vitap.ac.in"
        },
        "attendance": [
          {
            "class_number": "1001",
            "course_code": "CSE1001",
            "course_name": "Problem Solving and Programming",
            "course_type": "Embedded Theory",
            "course_type_code": "ETH",
            "course_slot": "A1",
            "faculty": "Dr. Faculty",
            "total_classes": 30,
            "attended_classes": 27,
            "attendance_percentage": 90.0,
            "debar_status": "Eligible",
            "course_id": "CSE1001_A1"
          }
        ],
        "timetable": {},
        "gradeHistory": {
          "cgpa": 9.2,
          "creditsEarned": 80,
          "creditsRegistered": 80,
          "courses": []
        },
        "marks": [],
        "examSchedule": []
      }
      ''',
    );

    final result = await repo.fetchDashboardData(session: null, semesterSubId: 'AP2025261');
    expect(result.isRight(), isTrue);
    result.match(
      (failure) => fail('Expected Right but got Left: $failure'),
      (dashboard) {
        expect(dashboard.attendance.isNotEmpty, isTrue);
        expect(dashboard.attendance.first.courseCode, 'CSE1001');
      },
    );
  });
}
