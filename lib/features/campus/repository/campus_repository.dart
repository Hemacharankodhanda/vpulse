import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:fpdart/fpdart.dart';
import '../../../core/errors/failure.dart';
import '../../../core/models/user_session.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/vtop_direct_scraper.dart';
import '../../../core/services/vtop/vtop_service.dart';
import '../model/campus_models.dart';

abstract interface class CampusRepository {
  Future<Either<Failure, List<OutingPass>>> getOutings({UserSession? session});
  Future<Either<Failure, List<BiometricLog>>> getBiometrics({UserSession? session, String? date});
  Future<Either<Failure, List<PendingFee>>> getPendingFees({UserSession? session});
  Future<Either<Failure, List<FeeReceipt>>> getFeeReceipts({UserSession? session});
  Future<Either<Failure, List<AssignmentItem>>> getDigitalAssignments({
    UserSession? session,
    String semSubId = 'CURRENT',
  });
  Future<Either<Failure, List<FacultyMember>>> getFacultyList({UserSession? session, String query = ''});
  Future<Either<Failure, FacultyMember>> getFacultyDetails(
    FacultyMember member, {
    UserSession? session,
  });
  Future<Either<Failure, MentorInfo?>> getMentorInfo({UserSession? session});
  Future<Either<Failure, List<AcademicCalendarDay>>> getAcademicCalendar({UserSession? session});
  Future<Either<Failure, bool>> submitGeneralOuting({
    required String place,
    required String purpose,
    required String fromDate,
    required String fromTime,
    required String toDate,
    required String toTime,
    UserSession? session,
  });
  Future<Either<Failure, bool>> submitWeekendOuting({
    required String place,
    required String purpose,
    required String fromDate,
    required String toDate,
    required String contactPerson,
    required String contactPhone,
    UserSession? session,
  });
  Future<Either<Failure, ({Uint8List bytes, String fileName})>> downloadOutpass({
    required OutingPass pass,
    UserSession? session,
  });
}

class RemoteCampusRepository implements CampusRepository {
  final ApiClient _apiClient;
  final VtopDirectScraper? _directScraper;
  final VtopClientService _vtopService;
  final FlutterSecureStorage? _secureStorage;
  List<FacultyMember>? _cachedFaculty;

  RemoteCampusRepository(
    this._apiClient, [
    this._directScraper,
    VtopClientService? vtopService,
    this._secureStorage,
  ]) : _vtopService = vtopService ?? VtopClientService.instance;

  Future<({String username, String? password})> _readCredentials(
    UserSession session,
  ) async {
    final savedUser =
        await _secureStorage?.read(key: 'vtop_saved_username') ??
            session.registrationNumber;
    final savedPass = await _secureStorage?.read(key: 'vtop_saved_password');
    return (username: savedUser, password: savedPass);
  }

  @override
  Future<Either<Failure, List<OutingPass>>> getOutings({UserSession? session}) async {
    if (session != null && !session.isDemo) {
      final creds = await _readCredentials(session);
      try {
        final items = await _vtopService.fetchOutings(
          username: creds.username,
          password: creds.password,
        );
        return Right(items);
      } catch (_) {
        // Fall through to direct scraper fallback
      }
    }

    final List<OutingPass> passes = [];

    if (_directScraper != null && session != null) {
      final genResult = await _directScraper.fetchGeneralOutings(session: session);
      final wkndResult = await _directScraper.fetchWeekendOutings(session: session);

      genResult.match(
        (_) => null,
        (list) => passes.addAll(list),
      );
      wkndResult.match(
        (_) => null,
        (list) => passes.addAll(list),
      );

      if (!session.isDemo) {
        return Right(passes);
      }
    }

    final genResult = await _apiClient.post(
      '/student/general_outing_requests',
      session: session,
    );
    final wkndResult = await _apiClient.post(
      '/student/weekend_outing_requests',
      session: session,
    );

    genResult.match(
      (failure) => null,
      (data) {
        if (data is List<dynamic>) {
          passes.addAll(data.map((e) => OutingPass.fromGeneralJson(e as Map<String, dynamic>)));
        }
      },
    );

    wkndResult.match(
      (failure) => null,
      (data) {
        if (data is List<dynamic>) {
          passes.addAll(data.map((e) => OutingPass.fromWeekendJson(e as Map<String, dynamic>)));
        }
      },
    );

    return Right(passes);
  }

