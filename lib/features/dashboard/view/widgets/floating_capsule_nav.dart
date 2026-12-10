import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../../core/common/widgets/pressable_scale.dart';
import '../../../../core/theme/radii.dart';
import '../../../../core/theme/tokens.dart';

class NavTabItem {
  final IconData icon;
  final IconData activeIcon;
  final String label;

  const NavTabItem({
    required this.icon,
    required this.activeIcon,
    required this.label,
  });
}

/// Google Pixel OS Material 3 Expressive Floating Navigation Capsule:
/// Solid tonal `surfaceContainerHigh` pill dock with expanding
/// `secondaryContainer` icon indicator pill, springy rebound curve, and
/// harmonized Plus Jakarta Sans labels.
class FloatingCapsuleNav extends StatelessWidget {
  final int selectedIndex;
  final ValueChanged<int> onTabSelected;
  final VoidCallback onSearchTapped;

  const FloatingCapsuleNav({
    super.key,
    required this.selectedIndex,
    required this.onTabSelected,
    required this.onSearchTapped,
  });

  static const List<NavTabItem> tabs = [
    NavTabItem(
      icon: Icons.home_outlined,
      activeIcon: Icons.home_rounded,
      label: 'Today',
    ),
    NavTabItem(
      icon: Icons.check_circle_outline_rounded,
      activeIcon: Icons.check_circle_rounded,
      label: 'Attendance',
    ),
    NavTabItem(
      icon: Icons.calendar_today_outlined,
      activeIcon: Icons.calendar_today_rounded,
      label: 'Timetable',
    ),
    NavTabItem(
      icon: Icons.grid_view_outlined,
      activeIcon: Icons.grid_view_rounded,
      label: 'Services',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final isDark = context.isDark;

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 0, 14, 10),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          decoration: BoxDecoration(
            color: isDark
                ? colors.surfaceContainerHigh
                : colors.surfaceContainer,
            borderRadius: AppRadii.pillBorder,
            border: Border.all(
              color: colors.outlineVariant.withValues(alpha: 0.45),
              width: 0.8,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: isDark ? 0.34 : 0.08),
                blurRadius: 18,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: SizedBox(
            height: 56,
            child: LayoutBuilder(
              builder: (context, constraints) {
                final count = tabs.length;
                final slotW = constraints.maxWidth / count;
                final pillW = (slotW - 12).clamp(48.0, 68.0);
                final pillLeft =
                    selectedIndex * slotW + (slotW - pillW) / 2;

                return Stack(
                  children: [
                    AnimatedPositioned(
                      duration: const Duration(milliseconds: 280),
                      curve: Curves.easeOutCubic,
                      left: pillLeft,
                      top: 3,
                      width: pillW,
                      height: 31,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: colors.secondaryContainer,
                          borderRadius: AppRadii.pillBorder,
                        ),
                      ),
                    ),
                    Row(
                      children: [
                        for (int i = 0; i < count; i++)
                          Expanded(
                            child: _buildNavItem(
                              context: context,
                              index: i,
                              item: tabs[i],
                              isSelected: selectedIndex == i,
                            ),
                          ),
                      ],
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildNavItem({
    required BuildContext context,
    required int index,
    required NavTabItem item,
    required bool isSelected,
  }) {
    final colors = context.colors;
    final iconColor =
        isSelected ? colors.onSecondaryContainer : colors.onSurfaceVariant;
    final labelColor = isSelected ? colors.onSurface : colors.onSurfaceVariant;

    return PressableScale(
      onTap: () {
        HapticFeedback.selectionClick();
        onTabSelected(index);
      },
      child: SizedBox(
        height: 56,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            SizedBox(
              height: 30,
              child: Center(
                child: AnimatedScale(
                  scale: isSelected ? 1.08 : 1.0,
                  duration: const Duration(milliseconds: 220),
                  curve: Curves.easeOutBack,
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 180),
                    child: Icon(
                      isSelected ? item.activeIcon : item.icon,
                      key: ValueKey<bool>(isSelected),
                      size: 20,
                      color: iconColor,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 3),
            Text(
              item.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: context.rowTitle.fontFamily,
                fontSize: 10.5,
                letterSpacing: 0.1,
                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                color: labelColor,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
