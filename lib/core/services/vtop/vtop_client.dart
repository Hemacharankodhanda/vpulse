import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:html/dom.dart' as dom;
import 'package:html/parser.dart' as html_parser;
import '../../../features/academics/model/academic_models.dart';
import '../../../features/attendance/model/attendance_item.dart';
import '../../../features/campus/model/campus_models.dart';
import '../../../features/timetable/model/timetable_class.dart';
import '../../models/semester_info.dart';
import '../../models/student_profile.dart';
import 'captcha_solver.dart';

sealed class VtopException implements Exception {
  final String message;
  const VtopException(this.message);

  @override
  String toString() => message;
}

class VtopSessionExpiredException extends VtopException {
  const VtopSessionExpiredException([super.message = 'VTOP session has expired.']);
}

class VtopInvalidCredentialsException extends VtopException {
  const VtopInvalidCredentialsException([super.message = 'Invalid username or password.']);
}

class VtopLoginOtpRequiredException extends VtopException {
  const VtopLoginOtpRequiredException([super.message = '2FA OTP is required for this login.']);
}

class VtopAuthenticationException extends VtopException {
  const VtopAuthenticationException(super.message);
}

class VtopParseException extends VtopException {
  const VtopParseException(super.message);
}

class VtopNetworkException extends VtopException {
  const VtopNetworkException(super.message);
}

/// Standalone, high-fidelity HTTP Client for VIT-AP VTOP.
///
/// Implements the exact session model, TLS handling, automated CAPTCHA solving,
/// and HTML parsing from `vitap_student_app` (`lib_vtop`).
class VtopClient {
  static const String baseUrl = 'https://vtop.vitap.ac.in';
  static const String defaultUserAgent =
      'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36';

  final String username;
  final String password;
  final String userAgent;

  final HttpClient _ioClient;
  final Map<String, String> _cookieJar = {};

  String? _csrfToken;
  String? _authorizedId;
  bool _isAuthenticated = false;
  Uri? _lastResponseUri;

  bool get isAuthenticated => _isAuthenticated;
  String? get csrfToken => _csrfToken;
  String get authorizedId => _authorizedId ?? username.trim().toUpperCase();
  Uri? get lastResponseUri => _lastResponseUri;
  Map<String, String> get cookies => Map.unmodifiable(_cookieJar);
  String get cookieHeader => _buildCookieHeader();

  VtopClient({
    required this.username,
    required this.password,
    String? userAgent,
    HttpClient? customHttpClient,
  })  : userAgent = (userAgent != null && userAgent.isNotEmpty) ? userAgent : defaultUserAgent,
        _ioClient = customHttpClient ?? _createDefaultHttpClient();

  static HttpClient _createDefaultHttpClient() {
    final client = HttpClient()
      ..badCertificateCallback = (X509Certificate cert, String host, int port) {
        // VTOP server omits Sectigo intermediate CA in its chain
        return host.contains('vitap.ac.in');
      };
    return client;
  }

  void _recordCookies(List<Cookie> cookies) {
    for (final c in cookies) {
      if (c.name.isNotEmpty) {
        _cookieJar[c.name] = c.value;
      }
    }
  }

  String _buildCookieHeader() {
    return _cookieJar.entries.map((e) => '${e.key}=${e.value}').join('; ');
  }

  void _setHeaders(HttpHeaders headers, {String? referer, String? contentType}) {
    headers.set('User-Agent', userAgent);
    headers.set('Accept', 'text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8');
    headers.set('Accept-Language', 'en-US,en;q=0.9');
    headers.set('Upgrade-Insecure-Requests', '1');
    headers.set('Sec-Fetch-Dest', 'document');
    headers.set('Sec-Fetch-Mode', 'navigate');
    headers.set('Sec-Fetch-Site', 'same-origin');
    headers.set('Sec-Fetch-User', '?1');
    headers.set('Priority', 'u=0, i');

    if (referer != null) {
      headers.set('Referer', referer);
    }
    if (contentType != null) {
      headers.set('Content-Type', contentType);
    }
    final cookieStr = _buildCookieHeader();
    if (cookieStr.isNotEmpty) {
      headers.set('Cookie', cookieStr);
    }
  }

  /// Sends a GET request and transparently follows 301/302/303/307 redirects while persisting cookies.
  Future<String> _get(Uri uri, {String? referer, int maxRedirects = 6}) async {
    Uri currentUri = uri;
    for (int i = 0; i < maxRedirects; i++) {
      final req = await _ioClient.getUrl(currentUri);
      _setHeaders(req.headers, referer: referer ?? '$baseUrl/vtop/open/page');
      final resp = await req.close();
      _recordCookies(resp.cookies);
      _lastResponseUri = currentUri;

      if (resp.statusCode == 301 || resp.statusCode == 302 || resp.statusCode == 303 || resp.statusCode == 307) {
        final loc = resp.headers.value('location');
        if (loc != null) {
          referer = currentUri.toString();
          currentUri = Uri.parse(loc.startsWith('http') ? loc : '$baseUrl$loc');
          continue;
        }
      }

      final body = await utf8.decodeStream(resp);
      _extractCsrfFromHtml(body);
      return body;
    }
    throw const VtopNetworkException('Too many redirects while communicating with VTOP.');
  }

  /// Sends a form-urlencoded POST request and follows any subsequent redirect (302) via GET.
  Future<String> _postForm(Uri uri, Map<String, String> body, {String? referer}) async {
    final req = await _ioClient.postUrl(uri);
    _setHeaders(
      req.headers,
      referer: referer ?? '$baseUrl/vtop/content',
      contentType: 'application/x-www-form-urlencoded',
    );

    final encodedBody = body.entries
        .map((e) => '${Uri.encodeQueryComponent(e.key)}=${Uri.encodeQueryComponent(e.value)}')
        .join('&');
    req.write(encodedBody);

    final resp = await req.close();
    _recordCookies(resp.cookies);
    _lastResponseUri = uri;

    if (resp.statusCode == 301 || resp.statusCode == 302 || resp.statusCode == 303 || resp.statusCode == 307) {
      final loc = resp.headers.value('location');
      if (loc != null) {
        final nextUri = Uri.parse(loc.startsWith('http') ? loc : '$baseUrl$loc');
        return await _get(nextUri, referer: uri.toString());
      }
    }

    final respBody = await utf8.decodeStream(resp);
    _extractCsrfFromHtml(respBody);
    return respBody;
  }

