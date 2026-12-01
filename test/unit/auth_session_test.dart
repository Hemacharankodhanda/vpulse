import 'package:flutter_test/flutter_test.dart';
import 'package:vitap_pulse/core/models/user_session.dart';

void main() {
  group('UserSession isDemo detection', () {
    test('Identifies demo session from demo cookie', () {
      const session = UserSession(
        registrationNumber: '21BCE7625',
        cookie: 'demo_cookie',
        csrfToken: 'csrf_mock',
        userAgent: 'MockAgent/1.0',
      );
      expect(session.isDemo, isTrue);
    });

    test('Identifies demo session from demo registration number', () {
      const session = UserSession(
        registrationNumber: 'DEMO_USER',
        cookie: 'real_session_cookie_123',
        csrfToken: 'csrf_real',
        userAgent: 'Dart/3.0',
      );
      expect(session.isDemo, isTrue);
    });

    test('Identifies live user session with live credentials', () {
      const session = UserSession(
        registrationNumber: '21BCE9999',
        cookie: 'vtop_real_auth_token_xyz',
        csrfToken: 'csrf_real',
        userAgent: 'Dart/3.0',
      );
      expect(session.isDemo, isFalse);
    });
  });
}
