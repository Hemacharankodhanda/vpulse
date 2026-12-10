import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fpdart/fpdart.dart';
import '../../../core/errors/failure.dart';
import '../../../core/models/user_session.dart';
import '../../../core/network/vtop_direct_scraper.dart';
import '../../../core/providers/core_providers.dart';
import '../../../core/services/downloads/downloaded_item.dart';
import '../../../core/services/downloads/downloads_service.dart';
import '../../../core/services/downloads/pdf_document_builder.dart';
import '../../../core/services/vtop/vtop_service.dart';
import '../../auth/viewmodel/auth_viewmodel.dart';
import '../../auth/viewmodel/semester_viewmodel.dart';
import '../../dashboard/viewmodel/dashboard_viewmodel.dart';
import '../model/course_page_models.dart';

@immutable
class CoursePageState {
  final List<CoursePageCourse> courses;
  final bool isLoadingCourses;
  final bool isBatchDownloading;
  final int batchCompleted;
  final int batchTotal;
  final String? batchCurrentTitle;
  final String? activeDownloadId;
  final String? errorMessage;

  const CoursePageState({
    this.courses = const [],
    this.isLoadingCourses = false,
    this.isBatchDownloading = false,
    this.batchCompleted = 0,
    this.batchTotal = 0,
    this.batchCurrentTitle,
    this.activeDownloadId,
    this.errorMessage,
  });