  void _extractCsrfFromHtml(String html) {
    if (html.isEmpty) return;
    try {
      final doc = html_parser.parse(html);
      final csrfInput = doc.querySelector('input[name="_csrf"]');
      final csrfVal = csrfInput?.attributes['value'];
      if (csrfVal != null && csrfVal.trim().isNotEmpty) {
        _csrfToken = csrfVal.trim();
      }

      final authInput = doc.querySelector('input[name="authorizedIDX"]');
      final authVal = authInput?.attributes['value'];
      if (authVal != null && authVal.trim().isNotEmpty) {
        _authorizedId = authVal.trim().toUpperCase();
      }
    } catch (_) {}

    // Robust fallback regexes covering any HTML attribute ordering
    if (_csrfToken == null) {
      final match = RegExp(r'name=["' "'" r']_csrf["' "'" r'][^>]*value=["' "'" r']([^"' "'" r']+)["' "'" r']', caseSensitive: false).firstMatch(html) ??
                    RegExp(r'name="_csrf"[^>]*value="([^"]+)"', caseSensitive: false).firstMatch(html);
      if (match != null && match.group(1) != null) {
        _csrfToken = match.group(1)!.trim();
      }
    }
    if (_authorizedId == null) {
      final regMatch = RegExp(r'name="authorizedIDX"[^>]*value="([^"]+)"', caseSensitive: false).firstMatch(html) ??
                       RegExp(r'value="([^"]+)"[^>]*name="authorizedIDX"', caseSensitive: false).firstMatch(html);
      if (regMatch != null && regMatch.group(1) != null && regMatch.group(1)!.trim().isNotEmpty) {
        _authorizedId = regMatch.group(1)!.trim().toUpperCase();
      }
    }
  }

  bool _isOtpRequired(String html) {
    try {
      final doc = html_parser.parse(html);
      return doc.querySelector('form#securityOtpForm') != null ||
             doc.querySelector('input#securityOtpCode') != null;
    } catch (_) {
      return false;
    }
  }

  void reset() {
    _cookieJar.clear();
    _csrfToken = null;
    _authorizedId = null;
    _lastResponseUri = null;
    _isAuthenticated = false;
  }

  /// Complete login sequence with automatic neural CAPTCHA solving.
  /// Retries up to 8 times if VTOP rejects the CAPTCHA.
  Future<void> login() async {
    if (!VtopCaptchaSolver.isInitialized) {
      await VtopCaptchaSolver.init();
    }
    final solver = VtopCaptchaSolver.instance;

    reset();

    const maxCapAttempts = 8;
    for (int attempt = 0; attempt < maxCapAttempts; attempt++) {
      String? base64Captcha;

      // 1. Initial handshake: establish session and load prelogin page
      if (attempt == 0 || _csrfToken == null) {
        reset();
        await _get(Uri.parse('$baseUrl/vtop/open/page'));

        if (_csrfToken == null) {
          throw const VtopParseException('Failed to obtain initial CSRF token from VTOP.');
        }

        final setupPage = await _postForm(
          Uri.parse('$baseUrl/vtop/prelogin/setup'),
          {'_csrf': _csrfToken!, 'flag': 'VTOP'},
          referer: '$baseUrl/vtop/open/page',
        );

        if (setupPage.contains('base64,')) {
          final match = RegExp(r'data:image/[^;]+;base64,([A-Za-z0-9+/=\s]+)').firstMatch(setupPage);
          if (match != null) {
            base64Captcha = match.group(1)!.replaceAll(RegExp(r'\s+'), '');
          }
        }
      }

      // 2. Dedicated fallback: retrieve in-built CAPTCHA directly from VTOP's captcha endpoint
      if (base64Captcha == null) {
        try {
          final capPage = await _get(
            Uri.parse('$baseUrl/vtop/get/new/captcha'),
            referer: '$baseUrl/vtop/login',
          );
          if (capPage.contains('base64,')) {
            final match = RegExp(r'data:image/[^;]+;base64,([A-Za-z0-9+/=\s]+)').firstMatch(capPage);
            if (match != null) {
              base64Captcha = match.group(1)!.replaceAll(RegExp(r'\s+'), '');
            }
          }
        } catch (_) {}
      }

      // 3. If captcha could not be loaded on this attempt, force full session refresh
      if (base64Captcha == null) {
        _csrfToken = null;
        continue;
      }

      // 4. Automatically solve CAPTCHA via Neural Net
      final solvedCaptcha = solver.solveFromBase64(base64Captcha);

      // 5. Submit credentials
      final loginResp = await _postForm(
        Uri.parse('$baseUrl/vtop/login'),
        {
          '_csrf': _csrfToken!,
          'username': username.trim().toUpperCase(),
          'password': password,
          'captchaStr': solvedCaptcha,
        },
        referer: '$baseUrl/vtop/login',
      );

      final finalUrl = _lastResponseUri?.toString() ?? '';

      // Check if redirected to error page or response contains error markers
      if (finalUrl.contains('error') ||
          loginResp.contains('Invalid Captcha') ||
          loginResp.contains('Invalid LoginId/Password') ||
          loginResp.contains('Invalid  Username/Password') ||
          loginResp.contains('Invalid User') ||
          loginResp.contains('User does not exist')) {

        // Check for Invalid Captcha -> loop and retry with fresh captcha
        if (loginResp.contains('Invalid Captcha') || loginResp.contains('captcha error')) {
          continue;
        }

        // Check for OTP Requirement on error page
        if (_isOtpRequired(loginResp)) {
          _isAuthenticated = false;
          throw const VtopLoginOtpRequiredException();
        }

        // Check for Bad Credentials
        if (loginResp.contains('Invalid LoginId/Password') ||
            loginResp.contains('Invalid  Username/Password') ||
            loginResp.contains('Invalid User') ||
            loginResp.contains('User does not exist')) {
          _isAuthenticated = false;
          throw const VtopInvalidCredentialsException();
        }

        // Check for specific alert error on page
        final doc = html_parser.parse(loginResp);
        final alertMsg = doc.querySelector('span.text-danger.text-center[role="alert"]')?.text.trim() ??
                         doc.querySelector('.text-danger')?.text.trim();
        if (alertMsg != null && alertMsg.isNotEmpty && !alertMsg.contains('Session Timed Out')) {
          _isAuthenticated = false;
          throw VtopAuthenticationException(alertMsg);
        }

        // Other portal error on error page -> retry with fresh session
        _csrfToken = null;
        continue;
      }

      // Check for OTP Requirement
      if (_isOtpRequired(loginResp)) {
        _isAuthenticated = false;
        throw const VtopLoginOtpRequiredException();
      }

      // Successful login established!
      // Prime the authenticated Spring Security session and capture post-login CSRF token & authorizedId
      if (_lastResponseUri?.path != '/vtop/content') {
        try {
          await _get(Uri.parse('$baseUrl/vtop/content'), referer: '$baseUrl/vtop/login');
        } catch (_) {}
      }

      _authorizedId ??= username.trim().toUpperCase();
      _isAuthenticated = true;
      return;
    }

    throw const VtopAuthenticationException('Maximum login attempts exceeded. Please try again.');
  }

  /// Sends a multipart/form-data POST request (used by VTOP for OTP validation & resend).
  Future<String> _postMultipart(Uri uri, Map<String, String> fields, {String? referer}) async {
    final boundary = '----DartBoundary${DateTime.now().millisecondsSinceEpoch}';
    final req = await _ioClient.postUrl(uri);
    _setHeaders(
      req.headers,
      referer: referer ?? '$baseUrl/vtop/login',
      contentType: 'multipart/form-data; boundary=$boundary',
    );

    final buffer = StringBuffer();
    for (final entry in fields.entries) {
      buffer.write('--$boundary\r\n');
      buffer.write('Content-Disposition: form-data; name="${entry.key}"\r\n\r\n');
      buffer.write('${entry.value}\r\n');
    }
    buffer.write('--$boundary--\r\n');

    req.write(buffer.toString());
    final resp = await req.close();
    _recordCookies(resp.cookies);
    _lastResponseUri = uri;

    return await utf8.decodeStream(resp);
  }