  @override
  Future<Either<Failure, List<BiometricLog>>> getBiometrics({UserSession? session, String? date}) async {
    final now = DateTime.now();
    final dayStr = now.day.toString().padLeft(2, '0');
    final monthStr = now.month.toString().padLeft(2, '0');
    final formattedDate = date ?? '$dayStr/$monthStr/${now.year}';

    if (session != null && !session.isDemo) {
      final savedUser = await _secureStorage?.read(key: 'vtop_saved_username') ?? session.registrationNumber;
      final savedPass = await _secureStorage?.read(key: 'vtop_saved_password');

      try {
        final items = await _vtopService.fetchBiometrics(
          formattedDate,
          username: savedUser,
          password: savedPass,
        );
        return Right(items);
      } catch (_) {
        if (_directScraper != null) {
          final directResult = await _directScraper.fetchBiometrics(session: session, date: formattedDate);
          return directResult.match(
            (_) => const Right(<BiometricLog>[]),
            (list) => Right(list),
          );
        }
      }
    } else if (session != null && session.isDemo && _directScraper != null) {
      final directResult = await _directScraper.fetchBiometrics(session: session, date: formattedDate);
      return directResult.match(
        (_) => const Right(<BiometricLog>[]),
        (list) => Right(list),
      );
    }

    final result = await _apiClient.post(
      '/student/biometric',
      session: session,
      body: {'date': formattedDate},
    );

    return result.fold(
      (_) => const Right(<BiometricLog>[]),
      (data) {
        if (data is! List<dynamic> || data.isEmpty) {
          return const Right(<BiometricLog>[]);
        }
        try {
          return Right(data.map((e) => BiometricLog.fromJson(e as Map<String, dynamic>)).toList());
        } catch (_) {
          return const Right(<BiometricLog>[]);
        }
      },
    );
  }

  @override
  Future<Either<Failure, List<PendingFee>>> getPendingFees({UserSession? session}) async {
    if (session != null && !session.isDemo) {
      final creds = await _readCredentials(session);
      try {
        final items = await _vtopService.fetchPendingPayments(
          username: creds.username,
          password: creds.password,
        );
        return Right(items);
      } catch (_) {}
    }

    if (_directScraper != null && session != null) {
      final directResult = await _directScraper.fetchPendingPayments(session: session);
      if (!session.isDemo) {
        return directResult.match(
          (_) => const Right(<PendingFee>[]),
          (list) => Right(list),
        );
      }
    }

    final result = await _apiClient.post(
      '/student/pending_payments',
      session: session,
    );

    return result.fold(
      (_) => const Right(<PendingFee>[]),
      (data) {
        if (data is! List<dynamic> || data.isEmpty) {
          return const Right(<PendingFee>[]);
        }
        try {
          return Right(data.map((e) => PendingFee.fromJson(e as Map<String, dynamic>)).toList());
        } catch (_) {
          return const Right(<PendingFee>[]);
        }
      },
    );
  }

  @override
  Future<Either<Failure, List<FeeReceipt>>> getFeeReceipts({UserSession? session}) async {
    if (session != null && !session.isDemo) {
      final creds = await _readCredentials(session);
      try {
        final items = await _vtopService.fetchPaymentReceipts(
          username: creds.username,
          password: creds.password,
        );
        return Right(items);
      } catch (_) {}
    }

    if (_directScraper != null && session != null) {
      final directResult = await _directScraper.fetchPaymentReceipts(session: session);
      if (!session.isDemo) {
        return directResult.match(
          (_) => const Right(<FeeReceipt>[]),
          (list) => Right(list),
        );
      }
    }

    final result = await _apiClient.post(
      '/student/payment_receipts',
      session: session,
    );

    return result.fold(
      (_) => const Right(<FeeReceipt>[]),
      (data) {
        if (data is! List<dynamic> || data.isEmpty) {
          return const Right(<FeeReceipt>[]);
        }
        try {
          return Right(data.map((e) => FeeReceipt.fromJson(e as Map<String, dynamic>)).toList());
        } catch (_) {
          return const Right(<FeeReceipt>[]);
        }
      },
    );
  }

