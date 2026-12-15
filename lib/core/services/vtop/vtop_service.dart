import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:crypto/crypto.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../features/academics/model/academic_models.dart';
import '../../../features/attendance/model/attendance_item.dart';
import '../../../features/campus/model/campus_models.dart';
import '../../../features/course_page/model/course_page_models.dart';
import '../../../features/timetable/model/timetable_class.dart';
import '../../models/semester_info.dart';
import '../../models/student_profile.dart';
import '../../utils/single_flight.dart';
import 'vtop_client.dart';

final vtopClientServiceProvider = Provider<VtopClientService>((ref) {
  return VtopClientService.instance;
});

/// Singleton service managing VTOP client instances and persistent sessions.
///
/// Ported directly from `vitap_student_app` (`vtop_service.dart`):
/// - Automatic session expiry detection (15-minute timeout)
/// - Proactive session renewal before expiry (14-minute threshold)
/// - Single-flight deduplication to avoid duplicate OTPs
/// - Transparent OTP handling via Completer pattern
/// - Automatic retry mechanism on session expiry
class VtopClientService {
  static VtopClientService? _instance;
  VtopClient? _client;
  bool _isInitialized = false;
  bool _otpPending = false;
  String? _currentUsername;
  String? _currentPasswordDigest;
  DateTime? _sessionCreatedAt;
  Completer<void>? _otpCompleter;

  final SingleFlight<String, VtopClient> _loginFlight = SingleFlight<String, VtopClient>();
  int _generation = 0;

  final StreamController<void> _otpRequiredController = StreamController<void>.broadcast();
  final StreamController<String> _authFailureController = StreamController<String>.broadcast();

  static const Duration _sessionExpiryDuration = Duration(minutes: 15);
  static const Duration _sessionRefreshThreshold = Duration(minutes: 14);

  VtopClientService._();

  static VtopClientService get instance {
    _instance ??= VtopClientService._();
    return _instance!;
  }

  factory VtopClientService() => instance;

  String _digestOf(String value) => sha256.convert(utf8.encode(value)).toString();

  Stream<void> get onOtpRequired => _otpRequiredController.stream;
  Stream<String> get onAuthFailure => _authFailureController.stream;

  bool get isOtpPending => _otpPending;
  bool get isAuthenticated => _client?.isAuthenticated ?? false;
  VtopClient? get activeClient => _client;
  String? get activeCookieHeader => _client?.cookieHeader;
  String? get activeCsrfToken => _client?.csrfToken;

  Future<VtopClient> getClient({
    required String username,
    required String password,
  }) {
    final String passwordDigest = _digestOf(password);

    if (!_needsNewClient(username, passwordDigest)) {
      return Future<VtopClient>.value(_client!);
    }

    final String key = '$username:$passwordDigest';
    final Future<VtopClient>? joined = _loginFlight.pendingFor(key);
    if (joined != null) {
      return joined;
    }

    if (_loginFlight.isRunning) {
      resetClient();
    }

    return _claimLogin(
      key: key,
      username: username,
      password: password,
      passwordDigest: passwordDigest,
    );
  }

  bool _needsNewClient(String username, String passwordDigest) =>
      _client == null ||
      !_isInitialized ||
      _currentUsername != username ||
      _currentPasswordDigest != passwordDigest ||
      _isSessionNearExpiry();

  bool _isSessionNearExpiry() {
    if (_sessionCreatedAt == null) return true;
    final age = DateTime.now().difference(_sessionCreatedAt!);
    return age >= _sessionRefreshThreshold;
  }

  bool isSessionExpired() {
    if (_sessionCreatedAt == null) return true;
    final age = DateTime.now().difference(_sessionCreatedAt!);
    return age >= _sessionExpiryDuration;
  }

  Future<VtopClient> _claimLogin({
    required String key,
    required String username,
    required String password,
    required String passwordDigest,
  }) {
    final int generation = ++_generation;

    return _loginFlight.run(
      key,
      () => _initializeClient(
        username: username,
        password: password,
        generation: generation,
      ).then((_) => _client!),
    );
  }