  /// Verifies 2FA Login OTP
  Future<void> verifyLoginOtp(String otpCode) async {
    if (_csrfToken == null) {
      throw const VtopSessionExpiredException();
    }

    final resp = await _postMultipart(
      Uri.parse('$baseUrl/vtop/validateSecurityOtp'),
      {
        '_csrf': _csrfToken!,
        'otpCode': otpCode.trim(),
      },
      referer: '$baseUrl/vtop/login',
    );

    if (resp.contains('"status":"INVALID"') || resp.contains('Invalid OTP')) {
      throw const VtopAuthenticationException('The OTP code entered is incorrect. Please try again.');
    }
    if (resp.contains('"status":"EXPIRED"') || resp.contains('OTP has expired')) {
      throw const VtopAuthenticationException('The OTP code has expired. Please sign in again.');
    }

    String redirectPath = '/vtop/content';
    try {
      final json = jsonDecode(resp) as Map<String, dynamic>;
      if (json['status'] == 'SUCCESS' && json.containsKey('redirectUrl')) {
        redirectPath = json['redirectUrl'] as String;
      }
    } catch (_) {}

    await _get(Uri.parse('$baseUrl$redirectPath'), referer: '$baseUrl/vtop/login');
    _authorizedId ??= username.trim().toUpperCase();
    _isAuthenticated = true;
  }

  /// Requests a new OTP to be sent for login authentication.
  Future<void> resendLoginOtp() async {
    if (_csrfToken == null) {
      throw const VtopSessionExpiredException();
    }

    final resp = await _postMultipart(
      Uri.parse('$baseUrl/vtop/resendSecurityOtp'),
      {
        '_csrf': _csrfToken!,
      },
      referer: '$baseUrl/vtop/login',
    );

    try {
      final json = jsonDecode(resp) as Map<String, dynamic>;
      if (json['status'] != 'SUCCESS') {
        throw VtopAuthenticationException(json['message']?.toString() ?? 'Failed to resend OTP.');
      }
    } catch (e) {
      if (e is VtopAuthenticationException) rethrow;
    }
  }

  /// Fetches registered semesters, checking timetable, attendance, marks, and exam schedule.
  Future<List<SemesterInfo>> getSemesters() async {
    // 1. Ensure /vtop/content is primed so session attributes and fresh CSRF tokens exist
    if (_lastResponseUri?.path != '/vtop/content') {
      try {
        await _get(Uri.parse('$baseUrl/vtop/content'), referer: '$baseUrl/vtop/login');
      } catch (_) {}
    }

    const pages = [
      'academics/common/StudentTimeTable',
      'academics/common/StudentAttendance',
      'examinations/StudentMarkView',
      'examinations/StudExamSchedule',
      'examinations/examGradeView/StudentGradeHistory',
    ];

    bool hadSessionExpiry = false;

    for (final page in pages) {
      try {
        final sems = await _fetchSemestersFrom(page);
        if (sems.isNotEmpty) {
          return sems;
        }
      } on VtopSessionExpiredException {
        hadSessionExpiry = true;
      } catch (_) {}
    }

    if (hadSessionExpiry) {
      throw const VtopSessionExpiredException('VTOP session expired while discovering registered semesters.');
    }

    return [];
  }

  Future<List<SemesterInfo>> _fetchSemestersFrom(String pagePath) async {
    if (_csrfToken == null) throw const VtopSessionExpiredException();

    final html = await _postForm(
      Uri.parse('$baseUrl/vtop/$pagePath'),
      {
        'verifyMenu': 'true',
        'authorizedID': authorizedId,
        '_csrf': _csrfToken!,
        'nocache': DateTime.now().millisecondsSinceEpoch.toString(),
      },
    );

    if (html.contains('Session Expired') || html.contains('Session Timed Out')) {
      throw const VtopSessionExpiredException('Session expired while fetching semesters.');
    }

    if (html.contains('This menu is not available at present')) {
      return [];
    }

    final doc = html_parser.parse(html);
    final selects = doc.querySelectorAll('select');
    dom.Element? select;
    for (final s in selects) {
      final name = (s.attributes['name'] ?? '').toLowerCase();
      final id = (s.attributes['id'] ?? '').toLowerCase();
      if (name.contains('semestersubid') ||
          id.contains('semestersubid') ||
          name.contains('semester') ||
          id.contains('semester')) {
        select = s;
        break;
      }
    }
    select ??= doc.querySelector('select[name="semesterSubId"]') ??
        doc.querySelector('select#semesterSubId') ??
        doc.querySelector('select');
    if (select == null) return [];

    final List<SemesterInfo> results = [];
    final options = select.querySelectorAll('option');
    for (final opt in options) {
      final val = (opt.attributes['value'] ?? '').trim();
      final text = opt.text.trim().replaceAll('- AMR', '').trim();
      if (val.isNotEmpty &&
          !val.toLowerCase().contains('select') &&
          !val.toLowerCase().contains('choose') &&
          !text.toLowerCase().contains('select') &&
          !text.toLowerCase().contains('choose')) {
        final info = SemesterInfo(id: val, name: text);
        if (!results.contains(info)) {
          results.add(info);
        }
      }
    }
    return results;
  }

  void _throwIfSessionExpired(String html) {
    final lower = html.toLowerCase();
    if (_lastResponseUri?.path.contains('/login') == true ||
        lower.contains('session expired') ||
        lower.contains('id="vtoploginform"') ||
        lower.contains('name="captchastr"')) {
      throw const VtopSessionExpiredException(
        'VTOP session expired. Re-authenticating...',
      );
    }
  }

  /// Scrapes attendance records for the given semesterSubId
  Future<List<AttendanceItem>> getAttendance(String semesterSubId) async {
    if (_csrfToken == null) throw const VtopSessionExpiredException();

    final html = await _postForm(
      Uri.parse('$baseUrl/vtop/processViewStudentAttendance'),
      {
        '_csrf': _csrfToken!,
        'semesterSubId': semesterSubId,
        'authorizedID': authorizedId,
      },
    );

    _throwIfSessionExpired(html);
    return parseAttendanceHtml(html);
  }

  /// Scrapes weekly timetable for the given semesterSubId
  Future<Map<String, List<TimetableClass>>> getTimetable(String semesterSubId) async {
    if (_csrfToken == null) throw const VtopSessionExpiredException();

    final html = await _postForm(
      Uri.parse('$baseUrl/vtop/processViewTimeTable'),
      {
        '_csrf': _csrfToken!,
        'semesterSubId': semesterSubId,
        'authorizedID': authorizedId,
      },
    );

    _throwIfSessionExpired(html);
    return parseTimetableHtml(html);
  }

