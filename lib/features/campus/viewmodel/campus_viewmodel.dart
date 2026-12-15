import 'dart:async';
import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/providers/core_providers.dart';
import '../../../core/services/downloads/downloaded_item.dart';
import '../../../core/services/downloads/downloads_service.dart';
import '../../auth/viewmodel/auth_viewmodel.dart';
import '../../auth/viewmodel/semester_viewmodel.dart';
import '../../dashboard/viewmodel/dashboard_viewmodel.dart';
import '../model/campus_models.dart';
import '../repository/campus_repository.dart';

export '../model/campus_models.dart' show CampusHubData;

const String kPrefCachedCampusData = 'cached_vtop_campus_hub_data';

class CampusViewModel extends Notifier<AsyncValue<CampusHubData>?> {
  late CampusRepository _repository;
  int _request = 0;

  @override
  AsyncValue<CampusHubData>? build() {
    final prefs = ref.watch(sharedPreferencesProvider);
    _repository = ref.watch(campusRepositoryProvider);
    final authState = ref.watch(authViewModelProvider);

    final auth = switch (authState) {
      AsyncData(:final value) => value,
      _ => null,
    };

    if (auth is AuthAuthenticated) {
      // 1. Load previously cached data immediately for zero-wait UI
      CampusHubData? cached;
      final cachedJson = prefs.getString('${kPrefCachedCampusData}_${auth.session.registrationNumber}');
      if (cachedJson != null && cachedJson.isNotEmpty) {
        try {
          cached = CampusHubData.fromJson(jsonDecode(cachedJson) as Map<String, dynamic>);
        } catch (_) {}
      }

      Future.microtask(loadCampusData);

      if (cached != null) {
        return AsyncValue.data(cached);
      }
      return const AsyncValue.loading();
    } else if (authState.isLoading) {
      return const AsyncValue.loading();
    }
    return null;
  }

  Future<void> loadCampusData() async {
    final request = ++_request;
    final prefs = ref.read(sharedPreferencesProvider);

    final authState = switch (ref.read(authViewModelProvider)) {
      AsyncData(:final value) => value,
      _ => null,
    };
    final session = authState is AuthAuthenticated ? authState.session : null;

    // Baseline current data or initialize empty container
    CampusHubData current = state?.value ?? const CampusHubData(
      outings: [],
      biometrics: [],
      pendingFees: [],
      feeReceipts: [],
      assignments: [],
      facultyList: [],
      calendarDays: [],
    );

    if (session != null && current.facultyList.isEmpty) {
      final cachedJson = prefs.getString('${kPrefCachedCampusData}_${session.registrationNumber}');
      if (cachedJson != null && cachedJson.isNotEmpty) {
        try {
          current = CampusHubData.fromJson(jsonDecode(cachedJson) as Map<String, dynamic>);
        } catch (_) {}
      }
    }

    // Step 1: Immediately load Faculty list (local asset, 100% offline)
    if (current.facultyList.isEmpty) {
      final facultyRes = await _repository.getFacultyList(session: session);
      facultyRes.match((_) => null, (list) {
        if (list.isNotEmpty) {
          current = current.copyWith(facultyList: list);
        }
      });
    }

    // Step 2: Immediately resolve Mentor from profile / dashboard if available
    if (current.mentor == null) {
      final dashData = switch (ref.read(dashboardViewModelProvider)) {
        AsyncData(:final value) => value,
        _ => null,
      };
      final m = dashData?.profile.mentorDetails;
      if (m != null && m.facultyName.isNotEmpty && m.facultyName.toUpperCase() != 'N/A') {
        current = current.copyWith(
          mentor: MentorInfo(
            id: m.facultyId,
            name: m.facultyName,
            designation: m.facultyDesignation,
            school: m.school.isNotEmpty ? m.school : m.facultyDepartment,
            cabin: m.cabin.isNotEmpty ? m.cabin : 'N/A',
            email: m.facultyEmail.isNotEmpty ? m.facultyEmail : 'N/A',
            phone: m.facultyMobileNumber.isNotEmpty
                ? m.facultyMobileNumber
                : (m.facultyIntercom.isNotEmpty ? m.facultyIntercom : 'N/A'),
          ),
        );
      }
    }

    if (request != _request) return;
    state = AsyncValue.data(current);

    // If demo session, load mock data or skip live VTOP scraping
    if (session == null) return;

    // Step 3: Sequentially fetch live sections from VTOP to prevent session collisions
    final activeSem = ref.read(selectedSemesterProvider)?.id ??
        prefs.getString('selected_vtop_semester_id') ?? '';

    // A. Outings
    try {
      final res = await _repository.getOutings(session: session);
      if (request != _request) return;
      res.match((_) => null, (list) {
        if (list.isNotEmpty || current.outings.isEmpty) {
          current = current.copyWith(outings: list);
        }
      });
      state = AsyncValue.data(current);
    } catch (_) {}

    // B. Biometrics
    try {
      final res = await _repository.getBiometrics(session: session);
      if (request != _request) return;
      res.match((_) => null, (list) {
        if (list.isNotEmpty || current.biometrics.isEmpty) {
          current = current.copyWith(biometrics: list);
        }
      });
      state = AsyncValue.data(current);
    } catch (_) {}

    // C. Digital Assignments
    try {
      final res = await _repository.getDigitalAssignments(session: session, semSubId: activeSem);
      if (request != _request) return;
      res.match((_) => null, (list) {
        if (list.isNotEmpty || current.assignments.isEmpty) {
          current = current.copyWith(assignments: list);
        }
      });
      state = AsyncValue.data(current);
    } catch (_) {}

    // D. Pending Fees & Receipts
    try {
      final feesRes = await _repository.getPendingFees(session: session);
      final receiptsRes = await _repository.getFeeReceipts(session: session);
      if (request != _request) return;
      feesRes.match((_) => null, (list) {
        if (list.isNotEmpty || current.pendingFees.isEmpty) {
          current = current.copyWith(pendingFees: list);
        }
      });
      receiptsRes.match((_) => null, (list) {
        if (list.isNotEmpty || current.feeReceipts.isEmpty) {
          current = current.copyWith(feeReceipts: list);
        }
      });
      state = AsyncValue.data(current);
    } catch (_) {}

    // E. Academic Calendar
    try {
      final res = await _repository.getAcademicCalendar(session: session);
      if (request != _request) return;
      res.match((_) => null, (list) {
        if (list.isNotEmpty || current.calendarDays.isEmpty) {
          current = current.copyWith(calendarDays: list);
        }
      });
      state = AsyncValue.data(current);
    } catch (_) {}

    // F. Persist fresh state to SharedPreferences cache
    try {
      await prefs.setString(
        '${kPrefCachedCampusData}_${session.registrationNumber}',
        jsonEncode(current.toJson()),
      );
    } catch (_) {}
  }

