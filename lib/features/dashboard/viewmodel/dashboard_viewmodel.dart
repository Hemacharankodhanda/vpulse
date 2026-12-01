import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/models/user_session.dart';
import '../../../core/providers/core_providers.dart';
import '../../auth/viewmodel/auth_viewmodel.dart';
import '../../auth/viewmodel/semester_viewmodel.dart';
import '../model/dashboard_data.dart';
import '../repository/dashboard_repository.dart';

class DashboardViewModel extends Notifier<AsyncValue<DashboardData>> {
  late DashboardRepository _repository;
  int _request = 0;
  Future<void>? _inFlightFetch;
  String? _inFlightSemesterId;

  @override
  AsyncValue<DashboardData> build() {
    _repository = ref.watch(dashboardRepositoryProvider);
    final selectedSemester = ref.watch(selectedSemesterProvider);
    final authState = ref.watch(authViewModelProvider);

    // Synchronously check cache for the active semester so UI never flashes blank
    final cached = _repository.getCachedData(selectedSemester?.id);

    final auth = switch (authState) {
      AsyncData(:final value) => value,
      _ => null,
    };

    if (auth is AuthAuthenticated && selectedSemester != null) {
      Future.microtask(fetchDashboardData);
    }

    if (cached != null) {
      return AsyncValue.data(cached);
    }
    return const AsyncValue.loading();
  }

  Future<void> fetchDashboardData() async {
    final selectedSemester = ref.read(selectedSemesterProvider);
    final semesterId = selectedSemester?.id;

    if (_inFlightFetch != null && _inFlightSemesterId == semesterId) {
      return _inFlightFetch!;
    }

    _inFlightSemesterId = semesterId;
    final currentFetch = _executeFetch(semesterId);
    _inFlightFetch = currentFetch;

    try {
      await currentFetch;
    } finally {
      if (_inFlightFetch == currentFetch) {
        _inFlightFetch = null;
      }
    }
  }

  Future<void> _executeFetch(String? semesterId) async {
    final request = ++_request;
    // If we don't have data, set loading; if we already have data, preserve it while fetching
    if (!state.hasValue) {
      state = const AsyncValue.loading();
    }

    UserSession? session;
    final authState = switch (ref.read(authViewModelProvider)) {
      AsyncData(:final value) => value,
      _ => null,
    };

    if (authState is AuthAuthenticated) {
      session = authState.session;
    }

    final result = await _repository.fetchDashboardData(
      session: session,
      semesterSubId: semesterId,
    );

    if (!ref.mounted || request != _request) return;

    result.fold(
      (failure) {
        if (!ref.mounted) return;
        if (!state.hasValue) {
          state = AsyncValue.error(failure, StackTrace.current);
        }
      },
      (data) {
        if (!ref.mounted) return;
        state = AsyncValue.data(data);
        ref.read(authRepositoryProvider).saveProfile(data.profile);
      },
    );
  }

  Future<void> refresh() {
    _inFlightFetch = null;
    return fetchDashboardData();
  }
}

final dashboardViewModelProvider =
    NotifierProvider<DashboardViewModel, AsyncValue<DashboardData>>(
  DashboardViewModel.new,
);