  @override
  Future<Either<Failure, List<AssignmentItem>>> getDigitalAssignments({
    UserSession? session,
    String semSubId = 'CURRENT',
  }) async {
    if (session != null && !session.isDemo) {
      final creds = await _readCredentials(session);
      try {
        final items = await _vtopService.fetchDigitalAssignments(
          semSubId,
          username: creds.username,
          password: creds.password,
        );
        return Right(items);
      } catch (_) {}
    }

    if (_directScraper != null && session != null) {
      final directResult = await _directScraper.fetchDigitalAssignments(session: session, semesterId: semSubId);
      if (!session.isDemo) {
        return directResult.match(
          (_) => const Right(<AssignmentItem>[]),
          (list) => Right(list),
        );
      }
    }

    final result = await _apiClient.post(
      '/student/digital_assignments',
      session: session,
      body: {'sem_sub_id': semSubId},
    );

    return result.fold(
      (_) => const Right(<AssignmentItem>[]),
      (data) {
        if (data is! List<dynamic> || data.isEmpty) {
          return const Right(<AssignmentItem>[]);
        }
        try {
          final List<AssignmentItem> assignments = [];
          for (final group in data) {
            if (group is Map<String, dynamic>) {
              final code = (group['course_code'] as String?) ?? '';
              final title = (group['course_title'] as String?) ?? '';
              final details = group['details'] as List<dynamic>? ?? [];
              for (final d in details) {
                if (d is Map<String, dynamic>) {
                  assignments.add(AssignmentItem.fromJson(d, courseCode: code, courseTitle: title));
                }
              }
            }
          }
          return Right(assignments);
        } catch (e) {
          return const Right(<AssignmentItem>[]);
        }
      },
    );
  }

  @override
  Future<Either<Failure, List<FacultyMember>>> getFacultyList({
    UserSession? session,
    String query = '',
  }) async {
    if (_cachedFaculty == null || _cachedFaculty!.isEmpty) {
      try {
        final jsonStr = await rootBundle.loadString('assets/faculty_list.json');
        final decoded = json.decode(jsonStr);
        if (decoded is List<dynamic>) {
          _cachedFaculty = decoded.map((e) {
            final map = e as Map<String, dynamic>;
            final name = (map['faculty_name'] as String?) ?? '';
            final desig = (map['designation'] as String?) ?? '';
            final school = (map['school_or_centre'] as String?) ?? '';
            final empId = (map['emp_id'] as String?) ?? '';
            return FacultyMember(
              id: empId,
              name: name,
              designation: desig,
              school: school,
              cabin: (map['cabin'] as String?) ?? '',
              email: (map['email'] as String?) ?? '',
              openHours: (map['open_hours'] as String?) ?? '',
            );
          }).toList();
        }
      } catch (e) {
        debugPrint('Could not load assets/faculty_list.json: $e');
      }
    }

    final all = (_cachedFaculty != null && _cachedFaculty!.isNotEmpty)
        ? _cachedFaculty!
        : const <FacultyMember>[];

    if (query.trim().isEmpty) {
      return Right(all);
    }

    final q = query.trim().toLowerCase();
    final filtered = all.where((f) {
      return f.name.toLowerCase().contains(q) ||
          f.school.toLowerCase().contains(q) ||
          f.designation.toLowerCase().contains(q) ||
          f.cabin.toLowerCase().contains(q) ||
          f.id.toLowerCase().contains(q);
    }).toList();

    return Right(filtered);
  }

  @override
  Future<Either<Failure, FacultyMember>> getFacultyDetails(
    FacultyMember member, {
    UserSession? session,
  }) async {
    if (session == null || session.isDemo || member.id.isEmpty) {
      return Right(member);
    }
    final creds = await _readCredentials(session);
    try {
      final fetched = await _vtopService.fetchFacultyDetails(
        empId: member.id,
        name: member.name,
        designation: member.designation,
        school: member.school,
        username: creds.username,
        password: creds.password,
      );
      if (fetched != null) {
        final merged = FacultyMember(
          id: member.id,
          name: fetched.name.isNotEmpty ? fetched.name : member.name,
          designation: fetched.designation.isNotEmpty
              ? fetched.designation
              : member.designation,
          department: fetched.department.isNotEmpty
              ? fetched.department
              : member.department,
          school: fetched.school.isNotEmpty ? fetched.school : member.school,
          cabin: fetched.cabin.isNotEmpty ? fetched.cabin : member.cabin,
          email: fetched.email.isNotEmpty ? fetched.email : member.email,
          openHours: fetched.openHours.isNotEmpty
              ? fetched.openHours
              : member.openHours,
          officeHours: fetched.officeHours.isNotEmpty
              ? fetched.officeHours
              : member.officeHours,
        );
        if (_cachedFaculty != null) {
          _cachedFaculty = [
            for (final item in _cachedFaculty!)
              if (item.id == merged.id) merged else item,
          ];
        }
        return Right(merged);
      }
      return const Left(
        UnexpectedFailure('Faculty details not available on VTOP.'),
      );
    } catch (e) {
      return Left(UnexpectedFailure('Failed to fetch faculty details: $e'));
    }
  }

