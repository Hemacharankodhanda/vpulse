import 'dart:convert';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:fpdart/fpdart.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../core/errors/failure.dart';
import '../../../core/models/student_profile.dart';
import '../../../core/models/user_session.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/vtop_direct_scraper.dart';
import '../../../core/services/vtop/vtop_service.dart';
import '../../academics/model/academic_models.dart';
import '../../attendance/model/attendance_item.dart';
import '../../timetable/model/timetable_class.dart';
import '../model/dashboard_data.dart';

abstract interface class DashboardRepository {
  Future<Either<Failure, DashboardData>> fetchDashboardData({
    UserSession? session,
    String? semesterSubId,
  });

  DashboardData? getCachedData(String? semesterSubId);
}

class RemoteDashboardRepository implements DashboardRepository {
  final SharedPreferences _preferences;
  final VtopClientService _vtopService;
  final FlutterSecureStorage _secureStorage;

  static const String _baseCacheKey = 'cached_dashboard_data_v1';

  RemoteDashboardRepository(
    ApiClient? apiClient,
    VtopDirectScraper? scraper,
    this._preferences, [
    VtopClientService? vtopService,
    FlutterSecureStorage? secureStorage,
  ])  : _vtopService = vtopService ?? VtopClientService.instance,
        _secureStorage = secureStorage ?? const FlutterSecureStorage();

  @override
  DashboardData? getCachedData(String? semesterSubId) {
    String activeSemId = (semesterSubId ?? '').trim();
    if (activeSemId.isEmpty) {
      activeSemId = _preferences.getString('selected_vtop_semester_id') ?? '';
    }
    final cacheKey = activeSemId.isNotEmpty
        ? '${_baseCacheKey}_$activeSemId'
        : _baseCacheKey;
    return _getCachedDashboardData(cacheKey);
  }