  /// Fetches live cabin number, email, and open hours for [member] from VTOP.
  Future<({FacultyMember? member, String? error})> fetchFacultyDetails(
    FacultyMember member,
  ) async {
    final authState = switch (ref.read(authViewModelProvider)) {
      AsyncData(:final value) => value,
      _ => null,
    };
    final session = authState is AuthAuthenticated ? authState.session : null;

    final result = await _repository.getFacultyDetails(
      member,
      session: session,
    );

    return result.fold(
      (failure) => (member: null, error: failure.message),
      (updated) {
        final current = state?.value;
        if (current != null) {
          final updatedList = [
            for (final item in current.facultyList)
              if (item.id == updated.id) updated else item,
          ];
          final nextState = current.copyWith(facultyList: updatedList);
          state = AsyncValue.data(nextState);

          if (session != null) {
            final prefs = ref.read(sharedPreferencesProvider);
            unawaited(prefs.setString(
              '${kPrefCachedCampusData}_${session.registrationNumber}',
              jsonEncode(nextState.toJson()),
            ));
          }
        }
        return (member: updated, error: null);
      },
    );
  }

  Future<bool> applyGeneralOuting({
    required String place,
    required String purpose,
    required String fromDate,
    required String fromTime,
    required String toDate,
    required String toTime,
  }) async {
    final authState = switch (ref.read(authViewModelProvider)) {
      AsyncData(:final value) => value,
      _ => null,
    };
    final session = authState is AuthAuthenticated ? authState.session : null;

    final result = await _repository.submitGeneralOuting(
      place: place,
      purpose: purpose,
      fromDate: fromDate,
      fromTime: fromTime,
      toDate: toDate,
      toTime: toTime,
      session: session,
    );

    return result.fold(
      (_) => false,
      (success) {
        if (state?.hasValue == true) {
          final current = state!.value!;
          final newPass = OutingPass(
            id: 'GEN-${DateTime.now().millisecondsSinceEpoch}',
            type: 'General',
            placeOfVisit: place,
            purposeOfVisit: purpose,
            fromDate: '$fromDate $fromTime',
            toDate: '$toDate $toTime',
            status: 'Pending',
          );
          final updated = current.copyWith(outings: [newPass, ...current.outings]);
          state = AsyncValue.data(updated);

          if (session != null) {
            final prefs = ref.read(sharedPreferencesProvider);
            unawaited(prefs.setString(
              '${kPrefCachedCampusData}_${session.registrationNumber}',
              jsonEncode(updated.toJson()),
            ));
          }
        }
        return true;
      },
    );
  }

