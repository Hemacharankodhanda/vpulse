import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/models/student_profile.dart';
import '../../../core/models/user_session.dart';
import '../../../core/network/vtop_direct_scraper.dart';
import '../../../core/providers/core_providers.dart';
import '../repository/auth_repository.dart';

sealed class AuthState {
  const AuthState();
}

class AuthUnauthenticated extends AuthState {
  const AuthUnauthenticated();
}

class AuthRequiresOtp extends AuthState {
  final Map<String, dynamic> challenge;
  const AuthRequiresOtp(this.challenge);
}

class AuthAuthenticated extends AuthState {
  final UserSession session;
  final StudentProfile? profile;
  const AuthAuthenticated(this.session, [this.profile]);
}

/// Dedicated provider for the live VTOP CAPTCHA challenge
final captchaChallengeProvider =
    AsyncNotifierProvider<CaptchaChallengeNotifier, VtopCaptchaChallenge?>(CaptchaChallengeNotifier.new);

class CaptchaChallengeNotifier extends AsyncNotifier<VtopCaptchaChallenge?> {
  @override
  Future<VtopCaptchaChallenge?> build() async {
    final repo = ref.watch(authRepositoryProvider);
    final result = await repo.fetchCaptchaChallenge();
    return result.fold(
      (failure) => throw failure,
      (challenge) => challenge,
    );
  }

  Future<void> reload() async {
    state = const AsyncValue.loading();
    final repo = ref.read(authRepositoryProvider);
    final result = await repo.fetchCaptchaChallenge();
    state = result.fold(
      (failure) => AsyncValue.error(failure, StackTrace.current),
      (challenge) => AsyncValue.data(challenge),
    );
  }
}

class AuthViewModel extends Notifier<AsyncValue<AuthState>> {
  late AuthRepository _repository;
  int _request = 0;

  @override
  AsyncValue<AuthState> build() {
    _repository = ref.watch(authRepositoryProvider);
    Future.microtask(checkPersistedSession);
    return const AsyncValue.loading();
  }

  Future<void> checkPersistedSession() async {
    final sessionOpt = await _repository.getPersistedSession();
    final profileOpt = await _repository.getPersistedProfile();

    sessionOpt.match(
      () => state = const AsyncValue.data(AuthUnauthenticated()),
      (session) => state = AsyncValue.data(
        AuthAuthenticated(session, profileOpt.toNullable()),
      ),
    );
  }

  Future<void> loginDirect({
    required String registrationNumber,
    required String password,
    required String captcha,
    required String csrfToken,
    required String cookie,
  }) async {
    final request = ++_request;
    state = const AsyncValue.loading();

    final result = await _repository.loginDirect(
      registrationNumber: registrationNumber,
      password: password,
      captcha: captcha,
      csrfToken: csrfToken,
      cookie: cookie,
    );

    if (request != _request) return;

    result.fold(
      (failure) {
        state = AsyncValue.error(failure, StackTrace.current);
        ref.read(captchaChallengeProvider.notifier).reload();
      },
      (authResult) {
        switch (authResult) {
          case AuthSuccess(:final session, :final profile):
            state = AsyncValue.data(AuthAuthenticated(session, profile));
          case AuthOtpRequired(:final challenge):
            state = AsyncValue.data(AuthRequiresOtp(challenge));
        }
      },
    );
  }

  Future<void> login({
    required String registrationNumber,
    required String password,
  }) async {
    final request = ++_request;
    state = const AsyncValue.loading();

    final result = await _repository.login(
      registrationNumber: registrationNumber,
      password: password,
    );

    if (request != _request) return;

    result.fold(
      (failure) => state = AsyncValue.error(failure, StackTrace.current),
      (authResult) {
        switch (authResult) {
          case AuthSuccess(:final session, :final profile):
            state = AsyncValue.data(AuthAuthenticated(session, profile));
          case AuthOtpRequired(:final challenge):
            state = AsyncValue.data(AuthRequiresOtp(challenge));
        }
      },
    );
  }

  Future<void> verifyOtp({
    required Map<String, dynamic> challenge,
    required String otp,
  }) async {
    final request = ++_request;
    state = const AsyncValue.loading();

    final result = await _repository.verifyOtp(challenge: challenge, otp: otp);

    if (request != _request) return;

    result.fold(
      (failure) => state = AsyncValue.error(failure, StackTrace.current),
      (success) {
        state = AsyncValue.data(AuthAuthenticated(success.session, success.profile));
      },
    );
  }

  Future<void> loginAsDemo() async {
    final request = ++_request;
    state = const AsyncValue.loading();

    final result = await _repository.loginDemo();

    if (request != _request) return;

    result.fold(
      (failure) => state = AsyncValue.error(failure, StackTrace.current),
      (authResult) {
        if (authResult is AuthSuccess) {
          state = AsyncValue.data(AuthAuthenticated(authResult.session, authResult.profile));
        }
      },
    );
  }

  Future<void> logout() async {
    state = const AsyncValue.loading();
    await _repository.logout();
    state = const AsyncValue.data(AuthUnauthenticated());
  }
}

final authViewModelProvider =
    NotifierProvider<AuthViewModel, AsyncValue<AuthState>>(AuthViewModel.new);
