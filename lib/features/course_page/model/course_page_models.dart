import 'package:flutter/foundation.dart';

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
    this.materials = const [],
    this.materialsLoaded = false,
    this.isLoading = false,
  });

  CoursePageCourse copyWith({
    String? faculty,
    String? slot,
    String? classId,
    String? erpId,
    List<CourseMaterialItem>? materials,
    bool? materialsLoaded,
    bool? isLoading,
  }) {
    return CoursePageCourse(
      courseCode: courseCode,
      courseTitle: courseTitle,
      courseType: courseType,
      faculty: faculty ?? this.faculty,
      slot: slot ?? this.slot,
      classId: classId ?? this.classId,
      erpId: erpId ?? this.erpId,
      materials: materials ?? this.materials,
      materialsLoaded: materialsLoaded ?? this.materialsLoaded,
      isLoading: isLoading ?? this.isLoading,
    );
  }
}
