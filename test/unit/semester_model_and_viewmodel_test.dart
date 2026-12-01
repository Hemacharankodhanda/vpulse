import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vitap_pulse/core/models/semester_info.dart';
import 'package:vitap_pulse/core/providers/core_providers.dart';
import 'package:vitap_pulse/features/auth/viewmodel/semester_viewmodel.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('SemesterInfo Model', () {
    test('Constructs, serializes and deserializes correctly', () {
      const sem = SemesterInfo(id: 'AP2024254', name: 'Winter Semester 2024-25');
      final json = sem.toJson();
      expect(json['id'], 'AP2024254');
      expect(json['name'], 'Winter Semester 2024-25');

      final deserialized = SemesterInfo.fromJson(json);
      expect(deserialized, equals(sem));
      expect(deserialized.hashCode, equals(sem.hashCode));
      expect(deserialized.toString(), contains('AP2024254'));
    });

    test('Handles missing fields gracefully in fromJson', () {
      final sem = SemesterInfo.fromJson({});
      expect(sem.id, '');
      expect(sem.name, '');
    });
  });

  group('SelectedSemesterNotifier', () {
    late SharedPreferences prefs;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      prefs = await SharedPreferences.getInstance();
    });

    test('Initializes with null when SharedPreferences is empty', () {
      final container = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
        ],
      );
      addTearDown(container.dispose);

      final state = container.read(selectedSemesterProvider);
      expect(state, isNull);
    });

    test('Initializes with persisted value when present in SharedPreferences', () {
      prefs.setString(kPrefSelectedSemesterId, 'AP2024251');
      prefs.setString(kPrefSelectedSemesterName, 'Fall Semester 2024-25');

      final container = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
        ],
      );
      addTearDown(container.dispose);

      final state = container.read(selectedSemesterProvider);
      expect(state, isNotNull);
      expect(state!.id, 'AP2024251');
      expect(state.name, 'Fall Semester 2024-25');
    });

    test('selectSemester updates state and writes to SharedPreferences', () async {
      final container = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
        ],
      );
      addTearDown(container.dispose);

      const targetSem = SemesterInfo(id: 'AP2024254', name: 'Winter Semester 2024-25');
      await container.read(selectedSemesterProvider.notifier).selectSemester(targetSem);

      final state = container.read(selectedSemesterProvider);
      expect(state, equals(targetSem));
      expect(prefs.getString(kPrefSelectedSemesterId), 'AP2024254');
      expect(prefs.getString(kPrefSelectedSemesterName), 'Winter Semester 2024-25');
    });

    test('clear removes semester from SharedPreferences and nulls state', () async {
      await prefs.setString(kPrefSelectedSemesterId, 'AP2024254');
      await prefs.setString(kPrefSelectedSemesterName, 'Winter Semester 2024-25');

      final container = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
        ],
      );
      addTearDown(container.dispose);

      expect(container.read(selectedSemesterProvider), isNotNull);

      await container.read(selectedSemesterProvider.notifier).clear();
      expect(container.read(selectedSemesterProvider), isNull);
      expect(prefs.getString(kPrefSelectedSemesterId), isNull);
      expect(prefs.getString(kPrefSelectedSemesterName), isNull);
    });
  });
}
