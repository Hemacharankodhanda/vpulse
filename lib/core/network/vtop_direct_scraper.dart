import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:fpdart/fpdart.dart';
import 'package:html/dom.dart' as dom;
import 'package:html/parser.dart' as html_parser;
import 'package:http/http.dart' as http;
import 'package:http/io_client.dart';
import '../errors/failure.dart';
import '../models/semester_info.dart';
import '../models/student_profile.dart';
import '../models/user_session.dart';
import '../services/downloads/pdf_document_builder.dart';
import '../services/vtop/vtop_client.dart';
import '../services/vtop/vtop_service.dart';
import '../../features/academics/model/academic_models.dart';
import '../../features/attendance/model/attendance_item.dart';
import '../../features/campus/model/campus_models.dart';
import '../../features/course_page/model/course_page_models.dart';
import '../../features/timetable/model/timetable_class.dart';

@immutable
class VtopCaptchaChallenge {
  final String csrfToken;
  final String cookie;
  final Uint8List captchaBytes;

  const VtopCaptchaChallenge({
    required this.csrfToken,
    required this.cookie,
    required this.captchaBytes,
  });
}

sealed class DirectAuthResult {
  const DirectAuthResult();
}

class DirectAuthSuccess extends DirectAuthResult {
  final UserSession session;
  const DirectAuthSuccess(this.session);
}

class DirectAuthOtpRequired extends DirectAuthResult {
  final Map<String, dynamic> challenge;
  const DirectAuthOtpRequired(this.challenge);
}

/// Standalone Client-Side Scraping Engine for VIT-AP VTOP Portal
/// Runs directly on the student device with zero reliance on intermediate servers.
class VtopDirectScraper {
  static const String baseUrl = 'https://vtop.vitap.ac.in';
  static const String defaultUserAgent =
      'Mozilla/5.0 (Linux; Android 14; Pixel 7) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Mobile Safari/537.36';

  final http.Client _client;

  VtopDirectScraper({http.Client? client}) : _client = client ?? _createDefaultClient();

  static http.Client _createDefaultClient() {
    final ioClient = HttpClient()
      ..badCertificateCallback = (X509Certificate cert, String host, int port) {
        // VTOP server omits Sectigo intermediate CA, which causes HandshakeException on Android devices
        return host.contains('vitap.ac.in');
      };
    return IOClient(ioClient);
  }

  String _effectiveCookie(UserSession session) {
    try {
      final active = VtopClientService.instance.activeClient;
      if (active != null && active.isAuthenticated) {
        final header = active.cookieHeader;
        if (header.isNotEmpty) return header;
      }
    } catch (_) {}
    return session.cookie;
  }

  String _effectiveCsrf(UserSession session) {
    try {
      final active = VtopClientService.instance.activeClient;
      if (active != null && active.isAuthenticated && active.csrfToken != null && active.csrfToken!.isNotEmpty) {
        return active.csrfToken!;
      }
    } catch (_) {}
    return session.csrfToken;
  }

  Map<String, String> _buildHeaders({String? cookie, String? referer, UserSession? session}) {
    final headers = <String, String>{
      'User-Agent': defaultUserAgent,
      'Accept': 'text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8',
      'Accept-Language': 'en-US,en;q=0.9',
      'Origin': baseUrl,
      'Referer': referer ?? '$baseUrl/vtop/content',
      'Upgrade-Insecure-Requests': '1',
      'Sec-Fetch-Dest': 'document',
      'Sec-Fetch-Mode': 'navigate',
      'Sec-Fetch-Site': 'same-origin',
      'Sec-Fetch-User': '?1',
    };
    final resolvedCookie = (session != null)
        ? _effectiveCookie(session)
        : (cookie != null && cookie.isNotEmpty ? cookie : null);
    if (resolvedCookie != null && resolvedCookie.isNotEmpty) {
      headers['Cookie'] = resolvedCookie;
    }
    return headers;
  }

  String _mergeCookies(String currentCookie, String? setCookieHeader) {
    if (setCookieHeader == null || setCookieHeader.isEmpty) return currentCookie;

    final Map<String, String> cookies = {};
    if (currentCookie.isNotEmpty) {
      for (final part in currentCookie.split(';')) {
        final kv = part.trim().split('=');
        if (kv.length >= 2) {
          cookies[kv[0].trim()] = kv.sublist(1).join('=').trim();
        }
      }
    }

    final rawCookies = setCookieHeader.split(RegExp(r',(?=\s*[A-Za-z0-9_\-]+=[^;]+)'));
    for (final cookieStr in rawCookies) {
      final firstPart = cookieStr.split(';').first.trim();
      final kv = firstPart.split('=');
      if (kv.length >= 2) {
        final key = kv[0].trim();
        final val = kv.sublist(1).join('=').trim();
        final lower = key.toLowerCase();
        if (lower != 'path' && lower != 'domain' && lower != 'expires' && lower != 'samesite') {
          cookies[key] = val;
        }
      }
    }

    return cookies.entries.map((e) => '${e.key}=${e.value}').join('; ');
  }

  /// Step 1: Pre-login handshake & CAPTCHA image retrieval
  Future<Either<Failure, VtopCaptchaChallenge>> fetchCaptchaChallenge() async {
    try {
      String cookie = '';

      // 1. Initial Page Load
      final pageUri = Uri.parse('$baseUrl/vtop/open/page');
      final pageResp = await _client.get(pageUri, headers: _buildHeaders(referer: '$baseUrl/vtop/'));
      cookie = _mergeCookies(cookie, pageResp.headers['set-cookie']);

      final pageDoc = html_parser.parse(pageResp.body);
      final initialCsrf = pageDoc.querySelector('input[name="_csrf"]')?.attributes['value'] ?? '';

      if (initialCsrf.isEmpty) {
        return const Left(AuthenticationFailure('Failed to obtain security token from VTOP portal.'));
      }

      // 2. Setup VTOP context
      final setupUri = Uri.parse('$baseUrl/vtop/prelogin/setup');
      final setupResp = await _client.post(
        setupUri,
        headers: _buildHeaders(cookie: cookie, referer: pageUri.toString()),
        body: {'_csrf': initialCsrf, 'flag': 'VTOP'},
      );
      cookie = _mergeCookies(cookie, setupResp.headers['set-cookie']);

      // 3. Request Fresh CAPTCHA Page
      final loginPageUri = Uri.parse('$baseUrl/vtop/login');
      final loginPageResp = await _client.get(
        loginPageUri,
        headers: _buildHeaders(cookie: cookie, referer: pageUri.toString()),
      );
      cookie = _mergeCookies(cookie, loginPageResp.headers['set-cookie']);

      final loginDoc = html_parser.parse(loginPageResp.body);
      final loginCsrf = loginDoc.querySelector('input[name="_csrf"]')?.attributes['value'] ?? initialCsrf;

      // Extract Base64 Image
      final regex = RegExp(r'data:image/(?:jpeg|png|jpg);base64,([A-Za-z0-9+/=]+)');
      final match = regex.firstMatch(loginPageResp.body);

      if (match == null || match.group(1) == null) {
        return const Left(ParsingFailure('VTOP CAPTCHA image not found in portal response.'));
      }

      final captchaBytes = base64Decode(match.group(1)!);

      return Right(VtopCaptchaChallenge(
        csrfToken: loginCsrf,
        cookie: cookie,
        captchaBytes: captchaBytes,
      ));
    } on SocketException catch (e) {
      return Left(NetworkFailure('Unable to reach VTOP portal: ${e.message}'));
    } catch (e) {
      return Left(UnexpectedFailure('VTOP handshake failed: $e'));
    }
  }

  /// Step 2: Submit credentials with student-entered CAPTCHA
  Future<Either<Failure, DirectAuthResult>> loginWithCaptcha({
    required String username,
    required String password,
    required String captcha,
    required String csrfToken,
    required String cookie,
  }) async {
    try {
      String activeCookie = cookie;
      final loginUri = Uri.parse('$baseUrl/vtop/login');

      final response = await _client.post(
        loginUri,
        headers: _buildHeaders(cookie: activeCookie, referer: loginUri.toString()),
        body: {
          '_csrf': csrfToken,
          'username': username.trim().toUpperCase(),
          'password': password,
          'captchaStr': captcha.trim(),
        },
      );
      activeCookie = _mergeCookies(activeCookie, response.headers['set-cookie']);

      // 1. Check for Invalid Captcha
      if (response.body.contains('Invalid Captcha') || response.body.contains('captcha error')) {
        return const Left(AuthenticationFailure('Incorrect CAPTCHA entered. Please refresh and try again.'));
      }

      // 2. Check for OTP requirement
      if (response.body.contains('validateSecurityOtp') ||
          response.body.contains('One Time Password') ||
          response.body.contains('securityOtpForm') ||
          response.body.contains('Security OTP')) {
        final doc = html_parser.parse(response.body);
        final otpCsrf = doc.querySelector('input[name="_csrf"]')?.attributes['value'] ?? csrfToken;

        return Right(DirectAuthOtpRequired({
          'cookie': activeCookie,
          'csrf_token': otpCsrf,
          'registration_number': username.trim().toUpperCase(),
        }));
      }

      // 3. Check for Credential Errors
      final loginDoc = html_parser.parse(response.body);
      final alertMsg = loginDoc.querySelector('span.text-danger.text-center[role="alert"]')?.text.trim();
      if (alertMsg != null && alertMsg.isNotEmpty) {
        return Left(AuthenticationFailure(alertMsg));
      }

      if (response.request?.url.toString().contains('error') == true ||
          response.body.contains('Invalid LoginId/Password') ||
          response.body.contains('Invalid  Username/Password') ||
          response.body.contains('Invalid User') ||
          response.body.contains('Invalid Password') ||
          response.body.contains('User does not exist')) {
        return const Left(AuthenticationFailure('Invalid Registration Number or Password.'));
      }

      // 4. Extract post-login CSRF token & authorized registration number
      final postLoginCsrf = loginDoc.querySelector('input[name="_csrf"]')?.attributes['value'];
      final authorizedId = loginDoc.querySelector('input[name="authorizedIDX"]')?.attributes['value'];

      String finalCsrf = postLoginCsrf ?? '';
      String realRegNo = (authorizedId != null && authorizedId.isNotEmpty)
          ? authorizedId.trim().toUpperCase()
          : username.trim().toUpperCase();

      // If post-login CSRF was not directly in the login response, fetch /vtop/content
      if (finalCsrf.isEmpty) {
        final contentUri = Uri.parse('$baseUrl/vtop/content');
        final contentResp = await _client.get(
          contentUri,
          headers: _buildHeaders(cookie: activeCookie, referer: loginUri.toString()),
        );
        activeCookie = _mergeCookies(activeCookie, contentResp.headers['set-cookie']);

        final contentDoc = html_parser.parse(contentResp.body);
        finalCsrf = contentDoc.querySelector('input[name="_csrf"]')?.attributes['value'] ?? '';
        final regFromContent = contentDoc.querySelector('input[name="authorizedIDX"]')?.attributes['value'];
        if (regFromContent != null && regFromContent.isNotEmpty) {
          realRegNo = regFromContent.trim().toUpperCase();
        }
      }

      // Verify login actually succeeded
      if (finalCsrf.isEmpty && response.body.contains('name="captchaStr"')) {
        return const Left(AuthenticationFailure('Login could not be verified. Please check credentials and try again.'));
      }

      final session = UserSession(
        registrationNumber: realRegNo,
        cookie: activeCookie,
        csrfToken: finalCsrf.isNotEmpty ? finalCsrf : csrfToken,
        userAgent: defaultUserAgent,
      );

      return Right(DirectAuthSuccess(session));
    } on SocketException catch (e) {
      return Left(NetworkFailure('Network disconnected during login: ${e.message}'));
    } catch (e) {
      return Left(UnexpectedFailure('VTOP authentication error: $e'));
    }
  }