  /// Scrapes Student Profile and Mentor Details
  Future<StudentProfile> getProfile() async {
    if (_csrfToken == null) throw const VtopSessionExpiredException();

    final html = await _postForm(
      Uri.parse('$baseUrl/vtop/studentsRecord/StudentProfileAllView'),
      {
        '_csrf': _csrfToken!,
        'authorizedID': authorizedId,
        'nocache': '@(new Date().getTime())',
      },
    );

    _throwIfSessionExpired(html);
    return parseProfileHtml(html, registrationNumber: authorizedId);
  }

  /// Scrapes Grade History (CGPA, credits, graded courses)
  Future<GradeHistory> getGradeHistory() async {
    if (_csrfToken == null) throw const VtopSessionExpiredException();

    final html = await _postForm(
      Uri.parse('$baseUrl/vtop/examinations/examGradeView/StudentGradeHistory'),
      {
        'verifyMenu': 'true',
        '_csrf': _csrfToken!,
        'authorizedID': authorizedId,
        'nocache': '@(new Date().getTime())',
      },
    );

    _throwIfSessionExpired(html);
    return parseGradeHistoryHtml(html);
  }

  /// Scrapes continuous assessment marks for all courses in a semester
  Future<List<CourseMarks>> getMarks(String semesterSubId) async {
    if (_csrfToken == null) throw const VtopSessionExpiredException();

    final html = await _postMultipart(
      Uri.parse('$baseUrl/vtop/examinations/doStudentMarkView'),
      {
        'authorizedID': authorizedId,
        'semesterSubId': semesterSubId,
        '_csrf': _csrfToken!,
      },
      referer: '$baseUrl/vtop/openPage',
    );

    _throwIfSessionExpired(html);
    return parseMarksHtml(html);
  }

  /// Scrapes examination schedule for all courses in a semester
  Future<List<ExamScheduleGroup>> getExamSchedule(String semesterSubId) async {
    if (_csrfToken == null) throw const VtopSessionExpiredException();

    final html = await _postMultipart(
      Uri.parse('$baseUrl/vtop/examinations/doSearchExamScheduleForStudent'),
      {
        'authorizedID': authorizedId,
        'semesterSubId': semesterSubId,
        '_csrf': _csrfToken!,
      },
      referer: '$baseUrl/vtop/openPage',
    );

    _throwIfSessionExpired(html);
    return parseExamScheduleHtml(html);
  }

  /// Scrapes detailed day-by-day attendance history for a single course
  Future<List<AttendanceDetailRecord>> getAttendanceDetail({
    required String semesterSubId,
    required String courseId,
    required String courseType,
  }) async {
    if (_csrfToken == null) throw const VtopSessionExpiredException();

    final now = DateTime.now().toUtc();
    final months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    final weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    final timestamp = '${weekdays[now.weekday - 1]}, ${now.day.toString().padLeft(2, '0')} ${months[now.month - 1]} ${now.year} ${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}:${now.second.toString().padLeft(2, '0')} GMT';

    final html = await _postForm(
      Uri.parse('$baseUrl/vtop/processViewAttendanceDetail'),
      {
        '_csrf': _csrfToken!,
        'semesterSubId': semesterSubId,
        'registerNumber': authorizedId,
        'courseId': courseId,
        'courseType': courseType,
        'authorizedID': authorizedId,
        'x': timestamp,
      },
    );

    return parseAttendanceDetailHtml(html);
  }

  /// Scrapes biometric punch logs for a given date formatted as 'dd/MM/yyyy'
  Future<List<BiometricLog>> getBiometrics(String date) async {
    if (_csrfToken == null) throw const VtopSessionExpiredException();

    final now = DateTime.now().toUtc();
    final months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    final weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    final timestamp = '${weekdays[now.weekday - 1]}, ${now.day.toString().padLeft(2, '0')} ${months[now.month - 1]} ${now.year} ${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}:${now.second.toString().padLeft(2, '0')} GMT';

    final html = await _postForm(
      Uri.parse('$baseUrl/vtop/getStudBioHistory'),
      {
        '_csrf': _csrfToken!,
        'fromDate': date,
        'authorizedID': authorizedId,
        'x': timestamp,
      },
    );

    if (html.contains('Session Expired') ||
        html.contains('session has expired') ||
        html.contains('Not authorized') ||
        html.contains('Session Timeout')) {
      throw const VtopSessionExpiredException();
    }

    return parseBiometricsHtml(html);
  }

  // --- Static Parsers for Direct Scraping Parity with vitap_student_app ---

  static List<AttendanceItem> parseAttendanceHtml(String html) {
    if (html.contains('This menu is not available at present') || html.contains('Session Expired')) {
      return [];
    }

    final doc = html_parser.parse(html);
    final rows = doc.querySelectorAll('tr');
    final List<AttendanceItem> items = [];
    final onclickRegex = RegExp(
      r'''callStudentAttendanceDetailDisplay\s*\(\s*['"]?([^'",\s]+)['"]?\s*,\s*['"]?([^'",\s]+)['"]?\s*,\s*['"]?([^'",\s]+)['"]?\s*,\s*['"]?([^'",\s]+)['"]?\s*\)''',
    );

    for (final row in rows) {
      final cells = row.querySelectorAll('td');
      if (cells.length < 9) continue;

      final firstText = cells[0].text.trim().toLowerCase();
      if (row.querySelector('th') != null || firstText.contains('s.no') || firstText.contains('sl')) {
        continue;
      }

      String courseId = '';
      String courseTypeCode = '';

      // Unescape entities in row HTML and check for onclick
      final rowHtml = row.innerHtml
          .replaceAll('&#39;', "'")
          .replaceAll('&apos;', "'")
          .replaceAll('&quot;', '"');

      final match = onclickRegex.firstMatch(rowHtml);
      if (match != null) {
        courseId = match.group(3) ?? '';
        courseTypeCode = match.group(4) ?? '';
      } else {
        // Fallback: search on individual anchor or button attributes
        final aTag = row.querySelector('a[onclick*="callStudentAttendanceDetailDisplay"], button[onclick*="callStudentAttendanceDetailDisplay"]');
        if (aTag != null) {
          final onclick = (aTag.attributes['onclick'] ?? '')
              .replaceAll('&#39;', "'")
              .replaceAll('&apos;', "'")
              .replaceAll('&quot;', '"');
          final aMatch = onclickRegex.firstMatch(onclick);
          if (aMatch != null) {
            courseId = aMatch.group(3) ?? '';
            courseTypeCode = aMatch.group(4) ?? '';
          }
        }
      }

      final rawCourseName = cells[2].text.trim().replaceAll(RegExp(r'\s+'), ' ');
      final nameParts = rawCourseName.split(' - ');
      final courseCode = nameParts.isNotEmpty ? nameParts[0].trim() : '';
      final courseName = nameParts.length > 1 ? nameParts[1].trim() : '';
      final courseType = nameParts.length > 2 ? nameParts.last.trim() : (courseTypeCode.isNotEmpty ? courseTypeCode : 'Theory');

      if (courseTypeCode.isEmpty) {
        courseTypeCode = courseType.toLowerCase().contains('lab') ? 'LO' : 'ETH';
      }
      if (courseId.isEmpty) {
        courseId = courseCode;
      }

      final rawCode = cells[3].text.trim().replaceAll(RegExp(r'\s+'), ' ');
      final codeParts = rawCode.split(' - ');
      final classNumber = codeParts.isNotEmpty ? codeParts[0].trim() : '';
      final slot = codeParts.length > 1 ? codeParts[1].trim() : '';

      final faculty = cells[4].text.trim().replaceAll(RegExp(r'\s+'), ' ');
      final attended = int.tryParse(cells[5].text.trim()) ?? 0;
      final total = int.tryParse(cells[6].text.trim()) ?? 0;
      final rawPct = cells[7].text.trim().replaceAll('%', '');
      final pct = double.tryParse(rawPct) ?? (total > 0 ? (attended / total * 100) : 0.0);
      final debar = cells.length > 8 ? cells[8].text.trim() : 'Not Debarred';

      if (courseCode.isNotEmpty) {
        items.add(AttendanceItem(
          classNumber: classNumber,
          courseCode: courseCode,
          courseName: courseName.isNotEmpty ? courseName : courseCode,
          courseType: courseType,
          courseTypeCode: courseTypeCode,
          courseSlot: slot,
          faculty: faculty,
          attendedClasses: attended,
          totalClasses: total,
          attendancePercentage: pct,
          debarStatus: debar.isEmpty ? '-' : debar,
          courseId: courseId,
        ));
      }
    }
    return items;
  }

