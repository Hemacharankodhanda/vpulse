import 'dart:async';
import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../core/models/semester_info.dart';
import '../../../core/providers/core_providers.dart';
import '../../../core/services/vtop/vtop_service.dart';
import 'auth_viewmodel.dart';

/// Key constants for SharedPreferences
const String kPrefSelectedSemesterId = 'selected_vtop_semester_id';
const String kPrefSelectedSemesterName = 'selected_vtop_semester_name';
const String kPrefCachedSemesters = 'cached_vtop_registered_semesters';

/// Notifier that stores and manages the currently active/selected semester.
class SelectedSemesterNotifier extends Notifier<SemesterInfo?> {
  late SharedPreferences _prefs;

  @override
  SemesterInfo? build() {
    _prefs = ref.watch(sharedPreferencesProvider);
    final id = _prefs.getString(kPrefSelectedSemesterId);
    final name = _prefs.getString(kPrefSelectedSemesterName);

    if (id != null && id.isNotEmpty) {
      return SemesterInfo(id: id, name: name ?? id);
    }
    return null;
  }

  Future<void> selectSemester(SemesterInfo semester) async {
    state = semester;
    await _prefs.setString(kPrefSelectedSemesterId, semester.id);
    await _prefs.setString(kPrefSelectedSemesterName, semester.name);
  }

  Future<void> clear() async {
    state = null;
    await _prefs.remove(kPrefSelectedSemesterId);
    await _prefs.remove(kPrefSelectedSemesterName);
  }
}

final selectedSemesterProvider =
    NotifierProvider<SelectedSemesterNotifier, SemesterInfo?>(
  SelectedSemesterNotifier.new,
);

/// AsyncNotifier that discovers all registered semesters for the logged-in student
/// directly from VTOP. Never injects mock semesters for real student accounts.
class SemestersListNotifier extends AsyncNotifier<List<SemesterInfo>> {
  @override
  Future<List<SemesterInfo>> build() async {
    final prefs = ref.watch(sharedPreferencesProvider);
    final vtopService = ref.watch(vtopClientServiceProvider);
    final secureStorage = ref.watch(secureStorageProvider);
    final authState = ref.watch(authViewModelProvider);

    final auth = switch (authState) {
      AsyncData(:final value) => value,
      _ => null,
    };

    if (auth is AuthAuthenticated) {
      final session = auth.session;

      // 1. Try to load student's previously cached registered semesters first
      List<SemesterInfo> cached = [];
      final cachedJson = prefs.getString('${kPrefCachedSemesters}_${session.registrationNumber}');
      if (cachedJson != null && cachedJson.isNotEmpty) {
        try {
          final list = jsonDecode(cachedJson) as List<dynamic>;
          cached = list
              .map((e) => SemesterInfo.fromJson(e as Map<String, dynamic>))
              .where((s) => s.id.isNotEmpty)
              .toList();
        } catch (_) {}
      }

      if (cached.isNotEmpty) {
        // Return cached semesters immediately, then refresh silently in background
        unawaited(Future.microtask(() async {
          try {
            final savedUser = await secureStorage.read(key: 'vtop_saved_username') ?? session.registrationNumber;
            final savedPass = await secureStorage.read(key: 'vtop_saved_password');
            final fresh = await vtopService.fetchSemesters(
              username: savedUser,
              password: savedPass,
            );
            if (fresh.isNotEmpty) {
              await prefs.setString(
                '${kPrefCachedSemesters}_${session.registrationNumber}',
                jsonEncode(fresh.map((e) => e.toJson()).toList()),
              );
              state = AsyncValue.data(fresh);
            }
          } catch (_) {}
        }));
        return cached;
      }

      // 2. Fetch fresh registered semesters from VTOP
      try {
        var savedUser = await secureStorage.read(key: 'vtop_saved_username');
        var savedPass = await secureStorage.read(key: 'vtop_saved_password');

        if (savedUser == null || savedUser.isEmpty) {
          savedUser = vtopService.activeClient?.username ?? session.registrationNumber;
        }
        if (savedPass == null || savedPass.isEmpty) {
          savedPass = vtopService.activeClient?.password;
        }

        // If activeClient has credentials, ensure secure storage is also populated
        if (savedUser.isNotEmpty && savedPass != null && savedPass.isNotEmpty) {
          unawaited(secureStorage.write(key: 'vtop_saved_username', value: savedUser));
          unawaited(secureStorage.write(key: 'vtop_saved_password', value: savedPass));
        }

        var semesters = await vtopService.fetchSemesters(
          username: savedUser,
          password: savedPass,
        );

        // Warmup retry: handles brief VTOP session initialization latency on first sign-in
        if (semesters.isEmpty && savedUser.isNotEmpty && savedPass != null && savedPass.isNotEmpty) {
          await Future<void>.delayed(const Duration(milliseconds: 600));
          semesters = await vtopService.fetchSemesters(
            username: savedUser,
            password: savedPass,
          );
        }

        if (semesters.isNotEmpty) {
          await prefs.setString(
            '${kPrefCachedSemesters}_${session.registrationNumber}',
            jsonEncode(semesters.map((e) => e.toJson()).toList()),
          );
          return semesters;
        }

        return <SemesterInfo>[];
      } catch (e) {
        rethrow;
      }
    }

    return const <SemesterInfo>[];
  }

  Future<void> refreshSemesters() async {
    state = const AsyncValue.loading();
    state = await AsyncValue.guard(() => build());
  }

  Future<void> refresh() => refreshSemesters();
}

final semestersListProvider =
    AsyncNotifierProvider<SemestersListNotifier, List<SemesterInfo>>(
  SemestersListNotifier.new,
);
