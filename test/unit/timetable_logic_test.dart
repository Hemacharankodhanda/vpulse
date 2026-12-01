import 'package:flutter_test/flutter_test.dart';
import 'package:vitap_pulse/features/timetable/model/timetable_class.dart';

void main() {
  group('TimetableClass Time Tracking Logic', () {
    const lecture = TimetableClass(
      day: 'Monday',
      startTime: '09:00',
      endTime: '09:50',
      courseName: 'Design and Analysis of Algorithms',
      slot: 'A1',
      venue: 'AB1-201',
      faculty: 'Dr. Sample Faculty',
      courseCode: 'CSE3011',
      courseType: 'Theory',
    );

    test('Calculates duration in minutes accurately', () {
      expect(lecture.startMinutes, 9 * 60);
      expect(lecture.endMinutes, 9 * 60 + 50);
      expect(lecture.durationMinutes, 50);
      expect(lecture.isLab, isFalse);
    });

    test('Identifies ongoing state correctly', () {
      // 09:25 Monday should be ongoing
      final testTime = DateTime(2026, 11, 16, 9, 25);
      expect(lecture.isOngoingAt(testTime, 'Monday'), isTrue);
      expect(lecture.isOngoingAt(testTime, 'Tuesday'), isFalse);

      // 08:55 Monday should be upcoming
      final earlyTime = DateTime(2026, 11, 16, 8, 55);
      expect(lecture.isOngoingAt(earlyTime, 'Monday'), isFalse);
      expect(lecture.isUpcomingAt(earlyTime, 'Monday'), isTrue);

      // 10:00 Monday should be past
      final lateTime = DateTime(2026, 11, 16, 10, 0);
      expect(lecture.isOngoingAt(lateTime, 'Monday'), isFalse);
      expect(lecture.isUpcomingAt(lateTime, 'Monday'), isFalse);
    });

    test('Calculates progress ratio within active window', () {
      // At 09:25 out of 09:00-09:50 -> 25 / 50 = 0.5 (50%)
      final halfTime = DateTime(2026, 11, 16, 9, 25);
      expect(lecture.progress(halfTime), closeTo(0.5, 0.01));
    });
  });
}