  static Map<String, List<TimetableClass>> parseTimetableHtml(String html) {
    final Map<String, List<TimetableClass>> weeklyTimetable = {
      'Monday': [],
      'Tuesday': [],
      'Wednesday': [],
      'Thursday': [],
      'Friday': [],
      'Saturday': [],
      'Sunday': [],
    };

    if (html.contains('This menu is not available at present') || html.contains('Session Expired')) {
      return weeklyTimetable;
    }

    final doc = html_parser.parse(html);
    final Map<String, String> classnameCode = {};
    final Map<String, String> facultyCode = {};
    final Map<String, String> courseToClassNbr = {};
    final Map<String, (String, String)> courseToSlotVenue = {};
    final tables = doc.querySelectorAll('table');

    // 1. First Pass: extract registered courses table
    for (final table in tables) {
      final rows = table.querySelectorAll('tr');
      for (final row in rows) {
        final cells = row.querySelectorAll('td');
        if (cells.length > 8) {
          final classNbr = cells[6].text.trim().replaceAll(RegExp(r'\s+'), '');
          final cname = cells[2].text.trim().replaceAll(RegExp(r'\s+'), ' ');
          final tep = cname.split(' - ').where((s) => s.isNotEmpty).toList();
          if (tep.length > 1) {
            final code = tep[0].trim();
            final nameParts = tep.sublist(1).join(' - ');
            final name = nameParts.split('(').first.trim();
            classnameCode.putIfAbsent(code, () => name);

            String courseType = 'UNK';
            if (cname.contains('( Embedded Theory )')) {
              courseType = 'ETH';
            } else if (cname.contains('( Embedded Lab )')) {
              courseType = 'ELA';
            } else if (cname.contains('( Theory Only )')) {
              courseType = 'TH';
            } else if (cname.contains('( Project )')) {
              courseType = 'PJT';
            }

            final courseKey = '${code}_$courseType';
            if (classNbr.isNotEmpty) {
              courseToClassNbr[courseKey] = classNbr;
            }

            final paragraphs = cells[7].querySelectorAll('p');
            if (paragraphs.length >= 2) {
              final slotText = paragraphs[0]
                  .text
                  .split(RegExp(r'\s+'))
                  .where((tok) => tok != '-')
                  .join(' ')
                  .trim();
              final venueText = paragraphs[1]
                  .text
                  .split(RegExp(r'\s+'))
                  .where((tok) => tok != '-')
                  .join(' ')
                  .trim();
              if (slotText.isNotEmpty && venueText.isNotEmpty) {
                courseToSlotVenue[courseKey] = (slotText, venueText);
              }
            } else {
              final cell7Text = cells[7].text.trim().replaceAll(RegExp(r'\s+'), ' ');
              final p = cell7Text.split(' - ');
              if (p.length >= 2) {
                courseToSlotVenue[courseKey] = (p[0].trim(), p[1].trim());
              }
            }

            final facultyInfo = cells[8].text.trim().replaceAll(RegExp(r'\s+'), ' ');
            if (facultyInfo.isNotEmpty && facultyInfo != 'Project') {
              final facultyName = facultyInfo.split(' - ').first.trim();
              if (facultyName.isNotEmpty && classNbr.isNotEmpty) {
                facultyCode[classNbr] = facultyName;
              }
            }
          }
        }
      }
    }

    // 2. Second pass: extract timetable matrix
    final List<_Timing> theoryTimings = [];
    final List<_Timing> labTimings = [];
    final List<_RawSlot> rawSlots = [];
    int countForOffset = 0;
    String currentDay = '';

    final tbodies = doc.querySelectorAll('tbody');
    dom.Element? matrixContainer;
    for (final dom.Element tb in tbodies) {
      if (tb.innerHtml.contains('THEORY') && tb.innerHtml.contains('LAB')) {
        matrixContainer = tb;
        break;
      }
    }
    if (matrixContainer == null) {
      for (final dom.Element t in tables) {
        if (t.innerHtml.contains('THEORY') && t.innerHtml.contains('LAB')) {
          matrixContainer = t;
          break;
        }
      }
    }
    matrixContainer ??= doc.body ?? doc.documentElement;
    if (matrixContainer == null) return weeklyTimetable;

    final List<dom.Element> matrixRows = matrixContainer.querySelectorAll('tr');
    for (final dom.Element row in matrixRows) {
      final List<dom.Element> cells = row.querySelectorAll('td');
      if (cells.length > 6) {
        final List<dom.Element> rowCells = List<dom.Element>.from(cells);
        if (countForOffset % 2 == 0) {
          currentDay = rowCells[0].text.trim().replaceAll(RegExp(r'\s+'), '').toUpperCase();
          rowCells.removeAt(0);
        }

        for (int index = 0; index < rowCells.length; index++) {
          final dom.Element val = rowCells[index];
          final String cellText = val.text.trim().replaceAll(RegExp(r'\s+'), ' ');
          if (countForOffset < 4) {
            if (countForOffset == 0) {
              theoryTimings.add(_Timing(serial: index, startTime: cellText));
            } else if (countForOffset == 1) {
              if (index < theoryTimings.length) {
                theoryTimings[index].endTime = cellText;
              }
            } else if (countForOffset == 2) {
              labTimings.add(_Timing(serial: index, startTime: cellText));
            } else if (countForOffset == 3) {
              if (index < labTimings.length) {
                labTimings[index].endTime = cellText;
              }
            }
          } else {
            if (cellText.length > 5 && index != 0) {
              final List<String> parts = cellText
                  .split('-')
                  .map((String s) => s.trim())
                  .where((String s) => s.isNotEmpty)
                  .toList();
              if (parts.length > 2) {
                final slotName = parts[0];
                final courseCode = parts[1];
                final courseType = parts[2];
                final roomNo = parts.length > 3 ? parts[3] : '';
                final block = parts.length > 4 ? parts.sublist(4).join(' ') : '';
                final courseName = classnameCode[courseCode] ?? courseCode;
                final courseKey = '${courseCode}_$courseType';
                final classNbr = courseToClassNbr[courseKey] ?? '';
                final isLab = countForOffset % 2 == 1;

                rawSlots.add(_RawSlot(
                  serial: index,
                  day: currentDay,
                  slot: slotName,
                  courseCode: courseCode,
                  courseType: courseType,
                  roomNo: roomNo,
                  block: block,
                  name: courseName,
                  classNbr: classNbr,
                  isLab: isLab,
                ));
              }
            }
          }
        }
        countForOffset++;
      }
    }

    for (final slot in rawSlots) {
      final timings = slot.isLab ? labTimings : theoryTimings;
      for (final t in timings) {
        if (t.serial == slot.serial) {
          slot.startTime = t.startTime;
          slot.endTime = t.endTime;
          break;
        }
      }
    }

    final Map<String, Map<String, List<_RawSlot>>> groupedSlots = {};
    for (final slot in rawSlots) {
      final dayKey = slot.day;
      final courseKey = '${slot.courseCode}_${slot.courseType}';
      groupedSlots.putIfAbsent(courseKey, () => {}).putIfAbsent(dayKey, () => []).add(slot);
    }

    final dayMap = {
      'MON': 'Monday',
      'TUE': 'Tuesday',
      'WED': 'Wednesday',
      'THU': 'Thursday',
      'FRI': 'Friday',
      'SAT': 'Saturday',
      'SUN': 'Sunday',
    };

    for (final entry in groupedSlots.entries) {
      final courseKey = entry.key;
      for (final dayEntry in entry.value.entries) {
        final day = dayEntry.key;
        final slots = dayEntry.value;
        if (slots.isEmpty) continue;

        slots.sort((a, b) => a.startTime.compareTo(b.startTime));

        final List<List<_RawSlot>> consecutiveGroups = [];
        List<_RawSlot> currentGroup = [];

        for (final slot in slots) {
          if (currentGroup.isEmpty) {
            currentGroup.add(slot);
          } else {
            final last = currentGroup.last;
            if ((last.endTime == slot.startTime || last.startTime == slot.startTime) &&
                last.courseCode == slot.courseCode &&
                last.courseType == slot.courseType) {
              currentGroup.add(slot);
            } else {
              consecutiveGroups.add(List.from(currentGroup));
              currentGroup = [slot];
            }
          }
        }
        if (currentGroup.isNotEmpty) {
          consecutiveGroups.add(currentGroup);
        }

        for (final group in consecutiveGroups) {
          final first = group.first;
          final last = group.last;
          final slotsCombined = group.map((s) => s.slot).join('+');

          final slotVenue = courseToSlotVenue[courseKey];
          final finalSlot = (slotVenue != null && slotVenue.$1.isNotEmpty)
              ? '${slotVenue.$1} -'
              : '$slotsCombined -';

          final venue = (slotVenue != null && slotVenue.$2.isNotEmpty)
              ? slotVenue.$2
              : '${first.roomNo}-${first.block.replaceAll(' ', '-')}';

          final faculty = facultyCode[first.classNbr] ??
              facultyCode.values.firstWhere((f) => true, orElse: () => 'Faculty Not Available');

          final targetDay = dayMap[day] ?? day;
          if (weeklyTimetable.containsKey(targetDay)) {
            weeklyTimetable[targetDay]!.add(TimetableClass(
              day: targetDay,
              startTime: first.startTime.isNotEmpty ? first.startTime : '09:00',
              endTime: last.endTime.isNotEmpty ? last.endTime : '09:50',
              courseName: first.name,
              slot: finalSlot,
              venue: venue,
              faculty: faculty,
              courseCode: first.courseCode,
              courseType: first.courseType,
            ));
          }
        }
      }
    }

    for (final list in weeklyTimetable.values) {
      list.sort((a, b) => a.startMinutes.compareTo(b.startMinutes));
    }

    return weeklyTimetable;
  }

