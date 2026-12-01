part of 'init_dependencies.dart';

Future<ProviderContainer> _initDependencies() async {
  const secureStorage = FlutterSecureStorage();
  final sharedPreferences = await SharedPreferences.getInstance();

  try {
    await VtopCaptchaSolver.init();
  } catch (_) {}

  return ProviderContainer(
    overrides: [
      secureStorageProvider.overrideWithValue(secureStorage),
      sharedPreferencesProvider.overrideWithValue(sharedPreferences),
    ],
  );
}
