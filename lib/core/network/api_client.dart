import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:fpdart/fpdart.dart';
import 'package:http/http.dart' as http;
import '../constants/api_constants.dart';
import '../errors/failure.dart';
import '../models/user_session.dart';

/// Wraps http.Client with API key, session handling, timeouts, and live VTOP communication.
class ApiClient {
  final http.Client _client;
  final String baseUrl;
  final String apiKey;

  ApiClient({
    http.Client? client,
    this.baseUrl = ApiConstants.defaultBaseUrl,
    this.apiKey = ApiConstants.defaultApiKey,
  }) : _client = client ?? http.Client();

  Map<String, String> _headers() => {
        'Content-Type': 'application/json',
        'X-API-Key': apiKey,
      };

  /// Posts to endpoint with session payload, returning `Either<Failure, dynamic>`
  Future<Either<Failure, dynamic>> post(
    String endpoint, {
    Map<String, dynamic>? body,
    UserSession? session,
  }) async {
    final cleanBase = baseUrl.endsWith('/') ? baseUrl.substring(0, baseUrl.length - 1) : baseUrl;
    final cleanEndpoint = endpoint.startsWith('/') ? endpoint : '/$endpoint';
    final fullUrl = (!cleanBase.startsWith('http://') && !cleanBase.startsWith('https://'))
        ? 'http://$cleanBase$cleanEndpoint'
        : '$cleanBase$cleanEndpoint';
    final uri = Uri.parse(fullUrl);
    final payload = <String, dynamic>{
      if (session != null) 'session': session.toJson(),
      ...?body,
    };

    try {
      final response = await _client
          .post(
            uri,
            headers: _headers(),
            body: jsonEncode(payload),
          )
          .timeout(ApiConstants.requestTimeout);

      if (response.statusCode == 401) {
        return const Left(AuthenticationFailure('Your VTOP session has expired.'));
      }

      if (response.statusCode != 200 && response.statusCode != 201) {
        return Left(ServerFailure(
          statusCode: response.statusCode,
          message: 'Server returned error ${response.statusCode}: ${response.body}',
        ));
      }

      final decoded = jsonDecode(response.body);
      return Right(decoded);
    } on SocketException catch (_) {
      return Left(NetworkFailure(
        'Could not connect to VTOP API server at $baseUrl.\n'
        'Check that the vit_ap_vtop_api server is running and the URL is reachable.',
      ));
    } on TimeoutException {
      return Left(NetworkFailure('VTOP API server at $baseUrl took too long to respond.'));
    } on FormatException {
      return const Left(ParsingFailure('Invalid JSON response format from server.'));
    } catch (e) {
      return Left(UnexpectedFailure(e.toString()));
    }
  }

  void close() {
    _client.close();
  }
}
