import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/theme/tokens.dart';
import '../../../academics/view/pages/academics_analytics_page.dart';
import '../../../attendance/view/pages/attendance_matrix_page.dart';
import '../../../campus/view/pages/campus_wallet_page.dart';
import '../../../timetable/view/pages/timetable_schedule_page.dart';
import '../widgets/floating_capsule_nav.dart';
import '../widgets/spotlight_sheet.dart';
import 'pulse_home_page.dart';

class PulseShellPage extends ConsumerStatefulWidget {
  const PulseShellPage({super.key});

  @override
  ConsumerState<PulseShellPage> createState() => _PulseShellPageState();
}

class _PulseShellPageState extends ConsumerState<PulseShellPage> {
  int _currentIndex = 0;

  void _onTabSelected(int index) {
    if (_currentIndex != index) {
      setState(() {
        _currentIndex = index;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      PulseHomePage(
        onNavigateToAttendance: () => _onTabSelected(1),
        onNavigateToSchedule: () => _onTabSelected(2),
        onNavigateToAcademics: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => const AcademicsAnalyticsPage(),
          ),
        ),
        onNavigateToCampus: () => _onTabSelected(3),
      ),
      const AttendanceMatrixPage(),
      const TimetableSchedulePage(),
      const CampusWalletPage(),
    ];

    return Scaffold(
      backgroundColor: context.canvasColor,
      extendBody: true,
      body: IndexedStack(
        index: _currentIndex,
        children: pages,
      ),
      bottomNavigationBar: FloatingCapsuleNav(
        selectedIndex: _currentIndex,
        onTabSelected: _onTabSelected,
        onSearchTapped: () => SpotlightSheet.show(context),
      ),
    );
  }
}
