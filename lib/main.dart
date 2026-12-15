import 'dart:async';
import 'package:dynamic_color/dynamic_color.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'core/common/widgets/global_otp_sheet.dart';
import 'core/haptics.dart';
import 'core/router/app_router.dart';
import 'core/services/native/ongoing_class_notification_service.dart';
import 'core/services/native/quick_actions_service.dart';
import 'core/services/native/timetable_widget_service.dart';
import 'core/services/vtop/vtop_service.dart';
import 'core/theme/app_theme.dart';
import 'core/theme/theme_provider.dart';
import 'features/dashboard/model/dashboard_data.dart';
import 'features/dashboard/viewmodel/dashboard_viewmodel.dart';
import 'init_dependencies.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  unawaited(SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge));
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      systemNavigationBarColor: Colors.transparent,
    ),
  );
  final container = await initDependencies();
  unawaited(TimetableWidgetService.initBackgroundRefresh());

  runApp(
    UncontrolledProviderScope(
      container: container,
      child: const PulseApp(),
    ),
  );
}

class PulseApp extends ConsumerStatefulWidget {
  const PulseApp({super.key});

  @override
  ConsumerState<PulseApp> createState() => _PulseAppState();
}

class _PulseAppState extends ConsumerState<PulseApp> {
  StreamSubscription<void>? _otpSubscription;
  bool _isOtpSheetShowing = false;

  @override
  void initState() {
    super.initState();
    final vtopService = ref.read(vtopClientServiceProvider);
    _otpSubscription = vtopService.onOtpRequired.listen((_) {
      _showGlobalOtpSheet();
    });
    QuickActionsService.init(
      (tabIndex) => ref.read(shellTabProvider.notifier).select(tabIndex),
    );
  }

  @override
  void dispose() {
    _otpSubscription?.cancel();
    OngoingClassNotificationService.dispose();
    super.dispose();
  }

  void _showGlobalOtpSheet() {
    if (_isOtpSheetShowing) return;

    final navigatorState = rootNavigatorKey.currentState;
    if (navigatorState == null) return;
    final overlay = navigatorState.overlay;
    if (overlay == null) return;

    _isOtpSheetShowing = true;
    showGlobalOtpBottomSheet(context: overlay.context).whenComplete(() {
      _isOtpSheetShowing = false;
      final vtopService = ref.read(vtopClientServiceProvider);
      if (vtopService.isOtpPending) {
        vtopService.cancelOtp();
      }
    });
  }

  ColorScheme? _toMaterialColorScheme(dynamic s, Brightness brightness) {
    if (s == null) return null;
    try {
      return ColorScheme(
        brightness: brightness,
        primary: s.primary as Color,
        onPrimary: s.onPrimary as Color,
        primaryContainer: s.primaryContainer as Color,
        onPrimaryContainer: s.onPrimaryContainer as Color,
        secondary: s.secondary as Color,
        onSecondary: s.onSecondary as Color,
        secondaryContainer: s.secondaryContainer as Color,
        onSecondaryContainer: s.onSecondaryContainer as Color,
        tertiary: s.tertiary as Color,
        onTertiary: s.onTertiary as Color,
        tertiaryContainer: s.tertiaryContainer as Color,
        onTertiaryContainer: s.onTertiaryContainer as Color,
        error: s.error as Color,
        onError: s.onError as Color,
        errorContainer: s.errorContainer as Color,
        onErrorContainer: s.onErrorContainer as Color,
        surface: s.surface as Color,
        onSurface: s.onSurface as Color,
        surfaceContainerLowest: s.surfaceContainerLowest as Color,
        surfaceContainerLow: s.surfaceContainerLow as Color,
        surfaceContainer: s.surfaceContainer as Color,
        surfaceContainerHigh: s.surfaceContainerHigh as Color,
        surfaceContainerHighest: s.surfaceContainerHighest as Color,
        onSurfaceVariant: s.onSurfaceVariant as Color,
        outline: s.outline as Color,
        outlineVariant: s.outlineVariant as Color,
        shadow: s.shadow as Color,
        scrim: s.scrim as Color,
        inverseSurface: s.inverseSurface as Color,
        onInverseSurface: s.onInverseSurface as Color,
        inversePrimary: s.inversePrimary as Color,
        surfaceTint: s.surfaceTint as Color,
      );
    } catch (_) {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final router = ref.watch(appRouterProvider);
    final themeMode = ref.watch(themeModeProvider);
    final seedPalette = ref.watch(seedPaletteProvider);
    ref.watch(hapticsEnabledProvider);

    ref.listen<AsyncValue<DashboardData>>(dashboardViewModelProvider, (_, next) {
      if (next case AsyncData(:final value)) {
        unawaited(TimetableWidgetService.syncTimetable(value.timetable));
        OngoingClassNotificationService.updateTimetable(value.timetable);
      }
    });

    return DynamicColorBuilder(
      builder: (lightDynamic, darkDynamic) {
        final lightScheme = _toMaterialColorScheme(lightDynamic, Brightness.light);
        final darkScheme = _toMaterialColorScheme(darkDynamic, Brightness.dark);

        return MaterialApp.router(
          title: 'VIT-AP Pulse',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.buildLightTheme(
            dynamicScheme: lightScheme,
            palette: seedPalette,
          ),
          darkTheme: AppTheme.buildDarkTheme(
            dynamicScheme: darkScheme,
            palette: seedPalette,
          ),
          themeMode: themeMode,
          routerConfig: router,
          builder: (context, child) {
            final isDark = Theme.of(context).brightness == Brightness.dark;
            final overlay = (isDark
                    ? SystemUiOverlayStyle.light
                    : SystemUiOverlayStyle.dark)
                .copyWith(
              statusBarColor: Colors.transparent,
              systemNavigationBarColor: Colors.transparent,
            );
            return AnnotatedRegion<SystemUiOverlayStyle>(
              value: overlay,
              child: child ?? const SizedBox.shrink(),
            );
          },
        );
      },
    );
  }
}
