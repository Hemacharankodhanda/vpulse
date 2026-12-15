import 'package:animations/animations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/haptics.dart';
import '../../../../core/services/native/quick_actions_service.dart';
import '../../../../core/theme/tokens.dart';
import '../../../attendance/view/pages/attendance_matrix_page.dart';
import '../../../campus/view/pages/campus_wallet_page.dart';
import '../../../timetable/view/pages/timetable_schedule_page.dart';

class PulseShellPage extends ConsumerStatefulWidget {
  const PulseShellPage({super.key});

  @override
  ConsumerState<PulseShellPage> createState() => _PulseShellPageState();
}

class _PulseShellPageState extends ConsumerState<PulseShellPage>
    with SingleTickerProviderStateMixin {
  int _currentIndex = 0;
  int? _outgoingIndex;
  bool _isReverse = false;
  late final AnimationController _transitionController;

  static const List<Widget> _pages = <Widget>[
    TimetableSchedulePage(),
    AttendanceMatrixPage(),
    CampusWalletPage(),
  ];

  @override
  void initState() {
    super.initState();
    _transitionController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 250),
      value: 1.0,
    );
    _transitionController.addStatusListener((status) {
      if (status == AnimationStatus.completed && _outgoingIndex != null) {
        setState(() {
          _outgoingIndex = null;
        });
      }
    });
  }

  @override
  void dispose() {
    _transitionController.dispose();
    super.dispose();
  }

  void _onTabSelected(int index) {
    if (_currentIndex == index) return;
    Haptics.selectionClick();
    ref.read(shellTabProvider.notifier).select(index);
    final disableAnimations =
        MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final reverse = index < _currentIndex;

    if (disableAnimations) {
      setState(() {
        _outgoingIndex = null;
        _currentIndex = index;
        _isReverse = reverse;
        _transitionController.value = 1.0;
      });
      return;
    }

    setState(() {
      _outgoingIndex = _currentIndex;
      _currentIndex = index;
      _isReverse = reverse;
    });
    _transitionController.forward(from: 0.0);
  }

  (Animation<double> primary, Animation<double> secondary) _animationsFor(
    int index,
  ) {
    if (_outgoingIndex == null) {
      return (kAlwaysCompleteAnimation, kAlwaysDismissedAnimation);
    }

    final isCurrent = index == _currentIndex;
    final isOutgoing = index == _outgoingIndex;
    if (!isCurrent && !isOutgoing) {
      return (kAlwaysCompleteAnimation, kAlwaysDismissedAnimation);
    }

    if (!_isReverse) {
      if (isCurrent) {
        return (_transitionController, kAlwaysDismissedAnimation);
      }
      return (kAlwaysCompleteAnimation, _transitionController);
    } else {
      final reversed = ReverseAnimation(_transitionController);
      if (isCurrent) {
        return (kAlwaysCompleteAnimation, reversed);
      }
      return (reversed, kAlwaysDismissedAnimation);
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<int>(shellTabProvider, (_, next) {
      if (next != _currentIndex) {
        _onTabSelected(next);
      }
    });

    return Scaffold(
      backgroundColor: context.canvasColor,
      extendBody: true,
      body: Stack(
        fit: StackFit.expand,
        children: [
          for (int i = 0; i < _pages.length; i++)
            Builder(
              builder: (context) {
                final isCurrent = i == _currentIndex;
                final isOutgoing = i == _outgoingIndex;
                final isVisible = isCurrent || isOutgoing;
                final (primaryAnim, secondaryAnim) = _animationsFor(i);

                return Offstage(
                  offstage: !isVisible,
                  child: TickerMode(
                    enabled: isVisible,
                    child: IgnorePointer(
                      ignoring: !isCurrent,
                      child: SharedAxisTransition(
                        animation: primaryAnim,
                        secondaryAnimation: secondaryAnim,
                        transitionType: SharedAxisTransitionType.horizontal,
                        fillColor: Colors.transparent,
                        child: _pages[i],
                      ),
                    ),
                  ),
                );
              },
            ),
        ],
      ),
      bottomNavigationBar: _buildBottomNav(context),
    );
  }

  Widget _buildBottomNav(BuildContext context) {
    final colors = context.colors;
    final textTheme = Theme.of(context).textTheme;
    final barBg = context.isDark
        ? colors.surfaceContainerHigh
        : colors.surfaceContainerLow;

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(36, 0, 36, 10),
        child: Material(
          color: barBg,
          elevation: 6,
          shadowColor: colors.shadow.withValues(alpha: 0.35),
          shape: StadiumBorder(
            side: BorderSide(
              color: colors.outlineVariant.withValues(alpha: 0.35),
              width: 0.8,
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: MediaQuery.removePadding(
            context: context,
            removeTop: true,
            removeBottom: true,
            child: NavigationBarTheme(
              data: NavigationBarThemeData(
                height: 60,
                backgroundColor: Colors.transparent,
                surfaceTintColor: Colors.transparent,
                elevation: 0,
                indicatorColor: colors.secondaryContainer,
                indicatorShape: const StadiumBorder(),
                labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
                iconTheme: WidgetStateProperty.resolveWith((states) {
                  final selected = states.contains(WidgetState.selected);
                  return IconThemeData(
                    size: 20,
                    color: selected
                        ? colors.onSecondaryContainer
                        : colors.onSurfaceVariant,
                  );
                }),
                labelTextStyle: WidgetStateProperty.resolveWith((states) {
                  final selected = states.contains(WidgetState.selected);
                  return textTheme.labelSmall?.copyWith(
                    fontSize: 11,
                    letterSpacing: 0.1,
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                    color: selected ? colors.onSurface : colors.onSurfaceVariant,
                  );
                }),
              ),
              child: NavigationBar(
                height: 60,
                selectedIndex: _currentIndex,
                onDestinationSelected: _onTabSelected,
                destinations: const [
                  NavigationDestination(
                    icon: Icon(Icons.calendar_today_outlined),
                    selectedIcon: Icon(Icons.calendar_today_rounded),
                    label: 'Timetable',
                  ),
                  NavigationDestination(
                    icon: Icon(Icons.check_circle_outline_rounded),
                    selectedIcon: Icon(Icons.check_circle_rounded),
                    label: 'Attendance',
                  ),
                  NavigationDestination(
                    icon: Icon(Icons.grid_view_outlined),
                    selectedIcon: Icon(Icons.grid_view_rounded),
                    label: 'Services',
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
