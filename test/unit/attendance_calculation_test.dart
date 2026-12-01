import 'package:flutter_test/flutter_test.dart';
import 'package:vitap_pulse/features/attendance/model/attendance_item.dart';

void main() {
  group('AttendanceItem Calculations & 120 FPS Bunk Simulator', () {
    test('Calculates safe margin to bunk correctly when above 75%', () {
      // 28 attended out of 30 total = 93.3%
      // At 75%: 28 / 0.75 = 37.33 total classes max
      // Bunkable = floor(37.33 - 30) = 7 classes!
      const item = AttendanceItem(
        classNumber: '1',
        courseCode: 'CSE3011',
        courseName: 'Design and Analysis of Algorithms',
        courseType: 'Theory',
        courseTypeCode: 'TH',
        courseSlot: 'A1',
        faculty: 'Dr. Sample',
        attendedClasses: 28,
        totalClasses: 30,
        attendancePercentage: 93.3,
        debarStatus: 'Not Debarred',
        courseId: 'CSE3011-A1',
      );

      expect(item.marginToBunk(target: 75.0), 7);
      expect(item.classesNeededToReach(target: 75.0), 0);
    });

    test('Calculates classes needed to reach 75% when in debar zone', () {
      // 18 attended out of 26 total = 69.2%
      // Target 75%: (0.75 * 26 - 18) / (1 - 0.75) = (19.5 - 18) / 0.25 = 1.5 / 0.25 = 6 classes
      const item = AttendanceItem(
        classNumber: '2',
        courseCode: 'CSE3013',
        courseName: 'Machine Learning',
        courseType: 'Theory',
        courseTypeCode: 'TH',
        courseSlot: 'C1',
        faculty: 'Dr. ML',
        attendedClasses: 18,
        totalClasses: 26,
        attendancePercentage: 69.2,
        debarStatus: 'Debarred',
        courseId: 'CSE3013-C1',
      );

      expect(item.marginToBunk(target: 75.0), 0);
      expect(item.classesNeededToReach(target: 75.0), 6);
    });

    test('Simulates projected percentage with added misses or attends', () {
      const item = AttendanceItem(
        classNumber: '3',
        courseCode: 'CSE3012',
        courseName: 'Computer Networks',
        courseType: 'Theory',
        courseTypeCode: 'TH',
        courseSlot: 'B1',
        faculty: 'Dr. CN',
        attendedClasses: 20,
        totalClasses: 25,
        attendancePercentage: 80.0,
        debarStatus: 'Not Debarred',
        courseId: 'CSE3012-B1',
      );

      // Miss 3 classes: 20 / 28 = 71.42%
      final projectedMiss = item.projectPercentage(additionalMissed: 3);
      expect(projectedMiss, closeTo(71.42, 0.05));

      // Attend 5 classes: 25 / 30 = 83.33%
      final projectedAttend = item.projectPercentage(additionalAttended: 5);
      expect(projectedAttend, closeTo(83.33, 0.05));
    });

    test('Accurately distinguishes Lab and Theory across all VTOP course type variants', () {
      const theoryItem1 = AttendanceItem(
        classNumber: '101',
        courseCode: 'CSE1012',
        courseName: 'Python Programming',
        courseType: 'Embedded Theory',
        courseTypeCode: 'ETH',
        courseSlot: 'A1+TA1',
        faculty: 'Prof. A',
        attendedClasses: 10,
        totalClasses: 10,
        attendancePercentage: 100.0,
        debarStatus: 'Not Debarred',
        courseId: 'CSE1012-ETH',
      );
      expect(theoryItem1.isTheory, isTrue);
      expect(theoryItem1.isLab, isFalse);

      const labItem1 = AttendanceItem(
        classNumber: '102',
        courseCode: 'CSE1012',
        courseName: 'Python Programming Lab',
        courseType: 'Embedded Lab',
        courseTypeCode: 'ELA',
        courseSlot: 'L1+L2',
        faculty: 'Prof. A',
        attendedClasses: 8,
        totalClasses: 10,
        attendancePercentage: 80.0,
        debarStatus: 'Not Debarred',
        courseId: 'CSE1012-ELA',
      );
      expect(labItem1.isLab, isTrue);
      expect(labItem1.isTheory, isFalse);

      const labOnlyItem = AttendanceItem(
        classNumber: '103',
        courseCode: 'PHY1001L',
        courseName: 'Physics Lab',
        courseType: 'Lab Only',
        courseTypeCode: 'LO',
        courseSlot: 'L31+L32',
        faculty: 'Prof. B',
        attendedClasses: 12,
        totalClasses: 12,
        attendancePercentage: 100.0,
        debarStatus: 'Not Debarred',
        courseId: 'PHY1001L-LO',
      );
      expect(labOnlyItem.isLab, isTrue);
      expect(labOnlyItem.isTheory, isFalse);

      const theoryOnlyItem = AttendanceItem(
        classNumber: '104',
        courseCode: 'MAT1011',
        courseName: 'Calculus',
        courseType: 'Theory Only',
        courseTypeCode: 'TH',
        courseSlot: 'B2+TB2',
        faculty: 'Prof. C',
        attendedClasses: 20,
        totalClasses: 22,
        attendancePercentage: 90.9,
        debarStatus: 'Not Debarred',
        courseId: 'MAT1011-TH',
      );
      expect(theoryOnlyItem.isTheory, isTrue);
      expect(theoryOnlyItem.isLab, isFalse);
    });
  });
}
