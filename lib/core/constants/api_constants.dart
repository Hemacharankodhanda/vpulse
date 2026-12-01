abstract final class ApiConstants {
  static const String defaultBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://127.0.0.1:8000',
  );

  static const String defaultApiKey = String.fromEnvironment(
    'API_KEY',
    defaultValue: 'test_key',
  );

  static const Duration requestTimeout = Duration(seconds: 15);

  // Storage keys
  static const String sessionKey = 'pulse_session';
  static const String demoModeKey = 'pulse_use_demo_mode';
  static const String regNumberKey = 'pulse_reg_number';
  static const String passwordKey = 'pulse_password';
  static const String customBaseUrlKey = 'pulse_custom_base_url';
}
