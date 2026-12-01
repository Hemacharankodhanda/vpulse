import 'package:flutter/foundation.dart';

@immutable
class UserSession {
  final String registrationNumber;
  final String cookie;
  final String csrfToken;
  final String userAgent;

  const UserSession({
    required this.registrationNumber,
    required this.cookie,
    required this.csrfToken,
    required this.userAgent,
  });

  factory UserSession.fromJson(Map<String, dynamic> json) {
    return UserSession(
      registrationNumber: (json['registration_number'] as String?) ?? '',
      cookie: (json['cookie'] as String?) ?? '',
      csrfToken: (json['csrf_token'] as String?) ?? '',
      userAgent: (json['user_agent'] as String?) ?? '',
    );
  }

  bool get isDemo =>
      cookie == 'demo_cookie' ||
      registrationNumber.toLowerCase().contains('demo');

  Map<String, dynamic> toJson() => {
        'registration_number': registrationNumber,
        'cookie': cookie,
        'csrf_token': csrfToken,
        'user_agent': userAgent,
      };

  UserSession copyWith({
    String? registrationNumber,
    String? cookie,
    String? csrfToken,
    String? userAgent,
  }) {
    return UserSession(
      registrationNumber: registrationNumber ?? this.registrationNumber,
      cookie: cookie ?? this.cookie,
      csrfToken: csrfToken ?? this.csrfToken,
      userAgent: userAgent ?? this.userAgent,
    );
  }
}