  Future<void> _initializeClient({
    required String username,
    required String password,
    required int generation,
  }) async {
    try {
      _client = VtopClient(
        username: username,
        password: password,
      );

      await _client!.login();

      _throwIfSuperseded(generation);

      _currentUsername = username;
      _currentPasswordDigest = _digestOf(password);
      _sessionCreatedAt = DateTime.now();
      _isInitialized = true;
    } on VtopAuthenticationException catch (e) {
      _clearSessionIfCurrent(generation);
      _authFailureController.add(e.message);
      rethrow;
    } on VtopInvalidCredentialsException catch (e) {
      _clearSessionIfCurrent(generation);
      _authFailureController.add(e.message);
      rethrow;
    } on VtopLoginOtpRequiredException {
      _throwIfSuperseded(generation);

      _currentUsername = username;
      _currentPasswordDigest = _digestOf(password);
      _otpPending = true;
      _otpCompleter = Completer<void>();

      _otpRequiredController.add(null);

      try {
        await _otpCompleter!.future;
      } catch (e) {
        if (_clearSessionIfCurrent(generation)) {
          _otpPending = false;
          _otpCompleter = null;
        }
        rethrow;
      }
    } catch (e) {
      _clearSessionIfCurrent(generation);
      rethrow;
    }
  }

  bool _clearSessionIfCurrent(int generation) {
    if (_generation != generation) return false;
    _isInitialized = false;
    _client = null;
    _currentUsername = null;
    _currentPasswordDigest = null;
    _sessionCreatedAt = null;
    return true;
  }

  void _throwIfSuperseded(int generation) {
    if (_generation != generation) {
      throw const VtopAuthenticationException(
        'The session was reset while signing in. Please try again.',
      );
    }
  }

  Future<void> submitLoginOtp(String otpCode) async {
    if (!_otpPending || _client == null) {
      throw StateError('No OTP-pending session available.');
    }
    await _client!.verifyLoginOtp(otpCode);
    _otpPending = false;
    _isInitialized = true;
    _sessionCreatedAt = DateTime.now();
    final completer = _otpCompleter;
    _otpCompleter = null;
    completer?.complete();
  }

  Future<void> resendLoginOtp() async {
    if (!_otpPending || _client == null) {
      throw StateError('No OTP-pending session available.');
    }
    await _client!.resendLoginOtp();
  }

  void cancelOtp() => cancelLoginOtp();

  void cancelLoginOtp() {
    _otpPending = false;
    _otpCompleter?.completeError(const VtopAuthenticationException('OTP verification cancelled.'));
    _otpCompleter = null;
    resetClient();
  }

  void resetClient() {
    _generation++;
    _isInitialized = false;
    _client?.close();
    _client = null;
    _currentUsername = null;
    _currentPasswordDigest = null;
    _sessionCreatedAt = null;
    _loginFlight.clear();
    _inFlightSemesters = null;
  }

  /// Automatically retries a VTOP operation on session expiry or transient network drops
  Future<T> executeWithRetry<T>({
    required String username,
    required String password,
    required Future<T> Function(VtopClient client) operation,
    int maxRetries = 2,
  }) async {
    int attempts = 0;
    while (attempts < maxRetries) {
      try {
        attempts++;
        final client = await getClient(username: username, password: password);
        return await operation(client);
      } catch (e) {
        if (attempts >= maxRetries) rethrow;

        if (e is VtopSessionExpiredException) {
          if (!_otpPending) resetClient();
          await Future<void>.delayed(const Duration(milliseconds: 500));
        } else if (e is SocketException ||
            e is TimeoutException ||
            e is HttpException ||
            e is VtopNetworkException) {
          await Future<void>.delayed(const Duration(milliseconds: 500));
        } else {
          rethrow;
        }
      }
    }
    throw const VtopAuthenticationException('Max retries exceeded while communicating with VTOP.');
  }

  Future<VtopClient> refreshSession({
    required String username,
    required String password,
  }) {
    if (!_otpPending) {
      resetClient();
    }
    return getClient(username: username, password: password);
  }

