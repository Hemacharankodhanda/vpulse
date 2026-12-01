import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../features/auth/view/pages/auth_login_page.dart';
import '../../features/auth/view/pages/semester_selection_page.dart';
import '../../features/auth/viewmodel/auth_viewmodel.dart';
import '../../features/auth/viewmodel/semester_viewmodel.dart';
import '../../features/dashboard/view/pages/pulse_shell_page.dart';
import '../../features/profile/view/pages/profile_page.dart';

final rootNavigatorKey = GlobalKey<NavigatorState>(debugLabel: 'rootNav');

final appRouterProvider = Provider<GoRouter>((ref) {
  final authNotifier = ValueNotifier<AsyncValue<AuthState>>(
    ref.read(authViewModelProvider),
  );

  ref.listen<AsyncValue<AuthState>>(authViewModelProvider, (_, next) {
    authNotifier.value = next;
  });

  ref.onDispose(authNotifier.dispose);

  return GoRouter(
    navigatorKey: rootNavigatorKey,
    initialLocation: '/',
    refreshListenable: authNotifier,
    redirect: (context, state) {
      final auth = switch (authNotifier.value) {
        AsyncData(:final value) => value,
        _ => null,
      };
      final isLoggingIn = state.matchedLocation == '/login';
      final isSelectingSemester = state.matchedLocation == '/select-semester';

      if (auth is! AuthAuthenticated) {
        return isLoggingIn ? null : '/login';
      }

      // Check if user has selected a semester
      final selectedSemester = ref.read(selectedSemesterProvider);

      if (isLoggingIn) {
        return selectedSemester == null ? '/select-semester' : '/';
      }

      if (selectedSemester == null && !isSelectingSemester) {
        return '/select-semester';
      }

      return null;
    },
    routes: [
      GoRoute(
        path: '/',
        name: 'shell',
        builder: (context, state) => const PulseShellPage(),
      ),
      GoRoute(
        path: '/login',
        name: 'login',
        builder: (context, state) => const AuthLoginPage(),
      ),
      GoRoute(
        path: '/select-semester',
        name: 'select-semester',
        builder: (context, state) {
          final isReconfigure = state.uri.queryParameters['reconfigure'] == 'true';
          return SemesterSelectionPage(canPop: isReconfigure);
        },
      ),
      GoRoute(
        path: '/profile',
        name: 'profile',
        builder: (context, state) => const ProfilePage(),
      ),
    ],
  );
});
