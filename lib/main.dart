import 'dart:async';
import 'package:dynamic_color/dynamic_color.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'core/common/widgets/global_otp_sheet.dart';
import 'core/router/app_router.dart';
import 'core/services/vtop/vtop_service.dart';
import 'core/theme/theme_provider.dart';
import 'core/theme/tokens.dart';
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
  Color? _dynamicSeedColor;

  @override
  void initState() {
    super.initState();
    final vtopService = ref.read(vtopClientServiceProvider);
    _otpSubscription = vtopService.onOtpRequired.listen((_) {
      _showGlobalOtpSheet();
    });
    unawaited(_loadPlatformDynamicColor());
  }

  Future<void> _loadPlatformDynamicColor() async {
    try {
      final corePalette = await DynamicColorPlugin.getCorePalette();
      if (corePalette != null && mounted) {
        setState(() {
          _dynamicSeedColor = Color(corePalette.primary.get(40));
        });
        return;
      }
    } catch (_) {}

    try {
      final accent = await DynamicColorPlugin.getAccentColor();
      if (accent != null && mounted) {
        setState(() {
          _dynamicSeedColor = accent;
        });
      }
    } catch (_) {}
  }

  @override
  void dispose() {
    _otpSubscription?.cancel();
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

  @override
  Widget build(BuildContext context) {
    final router = ref.watch(appRouterProvider);
    final themeMode = ref.watch(themeModeProvider);
    final seedPalette = ref.watch(seedPaletteProvider);

    return MaterialApp.router(
      title: 'VIT-AP Pulse',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.buildLightTheme(
        dynamicSeed: _dynamicSeedColor,
        palette: seedPalette,
      ),
      darkTheme: AppTheme.buildDarkTheme(
        dynamicSeed: _dynamicSeedColor,
        palette: seedPalette,
      ),
      themeMode: themeMode,
      routerConfig: router,
    );
  }
}
