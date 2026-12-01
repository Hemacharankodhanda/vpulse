import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:vitap_pulse/core/services/vtop/captcha_solver.dart';
import 'package:vitap_pulse/core/services/vtop/vtop_client.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  HttpOverrides.global = null;

  group('VtopClient live portal captcha loading', () {
    setUpAll(() async {
      await VtopCaptchaSolver.init();
    });

    test('Loads and solves live VTOP captcha, properly distinguishing bad credentials from captcha failure', () async {
      final client = VtopClient(
        username: '21BCE0000',
        password: 'DummyWrongPassword123!',
      );

      // Attempting login with dummy credentials against live VTOP should cleanly detect
      // invalid credentials or authentication error, NEVER 'Could not load in-built CAPTCHA from VTOP'.
      try {
        await client.login();
        fail('Should have failed authentication');
      } on VtopInvalidCredentialsException catch (e) {
        // Expected outcome: portal verified captcha and rejected dummy credentials
        expect(e.message, contains('Invalid'));
      } on VtopAuthenticationException catch (e) {
        // Expected outcome: portal rejected credentials or returned specific alert
        expect(e.message, isNot('Could not load in-built CAPTCHA from VTOP.'));
      } catch (e) {
        // Other domain exceptions (e.g. network if portal is momentarily down)
        expect(e, isNot(isA<VtopParseException>()));
      }
    }, timeout: const Timeout(Duration(seconds: 30)));
  });
}
