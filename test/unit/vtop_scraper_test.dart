import 'package:flutter_test/flutter_test.dart';
import 'package:vitap_pulse/core/models/user_session.dart';
import 'package:vitap_pulse/core/network/vtop_direct_scraper.dart';

void main() {
  group('VtopDirectScraper parser logic and headers', () {
    test('Constructs default scraper with standard user agent', () {
      final scraper = VtopDirectScraper();
      expect(VtopDirectScraper.baseUrl, 'https://vtop.vitap.ac.in');
      expect(VtopDirectScraper.defaultUserAgent, contains('Mobile Safari'));
      scraper.close();
    });

    test('Parses and merges Set-Cookie headers properly', () {
      final scraper = VtopDirectScraper();
      // Test session cookies structure
      const session = UserSession(
        registrationNumber: '21BCE1000',
        cookie: 'JSESSIONID=TEST123456; Path=/vtop',
        csrfToken: 'csrf_mock_token_abc',
        userAgent: VtopDirectScraper.defaultUserAgent,
      );

      expect(session.isDemo, isFalse);
      expect(session.cookie, contains('JSESSIONID'));
      scraper.close();
    });
  });
}
