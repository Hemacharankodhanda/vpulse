import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vitap_pulse/core/models/semester_info.dart';
import 'package:vitap_pulse/core/providers/core_providers.dart';
import 'package:vitap_pulse/features/auth/view/pages/semester_selection_page.dart';
import 'package:vitap_pulse/features/auth/viewmodel/semester_viewmodel.dart';

class _TestSemestersNotifier extends SemestersListNotifier {
  @override
  Future<List<SemesterInfo>> build() async {
    return const [
      SemesterInfo(id: 'AP2024254', name: 'Winter Semester 2024-25'),
      SemesterInfo(id: 'AP2024251', name: 'Fall Semester 2024-25'),
    ];
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('SemesterSelectionPage displays prompt and allows selection', (tester) async {
    SharedPreferences.setMockInitialValues({
      kPrefSelectedSemesterId: 'AP2024254',
      kPrefSelectedSemesterName: 'Winter Semester 2024-25',
    });
    final prefs = await SharedPreferences.getInstance();

    final router = GoRouter(
      initialLocation: '/select-semester',
      routes: [
        GoRoute(
          path: '/select-semester',
          builder: (context, state) => const SemesterSelectionPage(canPop: false),
        ),
        GoRoute(
          path: '/',
          builder: (context, state) => const Scaffold(body: Text('Home Dashboard')),
        ),
      ],
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          semestersListProvider.overrideWith(_TestSemestersNotifier.new),
        ],
        child: MaterialApp.router(
          routerConfig: router,
        ),
      ),
    );

    await tester.pumpAndSettle();

    // Verify header prompt
    expect(find.text('Which semester do you need to see data of?'), findsOneWidget);
    expect(find.text('Confirm & View Data'), findsOneWidget);

    // Verify semesters rendered
    expect(find.text('Winter Semester 2024-25'), findsOneWidget);
    expect(find.text('AP2024254'), findsOneWidget);
    expect(find.text('CURRENT'), findsOneWidget);

    // Tap the other semester card
    final fallFinder = find.text('Fall Semester 2024-25');
    expect(fallFinder, findsOneWidget);
    await tester.tap(fallFinder);
    await tester.pumpAndSettle();

    // Tap Confirm button
    await tester.tap(find.text('Confirm & View Data'));
    await tester.pumpAndSettle();

    // Verify redirected to Home Dashboard
    expect(find.text('Home Dashboard'), findsOneWidget);
  });
}