  Future<T> _runWithAutoRelogin<T>({
    required Future<T> Function(VtopClient client) operation,
    String? username,
    String? password,
  }) async {
    if (_client != null && _isInitialized && !_isSessionNearExpiry()) {
      try {
        return await operation(_client!);
      } on VtopSessionExpiredException {
        if (!_otpPending) resetClient();
        if (username == null || password == null) rethrow;
      } catch (e) {
        if (username != null &&
            password != null &&
            (e is SocketException ||
                e is TimeoutException ||
                e is HttpException ||
                e is VtopNetworkException)) {
          // Fall through to executeWithRetry
        } else {
          rethrow;
        }
      }
    }

    if (username != null && password != null) {
      return await executeWithRetry(
        username: username,
        password: password,
        operation: operation,
      );
    }

    throw const VtopSessionExpiredException('No active VTOP session.');
  }

  // Convenience methods using active client:
  Future<List<SemesterInfo>>? _inFlightSemesters;

  Future<List<SemesterInfo>> fetchSemesters({String? username, String? password}) {
    if (_inFlightSemesters != null) {
      return _inFlightSemesters!;
    }
    final future = _fetchSemestersInternal(username: username, password: password);
    _inFlightSemesters = future;
    return future.whenComplete(() => _inFlightSemesters = null);
  }

  Future<List<SemesterInfo>> _fetchSemestersInternal({String? username, String? password}) async {
    // 1. If active client is present and initialized, attempt discovery
    if (_client != null && _isInitialized) {
      try {
        final sems = await _client!.getSemesters();
        if (sems.isNotEmpty) {
          return sems;
        }
      } on VtopSessionExpiredException {
        if (!_otpPending) resetClient();
      } catch (_) {}
    }

    // 2. If active client was empty or failed, and credentials are provided, retry with fresh login
    if (username != null && password != null) {
      return await executeWithRetry(
        username: username,
        password: password,
        operation: (client) => client.getSemesters(),
      );
    }

    if (_client != null && _isInitialized) {
      return await _client!.getSemesters();
    }

    throw const VtopSessionExpiredException('No active VTOP session.');
  }

  Future<List<AttendanceItem>> fetchAttendance(String semesterSubId, {String? username, String? password}) {
    return _runWithAutoRelogin(
      username: username,
      password: password,
      operation: (client) => client.getAttendance(semesterSubId),
    );
  }

  Future<Map<String, List<TimetableClass>>> fetchTimetable(String semesterSubId, {String? username, String? password}) {
    return _runWithAutoRelogin(
      username: username,
      password: password,
      operation: (client) => client.getTimetable(semesterSubId),
    );
  }

  Future<StudentProfile> fetchProfile({String? username, String? password}) {
    return _runWithAutoRelogin(
      username: username,
      password: password,
      operation: (client) => client.getProfile(),
    );
  }

  Future<GradeHistory> fetchGradeHistory({String? username, String? password}) {
    return _runWithAutoRelogin(
      username: username,
      password: password,
      operation: (client) => client.getGradeHistory(),
    );
  }

  Future<List<CourseMarks>> fetchMarks(String semesterSubId, {String? username, String? password}) {
    return _runWithAutoRelogin(
      username: username,
      password: password,
      operation: (client) => client.getMarks(semesterSubId),
    );
  }

  Future<List<ExamScheduleGroup>> fetchExamSchedule(String semesterSubId, {String? username, String? password}) {
    return _runWithAutoRelogin(
      username: username,
      password: password,
      operation: (client) => client.getExamSchedule(semesterSubId),
    );
  }

  Future<List<CoursePageCourse>> fetchCoursePageCourses(
    String semesterSubId, {
    String? username,
    String? password,
  }) {
    return _runWithAutoRelogin(
      username: username,
      password: password,
      operation: (client) => client.getCoursePageCourses(semesterSubId),
    );
  }

  Future<List<CourseTeacherSlot>> fetchCoursePageTeachers({
    required String semesterSubId,
    required String classId,
    String? username,
    String? password,
  }) {
    return _runWithAutoRelogin(
      username: username,
      password: password,
      operation: (client) => client.getCoursePageTeachers(
        semesterSubId: semesterSubId,
        classId: classId,
      ),
    );
  }