  /// Step 3: Verify OTP when prompted by VTOP
  Future<Either<Failure, UserSession>> verifyOtp({
    required String otp,
    required String csrfToken,
    required String cookie,
    required String username,
  }) async {
    try {
      final otpUri = Uri.parse('$baseUrl/vtop/validateSecurityOtp');
      final request = http.MultipartRequest('POST', otpUri);
      request.headers.addAll(_buildHeaders(cookie: cookie, referer: '$baseUrl/vtop/login'));
      request.fields['otpCode'] = otp.trim();
      request.fields['_csrf'] = csrfToken;

      final streamedResp = await _client.send(request);
      final response = await http.Response.fromStream(streamedResp);
      var activeCookie = _mergeCookies(cookie, response.headers['set-cookie']);

      if (response.body.contains('INVALID') || response.body.contains('Invalid OTP')) {
        return const Left(AuthenticationFailure('The OTP code entered is invalid. Please try again.'));
      }

      if (response.body.contains('EXPIRED')) {
        return const Left(AuthenticationFailure('The OTP code has expired. Please sign in again.'));
      }

      // Parse redirectUrl from JSON response or fallback to /vtop/content
      String redirectPath = '/vtop/content';
      try {
        final json = jsonDecode(response.body) as Map<String, dynamic>;
        if (json.containsKey('redirectUrl')) {
          redirectPath = json['redirectUrl'] as String;
        }
      } catch (_) {}

      final contentUri = Uri.parse('$baseUrl$redirectPath');
      final contentResp = await _client.get(
        contentUri,
        headers: _buildHeaders(cookie: activeCookie, referer: '$baseUrl/vtop/login'),
      );
      activeCookie = _mergeCookies(activeCookie, contentResp.headers['set-cookie']);
      final contentDoc = html_parser.parse(contentResp.body);
      final finalCsrf = contentDoc.querySelector('input[name="_csrf"]')?.attributes['value'] ?? csrfToken;
      final realRegNo = contentDoc.querySelector('input[name="authorizedIDX"]')?.attributes['value'] ?? username.trim().toUpperCase();

      return Right(UserSession(
        registrationNumber: realRegNo.trim().toUpperCase(),
        cookie: activeCookie,
        csrfToken: finalCsrf,
        userAgent: defaultUserAgent,
      ));
    } catch (e) {
      return Left(UnexpectedFailure('OTP verification failed: $e'));
    }
  }

  /// Direct Scrape: Attendance Records
  Future<Either<Failure, List<AttendanceItem>>> fetchAttendance({
    required UserSession session,
    String semesterSubId = '',
  }) async {
    try {
      final uri = Uri.parse('$baseUrl/vtop/processViewStudentAttendance');

      final response = await _client.post(
        uri,
        headers: _buildHeaders(
          session: session,
          referer: '$baseUrl/vtop/content',
        ),
        body: {
          '_csrf': _effectiveCsrf(session),
          'semesterSubId': semesterSubId,
          'authorizedID': session.registrationNumber,
        },
      );

      if (response.statusCode != 200) {
        return Left(ServerFailure(statusCode: response.statusCode, message: 'VTOP attendance request failed.'));
      }

      if (response.body.contains('This menu is not available at present')) {
        return const Left(ServerFailure(
          statusCode: 200,
          message: 'Attendance menu is not currently available for this semester on VTOP.',
        ));
      }

      if (response.body.contains('Login') && response.body.contains('password') && response.body.contains('captchaStr')) {
        return const Left(AuthenticationFailure('VTOP session expired. Please sign in again.'));
      }

      final doc = html_parser.parse(response.body);
      final rows = doc.querySelectorAll('tr');
      final List<AttendanceItem> items = [];

      for (final row in rows) {
        final cells = row.querySelectorAll('td');
        if (cells.length < 8) continue;

        // Skip header rows
        final firstText = cells[0].text.trim().toLowerCase();
        if (row.querySelector('th') != null || firstText.contains('s.no') || firstText.contains('sl')) {
          continue;
        }

        // Course Detail (cells[2]): e.g. "CSE3009 - NoSQL Databases - Embedded Theory"
        String courseText = cells.length > 2 ? cells[2].text.replaceAll(RegExp(r'\s+'), ' ').trim() : '';
        if (courseText.isEmpty && cells.length > 1) {
          courseText = cells[1].text.replaceAll(RegExp(r'\s+'), ' ').trim();
        }
        final courseParts = courseText.split(' - ');
        final courseCode = courseParts.isNotEmpty ? courseParts[0].trim() : '';
        final courseName = courseParts.length > 1 ? courseParts[1].trim() : courseText;
        final courseType = courseParts.length > 2 ? courseParts.last.trim() : 'Theory';

        // Class Detail (cells[3]): e.g. "AP2026272000101 - C1+TCC1 - 430"
        final slotText = cells.length > 3 ? cells[3].text.replaceAll(RegExp(r'\s+'), ' ').trim() : '';
        final slotParts = slotText.split(' - ');
        final classNumber = slotParts.isNotEmpty ? slotParts[0].trim() : '';
        final courseSlot = slotParts.length > 1 ? slotParts[1].trim() : slotText;

        // Faculty Detail (cells[4]): e.g. "Test Faculty - SCOPE"
        final rawFaculty = cells.length > 4 ? cells[4].text.replaceAll(RegExp(r'\s+'), ' ').trim() : '';
        final faculty = rawFaculty.split(' - ').first.trim();

        // Attended & Total
        final attendedStr = cells.length > 5 ? cells[5].text.replaceAll(RegExp(r'[^\d]'), '') : '0';
        final totalStr = cells.length > 6 ? cells[6].text.replaceAll(RegExp(r'[^\d]'), '') : '0';
        final attended = int.tryParse(attendedStr) ?? 0;
        final total = int.tryParse(totalStr) ?? 0;

        // Percentage
        final pctRaw = cells.length > 7 ? cells[7].text.replaceAll('%', '').replaceAll(RegExp(r'[^\d.]'), '').trim() : '0';
        final pct = double.tryParse(pctRaw) ?? (total > 0 ? (attended / total * 100) : 0.0);

        // Debar Status
        String debarStatus = 'Eligible';
        if (cells.length > 8) {
          final rawDebar = cells[8].text.trim();
          if (rawDebar.isNotEmpty && rawDebar != '-') {
            debarStatus = rawDebar;
          }
        }

        if (courseCode.isNotEmpty) {
          String courseId = courseCode;
          String courseTypeCode = courseType.toLowerCase().contains('lab') ? 'LO' : 'ETH';

          final rowHtml = row.innerHtml
              .replaceAll('&#39;', "'")
              .replaceAll('&apos;', "'")
              .replaceAll('&quot;', '"');
          final match = RegExp(
            r'''callStudentAttendanceDetailDisplay\s*\(\s*['"]?([^'",\s]+)['"]?\s*,\s*['"]?([^'",\s]+)['"]?\s*,\s*['"]?([^'",\s]+)['"]?\s*,\s*['"]?([^'",\s]+)['"]?\s*\)''',
          ).firstMatch(rowHtml);
          if (match != null) {
            final cId = match.group(3) ?? '';
            final cType = match.group(4) ?? '';
            if (cId.isNotEmpty) courseId = cId;
            if (cType.isNotEmpty) courseTypeCode = cType;
          }

          items.add(AttendanceItem(
            classNumber: classNumber,
            courseCode: courseCode,
            courseName: courseName,
            courseType: courseType,
            courseTypeCode: courseTypeCode,
            courseSlot: courseSlot,
            faculty: faculty.isNotEmpty ? faculty : 'Faculty',
            attendedClasses: attended,
            totalClasses: total,
            attendancePercentage: pct,
            debarStatus: debarStatus,
            courseId: courseId,
          ));
        }
      }

      return Right(items);
    } catch (e) {
      return Left(UnexpectedFailure('Failed to scrape attendance: $e'));
    }
  }

