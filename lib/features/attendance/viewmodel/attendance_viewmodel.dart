import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/providers/core_providers.dart';
import '../../auth/viewmodel/auth_viewmodel.dart';
import '../../auth/viewmodel/semester_viewmodel.dart';
import '../../dashboard/viewmodel/dashboard_viewmodel.dart';
import '../model/attendance_item.dart';
import '../repository/attendance_repository.dart';

class AttendanceSimulationState {
  final Map<String, int> missOffsets;
  final Map<String, int> attendOffsets;

  const AttendanceSimulationState({
    this.missOffsets = const {},
    this.attendOffsets = const {},
  });

  AttendanceSimulationState copyWith({
    Map<String, int>? missOffsets,
    Map<String, int>? attendOffsets,
  }) {
    return AttendanceSimulationState(
      missOffsets: missOffsets ?? this.missOffsets,
      attendOffsets: attendOffsets ?? this.attendOffsets,
    );
  }
}

class AttendanceViewModel extends Notifier<AsyncValue<List<AttendanceItem>>> {
  late AttendanceRepository _repository;
  int _request = 0;

  @override
  AsyncValue<List<AttendanceItem>> build() {
    _repository = ref.watch(attendanceRepositoryProvider);
    final dashboardData = ref.watch(dashboardViewModelProvider);
    return switch (dashboardData) {
      AsyncData(:final value) => AsyncValue.data(value.attendance),
      AsyncLoading() => const AsyncValue.loading(),
      AsyncError(:final error, :final stackTrace) => AsyncValue.error(error, stackTrace),
    };
  }

  Future<void> loadAttendance() async {
    final request = ++_request;
    if (!state.hasValue) {
      state = const AsyncValue.loading();
    }

    final authState = switch (ref.read(authViewModelProvider)) {
      AsyncData(:final value) => value,
      _ => null,
    };
    final session = authState is AuthAuthenticated ? authState.session : null;

    final result = await _repository.getAttendance(session: session);

    if (request != _request) return;

    result.fold(
      (failure) {
        if (!state.hasValue) {
          state = AsyncValue.error(failure, StackTrace.current);
        }
      },
      (data) => state = AsyncValue.data(data),
    );
  }

  Future<void> refresh() async {
    await ref.read(dashboardViewModelProvider.notifier).refresh();
  }
}

final attendanceViewModelProvider =
    NotifierProvider<AttendanceViewModel, AsyncValue<List<AttendanceItem>>>(
  AttendanceViewModel.new,
);

class AttendanceSimulationNotifier extends Notifier<AttendanceSimulationState> {
  @override
  AttendanceSimulationState build() => const AttendanceSimulationState();

  void setMissOffset(String courseId, int offset) {
    final map = Map<String, int>.from(state.missOffsets);
    map[courseId] = offset;
    state = state.copyWith(missOffsets: map);
  }

  void setAttendOffset(String courseId, int offset) {
    final map = Map<String, int>.from(state.attendOffsets);
    map[courseId] = offset;
    state = state.copyWith(attendOffsets: map);
  }

  void reset(String courseId) {
    final misses = Map<String, int>.from(state.missOffsets)..remove(courseId);
    final attends = Map<String, int>.from(state.attendOffsets)..remove(courseId);
    state = AttendanceSimulationState(missOffsets: misses, attendOffsets: attends);
  }

  void resetAll() {
    state = const AttendanceSimulationState();
  }
}

final attendanceSimulationProvider =
    NotifierProvider<AttendanceSimulationNotifier, AttendanceSimulationState>(
  AttendanceSimulationNotifier.new,
);

final attendanceDetailProvider = FutureProvider.family<List<AttendanceDetailRecord>, ({String courseId, String courseType})>(
  (ref, args) async {
    final repo = ref.watch(attendanceRepositoryProvider);
    final authState = switch (ref.read(authViewModelProvider)) {
      AsyncData(:final value) => value,
      _ => null,
    };
    final session = authState is AuthAuthenticated ? authState.session : null;
    final selectedSem = ref.watch(selectedSemesterProvider);

    final result = await repo.getAttendanceDetail(
      session: session,
      courseId: args.courseId,
      courseType: args.courseType,
      semSubId: selectedSem?.id ?? 'CURRENT',
    );

    return result.fold(
      (failure) => throw failure,
      (data) => data,
    );
  },
);
