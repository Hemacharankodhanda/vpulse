import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:fpdart/fpdart.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../core/errors/failure.dart';
import '../../../core/models/student_profile.dart';
import '../../../core/models/user_session.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/vtop_direct_scraper.dart';
import '../../../core/services/vtop/vtop_client.dart';
import '../../../core/services/vtop/vtop_service.dart';

sealed class AuthResult {
  const AuthResult();
}

class AuthSuccess extends AuthResult {
  final UserSession session;
  final StudentProfile? profile;
  const AuthSuccess(this.session, [this.profile]);
}

class AuthOtpRequired extends AuthResult {
  final Map<String, dynamic> challenge;
  const AuthOtpRequired(this.challenge);
}

abstract interface class AuthRepository {
  Future<Either<Failure, VtopCaptchaChallenge>> fetchCaptchaChallenge();

  Future<Either<Failure, AuthResult>> loginDirect({
    required String registrationNumber,
    required String password,
    required String captcha,
    required String csrfToken,
    required String cookie,
  });

  Future<Either<Failure, AuthResult>> login({
    required String registrationNumber,
    required String password,
  });

  Future<Either<Failure, AuthResult>> loginDemo();

  Future<Either<Failure, AuthSuccess>> verifyOtp({
    required Map<String, dynamic> challenge,
    required String otp,
  });

  Future<Either<Failure, void>> logout();

  Future<Option<UserSession>> getPersistedSession();
  Future<Option<StudentProfile>> getPersistedProfile();
  Future<void> saveProfile(StudentProfile profile);
  Future<bool> isDemoMode();
  Future<void> setDemoMode(bool enabled);
}

class RemoteAuthRepository implements AuthRepository {
  final FlutterSecureStorage _secureStorage;
  final SharedPreferences _preferences;
  final VtopClientService _vtopService;

  static const String _sessionKey = 'auth_user_session';
  static const String _profileKey = 'auth_student_profile';
  static const String _demoModeKey = 'auth_demo_mode_active';
  static const String _savedUserKey = 'vtop_saved_username';
  static const String _savedPassKey = 'vtop_saved_password';

  RemoteAuthRepository(
    ApiClient? apiClient,
    VtopDirectScraper? scraper,
    this._secureStorage,
    this._preferences, [
    VtopClientService? vtopService,
  ]) : _vtopService = vtopService ?? VtopClientService.instance;

  @override
  Future<Either<Failure, VtopCaptchaChallenge>> fetchCaptchaChallenge() async {
    // Automatically solved now; return dummy for backward compatibility
    return Right(VtopCaptchaChallenge(
      csrfToken: '',
      cookie: '',
      captchaBytes: Uint8List(0),
    ));
  }

  @override
  Future<Either<Failure, AuthResult>> loginDirect({
    required String registrationNumber,
    required String password,
    required String captcha,
    required String csrfToken,
    required String cookie,
  }) async {
    return login(registrationNumber: registrationNumber, password: password);
  }

  @override
  Future<Either<Failure, AuthResult>> loginDemo() async {
    await setDemoMode(true);
    const session = UserSession(
      registrationNumber: '21BCE7625',
      cookie: 'demo_cookie',
      csrfToken: 'demo_token',
      userAgent: 'PulseClient/1.0',
    );
    await _persistSession(session);
    return const Right(AuthSuccess(session));
  }

  @override
  Future<Either<Failure, AuthResult>> login({
    required String registrationNumber,
    required String password,
  }) async {
    final reg = registrationNumber.trim().toUpperCase();
    await setDemoMode(false);

    try {
      final client = await _vtopService.getClient(
        username: reg,
        password: password,
      );

      final session = UserSession(
        registrationNumber: client.authorizedId,
        cookie: client.cookies.entries.map((e) => '${e.key}=${e.value}').join('; '),
        csrfToken: client.csrfToken ?? '',
        userAgent: client.userAgent,
      );

      await _persistSession(session);
      await _secureStorage.write(key: _savedUserKey, value: reg);
      await _secureStorage.write(key: _savedPassKey, value: password);

      return Right(AuthSuccess(session));
    } on VtopLoginOtpRequiredException {
      return const Right(AuthOtpRequired({'type': 'vtop_login_otp'}));
    } on VtopInvalidCredentialsException catch (e) {
      return Left(AuthenticationFailure(e.message));
    } on VtopAuthenticationException catch (e) {
      return Left(AuthenticationFailure(e.message));
    } on VtopNetworkException catch (e) {
      return Left(NetworkFailure(e.message));
    } catch (e) {
      return Left(UnexpectedFailure('Login failed: $e'));
    }
  }

  @override
  Future<Either<Failure, AuthSuccess>> verifyOtp({
    required Map<String, dynamic> challenge,
    required String otp,
  }) async {
    try {
      await _vtopService.submitLoginOtp(otp);
      final client = _vtopService.activeClient;

      final session = UserSession(
        registrationNumber: client?.authorizedId ?? '',
        cookie: client?.cookies.entries.map((e) => '${e.key}=${e.value}').join('; ') ?? '',
        csrfToken: client?.csrfToken ?? '',
        userAgent: client?.userAgent ?? VtopClient.defaultUserAgent,
      );

      await setDemoMode(false);
      await _persistSession(session);
      if (client != null && client.username.isNotEmpty && client.password.isNotEmpty) {
        await _secureStorage.write(key: _savedUserKey, value: client.username);
        await _secureStorage.write(key: _savedPassKey, value: client.password);
      }
      return Right(AuthSuccess(session));
    } on VtopAuthenticationException catch (e) {
      return Left(AuthenticationFailure(e.message));
    } catch (e) {
      return Left(UnexpectedFailure('OTP verification failed: $e'));
    }
  }

  @override
  Future<Either<Failure, void>> logout() async {
    _vtopService.resetClient();
    await _secureStorage.delete(key: _sessionKey);
    await _secureStorage.delete(key: _savedUserKey);
    await _secureStorage.delete(key: _savedPassKey);
    await _preferences.remove(_profileKey);
    await _preferences.remove(_demoModeKey);
    await _preferences.remove('selected_vtop_semester_id');
    await _preferences.remove('selected_vtop_semester_name');
    return const Right(null);
  }

  @override
  Future<Option<UserSession>> getPersistedSession() async {
    final raw = await _secureStorage.read(key: _sessionKey);
    if (raw == null) return const None();
    try {
      final json = jsonDecode(raw) as Map<String, dynamic>;
      return Some(UserSession.fromJson(json));
    } catch (_) {
      return const None();
    }
  }

  @override
  Future<Option<StudentProfile>> getPersistedProfile() async {
    final raw = _preferences.getString(_profileKey);
    if (raw == null) return const None();
    try {
      final json = jsonDecode(raw) as Map<String, dynamic>;
      return Some(StudentProfile.fromJson(json));
    } catch (_) {
      return const None();
    }
  }

  @override
  Future<void> saveProfile(StudentProfile profile) async {
    await _preferences.setString(_profileKey, jsonEncode(profile.toJson()));
  }

  @override
  Future<bool> isDemoMode() async {
    return _preferences.getBool(_demoModeKey) ?? false;
  }

  @override
  Future<void> setDemoMode(bool enabled) async {
    await _preferences.setBool(_demoModeKey, enabled);
  }

  Future<void> _persistSession(UserSession session) async {
    await _secureStorage.write(
      key: _sessionKey,
      value: jsonEncode(session.toJson()),
    );
  }
}