  /// Direct Scrape: Timetable Grid & Course List mapped to Weekdays
  Future<Either<Failure, Map<String, List<TimetableClass>>>> fetchTimetable({
    required UserSession session,
    String semesterSubId = '',
  }) async {
    try {
      final uri = Uri.parse('$baseUrl/vtop/processViewTimeTable');

      final response = await _client.post(
        uri,
        headers: _buildHeaders(
          session: session,
          referer: '$baseUrl/vtop/content',
        ),
        body: {
          '_csrf': _effectiveCsrf(session),
          'semesterSubId': semesterSubId,
          'authorizedID': session.registrationNumber,
        },
      );

      if (response.statusCode != 200) {
        return Left(ServerFailure(statusCode: response.statusCode, message: 'VTOP timetable request failed.'));
      }

      if (response.body.contains('This menu is not available at present')) {
        return const Left(ServerFailure(
          statusCode: 200,
          message: 'Timetable menu is not currently available for this semester on VTOP.',
        ));
      }

      if (response.body.contains('Login') && response.body.contains('password') && response.body.contains('captchaStr')) {
        return const Left(AuthenticationFailure('VTOP session expired. Please sign in again.'));
      }

      final doc = html_parser.parse(response.body);
      final Map<String, List<TimetableClass>> timetable = {
        'Monday': [],
        'Tuesday': [],
        'Wednesday': [],
        'Thursday': [],
        'Friday': [],
        'Saturday': [],
        'Sunday': [],
      };

      // VTOP course details table rows
      final rows = doc.querySelectorAll('tr');
      for (final row in rows) {
        final cells = row.querySelectorAll('td');
        if (cells.length >= 8) {
          final courseCell = cells[2].text.replaceAll(RegExp(r'\s+'), ' ').trim();
          if (courseCell.contains(' - ')) {
            final parts = courseCell.split(' - ');
            final code = parts[0].trim();
            String name = parts.length > 1 ? parts.sublist(1).join(' - ').trim() : courseCell;
            if (name.contains('(')) {
              name = name.split('(').first.trim();
            }

            final type = cells[3].text.replaceAll(RegExp(r'\s+'), ' ').trim();

            // Extract slot and venue
            String slot = '';
            String venue = 'CB';
            final paragraphs = cells[7].querySelectorAll('p');
            if (paragraphs.length >= 2) {
              slot = paragraphs[0].text.replaceAll('-', '').trim();
              venue = paragraphs[1].text.trim();
            } else {
              final slotVenue = cells[7].text.replaceAll(RegExp(r'\s+'), ' ').trim();
              if (slotVenue.contains('-')) {
                final sv = slotVenue.split('-');
                slot = sv[0].trim();
                venue = sv.sublist(1).join('-').trim();
              } else {
                slot = slotVenue;
              }
            }

            // Faculty
            String faculty = '';
            if (cells.length > 8) {
              final rawFac = cells[8].text.replaceAll(RegExp(r'\s+'), ' ').trim();
              faculty = rawFac.split(' - ').first.trim();
            }

            if (slot.isNotEmpty) {
              final mappedDays = _mapSlotToSchedule(slot);
              for (final item in mappedDays) {
                final classItem = TimetableClass(
                  day: item.day,
                  startTime: item.startTime,
                  endTime: item.endTime,
                  courseName: name,
                  slot: slot,
                  venue: venue.isNotEmpty ? venue : 'CB',
                  faculty: faculty.isNotEmpty ? faculty : 'Faculty',
                  courseCode: code,
                  courseType: type,
                );
                timetable[item.day]?.add(classItem);
              }
            }
          }
        }
      }

      // Sort classes chronologically by start time
      for (final day in timetable.keys) {
        timetable[day]!.sort((a, b) => a.startMinutes.compareTo(b.startMinutes));
      }

      return Right(timetable);
    } catch (e) {
      return Left(UnexpectedFailure('Failed to scrape timetable: $e'));
    }
  }

  /// Maps VIT-AP Slot codes to days of week and standard lecture timings
  List<({String day, String startTime, String endTime})> _mapSlotToSchedule(String slot) {
    final schedule = <({String day, String startTime, String endTime})>[];
    final tokens = slot.toUpperCase().split(RegExp(r'[+\s,]'));

    for (final raw in tokens) {
      final t = raw.trim();
      if (t.isEmpty) continue;

      if (t == 'A1') {
        schedule.add((day: 'Monday', startTime: '08:30', endTime: '09:20'));
        schedule.add((day: 'Thursday', startTime: '09:25', endTime: '10:15'));
      } else if (t == 'B1') {
        schedule.add((day: 'Tuesday', startTime: '08:30', endTime: '09:20'));
        schedule.add((day: 'Friday', startTime: '09:25', endTime: '10:15'));
      } else if (t == 'C1') {
        schedule.add((day: 'Wednesday', startTime: '08:30', endTime: '09:20'));
        schedule.add((day: 'Monday', startTime: '10:20', endTime: '11:10'));
      } else if (t == 'D1') {
        schedule.add((day: 'Thursday', startTime: '08:30', endTime: '09:20'));
        schedule.add((day: 'Tuesday', startTime: '10:20', endTime: '11:10'));
      } else if (t == 'E1') {
        schedule.add((day: 'Friday', startTime: '08:30', endTime: '09:20'));
        schedule.add((day: 'Wednesday', startTime: '10:20', endTime: '11:10'));
      } else if (t == 'F1') {
        schedule.add((day: 'Monday', startTime: '11:15', endTime: '12:05'));
        schedule.add((day: 'Thursday', startTime: '12:10', endTime: '13:00'));
      } else if (t == 'G1') {
        schedule.add((day: 'Tuesday', startTime: '11:15', endTime: '12:05'));
        schedule.add((day: 'Friday', startTime: '12:10', endTime: '13:00'));
      } else if (t == 'TA1') {
        schedule.add((day: 'Friday', startTime: '11:15', endTime: '12:05'));
      } else if (t == 'TB1') {
        schedule.add((day: 'Monday', startTime: '09:25', endTime: '10:15'));
      } else if (t == 'TC1') {
        schedule.add((day: 'Tuesday', startTime: '09:25', endTime: '10:15'));
      } else if (t == 'TD1') {
        schedule.add((day: 'Wednesday', startTime: '09:25', endTime: '10:15'));
      } else if (t == 'TE1') {
        schedule.add((day: 'Thursday', startTime: '10:20', endTime: '11:10'));
      } else if (t == 'TF1') {
        schedule.add((day: 'Friday', startTime: '10:20', endTime: '11:10'));
      } else if (t == 'TG1') {
        schedule.add((day: 'Monday', startTime: '12:10', endTime: '13:00'));
      } else if (t == 'TCC1') {
        schedule.add((day: 'Wednesday', startTime: '11:15', endTime: '12:05'));
      } else if (t == 'A2') {
        schedule.add((day: 'Monday', startTime: '14:00', endTime: '14:50'));
        schedule.add((day: 'Thursday', startTime: '14:55', endTime: '15:45'));
      } else if (t == 'B2') {
        schedule.add((day: 'Tuesday', startTime: '14:00', endTime: '14:50'));
        schedule.add((day: 'Friday', startTime: '14:55', endTime: '15:45'));
      } else if (t == 'C2') {
        schedule.add((day: 'Wednesday', startTime: '14:00', endTime: '14:50'));
        schedule.add((day: 'Monday', startTime: '15:50', endTime: '16:40'));
      } else if (t == 'D2') {
        schedule.add((day: 'Thursday', startTime: '14:00', endTime: '14:50'));
        schedule.add((day: 'Tuesday', startTime: '15:50', endTime: '16:40'));
      } else if (t == 'E2') {
        schedule.add((day: 'Friday', startTime: '14:00', endTime: '14:50'));
        schedule.add((day: 'Wednesday', startTime: '15:50', endTime: '16:40'));
      } else if (t == 'F2') {
        schedule.add((day: 'Monday', startTime: '16:45', endTime: '17:35'));
        schedule.add((day: 'Thursday', startTime: '17:40', endTime: '18:30'));
      } else if (t == 'G2') {
        schedule.add((day: 'Tuesday', startTime: '16:45', endTime: '17:35'));
        schedule.add((day: 'Friday', startTime: '17:40', endTime: '18:30'));
      } else if (t.startsWith('L')) {
        // Lab slots
        final numPart = int.tryParse(t.substring(1));
        if (numPart != null) {
          String day = 'Monday';
          if (numPart >= 1 && numPart <= 6) {
            day = 'Monday';
          } else if (numPart >= 7 && numPart <= 12) {
            day = 'Tuesday';
          } else if (numPart >= 13 && numPart <= 18) {
            day = 'Wednesday';
          } else if (numPart >= 19 && numPart <= 24) {
            day = 'Thursday';
          } else if (numPart >= 25 && numPart <= 30) {
            day = 'Friday';
          } else if (numPart >= 31 && numPart <= 36) {
            day = 'Monday';
          } else if (numPart >= 37 && numPart <= 42) {
            day = 'Tuesday';
          } else if (numPart >= 43 && numPart <= 48) {
            day = 'Wednesday';
          } else if (numPart >= 49 && numPart <= 54) {
            day = 'Thursday';
          } else if (numPart >= 55 && numPart <= 60) {
            day = 'Friday';
          }

          final isMorning = (numPart >= 1 && numPart <= 30);
          final start = isMorning ? '10:20' : '14:00';
          final end = isMorning ? '12:00' : '15:40';
          schedule.add((day: day, startTime: start, endTime: end));
        }
      }
    }

    return schedule;
  }

  /// Direct Scrape: Student Profile and Academic Record
  Future<Either<Failure, StudentProfile>> fetchProfile({
    required UserSession session,
  }) async {
    try {
      final uri = Uri.parse('$baseUrl/vtop/studentsRecord/StudentProfileAllView');
      final response = await _client.post(
        uri,
        headers: _buildHeaders(session: session, referer: '$baseUrl/vtop/content'),
        body: {
          '_csrf': _effectiveCsrf(session),
          'authorizedID': session.registrationNumber,
          'nocache': DateTime.now().millisecondsSinceEpoch.toString(),
        },
      );

      if (response.statusCode != 200 || response.body.contains('This menu is not available at present')) {
        return Right(StudentProfile(
          applicationNumber: '',
          registrationNumber: session.registrationNumber,
          studentName: session.registrationNumber,
          dob: '',
          gender: '',
          bloodGroup: '',
          email: '',
        ));
      }

      final profile = VtopClient.parseProfileHtml(
        response.body,
        registrationNumber: session.registrationNumber,
      );
      return Right(profile);
    } catch (e) {
      return Left(UnexpectedFailure('Failed to scrape student profile: $e'));
    }
  }