  static StudentProfile parseProfileHtml(String html, {String registrationNumber = ''}) {
    final doc = html_parser.parse(html);

    String normalise(String s) =>
        s.replaceAll(RegExp(r'\s+'), ' ').trim().toUpperCase();

    String extractTableValue(String label) {
      final normLabel = normalise(label);
      final rows = doc.querySelectorAll('tr');
      for (final row in rows) {
        final tds = row.querySelectorAll('td');
        if (tds.length >= 2) {
          final cellLabel = normalise(tds[0].text);
          if (cellLabel == normLabel) {
            return tds[1].text.trim();
          }
        }
      }
      return '';
    }

    final appNo = extractTableValue('APPLICATION NUMBER');
    final name = extractTableValue('STUDENT NAME');
    final dob = extractTableValue('DATE OF BIRTH');
    final gender = extractTableValue('GENDER');
    final blood = extractTableValue('BLOOD GROUP');
    final email = extractTableValue('EMAIL');

    final mentorSection = doc.querySelectorAll('.accordion-item, tr');
    String extractMentorValue(String label) {
      final normLabel = normalise(label);
      for (final el in mentorSection) {
        final rows = el.querySelectorAll('tr');
        for (final row in (rows.isEmpty ? [el] : rows)) {
          final tds = row.querySelectorAll('td');
          if (tds.length >= 2 && normalise(tds[0].text) == normLabel) {
            return tds[1].text.trim();
          }
        }
      }
      return '';
    }

    final mentorDetails = MentorDetails(
      facultyId: extractMentorValue('FACULTY ID'),
      facultyName: extractMentorValue('FACULTY NAME'),
      facultyDesignation: extractMentorValue('FACULTY DESIGNATION'),
      school: extractMentorValue('SCHOOL'),
      cabin: extractMentorValue('CABIN'),
      facultyDepartment: extractMentorValue('FACULTY DEPARTMENT'),
      facultyEmail: extractMentorValue('FACULTY EMAIL'),
      facultyIntercom: extractMentorValue('FACULTY INTERCOM'),
      facultyMobileNumber: extractMentorValue('FACULTY MOBILE NUMBER'),
    );

    return StudentProfile(
      applicationNumber: appNo,
      registrationNumber: registrationNumber,
      studentName: name.isNotEmpty ? name : registrationNumber,
      dob: dob,
      gender: gender,
      bloodGroup: blood,
      email: email,
      mentorDetails: mentorDetails.facultyName.isNotEmpty ? mentorDetails : null,
    );
  }

