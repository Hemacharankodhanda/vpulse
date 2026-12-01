import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../timetable/model/timetable_class.dart';
import 'dashboard_viewmodel.dart';

enum SearchResultKind { course, faculty, venue, assignment }

class SpotlightResult {
  final String title;
  final String subtitle;
  final String badge;
  final IconData icon;
  final SearchResultKind kind;
  final VoidCallback? onSelected;

  const SpotlightResult({
    required this.title,
    required this.subtitle,
    required this.badge,
    required this.icon,
    required this.kind,
    this.onSelected,
  });
}

final spotlightSearchProvider =
    Provider.family<List<SpotlightResult>, String>((ref, query) {
  if (query.trim().isEmpty) return const [];

  final dashboardState = ref.watch(dashboardViewModelProvider);
  final dashboard = switch (dashboardState) {
    AsyncData(:final value) => value,
    _ => null,
  };
  if (dashboard == null) return const [];

  final q = query.toLowerCase().trim();
  final List<SpotlightResult> results = [];

  // 1. Search in Attendance / Courses
  for (final a in dashboard.attendance) {
    if (a.courseCode.toLowerCase().contains(q) ||
        a.courseName.toLowerCase().contains(q) ||
        a.faculty.toLowerCase().contains(q) ||
        a.courseSlot.toLowerCase().contains(q)) {
      results.add(SpotlightResult(
        title: '${a.courseCode} — ${a.courseName}',
        subtitle: '${a.faculty} • Slot ${a.courseSlot} • ${a.attendancePercentage.toStringAsFixed(1)}% Attended',
        badge: a.attendancePercentage >= 75 ? 'Safe' : 'Debar Risk',
        icon: Icons.school_outlined,
        kind: SearchResultKind.course,
      ));
    }
  }

  // 2. Search in Timetable Venues / Slots
  dashboard.timetable.forEach((String day, List<TimetableClass> classes) {
    for (final c in classes) {
      if (c.venue.toLowerCase().contains(q) ||
          c.courseName.toLowerCase().contains(q) ||
          c.faculty.toLowerCase().contains(q)) {
        results.add(SpotlightResult(
          title: '${c.courseName} (${c.slot})',
          subtitle: '$day ${c.startTime}-${c.endTime} @ ${c.venue} (${c.faculty})',
          badge: c.venue,
          icon: Icons.room_outlined,
          kind: SearchResultKind.venue,
        ));
      }
    }
  });

  // Deduplicate by title
  final seen = <String>{};
  return results.where((r) => seen.add('${r.kind}-${r.title}')).take(10).toList();
});