  Future<List<CourseMaterialItem>> fetchCoursePageMaterials({
    required String semesterSubId,
    required String courseCode,
    required String courseTitle,
    required String classId,
    required String erpId,
    String? username,
    String? password,
  }) {
    return _runWithAutoRelogin(
      username: username,
      password: password,
      operation: (client) => client.getCoursePageMaterials(
        semesterSubId: semesterSubId,
        courseCode: courseCode,
        courseTitle: courseTitle,
        classId: classId,
        erpId: erpId,
      ),
    );
  }

  Future<({Uint8List bytes, String fileName})> downloadCoursePageFile({
    required String pathOrUrl,
    required String defaultFileName,
    String? username,
    String? password,
  }) {
    return _runWithAutoRelogin(
      username: username,
      password: password,
      operation: (client) => client.downloadCoursePageFile(
        pathOrUrl: pathOrUrl,
        defaultFileName: defaultFileName,
      ),
    );
  }

  Future<List<AttendanceDetailRecord>> fetchAttendanceDetail({
    required String semesterSubId,
    required String courseId,
    required String courseType,
    String? username,
    String? password,
  }) async {
    if (_client != null && _isInitialized) {
      try {
        final records = await _client!.getAttendanceDetail(
          semesterSubId: semesterSubId,
          courseId: courseId,
          courseType: courseType,
        );
        if (records.isNotEmpty) {
          return records;
        }
      } on VtopSessionExpiredException {
        // Stale session, retry with credentials
      } catch (_) {
        // Retry with credentials on transient errors
      }
    }
    if (username != null && password != null) {
      return await executeWithRetry(
        username: username,
        password: password,
        operation: (client) => client.getAttendanceDetail(
          semesterSubId: semesterSubId,
          courseId: courseId,
          courseType: courseType,
        ),
      );
    }
    throw const VtopSessionExpiredException('No active VTOP session.');
  }

  Future<T> _runAuthenticated<T>({
    required Future<T> Function(VtopClient client) operation,
    String? username,
    String? password,
  }) async {
    if (_client != null && _isInitialized) {
      try {
        return await operation(_client!);
      } on VtopSessionExpiredException {
        // Stale session, re-authenticate via executeWithRetry below
      } catch (_) {
        // Fall through to executeWithRetry
      }
    }
    if (username != null && password != null) {
      return await executeWithRetry(
        username: username,
        password: password,
        operation: operation,
      );
    }
    throw const VtopSessionExpiredException('No active VTOP session.');
  }

  Future<List<BiometricLog>> fetchBiometrics(
    String date, {
    String? username,
    String? password,
  }) {
    return _runAuthenticated(
      username: username,
      password: password,
      operation: (client) => client.getBiometrics(date),
    );
  }

  Future<List<OutingPass>> fetchOutings({
    String? username,
    String? password,
  }) {
    return _runAuthenticated(
      username: username,
      password: password,
      operation: (client) => client.getOutings(),
    );
  }

  Future<List<PendingFee>> fetchPendingPayments({
    String? username,
    String? password,
  }) {
    return _runAuthenticated(
      username: username,
      password: password,
      operation: (client) => client.getPendingFees(),
    );
  }

  Future<List<FeeReceipt>> fetchPaymentReceipts({
    String? username,
    String? password,
  }) {
    return _runAuthenticated(
      username: username,
      password: password,
      operation: (client) => client.getFeeReceipts(),
    );
  }

  Future<List<AssignmentItem>> fetchDigitalAssignments(
    String semesterSubId, {
    String? username,
    String? password,
  }) {
    return _runAuthenticated(
      username: username,
      password: password,
      operation: (client) => client.getDigitalAssignments(semesterSubId),
    );
  }

  Future<List<AcademicCalendarDay>> fetchAcademicCalendar(
    String semesterSubId, {
    String? username,
    String? password,
  }) {
    return _runAuthenticated(
      username: username,
      password: password,
      operation: (client) => client.getAcademicCalendar(semesterSubId),
    );
  }

  Future<FacultyMember?> fetchFacultyDetails({
    required String empId,
    String name = '',
    String designation = '',
    String school = '',
    String? username,
    String? password,
  }) {
    return _runAuthenticated(
      username: username,
      password: password,
      operation: (client) => client.getFacultyDetails(
        empId: empId,
        name: name,
        designation: designation,
        school: school,
      ),
    );
  }
}
