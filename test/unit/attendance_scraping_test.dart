import 'package:flutter_test/flutter_test.dart';
import 'package:vitap_pulse/core/services/vtop/vtop_client.dart';

void main() {
  const attendancePageHtml = '''
<div class="form-group" id="getStudentDetails">
  <table id="AttendanceDetailDataTable" class="table table-bordered table-hover responsive">
    <thead>
      <tr>
        <td><b>Sl.No.</b></td>
        <td><b>Class Group</b></td>
        <td><b>Course Detail</b></td>
        <td><b>Class Detail</b></td>
        <td><b>Faculty Detail</b></td>
        <td><b>Attended Classes</b></td>
        <td><b>Total Classes</b></td>
        <td><b>Attendance Percentage</b></td>
        <td><b>Debar Status</b></td>
        <td><b>Attendance Detail</b></td>
      </tr>
    </thead>
    <tbody>
      <tr>
        <td><span>1</span></td>
        <td><span>General (Semester)</span></td>
        <td><span>CSE3009 - NoSQL Databases - Embedded Theory</span></td>
        <td><span>AP2026272000101 - C1+TCC1 - 430</span></td>
        <td><span>Test Faculty - SCOPE</span></td>
        <td><span>23</span></td>
        <td><span>25</span></td>
        <td>
          <span>
            <span style="color: green; font-size: 20px;">92%</span>
          </span>
        </td>
        <td><span>-</span></td>
        <td>
          <a id="studentAttendanceDetilShow_0"
            onclick="javascript: callStudentAttendanceDetailDisplay(&#39;AP2026272&#39;,&#39;23BCE0001&#39;,&#39;AM_CSE3009_00200&#39;,&#39;ETH&#39;);"
            href="javascript:void(0);">
            <span title="Show" class="glyphicon glyphicon-eye-open"></span>
          </a>
        </td>
      </tr>
      <tr>
        <td><span>2</span></td>
        <td><span>General (Semester)</span></td>
        <td><span>CSE3009 - NoSQL Databases - Embedded Lab</span></td>
        <td><span>AP2026272000102 - L1+L2 - 409</span></td>
        <td><span>Test Faculty - SCOPE</span></td>
        <td><span>16</span></td>
        <td><span>20</span></td>
        <td>
          <span>
            <span style="color: green; font-size: 20px;">80%</span>
          </span>
        </td>
        <td><span>-</span></td>
        <td>
          <a id="studentAttendanceDetilShow_1"
            onclick="javascript: callStudentAttendanceDetailDisplay(&#39;AP2026272&#39;,&#39;23BCE0001&#39;,&#39;AM_CSE3009_00200&#39;,&#39;ELA&#39;);"
            href="javascript:void(0);">
            <span title="Show" class="glyphicon glyphicon-eye-open"></span>
          </a>
        </td>
      </tr>
    </tbody>
  </table>
</div>
''';

  const detailPageHtml = '''
<div id="StudentAttendanceDetailFragment">
  <table id="StudentCourseDetailDataTable" class="table table-bordered responsive">
    <thead>
      <tr>
        <td><b>Class Group</b></td>
        <td><b>Course Detail</b></td>
        <td><b>Class Detail</b></td>
        <td><b>Faculty Detail</b></td>
        <td><b>Registered Date &amp; Time</b></td>
        <td><b>Attendance Date / Type</b></td>
        <td><b>Attendance Status</b></td>
        <td><b>Debar Status</b></td>
      </tr>
    </thead>
    <tbody>
      <tr>
        <td><span>General (Semester)</span></td>
        <td><span>CSE3009 - NoSQL Databases - Embedded Theory</span></td>
        <td><span>AP2026272000101 - C1+TCC1 - 430</span></td>
        <td><span>Test Faculty - SCOPE</span></td>
        <td><span>05-07-2026 09:38:13</span></td>
        <td><span>06-07-2026</span><span><span> / Manual</span></span></td>
        <td>
          <span>
            <span><b>Present :</b> 14</span><br/>
            <span><b>Absent :</b> 2</span><br/>
            <span><b>Attended :</b> 23</span><br/>
            <span><b>Total Class :</b> 25</span><br/>
          </span>
        </td>
        <td><span>-</span></td>
      </tr>
    </tbody>
  </table>
  <table id="StudentAttendanceDetailDataTable" class="table table-bordered table-hover responsive">
    <thead>
      <tr>
        <td>Sl.No.</td>
        <td>Date</td>
        <td>Slot</td>
        <td>Day / Time</td>
        <td>Status</td>
        <td>Remarks</td>
      </tr>
    </thead>
    <tbody>
      <tr>
        <td align="center"><span>1</span></td>
        <td align="center"><span>24-09-2026</span></td>
        <td align="center"><span>C1</span></td>
        <td align="center"><span>THU / 09:00-09:50</span></td>
        <td align="center"><span><span>On Duty</span></span></td>
        <td><span>Approved</span></td>
      </tr>
      <tr>
        <td align="center"><span>2</span></td>
        <td align="center"><span>19-09-2026</span></td>
        <td align="center"><span>C1</span></td>
        <td align="center"><span>SAT / 10:00-10:50</span></td>
        <td align="center"><span><span>Present</span></span></td>
        <td><span></span></td>
      </tr>
      <tr>
        <td align="center"><span>3</span></td>
        <td align="center"><span>18-09-2026</span></td>
        <td align="center"><span>TCC1</span></td>
        <td align="center"><span>FRI / 08:00-08:50</span></td>
        <td align="center"><span><span style="color: red;">Absent</span></span></td>
        <td><span>No punch found</span></td>
      </tr>
    </tbody>
  </table>
</div>
''';

  test('parseAttendanceHtml parses courseId and courseTypeCode correctly', () {
    final items = VtopClient.parseAttendanceHtml(attendancePageHtml);
    expect(items.length, 2);
    expect(items[0].courseId, 'AM_CSE3009_00200');
    expect(items[0].courseTypeCode, 'ETH');
    expect(items[1].courseId, 'AM_CSE3009_00200');
    expect(items[1].courseTypeCode, 'ELA');
  });

  test('parseAttendanceDetailHtml parses detail records correctly without including summary table', () {
    final records = VtopClient.parseAttendanceDetailHtml(detailPageHtml);
    expect(records.length, 3);
    expect(records[0].serial, '1');
    expect(records[0].date, '24-09-2026');
    expect(records[0].slot, 'C1');
    expect(records[0].dayTime, 'THU / 09:00-09:50');
    expect(records[0].status, 'On Duty');
    expect(records[0].remark, 'Approved');
  });
}