  CoursePageState copyWith({
    List<CoursePageCourse>? courses,
    bool? isLoadingCourses,
    bool? isBatchDownloading,
    int? batchCompleted,
    int? batchTotal,
    String? batchCurrentTitle,
    bool clearBatchTitle = false,
    String? activeDownloadId,
    bool clearActiveDownloadId = false,
    String? errorMessage,
    bool clearError = false,
  }) {
    return CoursePageState(
      courses: courses ?? this.courses,
      isLoadingCourses: isLoadingCourses ?? this.isLoadingCourses,
      isBatchDownloading: isBatchDownloading ?? this.isBatchDownloading,
      batchCompleted: batchCompleted ?? this.batchCompleted,
      batchTotal: batchTotal ?? this.batchTotal,
      batchCurrentTitle: clearBatchTitle
          ? null
          : (batchCurrentTitle ?? this.batchCurrentTitle),
      activeDownloadId: clearActiveDownloadId
          ? null
          : (activeDownloadId ?? this.activeDownloadId),
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

final coursePageViewModelProvider =
    NotifierProvider<CoursePageViewModel, CoursePageState>(
  CoursePageViewModel.new,
);

class CoursePageViewModel extends Notifier<CoursePageState> {
  final VtopDirectScraper _scraper = VtopDirectScraper();

  @override
  CoursePageState build() {
    ref.watch(selectedSemesterProvider);
    final initialCourses = _coursesFromDashboard();
    final session = _currentSession();
    final needsRemote = session != null && !session.isDemo;
    if (needsRemote) {
      Future.microtask(loadCourses);
    }
    return CoursePageState(
      courses: initialCourses,
      isLoadingCourses: needsRemote && initialCourses.isEmpty,
    );
  }

  String _normalizedKind(String courseType) {
    final lower = courseType.trim().toLowerCase();
    if (lower.isEmpty) return '';
    if (lower.contains('lab') || lower == 'ela' || lower == 'lo') {
      return 'Lab';
    }
    if (lower.contains('project') || lower == 'pjt') {
      return 'Project';
    }
    return 'Theory';
  }

  String _courseKey(String courseCode, String courseType) {
    final code = courseCode.trim().toUpperCase();
    final kind = _normalizedKind(courseType);
    return kind.isEmpty ? code : '${code}_$kind';
  }

  List<CoursePageCourse> _coursesFromDashboard() {
    final dashboard = switch (ref.read(dashboardViewModelProvider)) {
      AsyncData(:final value) => value,
      _ => null,
    };
    final Map<String, CoursePageCourse> merged = {};
    if (dashboard != null) {
      for (final a in dashboard.attendance) {
        if (a.courseCode.isEmpty) continue;
        final key = _courseKey(a.courseCode, a.courseType);
        merged[key] = CoursePageCourse(
          courseCode: a.courseCode,
          courseTitle: a.courseName,
          courseType: a.courseType,
          classId: a.classNumber,
        );
      }
      for (final m in dashboard.marks) {
        if (m.courseCode.isEmpty) continue;
        final key = _courseKey(m.courseCode, m.courseType);
        merged.putIfAbsent(
          key,
          () => CoursePageCourse(
            courseCode: m.courseCode,
            courseTitle: m.courseTitle,
            courseType: m.courseType,
            faculty: m.faculty,
            slot: m.slot,
          ),
        );
      }
    }
    return merged.values.toList();
  }

  UserSession? _currentSession() {
    final authState = switch (ref.read(authViewModelProvider)) {
      AsyncData(:final value) => value,
      _ => null,
    };
    return authState is AuthAuthenticated ? authState.session : null;
  }

  UserSession _withActiveVtopSession(UserSession session) {
    final vtop = VtopClientService.instance;
    final cookie = vtop.activeCookieHeader;
    final csrf = vtop.activeCsrfToken;
    if (vtop.isAuthenticated &&
        cookie != null &&
        cookie.isNotEmpty &&
        csrf != null &&
        csrf.isNotEmpty) {
      return UserSession(
        registrationNumber: session.registrationNumber,
        cookie: cookie,
        csrfToken: csrf,
        userAgent: session.userAgent,
      );
    }
    return session;
  }

  Future<(String, String?)> _readSavedCredentials(UserSession session) async {
    try {
      final storage = ref.read(secureStorageProvider);
      final savedUser = await storage.read(key: 'vtop_saved_username');
      final savedPass = await storage.read(key: 'vtop_saved_password');
      return (
        (savedUser != null && savedUser.isNotEmpty)
            ? savedUser
            : session.registrationNumber,
        savedPass,
      );
    } catch (_) {
      return (session.registrationNumber, null);
    }
  }

  Future<Either<Failure, T>> _runWithSessionRecovery<T>(
    UserSession session,
    Future<Either<Failure, T>> Function(UserSession activeSession) action,
  ) async {
    final vtop = VtopClientService.instance;
    final (savedUser, savedPass) = await _readSavedCredentials(session);

    if (savedPass != null &&
        savedPass.isNotEmpty &&
        (!vtop.isAuthenticated || vtop.isSessionExpired())) {
      try {
        await vtop.getClient(username: savedUser, password: savedPass);
      } catch (e) {
        return Left(AuthenticationFailure('Session refresh failed: $e'));
      }
    }

    var res = await action(_withActiveVtopSession(session));
    final isExpired = res.fold(
      (failure) => failure is AuthenticationFailure,
      (_) => false,
    );

    if (isExpired && savedPass != null && savedPass.isNotEmpty) {
      try {
        await vtop.refreshSession(username: savedUser, password: savedPass);
        res = await action(_withActiveVtopSession(session));
      } catch (e) {
        return Left(AuthenticationFailure('Session refresh failed: $e'));
      }
    }

    return res;
  }

  Future<Either<Failure, T>> _runVtopCourseOp<T>({
    required UserSession session,
    required Future<T> Function(
      VtopClientService service,
      String username,
      String? password,
    ) clientOp,
    required Future<Either<Failure, T>> Function(UserSession activeSession)
        scraperFallback,
  }) async {
    final vtop = VtopClientService.instance;
    final (savedUser, savedPass) = await _readSavedCredentials(session);

    if ((savedPass != null && savedPass.isNotEmpty) || vtop.isAuthenticated) {
      try {
        final data = await clientOp(vtop, savedUser, savedPass);
        return Right(data);
      } catch (e) {
        if (savedPass != null && savedPass.isNotEmpty) {
          return Left(UnexpectedFailure(e.toString()));
        }
      }
    }

    return _runWithSessionRecovery(session, scraperFallback);
  }

  Future<void> loadCourses() async {
    state = state.copyWith(isLoadingCourses: true, clearError: true);

    final semester = ref.read(selectedSemesterProvider);
    final session = _currentSession();
    final Map<String, CoursePageCourse> merged = {
      for (final c in _coursesFromDashboard())
        _courseKey(c.courseCode, c.courseType): c,
    };

    String? loadError;
    if (session != null && !session.isDemo && semester != null) {
      final res = await _runVtopCourseOp<List<CoursePageCourse>>(
        session: session,
        clientOp: (vtop, user, pass) => vtop.fetchCoursePageCourses(
          semester.id,
          username: user,
          password: pass,
        ),
        scraperFallback: (active) => _scraper.fetchCoursePageCourses(
          session: active,
          semesterSubId: semester.id,
        ),
      );
      res.fold(
        (f) => loadError = f.message,
        (remoteCourses) {
          for (final rc in remoteCourses) {
            final exactKey = _courseKey(rc.courseCode, rc.courseType);
            final codeOnlyKey = rc.courseCode.trim().toUpperCase();
            final existing = merged[exactKey] ?? merged[codeOnlyKey];
            if (existing != null) {
              merged.remove(codeOnlyKey);
              merged[exactKey] = existing.copyWith(
                classId: rc.classId.isNotEmpty ? rc.classId : existing.classId,
                courseType: rc.courseType.isNotEmpty
                    ? rc.courseType
                    : existing.courseType,
              );
            } else {
              merged[exactKey] = rc;
            }
          }
        },
      );
    }

    state = state.copyWith(
      courses: merged.values.toList(),
      isLoadingCourses: false,
      errorMessage: merged.isEmpty ? loadError : null,
    );
  }

  int _findCourseIndex(
    String courseCode, {
    String? courseType,
    String? classId,
  }) {
    if (classId != null && classId.isNotEmpty) {
      final byClass = state.courses.indexWhere(
        (c) => c.courseCode == courseCode && c.classId == classId,
      );
      if (byClass != -1) return byClass;
    }
    if (courseType != null && courseType.isNotEmpty) {
      final byType = state.courses.indexWhere(
        (c) => c.courseCode == courseCode && c.courseType == courseType,
      );
      if (byType != -1) return byType;
    }
    return state.courses.indexWhere((c) => c.courseCode == courseCode);
  }

  Future<List<CourseTeacherSlot>> loadTeachersForCourse(
    String courseCode, {
    String? courseType,
    String? classId,
  }) async {
    final idx = _findCourseIndex(
      courseCode,
      courseType: courseType,
      classId: classId,
    );
    if (idx == -1) return const [];

    final course = state.courses[idx];
    if (course.teachersLoaded) return course.teachers;

    _updateCourse(idx, course.copyWith(isLoadingTeachers: true));

    final semester = ref.read(selectedSemesterProvider);
    final session = _currentSession();

    List<CourseTeacherSlot> teachers = const [];
    bool succeeded = true;
    String? errorMsg;

    if (session != null && !session.isDemo && semester != null) {
      var effectiveClassId = course.classId;
      if (effectiveClassId.isEmpty) {
        await loadCourses();
        final refreshedIdx = _findCourseIndex(
          courseCode,
          courseType: courseType ?? course.courseType,
        );
        if (refreshedIdx != -1) {
          effectiveClassId = state.courses[refreshedIdx].classId;
        }
      }
      final targetClassId =
          effectiveClassId.isNotEmpty ? effectiveClassId : course.courseCode;

      final res = await _runVtopCourseOp<List<CourseTeacherSlot>>(
        session: session,
        clientOp: (vtop, user, pass) => vtop.fetchCoursePageTeachers(
          semesterSubId: semester.id,
          classId: targetClassId,
          username: user,
          password: pass,
        ),
        scraperFallback: (active) => _scraper.fetchCourseTeachers(
          session: active,
          semesterSubId: semester.id,
          courseCode: course.courseCode,
          classId: targetClassId,
        ),
      );
      res.fold(
        (f) {
          succeeded = false;
          errorMsg = f.message;
        },
        (list) => teachers = list,
      );
    }

    if (session == null || session.isDemo) {
      teachers = _demoTeachersFor(course);
    }

    final latestIdx = _findCourseIndex(
      courseCode,
      courseType: courseType ?? course.courseType,
      classId: classId ?? course.classId,
    );
    if (latestIdx != -1) {
      _updateCourse(
        latestIdx,
        state.courses[latestIdx].copyWith(
          teachers: teachers,
          teachersLoaded: succeeded,
          isLoadingTeachers: false,
        ),
      );
    }
    if (errorMsg != null) {
      state = state.copyWith(errorMessage: errorMsg);
    }
    return teachers;
  }

  Future<void> selectTeacherForCourse(
    String courseCode,
    CourseTeacherSlot teacher, {
    String? courseType,
    String? classId,
  }) async {
    final idx = _findCourseIndex(
      courseCode,
      courseType: courseType,
      classId: classId,
    );
    if (idx == -1) return;

    _updateCourse(
      idx,
      state.courses[idx].copyWith(
        selectedTeacher: teacher,
        materials: const [],
        materialsLoaded: false,
      ),
    );
    await loadMaterialsForCourse(
      courseCode,
      teacher: teacher,
      courseType: courseType ?? state.courses[idx].courseType,
      classId: classId ?? state.courses[idx].classId,
    );
  }

  Future<List<CourseMaterialItem>> loadMaterialsForCourse(
    String courseCode, {
    CourseTeacherSlot? teacher,
    String? courseType,
    String? classId,
  }) async {
    final idx = _findCourseIndex(
      courseCode,
      courseType: courseType,
      classId: classId,
    );
    if (idx == -1) return const [];

    final course = state.courses[idx];
    final effectiveTeacher =
        teacher ?? course.selectedTeacher ?? course.teachers.firstOrNull;
    if (course.materialsLoaded &&
        (teacher == null || course.selectedTeacher == teacher)) {
      return course.materials;
    }

    _updateCourse(
      idx,
      course.copyWith(
        selectedTeacher: effectiveTeacher,
        isLoading: true,
      ),
    );

    final semester = ref.read(selectedSemesterProvider);
    final session = _currentSession();

    List<CourseMaterialItem> items = const [];
    bool succeeded = true;
    String? errorMsg;

    if (session != null && !session.isDemo && semester != null) {
      final targetClassId = effectiveTeacher?.classId ?? course.classId;
      final targetErpId = effectiveTeacher?.erpId ?? course.erpId;
      final res = await _runVtopCourseOp<List<CourseMaterialItem>>(
        session: session,
        clientOp: (vtop, user, pass) => vtop.fetchCoursePageMaterials(
          semesterSubId: semester.id,
          courseCode: course.courseCode,
          courseTitle: course.courseTitle,
          classId: targetClassId,
          erpId: targetErpId,
          username: user,
          password: pass,
        ),
        scraperFallback: (active) => _scraper.fetchCourseMaterials(
          session: active,
          semesterSubId: semester.id,
          courseCode: course.courseCode,
          courseTitle: course.courseTitle,
          classId: targetClassId,
          erpId: targetErpId,
        ),
      );
      res.fold(
        (f) {
          succeeded = false;
          errorMsg = f.message;
        },
        (list) => items = list,
      );
    }

    if (session == null || session.isDemo) {
      items = _demoMaterialsFor(course, teacher: effectiveTeacher);
    }

    final latestIdx = _findCourseIndex(
      courseCode,
      courseType: courseType ?? course.courseType,
      classId: classId ?? course.classId,
    );
    if (latestIdx != -1) {
      _updateCourse(
        latestIdx,
        state.courses[latestIdx].copyWith(
          selectedTeacher: effectiveTeacher,
          materials: items,
          materialsLoaded: succeeded,
          isLoading: false,
        ),
      );
    }
    if (errorMsg != null) {
      state = state.copyWith(errorMessage: errorMsg);
    }
    return items;
  }

  Future<({DownloadedItem? item, String? error})> downloadMaterial(
    CourseMaterialItem material,
  ) async {
    state = state.copyWith(activeDownloadId: material.id, clearError: true);
    final session = _currentSession();

    try {
      Uint8List bytes;
      String fileName = material.fileName;

      if (session != null &&
          !session.isDemo &&
          material.downloadUrl.isNotEmpty) {
        final res =
            await _runVtopCourseOp<({Uint8List bytes, String fileName})>(
          session: session,
          clientOp: (vtop, user, pass) => vtop.downloadCoursePageFile(
            pathOrUrl: material.downloadUrl,
            defaultFileName: material.fileName,
            username: user,
            password: pass,
          ),
          scraperFallback: (active) => _scraper.downloadCourseMaterial(
            session: active,
            pathOrUrl: material.downloadUrl,
            defaultFileName: material.fileName,
          ),
        );
        final failureOrData = res.fold(
          (f) => f,
          (data) {
            bytes = data.bytes;
            fileName = data.fileName;
            return null;
          },
        );

        if (failureOrData != null) {
          state = state.copyWith(clearActiveDownloadId: true);
          return (item: null, error: failureOrData.message);
        }
        bytes = res.getOrElse((_) => throw StateError('Unreachable')).bytes;
      } else {
        bytes = PdfDocumentBuilder.buildDocument(
          title: '${material.courseCode}: ${material.title}',
          lines: [
            'Course: ${material.courseTitle}',
            'Topic: ${material.topic}',
            if (material.date.isNotEmpty) 'Date: ${material.date}',
            'Downloaded from VIT-AP Pulse Course Page',
          ],
        );
      }

      final courseLabel = material.courseTitle.isNotEmpty
          ? '${material.courseCode} · ${material.courseTitle}'
          : material.courseCode;
      final saved = await ref.read(downloadsProvider.notifier).saveBytes(
            id: material.id,
            title: material.title,
            subtitle: '${material.courseCode} · ${material.topic}',
            courseName: courseLabel,
            fileName: fileName,
            category: DownloadCategory.materials,
            bytes: bytes,
          );
      state = state.copyWith(clearActiveDownloadId: true);
      return (item: saved, error: null);
    } catch (e) {
      state = state.copyWith(clearActiveDownloadId: true);
      return (item: null, error: 'Failed to download ${material.title}: $e');
    }
  }

  Future<int> downloadAllForCourse(
    String courseCode, {
    String? courseType,
    String? classId,
  }) async {
    final materials = await loadMaterialsForCourse(
      courseCode,
      courseType: courseType,
      classId: classId,
    );
    if (materials.isEmpty) return 0;

    state = state.copyWith(
      isBatchDownloading: true,
      batchCompleted: 0,
      batchTotal: materials.length,
      batchCurrentTitle: materials.first.title,
    );

    int successCount = 0;
    for (int i = 0; i < materials.length; i++) {
      final m = materials[i];
      state = state.copyWith(
        batchCompleted: i,
        batchCurrentTitle: m.title,
      );
      final res = await downloadMaterial(m);
      if (res.item != null) successCount++;
    }

    state = state.copyWith(
      isBatchDownloading: false,
      batchCompleted: materials.length,
      clearBatchTitle: true,
    );
    return successCount;
  }

  /// Fetches materials for all courses in the selected semester and downloads
  /// every material sequentially with live progress updates.
  Future<int> downloadAllForSemester() async {
    if (state.courses.isEmpty) {
      await loadCourses();
    }
    final allCourses = List<CoursePageCourse>.from(state.courses);
    if (allCourses.isEmpty) return 0;

    state = state.copyWith(
      isBatchDownloading: true,
      batchCompleted: 0,
      batchTotal: allCourses.length,
      batchCurrentTitle: 'Scanning semester courses...',
    );

    final allMaterials = <CourseMaterialItem>[];
    for (int i = 0; i < allCourses.length; i++) {
      state = state.copyWith(
        batchCurrentTitle: 'Loading ${allCourses[i].courseCode}...',
      );
      final teachers = await loadTeachersForCourse(
        allCourses[i].courseCode,
        courseType: allCourses[i].courseType,
        classId: allCourses[i].classId,
      );
      final chosenTeacher =
          allCourses[i].selectedTeacher ?? teachers.firstOrNull;
      final mats = await loadMaterialsForCourse(
        allCourses[i].courseCode,
        teacher: chosenTeacher,
        courseType: allCourses[i].courseType,
        classId: allCourses[i].classId,
      );
      allMaterials.addAll(mats);
    }

    if (allMaterials.isEmpty) {
      state = state.copyWith(
        isBatchDownloading: false,
        batchCompleted: 0,
        batchTotal: 0,
        clearBatchTitle: true,
      );
      return 0;
    }

    state = state.copyWith(
      batchCompleted: 0,
      batchTotal: allMaterials.length,
    );

    int successCount = 0;
    for (int i = 0; i < allMaterials.length; i++) {
      final m = allMaterials[i];
      state = state.copyWith(
        batchCompleted: i,
        batchCurrentTitle: '${m.courseCode} · ${m.title}',
      );
      final res = await downloadMaterial(m);
      if (res.item != null) successCount++;
    }

    state = state.copyWith(
      isBatchDownloading: false,
      batchCompleted: allMaterials.length,
      clearBatchTitle: true,
    );
    return successCount;
  }

  void _updateCourse(int idx, CoursePageCourse updated) {
    final next = List<CoursePageCourse>.from(state.courses);
    next[idx] = updated;
    state = state.copyWith(courses: next);
  }

  List<CourseTeacherSlot> _demoTeachersFor(CoursePageCourse course) {
    final primaryFaculty =
        course.faculty.isNotEmpty ? course.faculty : 'Dr. Arvind Kumar';
    final primarySlot = course.slot.isNotEmpty ? course.slot : 'A1+TA1';
    return [
      CourseTeacherSlot(
        classId: '${course.courseCode}_T1',
        erpId: 'FAC101',
        facultyName: primaryFaculty,
        slot: primarySlot,
        courseType: course.courseType,
      ),
      CourseTeacherSlot(
        classId: '${course.courseCode}_T2',
        erpId: 'FAC102',
        facultyName: 'Dr. Priya Nair',
        slot: 'B1+TB1',
        courseType: course.courseType,
      ),
    ];
  }

  List<CourseMaterialItem> _demoMaterialsFor(
    CoursePageCourse course, {
    CourseTeacherSlot? teacher,
  }) {
    final teacherSuffix =
        teacher != null ? ' (${teacher.facultyName})' : '';
    final idTag = teacher?.erpId ?? 'default';
    return [
      CourseMaterialItem(
        id: '${course.courseCode}_${idTag}_syllabus',
        courseCode: course.courseCode,
        courseTitle: course.courseTitle,
        title: 'Course Syllabus & Outcomes',
        topic: 'Syllabus$teacherSuffix',
        date: '01-Aug-2026',
        downloadUrl: '',
        fileName: '${course.courseCode}_Syllabus.pdf',
      ),
      CourseMaterialItem(
        id: '${course.courseCode}_${idTag}_mod1',
        courseCode: course.courseCode,
        courseTitle: course.courseTitle,
        title: 'Module 1 - Lecture Notes',
        topic: 'Core Foundations$teacherSuffix',
        date: '14-Aug-2026',
        downloadUrl: '',
        fileName: '${course.courseCode}_Module_1.pdf',
      ),
      CourseMaterialItem(
        id: '${course.courseCode}_${idTag}_mod2',
        courseCode: course.courseCode,
        courseTitle: course.courseTitle,
        title: 'Module 2 - Reference Slides',
        topic: 'Applied Concepts$teacherSuffix',
        date: '02-Sep-2026',
        downloadUrl: '',
        fileName: '${course.courseCode}_Module_2.pdf',
      ),
    ];
  }
}
