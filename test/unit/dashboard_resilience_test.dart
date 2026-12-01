import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fpdart/fpdart.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vitap_pulse/core/errors/failure.dart';
import 'package:vitap_pulse/core/models/semester_info.dart';
import 'package:vitap_pulse/core/models/student_profile.dart';
import 'package:vitap_pulse/core/models/user_session.dart';
import 'package:vitap_pulse/core/network/vtop_direct_scraper.dart';
import 'package:vitap_pulse/core/providers/core_providers.dart';
import 'package:vitap_pulse/features/academics/model/academic_models.dart';
import 'package:vitap_pulse/features/auth/repository/auth_repository.dart';
import 'package:vitap_pulse/features/auth/viewmodel/auth_viewmodel.dart';
import 'package:vitap_pulse/features/auth/viewmodel/semester_viewmodel.dart';
import 'package:vitap_pulse/features/dashboard/model/dashboard_data.dart';
import 'package:vitap_pulse/features/dashboard/repository/dashboard_repository.dart';
import 'package:vitap_pulse/features/dashboard/viewmodel/dashboard_viewmodel.dart';

class _MockAuthRepo implements AuthRepository {
  @override
  Future<Either<Failure, VtopCaptchaChallenge>> fetchCaptchaChallenge() async =>
      const Left(ParsingFailure('Not implemented'));

  @override
  Future<Either<Failure, AuthResult>> loginDirect({
    required String registrationNumber,
    required String password,
    required String captcha,
    required String csrfToken,
    required String cookie,
  }) async => const Left(ParsingFailure('Not implemented'));

  @override
  Future<Either<Failure, AuthResult>> login({
    required String registrationNumber,
    required String password,
  }) async => const Left(ParsingFailure('Not implemented'));

  @override
  Future<Either<Failure, AuthResult>> loginDemo() async =>
      const Left(ParsingFailure('Not implemented'));

  @override
  Future<Either<Failure, AuthSuccess>> verifyOtp({
    required Map<String, dynamic> challenge,
    required String otp,
  }) async => const Left(ParsingFailure('Not implemented'));

  @override
  Future<Either<Failure, void>> logout() async => const Right(null);

  @override
  Future<Option<UserSession>> getPersistedSession() async =>
      const Some(UserSession(
        registrationNumber: '21BCE1000',
        cookie: 'test_cookie',
        csrfToken: 'test_csrf',
        userAgent: 'test_agent',
      ));

  @override
  Future<Option<StudentProfile>> getPersistedProfile() async => const None();

  @override
  Future<void> saveProfile(StudentProfile profile) async {}

  @override
  Future<bool> isDemoMode() async => false;

  @override
  Future<void> setDemoMode(bool enabled) async {}
}

class _MockAuthViewModel extends AuthViewModel {
  @override
  AsyncValue<AuthState> build() {
    return const AsyncValue.data(AuthAuthenticated(
      UserSession(
        registrationNumber: '21BCE1000',
        cookie: 'test_cookie',
        csrfToken: 'test_csrf',
        userAgent: 'test_agent',
      ),
    ));
  }
}

class _ControlledAuthViewModel extends AuthViewModel {
  void emitAuthenticated(UserSession session) {
    state = AsyncValue.data(AuthAuthenticated(session));
  }

  void emitLoading() {
    state = const AsyncValue.loading();
  }

  @override
  AsyncValue<AuthState> build() {
    return const AsyncValue.loading();
  }
}

class _MockDashboardRepo implements DashboardRepository {
  DashboardData? cachedData;

  @override
  DashboardData? getCachedData(String? semesterSubId) => cachedData;

