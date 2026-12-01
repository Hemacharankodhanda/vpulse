import 'package:flutter/foundation.dart';

/// Sealed failure hierarchy for the entire application.
/// Repositories return `Either<Failure, T>` rather than throwing.
@immutable
sealed class Failure {
  final String message;
  final String? code;

  const Failure(this.message, {this.code});

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Failure &&
          runtimeType == other.runtimeType &&
          message == other.message &&
          code == other.code;

  @override
  int get hashCode => Object.hash(message, code);

  @override
  String toString() => '$runtimeType: $message${code != null ? ' ($code)' : ''}';
}

/// Network connectivity, DNS, socket, or timeout failure.
class NetworkFailure extends Failure {
  const NetworkFailure([super.message = 'No internet connection. Please check your network.']);
}

/// Authentication failed or session expired.
class AuthenticationFailure extends Failure {
  const AuthenticationFailure([super.message = 'Your session has expired. Please log in again.']);
}

/// VTOP requires an OTP challenge response.
class OtpRequiredFailure extends Failure {
  final Map<String, dynamic>? challengeData;
  const OtpRequiredFailure({
    String message = 'One-time password required.',
    this.challengeData,
  }) : super(message);
}

/// Server responded with 5xx or bad gateway.
class ServerFailure extends Failure {
  final int statusCode;
  const ServerFailure({
    required this.statusCode,
    String message = 'The server encountered an error. Please try again later.',
  }) : super(message, code: '$statusCode');
}

/// JSON decoding, type cast, or unexpected payload structure.
class ParsingFailure extends Failure {
  const ParsingFailure([super.message = 'Failed to parse response data.']);
}

/// Local storage read/write error.
class StorageFailure extends Failure {
  const StorageFailure([super.message = 'Failed to read or write local storage.']);
}

/// Generic or unexpected failure.
class UnexpectedFailure extends Failure {
  const UnexpectedFailure([super.message = 'An unexpected error occurred.']);
}
