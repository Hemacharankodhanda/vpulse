import 'package:flutter_test/flutter_test.dart';
import 'package:vitap_pulse/core/errors/failure.dart';

void main() {
  group('Failure sealed hierarchy exhaustiveness', () {
    test('Every failure subtype preserves message and code', () {
      const net = NetworkFailure('No connection');
      const auth = AuthenticationFailure('Session terminated');
      const otp = OtpRequiredFailure(message: 'OTP sent', challengeData: {'k': 'v'});
      const server = ServerFailure(statusCode: 502, message: 'Bad Gateway');
      const parse = ParsingFailure('Malformed JSON');

      expect(net.message, 'No connection');
      expect(auth.message, 'Session terminated');
      expect(otp.challengeData?['k'], 'v');
      expect(server.code, '502');
      expect(parse.message, 'Malformed JSON');
    });

    test('Sealed switch over failure compiles exhaustively', () {
      const Failure f = ServerFailure(statusCode: 500);

      final label = switch (f) {
        NetworkFailure() => 'net',
        AuthenticationFailure() => 'auth',
        OtpRequiredFailure() => 'otp',
        ServerFailure() => 'server',
        ParsingFailure() => 'parse',
        StorageFailure() => 'storage',
        UnexpectedFailure() => 'unexpected',
      };

      expect(label, 'server');
    });
  });
}