  Future<bool> applyWeekendOuting({
    required String place,
    required String purpose,
    required String fromDate,
    required String toDate,
    required String contactPerson,
    required String contactPhone,
  }) async {
    final authState = switch (ref.read(authViewModelProvider)) {
      AsyncData(:final value) => value,
      _ => null,
    };
    final session = authState is AuthAuthenticated ? authState.session : null;

    final result = await _repository.submitWeekendOuting(
      place: place,
      purpose: purpose,
      fromDate: fromDate,
      toDate: toDate,
      contactPerson: contactPerson,
      contactPhone: contactPhone,
      session: session,
    );

    return result.fold(
      (_) => false,
      (success) {
        if (state?.hasValue == true) {
          final current = state!.value!;
          final newPass = OutingPass(
            id: 'WKND-${DateTime.now().millisecondsSinceEpoch}',
            type: 'Weekend',
            placeOfVisit: place,
            purposeOfVisit: purpose,
            fromDate: fromDate,
            toDate: toDate,
            status: 'Pending',
          );
          final updated = current.copyWith(outings: [newPass, ...current.outings]);
          state = AsyncValue.data(updated);

          if (session != null) {
            final prefs = ref.read(sharedPreferencesProvider);
            unawaited(prefs.setString(
              '${kPrefCachedCampusData}_${session.registrationNumber}',
              jsonEncode(updated.toJson()),
            ));
          }
        }
        return true;
      },
    );
  }

  final Map<String, List<BiometricLog>> _dateBiometricsCache = {};

  Future<List<BiometricLog>> getBiometricsForDate(DateTime date, {bool forceRefresh = false}) async {
    final normalized = DateTime(date.year, date.month, date.day);
    final dayStr = normalized.day.toString().padLeft(2, '0');
    final monthStr = normalized.month.toString().padLeft(2, '0');
    final formattedDate = '$dayStr/$monthStr/${normalized.year}';

    if (!forceRefresh && _dateBiometricsCache.containsKey(formattedDate)) {
      return _dateBiometricsCache[formattedDate]!;
    }

    final authState = switch (ref.read(authViewModelProvider)) {
      AsyncData(:final value) => value,
      _ => null,
    };
    final session = authState is AuthAuthenticated ? authState.session : null;

    final result = await _repository.getBiometrics(session: session, date: formattedDate);
    return result.fold(
      (failure) => <BiometricLog>[],
      (logs) {
        if (logs.isNotEmpty) {
          _dateBiometricsCache[formattedDate] = logs;
        }
        return logs;
      },
    );
  }

  Future<({DownloadedItem? item, String? error})> downloadOutpass(
    OutingPass pass,
  ) async {
    final authState = switch (ref.read(authViewModelProvider)) {
      AsyncData(:final value) => value,
      _ => null,
    };
    final session = authState is AuthAuthenticated ? authState.session : null;

    final result = await _repository.downloadOutpass(
      pass: pass,
      session: session,
    );

    return result.fold(
      (failure) => (item: null, error: failure.message),
      (fileData) async {
        final saved = await ref.read(downloadsProvider.notifier).saveBytes(
              id: 'pass_${pass.type}_${pass.id}',
              title: pass.placeOfVisit.isNotEmpty
                  ? '${pass.placeOfVisit} (${pass.type})'
                  : '${pass.type} Outpass',
              subtitle:
                  '${pass.type} · ${pass.fromDate} · ${pass.status}',
              fileName: fileData.fileName,
              category: DownloadCategory.passes,
              bytes: fileData.bytes,
            );
        return (item: saved, error: null);
      },
    );
  }

  Future<void> refresh() => loadCampusData();
}

final campusViewModelProvider =
    NotifierProvider<CampusViewModel, AsyncValue<CampusHubData>?>(
  CampusViewModel.new,
);