  static GradeHistory parseGradeHistoryHtml(String html) {
    final doc = html_parser.parse(html);
    double cgpa = 0.0;
    int creditsRegistered = 0;
    int creditsEarned = 0;

    final summaryTables = doc.querySelectorAll('table.table.table-hover.table-bordered, table');
    for (final table in summaryTables) {
      if (table.innerHtml.contains('CGPA') || table.innerHtml.contains('Credits Earned')) {
        int regCol = -1;
        int earnCol = -1;
        int cgpaCol = -1;

        final rows = table.querySelectorAll('tr');
        for (final row in rows) {
          final cells = row.querySelectorAll('td, th');
          for (int c = 0; c < cells.length; c++) {
            final text = cells[c].text.trim().toLowerCase();
            if (text == 'cgpa' || text.contains('cgpa')) {
              cgpaCol = c;
            } else if (text.contains('registered')) {
              regCol = c;
            } else if (text.contains('earned')) {
              earnCol = c;
            }
          }

          if (cgpaCol != -1 && cells.length > cgpaCol) {
            final valText = cells[cgpaCol].text.trim();
            final parsedCgpa = double.tryParse(valText);
            if (parsedCgpa != null && parsedCgpa > 0.0 && parsedCgpa <= 10.0) {
              cgpa = parsedCgpa;
              if (regCol != -1 && cells.length > regCol) {
                final r = double.tryParse(cells[regCol].text.trim());
                if (r != null) creditsRegistered = r.round();
              }
              if (earnCol != -1 && cells.length > earnCol) {
                final e = double.tryParse(cells[earnCol].text.trim());
                if (e != null) creditsEarned = e.round();
              }
              break;
            }
          }
        }
      }

      // If not resolved by named column headers, parse the first row with valid numeric data
      if (cgpa == 0.0) {
        final bodyRows = table.querySelectorAll('tbody tr, tr');
        for (final row in bodyRows) {
          final cells = row.querySelectorAll('td');
          if (cells.length >= 3) {
            final r1 = double.tryParse(cells[0].text.trim());
            final r2 = double.tryParse(cells[1].text.trim());
            final r3 = double.tryParse(cells[2].text.trim());
            if (r3 != null && r3 > 0.0 && r3 <= 10.0) {
              cgpa = r3;
              if (r1 != null) creditsRegistered = r1.round();
              if (r2 != null) creditsEarned = r2.round();
              break;
            }
          }
        }
      }

      if (cgpa > 0.0) break;
    }

    final List<GradedCourse> courses = [];
    final courseTables = doc.querySelectorAll('table.customTable');
    for (final table in courseTables) {
      if (!table.innerHtml.contains('Course Code') && !table.innerHtml.contains('Effective Grades')) continue;
      final rows = table.querySelectorAll('tr.tableContent');
      for (final row in rows) {
        if (row.attributes['style']?.contains('display: none') == true ||
            row.id.contains('detailsView')) {
          continue;
        }
        final tds = row.querySelectorAll('td');
        if (tds.length >= 9) {
          final courseCode = tds[1].text.trim();
          if (courseCode.isEmpty || courseCode == 'Course Code' || courseCode.contains('Sl.')) {
            continue;
          }
          final title = tds[2].text.trim();
          final type = tds[3].text.trim();
          final credits = (double.tryParse(tds[4].text.trim()) ?? 0).toInt();
          final grade = tds[5].text.trim();
          final month = tds[6].text.trim();
          final dist = tds.length > 8 ? tds[8].text.trim() : '';

          if (courseCode.length >= 5 && grade.isNotEmpty && grade != '-') {
            courses.add(GradedCourse(
              courseCode: courseCode,
              courseTitle: title,
              courseType: type,
              credits: credits,
              grade: grade,
              examMonth: month,
              courseDistribution: dist,
            ));
          }
        }
      }
    }

    // Automatic fallback: If portal summary table was missing or had 0.0,
    // compute CGPA and credits accurately from the parsed course grades
    if (cgpa == 0.0 && courses.isNotEmpty) {
      double totalWeightedPoints = 0.0;
      int totalGradedCredits = 0;
      int calcEarned = 0;
      int calcRegistered = 0;

      for (final course in courses) {
        calcRegistered += course.credits;
        final pts = course.gradePoint;
        if (pts >= 0.0) {
          totalWeightedPoints += pts * course.credits;
          totalGradedCredits += course.credits;
          if (pts > 0.0) {
            calcEarned += course.credits;
          }
        } else if (course.grade.toUpperCase() == 'P') {
          calcEarned += course.credits;
        }
      }

      if (totalGradedCredits > 0) {
        cgpa = double.parse((totalWeightedPoints / totalGradedCredits).toStringAsFixed(2));
      }
      if (creditsEarned == 0) creditsEarned = calcEarned;
      if (creditsRegistered == 0) creditsRegistered = calcRegistered;
    }

    return GradeHistory(
      cgpa: cgpa,
      creditsEarned: creditsEarned,
      creditsRegistered: creditsRegistered,
      courses: courses,
    );
  }

  static List<CourseMarks> parseMarksHtml(String html) {
    if (html.contains('This menu is not available at present') || html.contains('Session Expired')) {
      return [];
    }

    final doc = html_parser.parse(html);
    final List<CourseMarks> courses = [];
    final contentRows = doc.querySelectorAll('tr.tableContent');
    CourseMarks? currentCourse;

    for (final row in contentRows) {
      final cells = row.querySelectorAll('td');
      if (cells.isEmpty) continue;

      final nestedTable = row.querySelector('table.customTable-level1');
      if (nestedTable != null && currentCourse != null) {
        final assessmentRows = nestedTable.querySelectorAll('tr.tableContent-level1');
        final List<MarkAssessment> assessments = [];
        for (final aRow in assessmentRows) {
          final aCells = aRow.querySelectorAll('td');
          if (aCells.length >= 7) {
            assessments.add(MarkAssessment(
              serialNumber: aCells[0].text.trim(),
              markTitle: aCells[1].text.trim(),
              maxMark: double.tryParse(aCells[2].text.trim()) ?? 0.0,
              weightage: double.tryParse(aCells[3].text.trim()) ?? 0.0,
              status: aCells[4].text.trim(),
              scoredMark: double.tryParse(aCells[5].text.trim()) ?? 0.0,
              weightageMark: double.tryParse(aCells[6].text.trim()) ?? 0.0,
              remark: aCells.length > 7 ? aCells[7].text.trim() : '-',
            ));
          }
        }
        courses.add(CourseMarks(
          serialNumber: currentCourse.serialNumber,
          courseCode: currentCourse.courseCode,
          courseTitle: currentCourse.courseTitle,
          courseType: currentCourse.courseType,
          faculty: currentCourse.faculty,
          slot: currentCourse.slot,
          assessments: assessments,
        ));
        currentCourse = null;
      } else if (cells.length >= 8) {
        currentCourse = CourseMarks(
          serialNumber: cells[0].text.trim(),
          courseCode: cells[2].text.trim(),
          courseTitle: cells[3].text.trim(),
          courseType: cells[4].text.trim(),
          faculty: cells.length > 6 ? cells[6].text.trim() : '',
          slot: cells.length > 7 ? cells[7].text.trim() : '',
          assessments: const [],
        );
      }
    }

    return courses;
  }