  @override
  Future<Either<Failure, DashboardData>> fetchDashboardData({
    UserSession? session,
    String? semesterSubId,
  }) async {
    String? savedUser = session?.registrationNumber;
    String? savedPass;
    try {
      savedUser = await _secureStorage.read(key: 'vtop_saved_username') ?? savedUser;
      savedPass = await _secureStorage.read(key: 'vtop_saved_password');
    } catch (_) {}

    if (session == null && (savedUser == null || savedPass == null)) {
      final cached = getCachedData(semesterSubId);
      if (cached != null) return Right(cached);
      return const Left(AuthenticationFailure('No active VTOP session found.'));
    }

    // Live student data via VtopClientService (Zero mock fallback)
    String activeSemId = (semesterSubId ?? '').trim();
    if (activeSemId.isEmpty) {
      activeSemId = _preferences.getString('selected_vtop_semester_id') ?? '';
    }

    // If active semester is still unknown, fetch semesters list from VTOP and select the first
    if (activeSemId.isEmpty) {
      try {
        final sems = await _vtopService.fetchSemesters(
          username: savedUser,
          password: savedPass,
        );
        if (sems.isNotEmpty) {
          activeSemId = sems.first.id;
          await _preferences.setString('selected_vtop_semester_id', activeSemId);
          await _preferences.setString('selected_vtop_semester_name', sems.first.name);
        }
      } catch (_) {}
    }

    final cacheKey = activeSemId.isNotEmpty
        ? '${_baseCacheKey}_$activeSemId'
        : _baseCacheKey;

    try {
      final regNumber = session?.registrationNumber ?? savedUser ?? '';

      // Execute requests sequentially to avoid VTOP session & CSRF token race conditions
      final profile = await _vtopService
          .fetchProfile(username: savedUser, password: savedPass)
          .catchError((_) => StudentProfile(
                applicationNumber: '',
                registrationNumber: regNumber,
                studentName: regNumber,
                dob: '',
                gender: '',
                bloodGroup: '',
                email: '',
              ));

      final attendance = await _vtopService
          .fetchAttendance(activeSemId, username: savedUser, password: savedPass)
          .catchError((_) => <AttendanceItem>[]);

      final timetable = await _vtopService
          .fetchTimetable(activeSemId, username: savedUser, password: savedPass)
          .catchError((_) => <String, List<TimetableClass>>{});

      final gradeHistory = await _vtopService
          .fetchGradeHistory(username: savedUser, password: savedPass)
          .catchError((_) => const GradeHistory(
                cgpa: 0.0,
                creditsEarned: 0,
                creditsRegistered: 0,
                courses: [],
              ));

      final marks = await _vtopService
          .fetchMarks(activeSemId, username: savedUser, password: savedPass)
          .catchError((_) => <CourseMarks>[]);

      final examSchedule = await _vtopService
          .fetchExamSchedule(activeSemId, username: savedUser, password: savedPass)
          .catchError((_) => <ExamScheduleGroup>[]);

      final cached = _getCachedDashboardData(cacheKey) ?? _getCachedDashboardData(_baseCacheKey);

      final hasLiveTimetable =
          timetable.values.any((dayClasses) => dayClasses.isNotEmpty);
      final effectiveProfile = (profile.studentName.isNotEmpty && profile.studentName != regNumber)
          ? profile
          : (cached?.profile ?? profile);
      final effectiveAttendance = attendance.isNotEmpty ? attendance : (cached?.attendance ?? attendance);
      final effectiveTimetable = hasLiveTimetable ? timetable : (cached?.timetable ?? timetable);
      final effectiveGradeHistory = (gradeHistory.courses.isNotEmpty || gradeHistory.cgpa > 0)
          ? gradeHistory
          : (cached?.gradeHistory ?? gradeHistory);
      final effectiveMarks = marks.isNotEmpty ? marks : (cached?.marks ?? marks);
      final effectiveExamSchedule = examSchedule.isNotEmpty ? examSchedule : (cached?.examSchedule ?? examSchedule);

      final dashboard = DashboardData(
        profile: effectiveProfile,
        attendance: effectiveAttendance,
        timetable: effectiveTimetable,
        gradeHistory: effectiveGradeHistory,
        examSchedule: effectiveExamSchedule,
        marks: effectiveMarks,
      );

      final hasEffectiveTimetable =
          effectiveTimetable.values.any((dayClasses) => dayClasses.isNotEmpty);

      // Only persist if we have valid data (never wipe existing valid cache with completely empty data)
      if (effectiveAttendance.isNotEmpty || hasEffectiveTimetable || effectiveGradeHistory.courses.isNotEmpty) {
        final encoded = jsonEncode({
          'profile': effectiveProfile.toJson(),
          'attendance': effectiveAttendance.map((e) => e.toJson()).toList(),
          'timetable': effectiveTimetable.map((k, v) => MapEntry(k, v.map((e) => e.toJson()).toList())),
          'gradeHistory': effectiveGradeHistory.toJson(),
          'marks': effectiveMarks.map((m) => m.toJson()).toList(),
          'examSchedule': effectiveExamSchedule.map((e) => e.toJson()).toList(),
        });
        await _preferences.setString(cacheKey, encoded);
        if (cacheKey != _baseCacheKey) {
          await _preferences.setString(_baseCacheKey, encoded);
        }
      }

      return Right(dashboard);
    } catch (e) {
      final cached = _getCachedDashboardData(cacheKey) ?? _getCachedDashboardData(_baseCacheKey);
      if (cached != null) return Right(cached);
      return Left(UnexpectedFailure('Failed to fetch VTOP data: $e'));
    }
  }

  DashboardData? _getCachedDashboardData(String key) {
    final raw = _preferences.getString(key) ?? _preferences.getString(_baseCacheKey);
    if (raw == null || raw.isEmpty) return null;
    try {
      final json = jsonDecode(raw) as Map<String, dynamic>;
      final profile = StudentProfile.fromJson(json['profile'] as Map<String, dynamic>);
      final attendance = (json['attendance'] as List<dynamic>? ?? [])
          .map((e) => AttendanceItem.fromJson(e as Map<String, dynamic>))
          .toList();
      final timetableRaw = json['timetable'] as Map<String, dynamic>? ?? {};
      final Map<String, List<TimetableClass>> timetable = {};
      timetableRaw.forEach((day, list) {
        if (list is List<dynamic>) {
          timetable[day] = list
              .map((e) => TimetableClass.fromJson(e as Map<String, dynamic>, day: day))
              .toList();
        }
      });

      final gradeHistoryRaw = json['gradeHistory'] as Map<String, dynamic>? ?? {};
      final gradeHistory = GradeHistory.fromJson(gradeHistoryRaw);

      final marksRaw = json['marks'] as List<dynamic>? ?? [];
      final marks = marksRaw
          .map((e) => CourseMarks.fromJson(e as Map<String, dynamic>))
          .toList();

      final examRaw = json['examSchedule'] as List<dynamic>? ?? [];
      final examSchedule = examRaw
          .map((e) => ExamScheduleGroup.fromJson(e as Map<String, dynamic>))
          .toList();

      return DashboardData(
        profile: profile,
        attendance: attendance,
        timetable: timetable,
        gradeHistory: gradeHistory,
        examSchedule: examSchedule,
        marks: marks,
      );
    } catch (_) {
      return null;
    }
  }
}