  @override
  Future<Either<Failure, MentorInfo?>> getMentorInfo({UserSession? session}) async {
    if (_directScraper != null && session != null) {
      final profileResult = await _directScraper.fetchProfile(session: session);
      final hasMentor = profileResult.fold(
        (_) => false,
        (profile) => profile.mentorDetails != null && profile.mentorDetails!.facultyName.isNotEmpty && profile.mentorDetails!.facultyName.toUpperCase() != 'N/A',
      );

      if (hasMentor || !session.isDemo) {
        return profileResult.fold(
          (failure) => const Right(null),
          (profile) {
            final m = profile.mentorDetails;
            if (m != null && m.facultyName.isNotEmpty && m.facultyName.toUpperCase() != 'N/A') {
              return Right(MentorInfo(
                id: m.facultyId,
                name: m.facultyName,
                designation: m.facultyDesignation,
                school: m.school.isNotEmpty ? m.school : m.facultyDepartment,
                cabin: m.cabin.isNotEmpty ? m.cabin : 'N/A',
                email: m.facultyEmail.isNotEmpty ? m.facultyEmail : 'N/A',
                phone: m.facultyMobileNumber.isNotEmpty
                    ? m.facultyMobileNumber
                    : (m.facultyIntercom.isNotEmpty ? m.facultyIntercom : 'N/A'),
              ));
            }
            return const Right(null);
          },
        );
      }
    }

    final result = await _apiClient.post(
      '/student/mentor',
      session: session,
    );

    return result.fold(
      (_) => const Right(null),
      (data) {
        if (data is Map<String, dynamic>) {
          return Right(MentorInfo.fromJson(data));
        }
        return const Right(null);
      },
    );
  }

  @override
  Future<Either<Failure, List<AcademicCalendarDay>>> getAcademicCalendar({
    UserSession? session,
  }) async {
    if (session != null && !session.isDemo) {
      final creds = await _readCredentials(session);
      try {
        final items = await _vtopService.fetchAcademicCalendar(
          'CURRENT',
          username: creds.username,
          password: creds.password,
        );
        return Right(items);
      } catch (_) {}
    }

    if (_directScraper != null && session != null) {
      final directResult = await _directScraper.fetchAcademicCalendar(session: session);
      if (!session.isDemo) {
        return directResult.match(
          (_) => const Right(<AcademicCalendarDay>[]),
          (list) => Right(list),
        );
      }
    }

    final result = await _apiClient.post(
      '/student/academic_calendar',
      session: session,
    );

    return result.fold(
      (_) => const Right(<AcademicCalendarDay>[]),
      (data) {
        if (data is List<dynamic> && data.isNotEmpty) {
          final list = data.map((e) => AcademicCalendarDay.fromJson(e as Map<String, dynamic>)).toList();
          return Right(list);
        }
        return const Right(<AcademicCalendarDay>[]);
      },
    );
  }

  @override
  Future<Either<Failure, bool>> submitGeneralOuting({
    required String place,
    required String purpose,
    required String fromDate,
    required String fromTime,
    required String toDate,
    required String toTime,
    UserSession? session,
  }) async {
    final result = await _apiClient.post(
      '/student/apply_general_outing',
      session: session,
      body: {
        'place': place,
        'purpose': purpose,
        'from_date': fromDate,
        'from_time': fromTime,
        'to_date': toDate,
        'to_time': toTime,
      },
    );

    return result.fold(
      (failure) => Left(failure),
      (_) => const Right(true),
    );
  }

  @override
  Future<Either<Failure, bool>> submitWeekendOuting({
    required String place,
    required String purpose,
    required String fromDate,
    required String toDate,
    required String contactPerson,
    required String contactPhone,
    UserSession? session,
  }) async {
    final result = await _apiClient.post(
      '/student/apply_weekend_outing',
      session: session,
      body: {
        'place': place,
        'purpose': purpose,
        'from_date': fromDate,
        'to_date': toDate,
        'contact_person': contactPerson,
        'contact_phone': contactPhone,
      },
    );

    return result.fold(
      (failure) => Left(failure),
      (_) => const Right(true),
    );
  }

  @override
  Future<Either<Failure, ({Uint8List bytes, String fileName})>> downloadOutpass({
    required OutingPass pass,
    UserSession? session,
  }) async {
    if (session == null) {
      return const Left(
        UnexpectedFailure('Please sign in to download outpass.'),
      );
    }
    final scraper = _directScraper ?? VtopDirectScraper();
    return scraper.downloadOutpass(session: session, pass: pass);
  }
}