  static List<ExamScheduleGroup> parseExamScheduleHtml(String html) {
    if (html.contains('This menu is not available at present') || html.contains('Session Expired')) {
      return [];
    }

    final doc = html_parser.parse(html);
    final List<ExamScheduleGroup> groups = [];
    String? currentExamType;
    List<ExamSubject> currentSubjects = [];

    final rows = doc.querySelectorAll('tr');
    // Skip the first 2 rows if present (semester title and table header row)
    final contentRows = rows.length > 2 ? rows.sublist(2) : rows;

    for (final row in contentRows) {
      final cells = row.querySelectorAll('td');
      if (cells.isEmpty) continue;

      if (cells.length < 3) {
        final title = cells[0].text.trim().replaceAll(RegExp(r'[\t\n]'), '');
        if (title.isNotEmpty &&
            !title.toLowerCase().contains('semester') &&
            !title.toLowerCase().contains('s.no') &&
            !title.toLowerCase().contains('course code')) {
          if (currentExamType != null && currentSubjects.isNotEmpty) {
            groups.add(ExamScheduleGroup(
              examType: currentExamType,
              subjects: List.from(currentSubjects),
            ));
            currentSubjects = [];
          }
          currentExamType = title;
        }
      } else if (cells.length >= 11 && currentExamType != null) {
        final code = cells[1].text.trim().replaceAll(RegExp(r'[\t\n]'), '');
        if (code.isNotEmpty &&
            code != 'Course Code' &&
            !code.toLowerCase().contains('code')) {
          currentSubjects.add(ExamSubject(
            serialNumber: cells[0].text.trim().replaceAll(RegExp(r'[\t\n]'), ''),
            courseCode: code,
            courseName: cells[2].text.trim().replaceAll(RegExp(r'[\t\n]'), ''),
            courseType: cells[3].text.trim().replaceAll(RegExp(r'[\t\n]'), ''),
            courseId: cells[4].text.trim().replaceAll(RegExp(r'[\t\n]'), ''),
            slot: cells[5].text.trim().replaceAll(RegExp(r'[\t\n]'), ''),
            examDate: cells[6].text.trim().replaceAll(RegExp(r'[\t\n]'), ''),
            examSession: cells[7].text.trim().replaceAll(RegExp(r'[\t\n]'), ''),
            reportingTime: cells[8].text.trim().replaceAll(RegExp(r'[\t\n]'), ''),
            examTime: cells[9].text.trim().replaceAll(RegExp(r'[\t\n]'), ''),
            venue: cells[10].text.trim().replaceAll(RegExp(r'[\t\n]'), ''),
            seatLocation: cells.length > 11 ? cells[11].text.trim().replaceAll(RegExp(r'[\t\n]'), '') : '-',
            seatNumber: cells.length > 12 ? cells[12].text.trim().replaceAll(RegExp(r'[\t\n]'), '') : '-',
          ));
        }
      }
    }

    if (currentExamType != null && currentSubjects.isNotEmpty) {
      groups.add(ExamScheduleGroup(
        examType: currentExamType,
        subjects: List.from(currentSubjects),
      ));
    }

    return groups;
  }

  static List<AttendanceDetailRecord> parseAttendanceDetailHtml(String html) {
    if (html.contains('Session Expired') ||
        html.contains('session has expired') ||
        html.contains('Not authorized') ||
        html.contains('Session Timeout')) {
      throw const VtopSessionExpiredException();
    }
    if (html.contains('This menu is not available at present')) {
      return [];
    }

    final doc = html_parser.parse(html);
    final List<AttendanceDetailRecord> records = [];

    // Specifically target the detailed attendance records table
    final table = doc.getElementById('StudentAttendanceDetailDataTable') ??
        doc.querySelector('table#StudentAttendanceDetailDataTable') ??
        (doc.querySelectorAll('table').length > 1 ? doc.querySelectorAll('table')[1] : doc.querySelector('table'));

    if (table == null) {
      return records;
    }

    final rows = table.querySelectorAll('tbody tr, tr');

    for (final row in rows) {
      final cells = row.querySelectorAll('td');
      if (cells.length >= 5) {
        final serial = cells[0].text.trim();
        // A real class record starts with a numeric serial: 1, 2, 3...
        if (!RegExp(r'^\d+$').hasMatch(serial)) {
          continue;
        }
        records.add(AttendanceDetailRecord(
          serial: serial,
          date: cells[1].text.trim(),
          slot: cells[2].text.trim(),
          dayTime: cells[3].text.trim(),
          status: cells[4].text.trim(),
          remark: cells.length > 5 ? cells[5].text.trim() : '-',
        ));
      }
    }

    return records;
  }

  static List<BiometricLog> parseBiometricsHtml(String html) {
    if (html.contains('Session Expired') ||
        html.contains('session has expired') ||
        html.contains('Not authorized') ||
        html.contains('Session Timeout')) {
      throw const VtopSessionExpiredException();
    }

    if (html.contains('No Record(S) Found') ||
        html.contains('This menu is not available at present')) {
      return [];
    }

    final doc = html_parser.parse(html);
    final results = <BiometricLog>[];

    final rows = doc.querySelectorAll('tr');
    if (rows.length < 2) return results;

    for (int r = 1; r < rows.length; r++) {
      final tds = rows[r].querySelectorAll('td');
      if (tds.length < 4) continue;

      final serial = tds[0].text.replaceAll(RegExp(r'\s+'), ' ').trim();
      if (serial.toLowerCase().contains('sl') || serial.toLowerCase().contains('s.no')) continue;

      final date = tds[1].text.replaceAll(RegExp(r'\s+'), ' ').trim();
      final inTime = tds[2].text.replaceAll(RegExp(r'\s+'), ' ').trim();
      final location = tds[3].text.replaceAll(RegExp(r'\s+'), ' ').trim();

      if (inTime.isEmpty && location.isEmpty) continue;

      results.add(BiometricLog(
        inTime: date.isNotEmpty ? '$date $inTime' : inTime,
        location: location.isNotEmpty ? location : 'Main Gate',
      ));
    }

    return results;
  }

  void close() {
    _ioClient.close(force: true);
  }
}

class _Timing {
  final int serial;
  String startTime;
  String endTime;
  _Timing({required this.serial, required this.startTime}) : endTime = '';
}

class _RawSlot {
  final int serial;
  final String day;
  final String slot;
  final String courseCode;
  final String courseType;
  final String roomNo;
  final String block;
  String startTime;
  String endTime;
  final String name;
  final String classNbr;
  final bool isLab;

  _RawSlot({
    required this.serial,
    required this.day,
    required this.slot,
    required this.courseCode,
    required this.courseType,
    required this.roomNo,
    required this.block,
    required this.name,
    required this.classNbr,
    required this.isLab,
  })  : startTime = '',
        endTime = '';
}