  @override
  Future<Either<Failure, DashboardData>> fetchDashboardData({
    UserSession? session,
    String? semesterSubId,
  }) async {
    const data = DashboardData(
      profile: StudentProfile(
        applicationNumber: '20230001',
        registrationNumber: '21BCE1000',
        studentName: 'Test Student',
        dob: '01-01-2005',
        gender: 'Male',
        bloodGroup: 'O+',
        email: 'test@vitap.ac.in',
      ),
      attendance: [],
      timetable: {},
      gradeHistory: GradeHistory(
        creditsRegistered: 80,
        creditsEarned: 80,
        cgpa: 9.0,
        courses: [],
      ),
      examSchedule: [],
      marks: [],
    );
    cachedData = data;
    return const Right(data);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('DashboardViewModel Resilience & Semester Switching', () {
    late SharedPreferences prefs;
    late _MockDashboardRepo repo;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      prefs = await SharedPreferences.getInstance();
      repo = _MockDashboardRepo();
    });

    test('DashboardViewModel is non-nullable and never initializes to null', () {
      final container = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          dashboardRepositoryProvider.overrideWithValue(repo),
          authRepositoryProvider.overrideWithValue(_MockAuthRepo()),
          authViewModelProvider.overrideWith(() => _MockAuthViewModel()),
        ],
      );
      addTearDown(container.dispose);

      final state = container.read(dashboardViewModelProvider);
      // State must be AsyncLoading or AsyncData, NEVER null
      expect(state, isNotNull);
      expect(state.isLoading, isTrue);
    });

    test('Selecting semester updates state without blanking out', () async {
      final container = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          dashboardRepositoryProvider.overrideWithValue(repo),
          authRepositoryProvider.overrideWithValue(_MockAuthRepo()),
          authViewModelProvider.overrideWith(() => _MockAuthViewModel()),
        ],
      );
      addTearDown(container.dispose);

      // Fetch initial data
      await container.read(dashboardViewModelProvider.notifier).fetchDashboardData();
      final state1 = container.read(dashboardViewModelProvider);
      expect(state1.hasValue, isTrue);
      expect(state1.value?.profile.studentName, 'Test Student');

      // Now switch semester
      await container.read(selectedSemesterProvider.notifier).selectSemester(
        const SemesterInfo(id: 'AP2025261', name: 'Fall 2025-26'),
      );

      final stateAfterSwitch = container.read(dashboardViewModelProvider);
      expect(stateAfterSwitch, isNotNull);
      // It immediately preserves cached value or enters loading without null
      expect(stateAfterSwitch.hasValue, isTrue);
    });

    test('DashboardViewModel automatically fetches and populates data when auth finishes in the background', () async {
      final controlledAuth = _ControlledAuthViewModel();
      final container = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          dashboardRepositoryProvider.overrideWithValue(repo),
          authRepositoryProvider.overrideWithValue(_MockAuthRepo()),
          authViewModelProvider.overrideWith(() => controlledAuth),
        ],
      );
      addTearDown(container.dispose);

      // Set up persisted semester for the returning student
      await prefs.setString(kPrefSelectedSemesterId, 'AP2025261');
      await prefs.setString(kPrefSelectedSemesterName, 'Fall Semester 2025-26');

      // In real UI, the page watches the provider
      final subscription = container.listen(dashboardViewModelProvider, (previous, next) {});
      addTearDown(subscription.close);

      // Initially auth is loading
      final initialDashboard = container.read(dashboardViewModelProvider);
      expect(initialDashboard.isLoading, isTrue);
      expect(initialDashboard.hasValue, isFalse);

      // Now auth completes in the background
      controlledAuth.emitAuthenticated(const UserSession(
        registrationNumber: '21BCE1000',
        cookie: 'test_cookie',
        csrfToken: 'test_csrf',
        userAgent: 'test_agent',
      ));

      // Pump microtasks and async fetch
      await Future<void>.delayed(const Duration(milliseconds: 50));

      final loadedDashboard = container.read(dashboardViewModelProvider);
      expect(loadedDashboard.hasValue, isTrue);
      expect(loadedDashboard.value?.profile.studentName, 'Test Student');
    });

    test('DashboardViewModel does not start background fetch when selectedSemester is null (onboarding)', () async {
      final controlledAuth = _ControlledAuthViewModel();
      final container = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          dashboardRepositoryProvider.overrideWithValue(repo),
          authRepositoryProvider.overrideWithValue(_MockAuthRepo()),
          authViewModelProvider.overrideWith(() => controlledAuth),
        ],
      );
      addTearDown(container.dispose);

      final subscription = container.listen(dashboardViewModelProvider, (previous, next) {});
      addTearDown(subscription.close);

      // Auth completes, but no semester is selected yet (user is on /select-semester)
      controlledAuth.emitAuthenticated(const UserSession(
        registrationNumber: '21BCE1000',
        cookie: 'test_cookie',
        csrfToken: 'test_csrf',
        userAgent: 'test_agent',
      ));

      await Future<void>.delayed(const Duration(milliseconds: 50));

      final state = container.read(dashboardViewModelProvider);
      // Still in loading (waiting for semester selection), never called fetchDashboardData
      expect(state.isLoading, isTrue);
      expect(state.hasValue, isFalse);

      // Once the user selects a semester on the semester selection page:
      await container.read(selectedSemesterProvider.notifier).selectSemester(
        const SemesterInfo(id: 'AP2025261', name: 'Fall 2025-26'),
      );

      await Future<void>.delayed(const Duration(milliseconds: 50));

      final stateAfterSelection = container.read(dashboardViewModelProvider);
      expect(stateAfterSelection.hasValue, isTrue);
      expect(stateAfterSelection.value?.profile.studentName, 'Test Student');
    });
  });
}
