import 'package:flutter_test/flutter_test.dart';
import 'package:vitap_pulse/core/network/vtop_direct_scraper.dart';
import 'package:vitap_pulse/core/services/vtop/vtop_client.dart';

void main() {
  group('VtopClient Timetable Parser (Parity with vitap_student_app)', () {
    const timetableHtml = '''
<!DOCTYPE html><html><body><table>
  <tbody>
    <tr><td>2</td><td>General (Semester)</td><td>CSE4007 - Digital Image Processing ( Embedded Theory )</td><td>3 0 0 0 3.0</td><td>-</td><td>Regular</td><td>AP2026272000042</td><td><p>A1+TA1 - </p><p>G17-AB-2</p></td><td>Sucharitha M - SENSE</td></tr>
    <tr><td>3</td><td>General (Semester)</td><td>CSE4007 - Digital Image Processing ( Embedded Lab )</td><td>0 0 2 0 1.0</td><td>-</td><td>Regular</td><td>AP2026272000235</td><td><p>L23+L24 - </p><p>114-AB-2</p></td><td>Sucharitha M - SENSE</td></tr>
  </tbody>
  <tbody>
    <tr><td>THEORY</td><td>Start</td><td>08:00</td><td>09:00</td><td>09:01</td><td>10:00</td><td>10:01</td><td>11:00</td><td>11:01</td><td>12:00</td><td>12:01</td><td>-</td><td>Lunch</td><td>14:00</td><td>14:01</td><td>15:00</td><td>15:01</td><td>16:00</td><td>16:01</td><td>17:00</td><td>17:01</td><td>18:00</td><td>-</td></tr>
    <tr><td>End</td><td>08:50</td><td>09:50</td><td>09:51</td><td>10:50</td><td>10:51</td><td>11:50</td><td>11:51</td><td>12:50</td><td>12:51</td><td>-</td><td>Lunch</td><td>14:50</td><td>14:51</td><td>15:50</td><td>15:51</td><td>16:50</td><td>16:51</td><td>17:50</td><td>17:51</td><td>18:50</td><td>-</td></tr>
    <tr><td>LAB</td><td>Start</td><td>08:00</td><td>08:50</td><td>08:51</td><td>09:50</td><td>09:51</td><td>10:40</td><td>10:41</td><td>11:40</td><td>11:41</td><td>12:30</td><td>Lunch</td><td>14:00</td><td>14:01</td><td>14:50</td><td>14:51</td><td>15:50</td><td>15:51</td><td>16:40</td><td>16:41</td><td>17:40</td><td>18:30</td></tr>
    <tr><td>End</td><td>08:50</td><td>09:40</td><td>09:41</td><td>10:40</td><td>10:41</td><td>11:30</td><td>11:31</td><td>12:30</td><td>12:31</td><td>13:10</td><td>Lunch</td><td>14:50</td><td>14:51</td><td>15:40</td><td>15:41</td><td>16:40</td><td>16:41</td><td>17:30</td><td>17:31</td><td>18:30</td><td>19:10</td></tr>
    <tr><td>FRI</td><td>THEORY</td><td>TCC1</td><td>TB1</td><td>-</td><td>TA1-CSE4007-ETH-G17-AB-2-ALL</td><td>-</td><td>F1</td><td>-</td><td>TE1</td><td>SD2</td><td>-</td><td>Lunch</td><td>C2</td><td>-</td><td>TB2</td><td>-</td><td>TA2</td><td>-</td><td>F2</td><td>-</td><td>TEE2</td><td>-</td></tr>
    <tr><td>LAB</td><td>L19</td><td>L20</td><td>--</td><td>L21</td><td>--</td><td>L22</td><td>--</td><td>L23-CSE4007-ELA-114-AB-2-ALL</td><td>--</td><td>L24-CSE4007-ELA-114-AB-2-ALL</td><td>Lunch</td><td>L49</td><td>--</td><td>L50</td><td>--</td><td>L51</td><td>--</td><td>L52</td><td>--</td><td>L53</td><td>L54</td></tr>
  </tbody>
</table></body></html>
''';

    test('Parses theory and lab classes with correct independent timings and venue', () {
      final tt = VtopClient.parseTimetableHtml(timetableHtml);
      final friday = tt['Friday'] ?? [];

      expect(friday.length, 2, reason: 'Expected one theory and one lab class on Friday');

      final theory = friday.firstWhere((c) => c.courseType == 'ETH');
      expect(theory.startTime, '10:00');
      expect(theory.endTime, '10:50');
      expect(theory.courseCode, 'CSE4007');
      expect(theory.courseName, 'Digital Image Processing');
      expect(theory.venue, 'G17-AB-2');
      expect(theory.faculty, 'Sucharitha M');

      final lab = friday.firstWhere((c) => c.courseType == 'ELA');
      expect(lab.startTime, '11:40');
      expect(lab.endTime, '13:10');
      expect(lab.slot, contains('L23+L24'));
      expect(lab.venue, '114-AB-2');
      expect(lab.faculty, 'Sucharitha M');
    });

    test('Parses vitap-mate fixture with <th> headers, (Embedded Theory) without spaces, and credits', () {
      const vitapMateHtml = '''
<div>
<table class="table">
  <tbody>
    <tr><th>Select</th><th>Sl.No</th><th>Class Group</th><th>Course</th><th>L T P J C</th><th>Category</th><th>Course Option</th><th>Class Id</th><th>Slot - Venue</th><th>Faculty Details</th><th>Status</th></tr>
    <tr><td><input type="checkbox"/></td><td>1</td><td>General (Semester)</td><td><p>CSE2001 - Data Structures (Embedded Theory)</p></td><td><p>3</p><p>0</p><p>0</p><p>0</p><p>3.0</p></td><td>Program Core</td><td>Regular</td><td>AP2026271000123</td><td>A1+TA1 - 107</td><td><p>Dr. Test Faculty - SCOPE</p></td><td>Registered</td></tr>
    <tr><td><input type="checkbox"/></td><td>2</td><td>General (Semester)</td><td><p>CSE2001 - Data Structures (Embedded Lab)</p></td><td><p>0</p><p>0</p><p>2</p><p>0</p><p>1.0</p></td><td>Program Core</td><td>Regular</td><td>AP2026271000124</td><td>L1+L2 - 305</td><td><p>Dr. Lab Faculty - SCOPE</p></td><td>Registered</td></tr>
    <tr><td><input type="checkbox"/></td><td>3</td><td>General (Semester)</td><td><p>MAT1001 - Calculus-I (Theory Only)</p></td><td>3 1 0 0 4.0</td><td>Foundation Core</td><td>Regular</td><td>AP2026271000200</td><td>B1 - 210</td><td>Prof. Maths Person - SAS</td><td>Registered</td></tr>
    <tr><td colspan="11">Total Number Of Credits: 8.0</td></tr>
  </tbody>
</table>
<table class="table" id="timeTableStyle">
  <tbody>
    <tr><td rowspan="2">THEORY</td><td>Start</td><td>08:00</td><td>09:00</td><td>10:00</td><td>11:00</td><td>12:00</td><td>14:00</td></tr>
    <tr><td>End</td><td>08:50</td><td>09:50</td><td>10:50</td><td>11:50</td><td>12:50</td><td>14:50</td></tr>
    <tr><td rowspan="2">LAB</td><td>Start</td><td>08:00</td><td>08:51</td><td>10:00</td><td>10:51</td><td>12:00</td><td>14:00</td></tr>
    <tr><td>End</td><td>08:50</td><td>09:40</td><td>10:50</td><td>11:40</td><td>12:50</td><td>14:50</td></tr>
    <tr><td rowspan="2">MON</td><td>THEORY</td><td>A1-CSE2001-ETH-107-AB1-ALL</td><td>B1-MAT1001-TH-210-AB2-ALL</td><td>C1</td><td>D1</td><td>E1</td><td>-</td></tr>
    <tr><td>LAB</td><td>L1-CSE2001-ELA-305-AB1-ALL</td><td>L2-CSE2001-ELA-305-AB1-ALL</td><td>L3</td><td>L4</td><td>L5</td><td>L6</td></tr>
  </tbody>
</table>
</div>
''';
      final tt = VtopClient.parseTimetableHtml(vitapMateHtml);
      final monday = tt['Monday'] ?? [];
      expect(monday.length, 3);

      final dsTheory = monday.firstWhere((c) => c.courseCode == 'CSE2001' && !c.isLab);
      expect(dsTheory.courseName, 'Data Structures');
      expect(dsTheory.faculty, 'Dr. Test Faculty');
      expect(dsTheory.credits, '3.0');
      expect(dsTheory.roomNo, '107');
      expect(dsTheory.block, 'AB1 ALL');
      expect(dsTheory.kind, 'Theory');
      expect(dsTheory.startTime, '08:00');
      expect(dsTheory.endTime, '08:50');

      final dsLab = monday.firstWhere((c) => c.courseCode == 'CSE2001' && c.isLab);
      expect(dsLab.courseName, 'Data Structures');
      expect(dsLab.faculty, 'Dr. Lab Faculty');
      expect(dsLab.credits, '1.0');
      expect(dsLab.slot, 'L1+L2');
      expect(dsLab.kind, 'Lab');
      expect(dsLab.startTime, '08:00');
      expect(dsLab.endTime, '09:40');

      final math = monday.firstWhere((c) => c.courseCode == 'MAT1001');
      expect(math.courseName, 'Calculus-I');
      expect(math.faculty, 'Prof. Maths Person');
      expect(math.credits, '4.0');
      expect(math.startTime, '09:00');
      expect(math.endTime, '09:50');
    });
  });

  group('VtopClient Marks Parser (Parity with vitap_student_app)', () {
    const marksHtml = '''
<div id="main-section">
  <table class="customTable">
    <tr class="tableHeader">
      <td>Sl.No.</td><td>ClassNbr</td><td>Course Code</td><td>Course Title</td>
      <td>Course Type</td><td>Course System</td><td>Faculty</td><td>Slot</td><td>Course Mode</td>
    </tr>
    <tr class="tableContent">
      <td>1</td><td>AP2026272000101</td><td>CSE3009</td><td>NoSQL Databases</td>
      <td>Embedded Theory</td><td>FFCS</td><td>Dr. Smith</td><td>C1+TCC1</td><td>CBL</td>
    </tr>
    <tr class="tableContent">
      <td colspan="9">
        <table class="customTable-level1">
          <tr class="tableHeader-level1">
            <td>Sl.No.</td><td>Mark Title</td><td>Max. Mark</td><td>Weightage %</td>
            <td>Status</td><td>Scored Mark</td><td>Weightage Mark</td><td>Remark</td>
          </tr>
          <tr class="tableContent-level1">
            <td>1</td><td>CAT1</td><td>50</td><td>15</td><td>Present</td><td>40.0</td><td>12.0</td><td>Good</td>
          </tr>
          <tr class="tableContent-level1">
            <td>2</td><td>Digital Assignment-1</td><td>20</td><td>10</td><td>Present</td><td>18.0</td><td>9.0</td><td>-</td>
          </tr>
        </table>
      </td>
    </tr>
  </table>
</div>
''';

    test('Parses course-wise continuous assessment marks and weightages', () {
      final marks = VtopClient.parseMarksHtml(marksHtml);
      expect(marks.length, 1);

      final course = marks.first;
      expect(course.courseCode, 'CSE3009');
      expect(course.courseTitle, 'NoSQL Databases');
      expect(course.courseType, 'Embedded Theory');
      expect(course.faculty, 'Dr. Smith');
      expect(course.slot, 'C1+TCC1');
      expect(course.assessments.length, 2);

      final cat1 = course.assessments[0];
      expect(cat1.markTitle, 'CAT1');
      expect(cat1.maxMark, 50.0);
      expect(cat1.weightage, 15.0);
      expect(cat1.scoredMark, 40.0);
      expect(cat1.weightageMark, 12.0);
      expect(cat1.remark, 'Good');

      final da1 = course.assessments[1];
      expect(da1.markTitle, 'Digital Assignment-1');
      expect(da1.maxMark, 20.0);
      expect(da1.scoredMark, 18.0);
      expect(da1.weightageMark, 9.0);

      expect(course.totalScoredWeightage, 21.0);
      expect(course.totalMaxWeightage, 25.0);
    });
  });

  group('VtopClient Exam Schedule Parser (Parity with vitap_student_app)', () {
    const scheduleHtml = '''
<div class="fixedTableContainer">
  <table class="customTable">
    <tr class="tableHeader"><td colspan="13">Fall 2026</td></tr>
    <tr class="tableHeader">
      <td>S.No.</td><td>Course Code</td><td>Course Title</td><td>Course Type</td>
      <td>Class ID</td><td>Slot</td><td>Exam Date</td><td>Exam Session</td>
      <td>Reporting Time</td><td>Exam Time</td><td>Venue</td><td>Seat Location</td><td>Seat No.</td>
    </tr>
    <tr class="tableContent">
      <td colspan="13" class="panelHead-secondary">CAT1</td>
    </tr>
    <tr class="tableContent">
      <td>1</td><td>CSE3009</td><td>NoSQL Databases</td><td>ETH</td>
      <td>AP2026272000101</td><td>C1+TCC1</td><td>19-Aug-2026</td><td>FN1</td>
      <td>09:30 AM</td><td>10:00 AM - 11:30 AM</td><td>AB2-101</td><td>R1C1</td><td>12</td>
    </tr>
  </table>
</div>
''';

    test('Parses exam schedule groups, subjects, venue, and seat allocations', () {
      final groups = VtopClient.parseExamScheduleHtml(scheduleHtml);
      expect(groups.length, 1);

      final cat1 = groups.first;
      expect(cat1.examType, 'CAT1');
      expect(cat1.subjects.length, 1);

      final sub = cat1.subjects.first;
      expect(sub.courseCode, 'CSE3009');
      expect(sub.courseName, 'NoSQL Databases');
      expect(sub.courseType, 'ETH');
      expect(sub.slot, 'C1+TCC1');
      expect(sub.examDate, '19-Aug-2026');
      expect(sub.examSession, 'FN1');
      expect(sub.reportingTime, '09:30 AM');
      expect(sub.examTime, '10:00 AM - 11:30 AM');
      expect(sub.venue, 'AB2-101');
      expect(sub.seatLocation, 'R1C1');
      expect(sub.seatNumber, '12');
    });
  });

  group('VtopClient Grade History Parser (Parity with vitap_student_app)', () {
    const gradeHtml = '''
<div>
  <table class="table table-hover table-bordered">
    <tbody>
      <tr><td>84</td><td>84</td><td>9.12</td></tr>
    </tbody>
  </table>
  <table class="customTable">
    <tr class="tableHeader"><td colspan="11">Course Code</td></tr>
    <tr class="tableContent">
      <td>1</td><td>CSE1012</td><td>Problem Solving using Python</td><td>ETL</td>
      <td>4.0</td><td>A</td><td>Jan-2024</td><td>29-Mar-2024</td><td>UC</td><td>-</td>
    </tr>
    <tr class="tableContent" style="display: none;" id="detailsView_CSE1012">
      <td colspan="11">Hidden Attempt Details</td>
    </tr>
  </table>
</div>
''';

    test('Parses CGPA, credits earned, and filters out hidden course attempt rows', () {
      final history = VtopClient.parseGradeHistoryHtml(gradeHtml);
      expect(history.cgpa, 9.12);
      expect(history.creditsRegistered, 84);
      expect(history.creditsEarned, 84);
      expect(history.courses.length, 1);

      final course = history.courses.first;
      expect(course.courseCode, 'CSE1012');
      expect(course.courseTitle, 'Problem Solving using Python');
      expect(course.courseType, 'ETL');
      expect(course.credits, 4);
      expect(course.grade, 'A');
      expect(course.examMonth, 'Jan-2024');
    });

    test('Parses floating point credits and CGPA matching real VTOP grade page format', () {
      const realVtopGradeHtml = '''
<div class="box-body table-responsive">
  <table class="table table-hover table-bordered">
    <thead style="background-color: #626D71">
      <tr>
        <td>Credits Registered</td><td>Credits Earned</td><td>CGPA</td>
        <td>S Grades</td><td>A Grades</td><td>B Grades</td><td>C Grades</td>
        <td>D Grades</td><td>E Grades</td><td>F Grades</td><td>N Grades</td>
      </tr>
    </thead>
    <tbody>
      <tr style="font-weight: bold;">
        <td>10.0</td><td>10.0</td><td>8.60</td>
        <td>1</td><td>1</td><td>1</td><td>0</td>
        <td>0</td><td>0</td><td>0</td><td>0</td>
      </tr>
    </tbody>
  </table>
  <table class="customTable">
    <tr class="tableHeader"><td colspan="11">Effective Grades</td></tr>
    <tr class="tableContent">
      <td>1</td><td>CSE1012</td><td>Python</td><td>ETL</td><td>4.0</td><td>A</td><td>Jan-2024</td><td>29-Mar-2024</td><td>UC</td><td>-</td>
    </tr>
    <tr class="tableContent">
      <td>2</td><td>MAT1011</td><td>Calculus</td><td>TH</td><td>3.0</td><td>B</td><td>Jan-2024</td><td>29-Mar-2024</td><td>FC</td><td>-</td>
    </tr>
    <tr class="tableContent">
      <td>3</td><td>STS4006</td><td>Competitive Coding</td><td>TH</td><td>3.0</td><td>S</td><td>May-2024</td><td>15-Jun-2024</td><td>UE</td><td>-</td>
    </tr>
  </table>
</div>
''';

      final history = VtopClient.parseGradeHistoryHtml(realVtopGradeHtml);
      expect(history.cgpa, 8.60);
      expect(history.creditsRegistered, 10);
      expect(history.creditsEarned, 10);
      expect(history.courses.length, 3);
      expect(history.effectiveCgpa, 8.60);

      // Verify Semester GPA calculation
      // Jan-2024: (4 * 9 [A] + 3 * 8 [B]) / (4 + 3) = (36 + 24) / 7 = 60 / 7 ≈ 8.57
      expect(history.semesterGpa('Jan-2024'), 8.57);
      // May-2024: (3 * 10 [S]) / 3 = 10.0
      expect(history.semesterGpa('May-2024'), 10.0);
    });

    test('Calculates effective CGPA when portal CGPA summary is absent', () {
      const coursesOnlyHtml = '''
<div>
  <table class="customTable">
    <tr class="tableHeader"><td colspan="11">Effective Grades</td></tr>
    <tr class="tableContent">
      <td>1</td><td>CSE1012</td><td>Python</td><td>ETL</td><td>4.0</td><td>S</td><td>Jan-2024</td><td>29-Mar-2024</td><td>UC</td><td>-</td>
    </tr>
    <tr class="tableContent">
      <td>2</td><td>MAT1011</td><td>Calculus</td><td>TH</td><td>4.0</td><td>A</td><td>Jan-2024</td><td>29-Mar-2024</td><td>FC</td><td>-</td>
    </tr>
  </table>
</div>
''';

      final history = VtopClient.parseGradeHistoryHtml(coursesOnlyHtml);
      // (4 * 10 + 4 * 9) / 8 = 76 / 8 = 9.5
      expect(history.effectiveCgpa, 9.50);
      expect(history.creditsRegistered, 8);
      expect(history.creditsEarned, 8);
    });
  });

  group('VtopClient Student Profile Parser (Parity with vitap_student_app)', () {
    const profileHtml = '''
<table>
  <tr><td>APPLICATION\r\n\t\t\tNUMBER</td><td>2023000000</td></tr>
  <tr><td>STUDENT\r\n\t\t\tNAME</td><td>A Student</td></tr>
  <tr><td>DATE OF\r\n\t\t\tBIRTH</td><td>01-JAN-2005</td></tr>
  <tr><td>GENDER</td><td>Male</td></tr>
  <tr><td>BLOOD\r\n\t\t\tGROUP</td><td>O+</td></tr>
  <tr><td>EMAIL</td><td>student@vitap.ac.in</td></tr>
</table>
<div class="accordion-item">
  <strong>PROCTOR\r\n\t\t\tINFORMATION</strong>
  <table>
    <tr><td>FACULTY\r\n\t\t\tID</td><td>70000</td></tr>
    <tr><td>FACULTY\r\n\t\t\tNAME</td><td>A Faculty</td></tr>
    <tr><td>FACULTY\r\n\t\t\tEMAIL</td><td>faculty@vitap.ac.in</td></tr>
    <tr><td>SCHOOL</td><td>SCOPE</td></tr>
    <tr><td>CABIN</td><td>AB1-101</td></tr>
  </table>
</div>
''';

    test('Parses split-label profile fields and proctor details properly', () {
      final profile = VtopClient.parseProfileHtml(profileHtml, registrationNumber: '21BCE1000');
      expect(profile.registrationNumber, '21BCE1000');
      expect(profile.applicationNumber, '2023000000');
      expect(profile.studentName, 'A Student');
      expect(profile.dob, '01-JAN-2005');
      expect(profile.gender, 'Male');
      expect(profile.bloodGroup, 'O+');
      expect(profile.email, 'student@vitap.ac.in');

      expect(profile.mentorDetails, isNotNull);
      final mentor = profile.mentorDetails!;
      expect(mentor.facultyId, '70000');
      expect(mentor.facultyName, 'A Faculty');
      expect(mentor.facultyEmail, 'faculty@vitap.ac.in');
      expect(mentor.school, 'SCOPE');
      expect(mentor.cabin, 'AB1-101');
    });
  });

  group('VtopDirectScraper Payment Parsers (Parity with vitap_student_app)', () {
    const receiptsHtml = '''
<table class="table table-bordered">
  <tr>
    <th>RECEIPT NUMBER</th><th>DATE</th><th>INVOICE NUMBER</th>
    <th>FEE GROUP</th><th>FEE SUBGROUP</th><th>AMOUNT</th>
    <th>CAMPUS CODE</th><th>VIEW</th>
  </tr>
  <tr>
    <td>78323</td><td>08-JUL-2026</td><td>AM2600123276</td>
    <td>HOSTEL FEE</td><td>Hostelfee</td><td>199300.0</td><td>AMR</td>
    <td><button onclick="javascript:doDuplicateReceipt('78323/27/AMR');"></button></td>
  </tr>
  <tr>
    <td>78324</td><td>15-AUG-2026</td><td>AM2600123277</td>
    <td>TUITION FEE</td><td>Tuition</td><td>145000.0</td><td>AMR</td>
    <td><button onclick="javascript:doDuplicateReceipt('78324/27/AMR');"></button></td>
  </tr>
</table>
''';

    test('Parses payment receipts and extracts duplicate receipt IDs from onclick', () {
      final receipts = VtopDirectScraper.parsePaymentReceiptsHtml(receiptsHtml);
      expect(receipts.length, 2);

      expect(receipts[0].receiptNo, '78323/27/AMR');
      expect(receipts[0].date, '08-JUL-2026');
      expect(receipts[0].amount, 199300.0);
      expect(receipts[0].status, 'Success');

      expect(receipts[1].receiptNo, '78324/27/AMR');
      expect(receipts[1].date, '15-AUG-2026');
      expect(receipts[1].amount, 145000.0);
    });

    const pendingHtml = '''
<table class="table table-bordered table-responsive table-hover">
  <tr>
    <th>S.No</th><th>FPrefNo</th><th>Fees Heads</th><th>End Date</th>
    <th>Amount</th><th>Fine</th><th>Total Amount</th><th>Status</th>
  </tr>
  <tr>
    <td>1</td><td>12345</td><td>Supplementary Exam Fee</td><td>2026-11-25</td>
    <td>2500</td><td>0</td><td>2500</td><td>Unpaid</td>
  </tr>
</table>
''';

    test('Parses pending payments with fee heads, amount and due dates', () {
      final pending = VtopDirectScraper.parsePendingPaymentsHtml(pendingHtml);
      expect(pending.length, 1);

      expect(pending[0].feesHeads, 'Supplementary Exam Fee');
      expect(pending[0].amount, 2500.0);
      expect(pending[0].endDate, '2026-11-25');
      expect(pending[0].status, 'Pending');
    });
  });

  group('VtopDirectScraper Outings and Campus Services Parsers', () {
    const generalOutingHtml = '''
<table id="BookingRequests" class="table">
  <tr>
    <th>Sl.No</th><th>Reg.No</th><th>Place of Visit</th><th>Purpose</th>
    <th>From Date</th><th>From Time</th><th>To Date</th><th>To Time</th>
    <th>Remarks</th><th>Status</th><th>Download</th>
  </tr>
  <tr>
    <td>1</td><td>21BCE7625</td><td>Vijayawada (PVP Square)</td><td>Shopping</td>
    <td>15-Nov-2026</td><td>09:00 AM</td><td>15-Nov-2026</td><td>06:00 PM</td>
    <td>-</td><td>Approved</td><td><a data-url="/vtop/hostel/downloadLeavePass/L2234920">Download</a></td>
  </tr>
</table>
''';

    test('Parses general outing records with leave ID', () {
      final outings = VtopDirectScraper.parseGeneralOutingsHtml(generalOutingHtml);
      expect(outings.length, 1);
      expect(outings[0].id, 'L2234920');
      expect(outings[0].type, 'General');
      expect(outings[0].placeOfVisit, 'Vijayawada (PVP Square)');
      expect(outings[0].purposeOfVisit, 'Shopping');
      expect(outings[0].status, 'Approved');
      expect(outings[0].fromDate, '15-Nov-2026 09:00 AM');
      expect(outings[0].toDate, '15-Nov-2026 06:00 PM');
    });

    const weekendOutingHtml = '''
<table id="BookingRequests" class="table">
  <tr>
    <th>Sl.No</th><th>Reg.No</th><th>Block</th><th>Room</th>
    <th>Place of Visit</th><th>Purpose</th><th>Time</th>
    <th>Contact</th><th>Parent Contact</th><th>Date</th>
    <th>Booking ID</th><th>Remarks</th><th>Status</th><th>Download</th>
  </tr>
  <tr>
    <td>1</td><td>21BCE7625</td><td>MH-2</td><td>314</td>
    <td>Hyderabad</td><td>Home Visit</td><td>05:00 PM</td>
    <td>9876543210</td><td>9876543211</td><td>2026-11-22</td>
    <td>W23235307220</td><td>-</td><td>Approved</td>
    <td><a data-leave-url="/vtop/hostel/downloadOutingForm/W23235307220">Download</a></td>
  </tr>
</table>
''';

    test('Parses weekend outing records with hostel block and booking ID', () {
      final outings = VtopDirectScraper.parseWeekendOutingsHtml(weekendOutingHtml);
      expect(outings.length, 1);
      expect(outings[0].id, 'W23235307220');
      expect(outings[0].type, 'Weekend');
      expect(outings[0].placeOfVisit, 'Hyderabad');
      expect(outings[0].purposeOfVisit, 'Home Visit');
      expect(outings[0].status, 'Approved');
      expect(outings[0].hostelBlock, 'MH-2');
      expect(outings[0].roomNumber, '314');
    });

    const biometricsHtml = '''
<table>
  <tr><th>S.No</th><th>Date</th><th>In Time</th><th>Location</th></tr>
  <tr><td>1</td><td>19-Nov-2026</td><td>08:42 AM</td><td>Main Gate Turnstile 01</td></tr>
  <tr><td>2</td><td>19-Nov-2026</td><td>12:30 PM</td><td>Central Library Entrance</td></tr>
</table>
''';

    test('Parses biometric punches with date, time and venue', () {
      final bio = VtopDirectScraper.parseBiometricsHtml(biometricsHtml);
      expect(bio.length, 2);
      expect(bio[0].inTime, '19-Nov-2026 08:42 AM');
      expect(bio[0].location, 'Main Gate Turnstile 01');
      expect(bio[1].inTime, '19-Nov-2026 12:30 PM');
      expect(bio[1].location, 'Central Library Entrance');
    });

    const assignmentsHtml = '''
<table>
  <tr><th>S.No</th><th>Class ID</th><th>Course Code</th><th>Course Title</th><th>Type</th><th>Faculty</th><th>Option</th></tr>
  <tr><td>1</td><td>CL101</td><td>CSE3011</td><td>Design and Analysis of Algorithms</td><td>Theory</td><td>Dr. S. Senthil</td><td>View</td></tr>
</table>
''';

    test('Parses digital assignments courses', () {
      final da = VtopDirectScraper.parseDigitalAssignmentsHtml(assignmentsHtml);
      expect(da.length, 1);
      expect(da[0].courseCode, 'CSE3011');
      expect(da[0].courseTitle, 'Design and Analysis of Algorithms');
    });
  });
}
