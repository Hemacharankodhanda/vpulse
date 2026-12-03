import 'package:flutter/foundation.dart';

@immutable
class CourseTeacherSlot {
  final String classId;
  final String erpId;
  final String facultyName;
  final String slot;
  final String courseType;

  const CourseTeacherSlot({
    required this.classId,
    this.erpId = '',
    required this.facultyName,
    this.slot = '',
    this.courseType = '',
  });
}

@immutable
class CourseMaterialItem {
  final String id;
  final String courseCode;
  final String courseTitle;
  final String title;
  final String topic;
  final String date;
  final String downloadUrl;
  final String fileName;

  const CourseMaterialItem({
    required this.id,
    required this.courseCode,
    required this.courseTitle,
    required this.title,
    required this.topic,
    required this.date,
    required this.downloadUrl,
    required this.fileName,
  });
}

@immutable
class CoursePageCourse {
  final String courseCode;
  final String courseTitle;
  final String courseType;
  final String faculty;
  final String slot;
  final String classId;
  final String erpId;
  final List<CourseTeacherSlot> teachers;
  final bool teachersLoaded;
  final bool isLoadingTeachers;
  final CourseTeacherSlot? selectedTeacher;
  final List<CourseMaterialItem> materials;
  final bool materialsLoaded;
  final bool isLoading;

  const CoursePageCourse({
    required this.courseCode,
    required this.courseTitle,
    this.courseType = 'Theory',
    this.faculty = '',
    this.slot = '',
    this.classId = '',
    this.erpId = '',
    this.teachers = const [],
    this.teachersLoaded = false,
    this.isLoadingTeachers = false,
    this.selectedTeacher,
    this.materials = const [],
    this.materialsLoaded = false,
    this.isLoading = false,
  });

  String get uniqueKey => '${courseCode}_${courseType}_$classId';

  CoursePageCourse copyWith({
    String? courseType,
    String? faculty,
    String? slot,
    String? classId,
    String? erpId,
    List<CourseTeacherSlot>? teachers,
    bool? teachersLoaded,
    bool? isLoadingTeachers,
    CourseTeacherSlot? selectedTeacher,
    bool clearSelectedTeacher = false,
    List<CourseMaterialItem>? materials,
    bool? materialsLoaded,
    bool? isLoading,
  }) {
    return CoursePageCourse(
      courseCode: courseCode,
      courseTitle: courseTitle,
      courseType: courseType ?? this.courseType,
      faculty: faculty ?? this.faculty,
      slot: slot ?? this.slot,
      classId: classId ?? this.classId,
      erpId: erpId ?? this.erpId,
      teachers: teachers ?? this.teachers,
      teachersLoaded: teachersLoaded ?? this.teachersLoaded,
      isLoadingTeachers: isLoadingTeachers ?? this.isLoadingTeachers,
      selectedTeacher: clearSelectedTeacher
          ? null
          : (selectedTeacher ?? this.selectedTeacher),
      materials: materials ?? this.materials,
      materialsLoaded: materialsLoaded ?? this.materialsLoaded,
      isLoading: isLoading ?? this.isLoading,
    );
  }
}
