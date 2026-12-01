import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:fpdart/fpdart.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../core/errors/failure.dart';
import '../../../core/models/user_session.dart';
import '../../../core/network/api_client.dart';
import '../../../core/services/vtop/vtop_service.dart';
import '../model/attendance_item.dart';

abstract interface class AttendanceRepository {
  Future<Either<Failure, List<AttendanceItem>>> getAttendance({
    UserSession? session,
    String semSubId = 'CURRENT',
  });

  Future<Either<Failure, List<AttendanceDetailRecord>>> getAttendanceDetail({
    UserSession? session,
    required String courseId,
    required String courseType,
    String semSubId = 'CURRENT',
  });
}

class RemoteAttendanceRepository implements AttendanceRepository {
  final ApiClient _apiClient;
  final VtopClientService _vtopService;
  final SharedPreferences? _preferences;
  final FlutterSecureStorage? _secureStorage;

  RemoteAttendanceRepository(
    this._apiClient, [
    VtopClientService? vtopService,
    this._preferences,
    this._secureStorage,
  ]) : _vtopService = vtopService ?? VtopClientService.instance;

  @override
  Future<Either<Failure, List<AttendanceItem>>> getAttendance({
    UserSession? session,
    String semSubId = 'CURRENT',
  }) async {
    if (session != null) {
      try {
        final semId = (semSubId.isNotEmpty && semSubId != 'CURRENT')
            ? semSubId
            : (_preferences?.getString('selected_vtop_semester_id') ?? '');
        final savedUser = await _secureStorage?.read(key: 'vtop_saved_username') ?? session.registrationNumber;
        final savedPass = await _secureStorage?.read(key: 'vtop_saved_password');

        final items = await _vtopService.fetchAttendance(
          semId,
          username: savedUser,
          password: savedPass,
        );
        return Right(items);
      } catch (e) {
        return Left(UnexpectedFailure('Failed to fetch live attendance: $e'));
      }
    }

    final result = await _apiClient.post(
      '/student/attendance',
      session: session,
      body: {'sem_sub_id': semSubId},
    );

    return result.fold(
      Left.new,
      (data) {
        if (data is! List<dynamic>) {
          return const Left(ParsingFailure('Attendance response was not a list.'));
        }
        try {
          final items = data
              .map((e) => AttendanceItem.fromJson(e as Map<String, dynamic>))
              .toList();
          return Right(items);
        } catch (e) {
          return Left(ParsingFailure('Failed to parse attendance records: $e'));
        }
      },
    );
  }

  @override
  Future<Either<Failure, List<AttendanceDetailRecord>>> getAttendanceDetail({
    UserSession? session,
    required String courseId,
    required String courseType,
    String semSubId = 'CURRENT',
  }) async {
    if (session != null) {
      try {
        final semId = (semSubId.isNotEmpty && semSubId != 'CURRENT')
            ? semSubId
            : (_preferences?.getString('selected_vtop_semester_id') ?? '');
        final savedUser = await _secureStorage?.read(key: 'vtop_saved_username') ?? session.registrationNumber;
        final savedPass = await _secureStorage?.read(key: 'vtop_saved_password');

        final items = await _vtopService.fetchAttendanceDetail(
          semesterSubId: semId,
          courseId: courseId,
          courseType: courseType,
          username: savedUser,
          password: savedPass,
        );
        return Right(items);
      } catch (e) {
        return Left(UnexpectedFailure('Failed to fetch attendance register: $e'));
      }
    }

    final result = await _apiClient.post(
      '/student/attendance_detail',
      session: session,
      body: {
        'sem_sub_id': semSubId,
        'course_id': courseId,
        'course_type': courseType,
      },
    );

    return result.fold(
      Left.new,
      (data) {
        if (data is! List<dynamic>) {
          return const Left(ParsingFailure('Detailed attendance register was not a list.'));
        }
        try {
          final items = data
              .map((e) => AttendanceDetailRecord.fromJson(e as Map<String, dynamic>))
              .toList();
          return Right(items);
        } catch (e) {
          return Left(ParsingFailure('Failed to parse attendance detail entries: $e'));
        }
      },
    );
  }
}
