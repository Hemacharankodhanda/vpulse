import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../constants/api_constants.dart';
import '../network/api_client.dart';
import '../network/vtop_direct_scraper.dart';
import '../services/vtop/vtop_service.dart';
import '../../features/auth/repository/auth_repository.dart';
import '../../features/dashboard/repository/dashboard_repository.dart';
import '../../features/attendance/repository/attendance_repository.dart';
import '../../features/campus/repository/campus_repository.dart';

/// Storage providers initialized asynchronously in initDependencies()
final secureStorageProvider = Provider<FlutterSecureStorage>(
  (ref) => throw UnimplementedError('secureStorageProvider was not overridden in initDependencies'),
);

final sharedPreferencesProvider = Provider<SharedPreferences>(
  (ref) => throw UnimplementedError('sharedPreferencesProvider was not overridden in initDependencies'),
);

/// Standalone VTOP direct client scraper
final vtopDirectScraperProvider = Provider<VtopDirectScraper>((ref) {
  final scraper = VtopDirectScraper();
  ref.onDispose(scraper.close);
  return scraper;
});

/// Dynamic Base URL provider (for optional remote API fallback)
final baseUrlProvider = NotifierProvider<BaseUrlNotifier, String>(BaseUrlNotifier.new);

class BaseUrlNotifier extends Notifier<String> {
  @override
  String build() {
    final prefs = ref.watch(sharedPreferencesProvider);
    return prefs.getString(ApiConstants.customBaseUrlKey) ?? ApiConstants.defaultBaseUrl;
  }

  Future<void> setBaseUrl(String newUrl) async {
    final prefs = ref.read(sharedPreferencesProvider);
    var trimmed = newUrl.trim();
    if (trimmed.isNotEmpty && !trimmed.startsWith('http://') && !trimmed.startsWith('https://')) {
      trimmed = 'http://$trimmed';
    }
    while (trimmed.endsWith('/')) {
      trimmed = trimmed.substring(0, trimmed.length - 1);
    }
    await prefs.setString(ApiConstants.customBaseUrlKey, trimmed);
    state = trimmed;
  }
}

/// Network Client provider wired with dynamic Base URL
final apiClientProvider = Provider<ApiClient>((ref) {
  final baseUrl = ref.watch(baseUrlProvider);
  final client = ApiClient(baseUrl: baseUrl);
  ref.onDispose(client.close);
  return client;
});

/// Repository providers wired via constructor injection
final authRepositoryProvider = Provider<AuthRepository>((ref) {
  return RemoteAuthRepository(
    ref.watch(apiClientProvider),
    ref.watch(vtopDirectScraperProvider),
    ref.watch(secureStorageProvider),
    ref.watch(sharedPreferencesProvider),
    ref.watch(vtopClientServiceProvider),
  );
});

final dashboardRepositoryProvider = Provider<DashboardRepository>((ref) {
  return RemoteDashboardRepository(
    ref.watch(apiClientProvider),
    ref.watch(vtopDirectScraperProvider),
    ref.watch(sharedPreferencesProvider),
    ref.watch(vtopClientServiceProvider),
    ref.watch(secureStorageProvider),
  );
});

final attendanceRepositoryProvider = Provider<AttendanceRepository>((ref) {
  return RemoteAttendanceRepository(
    ref.watch(apiClientProvider),
    ref.watch(vtopClientServiceProvider),
    ref.watch(sharedPreferencesProvider),
    ref.watch(secureStorageProvider),
  );
});

final campusRepositoryProvider = Provider<CampusRepository>((ref) {
  return RemoteCampusRepository(
    ref.watch(apiClientProvider),
    ref.watch(vtopDirectScraperProvider),
    ref.watch(vtopClientServiceProvider),
    ref.watch(secureStorageProvider),
  );
});