  /// Direct Scrape: Grade History (CGPA and Credits)
  Future<Either<Failure, GradeHistory>> fetchGradeHistory({
    required UserSession session,
  }) async {
    try {
      final uri = Uri.parse('$baseUrl/vtop/examinations/examGradeView/StudentGradeHistory');
      final response = await _client.post(
        uri,
        headers: _buildHeaders(session: session, referer: '$baseUrl/vtop/content'),
        body: {
          'verifyMenu': 'true',
          '_csrf': _effectiveCsrf(session),
          'authorizedID': session.registrationNumber,
          'nocache': '@(new Date().getTime())',
        },
      );

      if (response.statusCode != 200 || response.body.contains('This menu is not available at present')) {
        return const Right(GradeHistory(
          cgpa: 0.0,
          creditsEarned: 0,
          creditsRegistered: 0,
          courses: [],
        ));
      }

      return Right(VtopClient.parseGradeHistoryHtml(response.body));
    } catch (_) {
      return const Right(GradeHistory(
        cgpa: 0.0,
        creditsEarned: 0,
        creditsRegistered: 0,
        courses: [],
      ));
    }
  }

  /// Direct Scrape: Fetch Available Registered Semesters
  Future<Either<Failure, List<SemesterInfo>>> fetchSemesters({
    required UserSession session,
  }) async {
    try {
      final List<SemesterInfo> semesters = [];
      final endpoints = [
        '$baseUrl/vtop/academics/common/StudentTimeTable',
        '$baseUrl/vtop/academics/common/StudentAttendance',
        '$baseUrl/vtop/examinations/StudentMarkView',
        '$baseUrl/vtop/examinations/StudExamSchedule',
      ];

      for (final endpoint in endpoints) {
        try {
          final uri = Uri.parse(endpoint);
          final response = await _client.post(
            uri,
            headers: _buildHeaders(session: session, referer: '$baseUrl/vtop/content'),
            body: {
              'verifyMenu': 'true',
              'authorizedID': session.registrationNumber,
              '_csrf': _effectiveCsrf(session),
              'nocache': DateTime.now().millisecondsSinceEpoch.toString(),
            },
          );

          if (response.statusCode == 200 && !response.body.contains('This menu is not available at present')) {
            final doc = html_parser.parse(response.body);
            final select = doc.querySelector('select[name="semesterSubId"]') ??
                doc.querySelector('select#semesterSubId') ??
                doc.querySelector('select');
            if (select != null) {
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
                  if (!semesters.contains(info)) {
                    semesters.add(info);
                  }
                }
              }
            }
          }
          if (semesters.isNotEmpty) break;
        } catch (_) {}
      }

      return Right(semesters);
    } catch (e) {
      return Left(UnexpectedFailure('Failed to fetch semesters: $e'));
    }
  }

  /// Direct Scrape: Payment Receipts
  Future<Either<Failure, List<FeeReceipt>>> fetchPaymentReceipts({
    required UserSession session,
  }) async {
    try {
      final uri = Uri.parse('$baseUrl/vtop/p2p/getReceiptsApplno');
      final response = await _client.post(
        uri,
        headers: _buildHeaders(session: session, referer: '$baseUrl/vtop/content'),
        body: {
          'verifyMenu': 'true',
          '_csrf': _effectiveCsrf(session),
          'authorizedID': session.registrationNumber,
          'nocache': DateTime.now().millisecondsSinceEpoch.toString(),
        },
      );

      if (response.statusCode != 200 || response.body.contains('This menu is not available at present')) {
        return const Right([]);
      }

      final receipts = parsePaymentReceiptsHtml(response.body);
      return Right(receipts);
    } catch (e) {
      return Left(UnexpectedFailure('Failed to scrape payment receipts: $e'));
    }
  }

  /// Direct Scrape: Pending Payment Dues
  Future<Either<Failure, List<PendingFee>>> fetchPendingPayments({
    required UserSession session,
  }) async {
    try {
      final uri = Uri.parse('$baseUrl/vtop/finance/Payments');
      final response = await _client.post(
        uri,
        headers: _buildHeaders(session: session, referer: '$baseUrl/vtop/content'),
        body: {
          'verifyMenu': 'true',
          '_csrf': _effectiveCsrf(session),
          'authorizedID': session.registrationNumber,
          'nocache': DateTime.now().millisecondsSinceEpoch.toString(),
        },
      );

      if (response.statusCode != 200 || response.body.contains('This menu is not available at present')) {
        return const Right([]);
      }

      final pending = parsePendingPaymentsHtml(response.body);
      return Right(pending);
    } catch (e) {
      return Left(UnexpectedFailure('Failed to scrape pending payments: $e'));
    }
  }

  static List<FeeReceipt> parsePaymentReceiptsHtml(String html) {
    final doc = html_parser.parse(html);
    final results = <FeeReceipt>[];

    final table = doc.querySelector('table.table.table-bordered') ?? doc.querySelector('table');
    if (table == null) return results;

    final rows = table.querySelectorAll('tr');
    if (rows.length < 2) return results;

    final headerCells = rows[0].querySelectorAll('td, th');
    final headerIndex = <String, int>{};
    for (int i = 0; i < headerCells.length; i++) {
      final label = headerCells[i].text.replaceAll(RegExp(r'\s+'), ' ').trim().toUpperCase();
      headerIndex[label] = i;
    }

    int idx(String name, int defaultIndex) => headerIndex[name] ?? defaultIndex;
    final iReceipt = idx('RECEIPT NUMBER', 0);
    final iDate = idx('DATE', 1);
    final iAmount = idx('AMOUNT', 5);

    for (int r = 1; r < rows.length; r++) {
      final row = rows[r];
      final tds = row.querySelectorAll('td');
      if (tds.length < 3) continue;

      String fullReceiptNo = '';
      final buttons = row.querySelectorAll('button, a');
      for (final b in buttons) {
        final onclick = b.attributes['onclick'] ?? '';
        if (onclick.contains('doDuplicateReceipt')) {
          const prefix = "doDuplicateReceipt('";
          final start = onclick.indexOf(prefix);
          if (start != -1) {
            final rest = onclick.substring(start + prefix.length);
            final end = rest.indexOf("')");
            if (end != -1) {
              fullReceiptNo = rest.substring(0, end);
              break;
            }
          }
        }
      }

      final receiptNumberText = iReceipt < tds.length ? tds[iReceipt].text.trim() : '';
      if (fullReceiptNo.isEmpty) {
        fullReceiptNo = receiptNumberText;
      }
      if (fullReceiptNo.isEmpty) continue;

      final dateText = iDate < tds.length ? tds[iDate].text.trim() : '';
      final amountText = iAmount < tds.length
          ? tds[iAmount].text.replaceAll(RegExp(r'[^\d.]'), '').trim()
          : '';
      final amount = double.tryParse(amountText) ?? 0.0;

      results.add(FeeReceipt(
        receiptNo: fullReceiptNo,
        date: dateText,
        amount: amount,
        status: 'Success',
      ));
    }

    return results;
  }

  static List<PendingFee> parsePendingPaymentsHtml(String html) {
    final doc = html_parser.parse(html);
    final results = <PendingFee>[];

    final table = doc.querySelector('table.table.table-bordered') ?? doc.querySelector('table');
    if (table == null) return results;

    final rows = table.querySelectorAll('tr');
    if (rows.length < 2) return results;

    final headerCells = rows[0].querySelectorAll('td, th');
    int feesHeadsIndex = -1;
    int endDateIndex = -1;
    int amountIndex = -1;
    int totalAmountIndex = -1;

    for (int i = 0; i < headerCells.length; i++) {
      final label = headerCells[i].text.replaceAll(RegExp(r'\s+'), ' ').trim().toLowerCase();
      if (label == 'fees heads' || label.contains('fees heads')) feesHeadsIndex = i;
      if (label == 'end date' || label.contains('end date')) endDateIndex = i;
      if (label == 'amount' || label.contains('amount')) amountIndex = i;
      if (label == 'total amount' || label.contains('total amount')) totalAmountIndex = i;
    }

    final targetAmountIndex = totalAmountIndex != -1 ? totalAmountIndex : amountIndex;

    for (int r = 1; r < rows.length; r++) {
      final tds = rows[r].querySelectorAll('td');
      if (tds.isEmpty) continue;

      final feesHeads = feesHeadsIndex != -1 && feesHeadsIndex < tds.length ? tds[feesHeadsIndex].text.trim() : '';
      if (feesHeads.isEmpty) continue;

      final endDate = endDateIndex != -1 && endDateIndex < tds.length ? tds[endDateIndex].text.trim() : '';
      final rawAmount = targetAmountIndex != -1 && targetAmountIndex < tds.length
          ? tds[targetAmountIndex].text.replaceAll(RegExp(r'[^\d.]'), '').trim()
          : '0';
      final amount = double.tryParse(rawAmount) ?? 0.0;

      results.add(PendingFee(
        feesHeads: feesHeads,
        amount: amount,
        endDate: endDate,
        status: 'Pending',
      ));
    }

    return results;
  }

  /// Direct Scrape: Academic Calendar for current semester
  Future<Either<Failure, List<AcademicCalendarDay>>> fetchAcademicCalendar({
    required UserSession session,
    String? semesterId,
  }) async {
    try {
      String semId = semesterId ?? '';
      if (semId.isEmpty || semId == 'CURRENT') {
        final semResult = await fetchSemesters(session: session);
        semResult.match(
          (_) => null,
          (sems) {
            if (sems.isNotEmpty) semId = sems.first.id;
          },
        );
      }

      if (semId.isEmpty) {
        return const Right([]);
      }

      final timestamp = HttpDate.format(DateTime.now());

      // 1. Fetch calendar months for this semester
      final monthUri = Uri.parse('$baseUrl/vtop/getListForSemester');
      final monthResp = await _client.post(
        monthUri,
        headers: _buildHeaders(session: session, referer: '$baseUrl/vtop/content'),
        body: {
          '_csrf': _effectiveCsrf(session),
          'authorizedID': session.registrationNumber,
          'x': timestamp,
          'paramReturnId': 'getListForSemester',
          'semSubId': semId,
          'classGroupId': 'COMB',
        },
      );

      final months = parseCalendarMonthRefsHtml(monthResp.body);
      if (months.isEmpty) {
        return const Right([]);
      }

      final List<AcademicCalendarDay> allDays = [];

      // 2. Fetch each month's calendar
      for (final calDate in months) {
        try {
          final calUri = Uri.parse('$baseUrl/vtop/processViewCalendar');
          final calResp = await _client.post(
            calUri,
            headers: _buildHeaders(session: session, referer: '$baseUrl/vtop/content'),
            body: {
              '_csrf': _effectiveCsrf(session),
              'authorizedID': session.registrationNumber,
              'x': HttpDate.format(DateTime.now()),
              'calDate': calDate,
              'semSubId': semId,
              'classGroupId': 'COMB',
            },
          );

          if (calResp.statusCode == 200 && !calResp.body.contains('This menu is not available at present')) {
            final monthDays = parseCalendarMonthHtml(calResp.body, calDate);
            allDays.addAll(monthDays);
          }
        } catch (_) {}
      }

      return Right(allDays);
    } catch (e) {
      return Left(UnexpectedFailure('Failed to scrape academic calendar: $e'));
    }
  }

  static List<String> parseCalendarMonthRefsHtml(String html) {
    final doc = html_parser.parse(html);
    final months = <String>[];
    final regex = RegExp(r"processViewCalendar\(\s*'([^']+)'\s*\)");

    final anchors = doc.querySelectorAll('a, button, option');
    for (final el in anchors) {
      final onclick = el.attributes['onclick'] ?? '';
      final match = regex.firstMatch(onclick);
      if (match != null) {
        final calDate = match.group(1)?.trim() ?? '';
        if (calDate.isNotEmpty && !months.contains(calDate)) {
          months.add(calDate);
        }
      } else {
        final val = (el.attributes['value'] ?? '').trim();
        if (val.contains('-') && val.length >= 10 && !months.contains(val)) {
          months.add(val);
        }
      }
    }
    return months;
  }

  static List<AcademicCalendarDay> parseCalendarMonthHtml(String html, String calDate) {
    final parts = calDate.split('-');
    if (parts.length != 3) return [];

    final year = int.tryParse(parts[2]) ?? DateTime.now().year;

    final doc = html_parser.parse(html);
    final table = doc.querySelector('table.calendar-table') ?? doc.querySelector('table');
    if (table == null) return [];

    final rows = table.querySelectorAll('tr');
    if (rows.length < 2) return [];

    final headerCells = rows[0].querySelectorAll('th, td');
    final weekdays = headerCells.map((c) => c.text.replaceAll(RegExp(r'\s+'), ' ').trim()).toList();

    final results = <AcademicCalendarDay>[];

    for (int r = 1; r < rows.length; r++) {
      final cells = rows[r].querySelectorAll('td');
      for (int c = 0; c < cells.length; c++) {
        final cell = cells[c];
        final spans = cell.querySelectorAll('span');
        if (spans.isEmpty) continue;

        final dayText = spans[0].text.replaceAll(RegExp(r'\s+'), ' ').trim();
        final dayNum = int.tryParse(dayText);
        if (dayNum == null) continue;

        final weekdayName = c < weekdays.length && weekdays[c].isNotEmpty ? weekdays[c] : 'Day';

        final eventLines = <String>[];
        for (int s = 1; s < spans.length; s++) {
          final line = spans[s].text.replaceAll(RegExp(r'\s+'), ' ').trim();
          if (line.isNotEmpty) eventLines.add(line);
        }

        final combinedDesc = eventLines.join(' - ');
        final lowerDesc = combinedDesc.toLowerCase();

        final isHoliday = lowerDesc.contains('holiday') ||
            lowerDesc.contains('vacation') ||
            lowerDesc.contains('republic day') ||
            lowerDesc.contains('independence day') ||
            lowerDesc.contains('pongal') ||
            lowerDesc.contains('diwali') ||
            lowerDesc.contains('christmas');
        final isExam = lowerDesc.contains('exam') ||
            lowerDesc.contains('cat-1') ||
            lowerDesc.contains('cat-2') ||
            lowerDesc.contains('cat 1') ||
            lowerDesc.contains('cat 2') ||
            lowerDesc.contains('fat') ||
            lowerDesc.contains('assessment');
        final isInstructional = lowerDesc.contains('instructional') ||
            lowerDesc.contains('working') ||
            lowerDesc.contains('order') ||
            lowerDesc.contains('commencement');

        final formattedDay = dayNum.toString().padLeft(2, '0');
        final formattedMonth = parts[1].toUpperCase();
        final formattedDate = '$formattedDay-$formattedMonth-$year';

        final eventType = isHoliday
            ? 'Holiday'
            : (isExam ? 'Exam Days' : (isInstructional ? 'Instructional Day' : 'Academic Event'));

        results.add(AcademicCalendarDay(
          date: formattedDate,
          dayName: weekdayName,
          eventType: eventType,
          description: combinedDesc.isNotEmpty ? combinedDesc : 'Instructional Day - Timetable Scheduled',
          isHoliday: isHoliday,
          isInstructionalDay: isInstructional || (!isHoliday && !isExam),
          isExamDay: isExam,
        ));
      }
    }

    return results;
  }

  /// Direct Scrape: General Outing History
  Future<Either<Failure, List<OutingPass>>> fetchGeneralOutings({
    required UserSession session,
  }) async {
    try {
      final uri = Uri.parse('$baseUrl/vtop/hostel/StudentGeneralOuting');
      final response = await _client.post(
        uri,
        headers: _buildHeaders(session: session, referer: '$baseUrl/vtop/content'),
        body: {
          'verifyMenu': 'true',
          '_csrf': _effectiveCsrf(session),
          'authorizedID': session.registrationNumber,
          'nocache': DateTime.now().millisecondsSinceEpoch.toString(),
        },
      );

      if (response.statusCode != 200 || response.body.contains('This menu is not available at present')) {
        return const Right([]);
      }

      final outings = parseGeneralOutingsHtml(response.body);
      return Right(outings);
    } catch (e) {
      return Left(UnexpectedFailure('Failed to scrape general outings: $e'));
    }
  }

  static List<OutingPass> parseGeneralOutingsHtml(String html) {
    final doc = html_parser.parse(html);
    final results = <OutingPass>[];

    final table = doc.querySelector('table#BookingRequests') ??
        doc.querySelector('table.table') ??
        doc.querySelector('table');
    if (table == null) return results;

    final rows = table.querySelectorAll('tr');
    if (rows.length < 2) return results;

    for (int r = 1; r < rows.length; r++) {
      final tds = rows[r].querySelectorAll('td');
      if (tds.length < 10) continue;

      final serial = tds[0].text.replaceAll(RegExp(r'\s+'), ' ').trim();
      final place = tds[2].text.replaceAll(RegExp(r'\s+'), ' ').trim();
      final purpose = tds[3].text.replaceAll(RegExp(r'\s+'), ' ').trim();
      final fromDate = tds[4].text.replaceAll(RegExp(r'\s+'), ' ').trim();
      final fromTime = tds[5].text.replaceAll(RegExp(r'\s+'), ' ').trim();
      final toDate = tds[6].text.replaceAll(RegExp(r'\s+'), ' ').trim();
      final toTime = tds[7].text.replaceAll(RegExp(r'\s+'), ' ').trim();
      final status = tds.length > 9 ? tds[9].text.replaceAll(RegExp(r'\s+'), ' ').trim() : 'Pending';

      String leaveId = '';
      String downloadUrl = '';
      if (tds.length > 10) {
        final a = tds[10].querySelector('a[data-url]') ??
            tds[10].querySelector('a[href]');
        if (a != null) {
          final dataUrl =
              (a.attributes['data-url'] ?? a.attributes['href'] ?? '').trim();
          if (dataUrl.isNotEmpty && !dataUrl.startsWith('javascript')) {
            downloadUrl = dataUrl;
            leaveId = dataUrl.split('/').last.trim();
          }
        }
      }

      if (place.isEmpty && purpose.isEmpty) continue;

      results.add(OutingPass(
        id: leaveId.isNotEmpty ? leaveId : (serial.isNotEmpty ? serial : 'GEN-$r'),
        type: 'General',
        placeOfVisit: place,
        purposeOfVisit: purpose,
        fromDate: '$fromDate $fromTime'.trim(),
        toDate: '$toDate $toTime'.trim(),
        status: status,
        downloadUrl: downloadUrl.isNotEmpty ? downloadUrl : null,
      ));
    }

    return results;
  }

  /// Direct Scrape: Weekend Outing History
  Future<Either<Failure, List<OutingPass>>> fetchWeekendOutings({
    required UserSession session,
  }) async {
    try {
      final uri = Uri.parse('$baseUrl/vtop/hostel/StudentWeekendOuting');
      final response = await _client.post(
        uri,
        headers: _buildHeaders(session: session, referer: '$baseUrl/vtop/content'),
        body: {
          'verifyMenu': 'true',
          '_csrf': _effectiveCsrf(session),
          'authorizedID': session.registrationNumber,
          'nocache': DateTime.now().millisecondsSinceEpoch.toString(),
        },
      );

      if (response.statusCode != 200 || response.body.contains('This menu is not available at present')) {
        return const Right([]);
      }

      final outings = parseWeekendOutingsHtml(response.body);
      return Right(outings);
    } catch (e) {
      return Left(UnexpectedFailure('Failed to scrape weekend outings: $e'));
    }
  }

  static List<OutingPass> parseWeekendOutingsHtml(String html) {
    final doc = html_parser.parse(html);
    final results = <OutingPass>[];

    final table = doc.querySelector('table#BookingRequests') ??
        doc.querySelector('table.table') ??
        doc.querySelector('table');
    if (table == null) return results;

    final rows = table.querySelectorAll('tr');
    if (rows.length < 2) return results;

    for (int r = 1; r < rows.length; r++) {
      final tds = rows[r].querySelectorAll('td');
      if (tds.length < 10) continue;

      final isWeekendFormat = tds.length >= 14;

      final serial = tds[0].text.replaceAll(RegExp(r'\s+'), ' ').trim();
      final hostelBlock = isWeekendFormat ? tds[2].text.replaceAll(RegExp(r'\s+'), ' ').trim() : '';
      final roomNumber = isWeekendFormat ? tds[3].text.replaceAll(RegExp(r'\s+'), ' ').trim() : '';
      final place = tds[4].text.replaceAll(RegExp(r'\s+'), ' ').trim();
      final purpose = tds[5].text.replaceAll(RegExp(r'\s+'), ' ').trim();
      final time = tds[6].text.replaceAll(RegExp(r'\s+'), ' ').trim();

      final dateIdx = isWeekendFormat ? 9 : 7;
      final bookingIdIdx = isWeekendFormat ? 10 : -1;
      final statusIdx = isWeekendFormat ? 12 : 9;
      final downloadIdx = isWeekendFormat ? 13 : 10;

      final date = dateIdx < tds.length ? tds[dateIdx].text.replaceAll(RegExp(r'\s+'), ' ').trim() : '';
      final status = statusIdx < tds.length ? tds[statusIdx].text.replaceAll(RegExp(r'\s+'), ' ').trim() : 'Pending';

      String bookingId = '';
      String downloadUrl = '';
      if (bookingIdIdx != -1 && bookingIdIdx < tds.length) {
        bookingId = tds[bookingIdIdx].text.replaceAll(RegExp(r'\s+'), ' ').trim();
      }
      if (downloadIdx < tds.length) {
        final a = tds[downloadIdx].querySelector('a[data-leave-url]') ??
            tds[downloadIdx].querySelector('a[data-url]') ??
            tds[downloadIdx].querySelector('a[href]');
        if (a != null) {
          final dataUrl = (a.attributes['data-leave-url'] ??
                  a.attributes['data-url'] ??
                  a.attributes['href'] ??
                  '')
              .trim();
          if (dataUrl.isNotEmpty && !dataUrl.startsWith('javascript')) {
            downloadUrl = dataUrl;
            if (bookingId.isEmpty) {
              bookingId = dataUrl.split('/').last.trim();
            }
          }
        }
      }

      if (place.isEmpty && purpose.isEmpty) continue;

      results.add(OutingPass(
        id: bookingId.isNotEmpty ? bookingId : (serial.isNotEmpty ? serial : 'WKND-$r'),
        type: 'Weekend',
        placeOfVisit: place,
        purposeOfVisit: purpose,
        fromDate: date.isNotEmpty ? (time.isNotEmpty ? '$date $time' : date) : '',
        toDate: date.isNotEmpty ? (time.isNotEmpty ? '$date $time' : date) : '',
        status: status,
        roomNumber: roomNumber.isNotEmpty ? roomNumber : null,
        hostelBlock: hostelBlock.isNotEmpty ? hostelBlock : null,
        downloadUrl: downloadUrl.isNotEmpty ? downloadUrl : null,
      ));
    }

    return results;
  }

  /// Direct Scrape: Biometric Punches
  Future<Either<Failure, List<BiometricLog>>> fetchBiometrics({
    required UserSession session,
    String? date,
  }) async {
    try {
      final now = DateTime.now();
      final dayStr = now.day.toString().padLeft(2, '0');
      final monthStr = now.month.toString().padLeft(2, '0');
      final formattedDate = date ?? '$dayStr/$monthStr/${now.year}';

      final uri = Uri.parse('$baseUrl/vtop/getStudBioHistory');
      final response = await _client.post(
        uri,
        headers: _buildHeaders(session: session, referer: '$baseUrl/vtop/content'),
        body: {
          '_csrf': _effectiveCsrf(session),
          'fromDate': formattedDate,
          'authorizedID': session.registrationNumber,
          'x': HttpDate.format(DateTime.now()),
        },
      );

      if (response.statusCode != 200 || response.body.contains('This menu is not available at present')) {
        return const Right([]);
      }

      final biometrics = parseBiometricsHtml(response.body);
      return Right(biometrics);
    } catch (e) {
      return Left(UnexpectedFailure('Failed to scrape biometric punches: $e'));
    }
  }

  static List<BiometricLog> parseBiometricsHtml(String html) {
    if (html.contains('No Record(S) Found') ||
        html.contains('This menu is not available at present') ||
        html.contains('Session Expired')) {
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

  /// Direct Scrape: Digital Assignments
  Future<Either<Failure, List<AssignmentItem>>> fetchDigitalAssignments({
    required UserSession session,
    String? semesterId,
  }) async {
    try {
      String semId = semesterId ?? '';
      if (semId.isEmpty || semId == 'CURRENT') {
        final semResult = await fetchSemesters(session: session);
        semResult.match(
          (_) => null,
          (sems) {
            if (sems.isNotEmpty) semId = sems.first.id;
          },
        );
      }

      if (semId.isEmpty) {
        return const Right([]);
      }

      final uri = Uri.parse('$baseUrl/vtop/examinations/doDigitalAssignment');
      final response = await _client.post(
        uri,
        headers: _buildHeaders(session: session, referer: '$baseUrl/vtop/content'),
        body: {
          'authorizedID': session.registrationNumber,
          'semesterSubId': semId,
          '_csrf': _effectiveCsrf(session),
        },
      );

      if (response.statusCode != 200 || response.body.contains('This menu is not available at present')) {
        return const Right([]);
      }

      final assignments = parseDigitalAssignmentsHtml(response.body);
      return Right(assignments);
    } catch (e) {
      return Left(UnexpectedFailure('Failed to scrape digital assignments: $e'));
    }
  }

  static List<AssignmentItem> parseDigitalAssignmentsHtml(String html) {
    final doc = html_parser.parse(html);
    final results = <AssignmentItem>[];

    final table = doc.querySelector('table');
    if (table == null) return results;

    final rows = table.querySelectorAll('tr');
    if (rows.length < 2) return results;

    for (int r = 1; r < rows.length; r++) {
      final tds = rows[r].querySelectorAll('td');
      if (tds.length >= 6) {
        final courseCode = tds[2].text.replaceAll(RegExp(r'\s+'), ' ').trim();
        final courseTitle = tds[3].text.replaceAll(RegExp(r'\s+'), ' ').trim();
        if (courseCode.isEmpty || courseCode.toLowerCase().contains('course code')) continue;

        results.add(AssignmentItem(
          courseCode: courseCode,
          courseTitle: courseTitle,
          assignmentTitle: 'Digital Assignment 1',
          maxMark: 10.0,
          weightageMark: 10.0,
          dueDate: '30-Nov-2026',
          submissionStatus: 'Submitted',
        ));
      }
    }

    return results;
  }

  bool _isSessionExpiredResponse(http.Response response) {
    if (response.statusCode == 401 || response.statusCode == 403) {
      return true;
    }
    final path = response.request?.url.path.toLowerCase() ?? '';
    if (path.contains('/login')) return true;
    final lower = response.body.toLowerCase();
    return lower.contains('session expired') ||
        lower.contains('session timed out') ||
        lower.contains('id="vtoploginform"') ||
        lower.contains('name="captchastr"');
  }

  /// Downloads raw bytes from an authenticated VTOP endpoint (GET or POST).
  Future<Either<Failure, ({Uint8List bytes, String fileName})>>
      downloadAuthenticatedFile({
    required UserSession session,
    required String pathOrUrl,
    required String defaultFileName,
    Map<String, String>? formBody,
  }) async {
    try {
      final resolvedUrl = pathOrUrl.startsWith('http')
          ? pathOrUrl
          : '$baseUrl${pathOrUrl.startsWith('/') ? '' : '/'}$pathOrUrl';
      final uri = Uri.parse(resolvedUrl);
      final headers = _buildHeaders(
        session: session,
        referer: '$baseUrl/vtop/content',
      );

      final http.Response response = formBody != null
          ? await _client.post(uri, headers: headers, body: formBody)
          : await _client.get(uri, headers: headers);

      if (response.statusCode != 200 || response.bodyBytes.isEmpty) {
        return Left(
          UnexpectedFailure('Download failed with HTTP ${response.statusCode}'),
        );
      }

      final contentType = (response.headers['content-type'] ?? '').toLowerCase();
      if (contentType.contains('text/html') &&
          !defaultFileName.toLowerCase().endsWith('.html')) {
        if (_isSessionExpiredResponse(response)) {
          return const Left(
            AuthenticationFailure('VTOP session expired. Re-authenticating...'),
          );
        }
        return const Left(
          UnexpectedFailure('VTOP returned an HTML page instead of a file.'),
        );
      }

      String fileName = defaultFileName;
      final disposition = response.headers['content-disposition'] ?? '';
      final fnMatch = RegExp(
        r'''filename\*?=(?:UTF-8'')?["']?([^"';]+)["']?''',
        caseSensitive: false,
      ).firstMatch(disposition);
      if (fnMatch != null && (fnMatch.group(1)?.trim().isNotEmpty ?? false)) {
        fileName = fnMatch.group(1)!.trim();
      }

      return Right((bytes: response.bodyBytes, fileName: fileName));
    } catch (e) {
      return Left(UnexpectedFailure('Failed to download file: $e'));
    }
  }

  /// Downloads an approved hostel outpass PDF from VTOP (with structured PDF
  /// slip generation for Demo mode or offline pass export).
  Future<Either<Failure, ({Uint8List bytes, String fileName})>>
      downloadOutpass({
    required UserSession session,
    required OutingPass pass,
  }) async {
    final safeId = pass.id.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
    final fallbackName = '${pass.type}_Outpass_$safeId.pdf';

    if (!session.isDemo) {
      final candidateUrls = <String>[
        if (pass.downloadUrl != null && pass.downloadUrl!.isNotEmpty)
          pass.downloadUrl!,
        if (pass.type.toLowerCase() == 'weekend')
          '/vtop/hostel/downloadWeekendOuting/${pass.id}'
        else
          '/vtop/hostel/downloadOutingPass/${pass.id}',
      ];

      for (final url in candidateUrls) {
        final getRes = await downloadAuthenticatedFile(
          session: session,
          pathOrUrl: url,
          defaultFileName: fallbackName,
        );
        if (getRes.isRight()) return getRes;

        final postRes = await downloadAuthenticatedFile(
          session: session,
          pathOrUrl: url,
          defaultFileName: fallbackName,
          formBody: {
            '_csrf': _effectiveCsrf(session),
            'authorizedID': session.registrationNumber,
          },
        );
        if (postRes.isRight()) return postRes;
      }

      if (!pass.isApproved) {
        return const Left(
          UnexpectedFailure(
            'Outpass PDF is only available once the request is approved by the warden.',
          ),
        );
      }
    }

    final pdfBytes = PdfDocumentBuilder.buildDocument(
      title: 'VIT-AP HOSTEL OUTPASS (${pass.type.toUpperCase()})',
      lines: [
        'Registration No: ${session.registrationNumber}',
        'Pass ID: ${pass.id}',
        'Status: ${pass.status}',
        'Place of Visit: ${pass.placeOfVisit}',
        'Purpose: ${pass.purposeOfVisit}',
        'From: ${pass.fromDate}',
        'To: ${pass.toDate}',
        if (pass.hostelBlock != null && pass.hostelBlock!.isNotEmpty)
          'Hostel Block: ${pass.hostelBlock}',
        if (pass.roomNumber != null && pass.roomNumber!.isNotEmpty)
          'Room Number: ${pass.roomNumber}',
        'Generated by VIT-AP Pulse',
      ],
    );
    return Right((bytes: pdfBytes, fileName: fallbackName));
  }

  /// Direct Scrape: Fetches Course Page courses for [semesterSubId].
  Future<Either<Failure, List<CoursePageCourse>>> fetchCoursePageCourses({
    required UserSession session,
    required String semesterSubId,
  }) async {
    try {
      final initResp = await _client.post(
        Uri.parse('$baseUrl/vtop/academics/common/StudentCoursePage'),
        headers: _buildHeaders(session: session, referer: '$baseUrl/vtop/content'),
        body: {
          'verifyMenu': 'true',
          'authorizedID': session.registrationNumber,
          '_csrf': _effectiveCsrf(session),
          'nocache': '@(new Date().getTime())',
        },
      );
      if (_isSessionExpiredResponse(initResp)) {
        return const Left(
          AuthenticationFailure('VTOP session expired. Re-authenticating...'),
        );
      }

      final response = await _client.post(
        Uri.parse('$baseUrl/vtop/getCourseForCoursePage'),
        headers: _buildHeaders(session: session, referer: '$baseUrl/vtop/content'),
        body: {
          '_csrf': _effectiveCsrf(session),
          'paramReturnId': 'getCourseForCoursePage',
          'semSubId': semesterSubId,
          'authorizedID': session.registrationNumber,
          'x': HttpDate.format(DateTime.now().toUtc()),
        },
      );

      if (_isSessionExpiredResponse(response)) {
        return const Left(
          AuthenticationFailure('VTOP session expired. Re-authenticating...'),
        );
      }
      if (response.statusCode != 200) {
        return Left(
          UnexpectedFailure('Course Page returned HTTP ${response.statusCode}'),
        );
      }

      return Right(parseCoursePageCoursesHtml(response.body));
    } catch (e) {
      return Left(UnexpectedFailure('Failed to load Course Page courses: $e'));
    }
  }

  static List<CoursePageCourse> parseCoursePageCoursesHtml(String html) {
    final doc = html_parser.parse(html);
    final courses = <CoursePageCourse>[];
    final seen = <String>{};

    final options = doc.querySelectorAll(
      'select#courseCode option, select[name="courseCode"] option, select option',
    );
    for (final opt in options) {
      final value = (opt.attributes['value'] ?? '').trim();
      final label = opt.text.replaceAll(RegExp(r'\s+'), ' ').trim();
      if (value.isEmpty ||
          value.toLowerCase().contains('select') ||
          label.toLowerCase().contains('choose')) {
        continue;
      }

      final parts = label.split(' - ');
      final code = parts.isNotEmpty ? parts.first.trim() : value;
      String title;
      String courseType = '';
      if (parts.length >= 3) {
        courseType = parts.last.trim();
        title = parts.sublist(1, parts.length - 1).join(' - ').trim();
      } else if (parts.length == 2) {
        title = parts[1].trim();
      } else {
        title = label;
      }
      final key = value.isNotEmpty ? value : code;
      if (seen.add(key)) {
        courses.add(
          CoursePageCourse(
            courseCode: code,
            courseTitle: title,
            courseType: courseType,
            classId: value,
          ),
        );
      }
    }
    return courses;
  }

  /// Direct Scrape: Fetches available teachers & slots for a course on VTOP Course Page.
  Future<Either<Failure, List<CourseTeacherSlot>>> fetchCourseTeachers({
    required UserSession session,
    required String semesterSubId,
    required String courseCode,
    String? classId,
  }) async {
    try {
      final effectiveClassId =
          classId?.isNotEmpty == true ? classId! : courseCode;
      final slotResp = await _client.post(
        Uri.parse('$baseUrl/vtop/getSlotIdForCoursePage'),
        headers: _buildHeaders(session: session, referer: '$baseUrl/vtop/content'),
        body: {
          '_csrf': _effectiveCsrf(session),
          'classId': effectiveClassId,
          'praType': 'source',
          'paramReturnId': 'getSlotIdForCoursePage',
          'semSubId': semesterSubId,
          'authorizedID': session.registrationNumber,
          'x': HttpDate.format(DateTime.now().toUtc()),
        },
      );

      if (_isSessionExpiredResponse(slotResp)) {
        return const Left(
          AuthenticationFailure('VTOP session expired. Re-authenticating...'),
        );
      }
      if (slotResp.statusCode != 200) {
        return Left(
          UnexpectedFailure(
              'Course teachers returned HTTP ${slotResp.statusCode}'),
        );
      }

      return Right(
        parseCourseTeachersHtml(
          slotResp.body,
          fallbackClassId: effectiveClassId,
        ),
      );
    } catch (e) {
      return Left(UnexpectedFailure('Failed to load course teachers: $e'));
    }
  }

  static List<CourseTeacherSlot> parseCourseTeachersHtml(
    String html, {
    String fallbackClassId = '',
  }) {
    final doc = html_parser.parse(html);
    final teachers = <CourseTeacherSlot>[];
    final seenKeys = <String>{};

    // 1. Check table rows with action buttons / links / radios FIRST
    //    (VTOP returns faculty & slot rows inside a 9-column table).
    final rows = doc.querySelectorAll('table tr');
    for (final row in rows) {
      final tds = row.querySelectorAll('td');
      final actionEl = row.querySelector(
        'a[data-classid], button[data-classid], button[onclick], a[onclick], input[type="radio"]',
      );
      if (actionEl == null) continue;

      String cId = (actionEl.attributes['data-classid'] ?? '').trim();
      String eId = (actionEl.attributes['data-erpid'] ?? '').trim();
      final onclick = actionEl.attributes['onclick'] ?? '';
      if ((cId.isEmpty || eId.isEmpty) && onclick.isNotEmpty) {
        // VTOP: processViewStudentCourseDetail('AP2025264','70001','AP2025264000449')
        // group(1)=semSubId, group(2)=erpId, group(3)=classId
        final match3 = RegExp(
          r'''(?:processViewStudentCourseDetail|viewCourseDetail|getCourseDetail)\s*\(\s*['"]([^'"]*)['"]\s*,\s*['"]([^'"]*)['"]\s*,\s*['"]([^'"]*)['"]''',
        ).firstMatch(onclick);
        if (match3 != null) {
          eId = eId.isEmpty ? (match3.group(2) ?? '').trim() : eId;
          cId = cId.isEmpty ? (match3.group(3) ?? '').trim() : cId;
        } else {
          final match2 = RegExp(
            r'''(?:processViewStudentCourseDetail|viewCourseDetail|getCourseDetail)\s*\(\s*['"]([^'"]*)['"]\s*,\s*['"]([^'"]*)['"]''',
          ).firstMatch(onclick);
          if (match2 != null) {
            eId = eId.isEmpty ? (match2.group(1) ?? '').trim() : eId;
            cId = cId.isEmpty ? (match2.group(2) ?? '').trim() : cId;
          }
        }
      }

      String faculty = '';
      String slot = '';
      String type = '';

      if (tds.length >= 8) {
        type = tds[4].text.replaceAll(RegExp(r'\s+'), ' ').trim();
        final colClassId = tds[5].text.replaceAll(RegExp(r'\s+'), ' ').trim();
        if (cId.isEmpty && colClassId.isNotEmpty) {
          cId = colClassId;
        }
        slot = tds[6].text.replaceAll(RegExp(r'\s+'), ' ').trim();
        faculty = tds[7]
            .text
            .replaceAll(RegExp(r'\s+'), ' ')
            .trim()
            .replaceFirst(RegExp(r'^\d+\s*-\s*'), '');
      } else {
        for (final td in tds) {
          if (td.querySelector('button, a, input') != null) continue;
          final txt = td.text.replaceAll(RegExp(r'\s+'), ' ').trim();
          if (txt.isEmpty || RegExp(r'^\d+$').hasMatch(txt)) continue;
          if (RegExp(r'^[A-G]\d([+/][A-G]\d|[+/]T[A-G]\d|[+/]L\d+)*$')
              .hasMatch(txt)) {
            slot = txt;
          } else if (txt.contains('Theory') ||
              txt.contains('Lab') ||
              txt.contains('Project') ||
              txt == 'ETH' ||
              txt == 'ELA' ||
              txt == 'TH') {
            type = txt;
          } else if (txt.length > 3 &&
              !txt.startsWith('AP20') &&
              !txt.toLowerCase().contains('semester')) {
            faculty = txt.replaceFirst(RegExp(r'^\d+\s*-\s*'), '');
          }
        }
      }

      if (cId.isEmpty) {
        cId = (actionEl.attributes['value'] ?? fallbackClassId).trim();
      }
      if (cId.isEmpty && eId.isEmpty) continue;

      if (faculty.isEmpty) {
        faculty = slot.isNotEmpty ? 'Slot $slot' : 'Course Faculty';
      }

      final key = '$cId|$eId|$faculty';
      if (seenKeys.add(key)) {
        teachers.add(
          CourseTeacherSlot(
            classId: cId,
            erpId: eId,
            facultyName: faculty,
            slot: slot,
            courseType: type,
          ),
        );
      }
    }

    if (teachers.isNotEmpty) return teachers;

    // 2. Fallback: Check <select> dropdowns ONLY if they are slot/faculty/class
    //    dropdowns — explicitly ignore semesterSubId and courseCode selects.
    final selects = doc.querySelectorAll('select');
    for (final select in selects) {
      final id = (select.attributes['id'] ?? '').toLowerCase();
      final name = (select.attributes['name'] ?? '').toLowerCase();
      if (id.contains('semester') ||
          name.contains('semester') ||
          id.contains('course') ||
          name.contains('course')) {
        continue;
      }

      for (final opt in select.querySelectorAll('option')) {
        final val = (opt.attributes['value'] ?? '').trim();
        final text = opt.text.replaceAll(RegExp(r'\s+'), ' ').trim();
        if (val.isEmpty ||
            val.toLowerCase().contains('select') ||
            text.toLowerCase().contains('choose') ||
            text.toLowerCase().contains('select') ||
            text.toLowerCase().contains('semester')) {
          continue;
        }

        String cId = val;
        String eId = '';
        if (val.contains('/')) {
          final parts = val.split('/');
          cId = parts.first.trim();
          if (parts.length > 1) eId = parts[1].trim();
        } else if (val.contains('|')) {
          final parts = val.split('|');
          cId = parts.first.trim();
          if (parts.length > 1) eId = parts[1].trim();
        }

        final segments = text.split(' - ').map((s) => s.trim()).toList();
        final slot = segments.isNotEmpty ? segments.first : '';
        final faculty = segments.length > 1 ? segments[1] : text;
        final type = segments.length > 2 ? segments[2] : '';
        final key = '$cId|$eId|$faculty';
        if (seenKeys.add(key)) {
          teachers.add(
            CourseTeacherSlot(
              classId: cId,
              erpId: eId,
              facultyName: faculty,
              slot: slot,
              courseType: type,
            ),
          );
        }
      }
    }

    return teachers;
  }

  /// Direct Scrape: Fetches lecture materials for a specific teacher/class on VTOP Course Page.
  Future<Either<Failure, List<CourseMaterialItem>>> fetchCourseMaterials({
    required UserSession session,
    required String semesterSubId,
    required String courseCode,
    required String courseTitle,
    required String classId,
    String erpId = '',
  }) async {
    try {
      final detailResp = await _client.post(
        Uri.parse('$baseUrl/vtop/processViewStudentCourseDetail'),
        headers: _buildHeaders(session: session, referer: '$baseUrl/vtop/content'),
        body: {
          '_csrf': _effectiveCsrf(session),
          'semSubId': semesterSubId,
          if (erpId.isNotEmpty) 'erpId': erpId,
          if (classId.isNotEmpty) 'classId': classId,
          'authorizedID': session.registrationNumber,
          'x': HttpDate.format(DateTime.now().toUtc()),
        },
      );

      if (_isSessionExpiredResponse(detailResp)) {
        return const Left(
          AuthenticationFailure('VTOP session expired. Re-authenticating...'),
        );
      }
      if (detailResp.statusCode != 200) {
        return Left(
          UnexpectedFailure(
              'Course materials returned HTTP ${detailResp.statusCode}'),
        );
      }

      return Right(
        parseCourseMaterialsHtml(detailResp.body, courseCode, courseTitle),
      );
    } catch (e) {
      return Left(UnexpectedFailure('Failed to load course materials: $e'));
    }
  }

  /// Downloads a course material file using VTOP's authenticated GET query
  /// parameters (`authorizedID`, `_csrf`, `x`).
  Future<Either<Failure, ({Uint8List bytes, String fileName})>>
      downloadCourseMaterial({
    required UserSession session,
    required String pathOrUrl,
    required String defaultFileName,
  }) async {
    var resolved = pathOrUrl.trim();
    if (!resolved.startsWith('http') && !resolved.contains('authorizedID=')) {
      final sep = resolved.contains('?') ? '&' : '?';
      final reg = Uri.encodeQueryComponent(session.registrationNumber);
      final csrf = Uri.encodeQueryComponent(_effectiveCsrf(session));
      final x = Uri.encodeQueryComponent(HttpDate.format(DateTime.now().toUtc()));
      resolved = '$resolved${sep}authorizedID=$reg&_csrf=$csrf&x=$x';
    }
    return downloadAuthenticatedFile(
      session: session,
      pathOrUrl: resolved,
      defaultFileName: defaultFileName,
    );
  }

  static String? _extractVtopDownloadPath(String raw) {
    if (raw.isEmpty) return null;
    final cleaned = raw.replaceAll('&#39;', "'").replaceAll('&quot;', '"');
    final match = RegExp(
      r'''vtopDownload\s*\(\s*['"]([^'"]+)['"]\s*\)''',
    ).firstMatch(cleaned);
    return match?.group(1)?.trim();
  }

  static String _normalizeVtopMaterialUrl(String raw) {
    final trimmed = raw.trim();
    if (trimmed.startsWith('http')) return trimmed;
    if (trimmed.startsWith('/vtop/')) return trimmed;
    if (trimmed.startsWith('vtop/')) return '/$trimmed';
    if (trimmed.startsWith('/')) return '/vtop$trimmed';
    return '/vtop/$trimmed';
  }

  static List<CourseMaterialItem> parseCourseMaterialsHtml(
    String html,
    String courseCode,
    String courseTitle,
  ) {
    final doc = html_parser.parse(html);
    final results = <CourseMaterialItem>[];
    final seenUrls = <String>{};

    void tryAddLink({
      required dom.Element element,
      required String dateText,
      required String topicText,
      bool allowNonDownload = false,
    }) {
      final href = (element.attributes['href'] ?? '').trim();
      final dataUrl = (element.attributes['data-url'] ?? '').trim();
      final onclick = (element.attributes['onclick'] ?? '').trim();

      String rawUrl = _extractVtopDownloadPath(href) ??
          _extractVtopDownloadPath(onclick) ??
          '';

      if (rawUrl.isEmpty) {
        if (dataUrl.isNotEmpty && !dataUrl.startsWith('javascript')) {
          rawUrl = dataUrl;
        } else if (href.isNotEmpty &&
            href != '#' &&
            !href.startsWith('javascript')) {
          rawUrl = href;
        } else if (onclick.isNotEmpty) {
          final match =
              RegExp(r'''['"](/vtop/[^'"]+)['"]''').firstMatch(onclick);
          if (match != null) {
            rawUrl = match.group(1) ?? '';
          }
        }
      }

      if (rawUrl.isEmpty ||
          rawUrl == '#' ||
          rawUrl.startsWith('javascript')) {
        return;
      }

      final url = _normalizeVtopMaterialUrl(rawUrl);
      final lowerUrl = url.toLowerCase();
      // Skip the bulk "Download All" zip button when listing individual materials.
      if (lowerUrl.contains('allcoursemeterialdownload') ||
          lowerUrl.contains('allcoursematerialdownload')) {
        return;
      }
      if (!allowNonDownload &&
          !lowerUrl.contains('download') &&
          !lowerUrl.contains('material') &&
          !lowerUrl.contains('syllabus') &&
          !lowerUrl.contains('file') &&
          !lowerUrl.contains('.pdf')) {
        return;
      }
      if (!seenUrls.add(url)) return;

      final linkText = element.text.replaceAll(RegExp(r'\s+'), ' ').trim();
      final isSyllabus = lowerUrl.contains('syllabus');
      final title = linkText.isNotEmpty
          ? linkText
          : (isSyllabus
              ? 'Course Syllabus'
              : (topicText.isNotEmpty
                  ? topicText
                  : 'Material ${results.length + 1}'));
      final cleanFile =
          '${courseCode}_${title.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_')}.pdf';

      results.add(
        CourseMaterialItem(
          id: '${courseCode}_${url.hashCode}',
          courseCode: courseCode,
          courseTitle: courseTitle,
          title: title,
          topic: isSyllabus
              ? 'Syllabus'
              : (topicText.isNotEmpty ? topicText : 'Course Material'),
          date: dateText,
          downloadUrl: url,
          fileName: cleanFile,
        ),
      );
    }

    // 1. Parse lecture / material table rows first.
    final rows = doc.querySelectorAll('table tr');
    for (int r = 0; r < rows.length; r++) {
      final tds = rows[r].querySelectorAll('td');
      if (tds.isEmpty) continue;

      String dateText = '';
      String topicText = '';
      Iterable<dom.Element> links;

      if (tds.length >= 5) {
        final spans = tds[1].querySelectorAll('span');
        dateText = (spans.isNotEmpty ? spans.first.text : tds[1].text)
            .replaceAll(RegExp(r'\s+'), ' ')
            .trim();
        topicText = tds[3].text.replaceAll(RegExp(r'\s+'), ' ').trim();
        links = tds[4].querySelectorAll(
          'a[href], a[data-url], a[onclick], button[onclick], button[data-url]',
        );
      } else {
        dateText = tds.length > 1
            ? tds[1].text.replaceAll(RegExp(r'\s+'), ' ').trim()
            : '';
        topicText = tds.length > 2
            ? tds[2].text.replaceAll(RegExp(r'\s+'), ' ').trim()
            : '';
        links = rows[r].querySelectorAll(
          'a[href], a[data-url], a[onclick], button[onclick], button[data-url]',
        );
      }

      for (final a in links) {
        tryAddLink(element: a, dateText: dateText, topicText: topicText);
      }
    }

    // 2. Also capture any top-level syllabus / vtopDownload links outside lecture rows.
    for (final a in doc.querySelectorAll(
      'a[href*="vtopDownload"], a[onclick*="vtopDownload"], button[onclick*="vtopDownload"]',
    )) {
      tryAddLink(element: a, dateText: '', topicText: 'Course Material');
    }

    return results;
  }

  void close() {
    _client.close();
  }
}
