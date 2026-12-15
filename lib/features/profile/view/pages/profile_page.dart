import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:vitap_pulse/core/common/widgets/flat_row.dart';
import 'package:vitap_pulse/core/common/widgets/liquid_glass.dart';
import 'package:vitap_pulse/core/common/widgets/pixel_grouped_list.dart';
import 'package:vitap_pulse/core/common/widgets/pixel_loading.dart';
import 'package:vitap_pulse/core/common/widgets/pixel_motion.dart';
import 'package:vitap_pulse/core/common/widgets/pixel_shapes.dart';
import 'package:vitap_pulse/core/common/widgets/rounded_pill.dart';
import 'package:vitap_pulse/core/common/widgets/screen_header.dart';
import 'package:vitap_pulse/core/haptics.dart';
import 'package:vitap_pulse/core/models/student_profile.dart';
import 'package:vitap_pulse/core/theme/radii.dart';
import 'package:vitap_pulse/core/theme/spacing.dart';
import 'package:vitap_pulse/core/theme/status_colors.dart';
import 'package:vitap_pulse/core/theme/theme_provider.dart';
import 'package:vitap_pulse/core/theme/tokens.dart';
import 'package:vitap_pulse/features/auth/view/pages/semester_selection_page.dart';
import 'package:vitap_pulse/features/auth/viewmodel/auth_viewmodel.dart';
import 'package:vitap_pulse/features/auth/viewmodel/semester_viewmodel.dart';
import 'package:vitap_pulse/features/dashboard/model/dashboard_data.dart';
import 'package:vitap_pulse/features/dashboard/viewmodel/dashboard_viewmodel.dart';

/// Google Pixel Settings-inspired Student Profile page with Material You
/// Theme & Color Palette customization.
class ProfilePage extends ConsumerWidget {
  final DashboardData? data;

  const ProfilePage({
    super.key,
    this.data,
  });

  String _getInitials(String name) {
    final parts = name.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty || parts[0].isEmpty) return 'ST';
    if (parts.length == 1) {
      return parts[0].substring(0, parts[0].length >= 2 ? 2 : 1).toUpperCase();
    }
    return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
  }

  void _showThemeBottomSheet(
    BuildContext context,
    WidgetRef ref,
    ThemeMode currentMode,
  ) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) {
        return LiquidGlassSheet(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.gutter,
            8,
            AppSpacing.gutter,
            28,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const RoundedEyebrow('APPEARANCE'),
              const SizedBox(height: 8),
              Text(
                'Theme',
                style: sheetCtx.pageTitle.copyWith(fontSize: 22),
              ),
              const SizedBox(height: 4),
              Text(
                'Choose how VIT-AP Pulse looks on your device',
                style: sheetCtx.secondary,
              ),
              const SizedBox(height: 16),
              PixelGroupedList(
                children: [
                  _buildThemeOption(
                    sheetCtx,
                    ref,
                    index: 0,
                    total: 3,
                    title: 'Dark',
                    description: 'Calm, deep monochrome dark theme',
                    icon: Icons.dark_mode_outlined,
                    isSelected: currentMode == ThemeMode.dark,
                    onSelect: () => ref
                        .read(themeModeProvider.notifier)
                        .setThemeMode(ThemeMode.dark),
                  ),
                  _buildThemeOption(
                    sheetCtx,
                    ref,
                    index: 1,
                    total: 3,
                    title: 'Light',
                    description: 'Clean, high-contrast light theme',
                    icon: Icons.light_mode_outlined,
                    isSelected: currentMode == ThemeMode.light,
                    onSelect: () => ref
                        .read(themeModeProvider.notifier)
                        .setThemeMode(ThemeMode.light),
                  ),
                  _buildThemeOption(
                    sheetCtx,
                    ref,
                    index: 2,
                    total: 3,
                    title: 'System default',
                    description: 'Match system device settings',
                    icon: Icons.brightness_auto_outlined,
                    isSelected: currentMode == ThemeMode.system,
                    onSelect: () => ref
                        .read(themeModeProvider.notifier)
                        .setThemeMode(ThemeMode.system),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  void _showPaletteBottomSheet(
    BuildContext context,
    WidgetRef ref,
    AppSeedPalette currentPalette,
  ) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (sheetCtx) {
        return LiquidGlassSheet(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.gutter,
            8,
            AppSpacing.gutter,
            28,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const RoundedEyebrow('MATERIAL YOU'),
                const SizedBox(height: 8),
                Text(
                  'Color Palette',
                  style: sheetCtx.pageTitle.copyWith(fontSize: 22),
                ),
                const SizedBox(height: 4),
                Text(
                  'Use wallpaper dynamic colors or pick an accent seed',
                  style: sheetCtx.secondary,
                ),
                const SizedBox(height: 16),
                PixelGroupedList(
                  children: [
                    for (int i = 0; i < AppSeedPalette.values.length; i++)
                      _buildPaletteOption(
                        sheetCtx,
                        ref,
                        index: i,
                        total: AppSeedPalette.values.length,
                        palette: AppSeedPalette.values[i],
                        isSelected: currentPalette == AppSeedPalette.values[i],
                      ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildPaletteOption(
    BuildContext context,
    WidgetRef ref, {
    required int index,
    required int total,
    required AppSeedPalette palette,
    required bool isSelected,
  }) {
    final colors = context.colors;
    return PixelGroupedItem(
      index: index,
      total: total,
      color: isSelected ? colors.primaryContainer : context.surfaceWellColor,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      onTap: () {
        HapticFeedback.selectionClick();
        ref.read(seedPaletteProvider.notifier).setPalette(palette);
        Navigator.of(context).pop();
      },
      child: Row(
        children: [
          Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              color: palette.seedColor,
              shape: BoxShape.circle,
              border: Border.all(
                color: isSelected ? colors.onSurface : Colors.transparent,
                width: 2,
              ),
            ),
            child: palette == AppSeedPalette.dynamic
                ? Icon(Icons.auto_awesome_rounded,
                    size: 14, color: colors.onPrimary)
                : null,
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  palette.label,
                  style: TextStyle(
                    fontFamily: context.rowTitle.fontFamily,
                    fontSize: 16,
                    fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                    color: isSelected
                        ? colors.onPrimaryContainer
                        : context.textPrimaryColor,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  palette.subtitle,
                  style: context.secondary.copyWith(
                    color: isSelected
                        ? colors.onPrimaryContainer.withValues(alpha: 0.8)
                        : context.textSecondaryColor,
                  ),
                ),
              ],
            ),
          ),
          if (isSelected)
            Icon(
              Icons.check_circle_rounded,
              size: 20,
              color: colors.onPrimaryContainer,
            ),
        ],
      ),
    );
  }

  Widget _buildThemeOption(
    BuildContext context,
    WidgetRef ref, {
    required int index,
    required int total,
    required String title,
    required String description,
    required IconData icon,
    required bool isSelected,
    required VoidCallback onSelect,
  }) {
    final colors = context.colors;
    return PixelGroupedItem(
      index: index,
      total: total,
      color: isSelected ? colors.primaryContainer : context.surfaceWellColor,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      onTap: () {
        HapticFeedback.selectionClick();
        onSelect();
        Navigator.of(context).pop();
      },
      child: Row(
        children: [
          Icon(
            icon,
            size: 20,
            color: isSelected
                ? colors.onPrimaryContainer
                : context.iconGrayColor,
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontFamily: context.rowTitle.fontFamily,
                    fontSize: 16.5,
                    fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                    color: isSelected
                        ? colors.onPrimaryContainer
                        : context.textPrimaryColor,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  description,
                  style: context.secondary.copyWith(
                    color: isSelected
                        ? colors.onPrimaryContainer.withValues(alpha: 0.8)
                        : context.textSecondaryColor,
                  ),
                ),
              ],
            ),
          ),
          if (isSelected)
            Icon(
              Icons.check_circle_rounded,
              size: 20,
              color: colors.onPrimaryContainer,
            ),
        ],
      ),
    );
  }

  void _confirmSignOut(BuildContext context, WidgetRef ref) {
    final status = context.statusColors;
    showDialog<void>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        backgroundColor: dialogCtx.surfaceColor,
        shape: const RoundedRectangleBorder(borderRadius: AppRadii.heroBorder),
        title: Text(
          'Sign Out',
          style: TextStyle(
            fontFamily: dialogCtx.rowTitle.fontFamily,
            fontSize: 20,
            fontWeight: FontWeight.w600,
            color: dialogCtx.textPrimaryColor,
          ),
        ),
        content: Text(
          'Are you sure you want to sign out of your VTOP account?',
          style: TextStyle(
            fontFamily: dialogCtx.rowTitle.fontFamily,
            fontSize: 14,
            color: dialogCtx.textSecondaryColor,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(),
            child: Text(
              'Cancel',
              style: TextStyle(
                fontFamily: dialogCtx.rowTitle.fontFamily,
                fontSize: 14,
                color: dialogCtx.textSecondaryColor,
              ),
            ),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: status.destructive,
              foregroundColor: dialogCtx.colors.onError,
            ),
            onPressed: () {
              Navigator.of(dialogCtx).pop();
              Navigator.of(context).maybePop();
              ref.read(selectedSemesterProvider.notifier).clear();
              ref.read(authViewModelProvider.notifier).logout();
            },
            child: const Text('Sign Out'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dashboardState = ref.watch(dashboardViewModelProvider);
    final activeData = data ??
        switch (dashboardState) {
          AsyncData(:final value) => value,
          _ => null,
        };

    final profile = activeData?.profile ??
        const StudentProfile(
          applicationNumber: '',
          registrationNumber: '',
          studentName: 'Student',
          dob: '',
          gender: '',
          bloodGroup: '',
          email: '',
        );

    final selectedSemester = ref.watch(selectedSemesterProvider);
    final semesterName = selectedSemester?.name ?? 'Not selected';

    final effectiveGpa = activeData?.gradeHistory.effectiveCgpa ?? 0.0;
    final fallbackGpa = activeData?.gradeHistory.cgpa ?? 0.0;
    final displayGpa = effectiveGpa > 0.0 ? effectiveGpa : fallbackGpa;
    final gpaStr = displayGpa > 0.0 ? displayGpa.toStringAsFixed(2) : '--';
    final creditsEarned = activeData?.gradeHistory.creditsEarned ?? 0;

    final currentThemeMode = ref.watch(themeModeProvider);
    final currentPalette = ref.watch(seedPaletteProvider);
    final hapticsEnabled = ref.watch(hapticsEnabledProvider);

    final mentor = profile.mentorDetails;
    final colors = context.colors;
    final status = context.statusColors;

    return Scaffold(
      backgroundColor: context.canvasColor,
      body: SafeArea(
        child: PixelRefreshIndicator(
          onRefresh: () =>
              ref.read(dashboardViewModelProvider.notifier).refresh(),
          color: colors.primary,
          backgroundColor: context.surfaceColor,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(
              parent: BouncingScrollPhysics(),
            ),
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.gutter,
              vertical: 16,
            ),
            children: [
              // Header
              ScreenHeader(
                overline: 'STUDENT ACCOUNT',
                title: 'Profile',
                padding: EdgeInsets.zero,
                leading: RoundedIconButton(
                  icon: Icons.arrow_back_rounded,
                  onTap: () => Navigator.of(context).maybePop(),
                ),
                action: RoundedIconButton(
                  icon: Icons.refresh_rounded,
                  onTap: () =>
                      ref.read(dashboardViewModelProvider.notifier).refresh(),
                ),
              ),

              const SizedBox(height: AppSpacing.lg),

              // 1. Pixel Identity Hero Banner (primaryContainer)
              PixelEntrance(
                index: 0,
                child: Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: colors.primaryContainer,
                    borderRadius: AppRadii.heroBorder,
                  ),
                  child: Row(
                    children: [
                      PixelShapeBadge(
                        kind: PixelShapeKind.scallop12,
                        size: 62,
                        backgroundColor: colors.primary,
                        child: Text(
                          _getInitials(profile.studentName),
                          style: TextStyle(
                            fontFamily: context.pageTitle.fontFamily,
                            fontSize: 19,
                            fontWeight: FontWeight.w700,
                            color: colors.onPrimary,
                          ),
                        ),
                      ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            profile.studentName.isNotEmpty
                                ? profile.studentName
                                : 'Student Overview',
                            style: context.rowTitle.copyWith(
                              fontWeight: FontWeight.w700,
                              fontSize: 18,
                              color: colors.onPrimaryContainer,
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                          if (profile.registrationNumber.isNotEmpty) ...[
                            const SizedBox(height: 5),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 9,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: colors.primary,
                                borderRadius: AppRadii.pillBorder,
                              ),
                              child: Text(
                                profile.registrationNumber,
                                style: context.meta.copyWith(
                                  color: colors.onPrimary,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                          if (profile.email.isNotEmpty) ...[
                            const SizedBox(height: 4),
                            Text(
                              profile.email,
                              style: context.meta.copyWith(
                                color: colors.onPrimaryContainer
                                    .withValues(alpha: 0.8),
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              ),

              const SizedBox(height: AppSpacing.xl),

              // 2. Academic Overview Section
              const Align(
                alignment: Alignment.centerLeft,
                child: RoundedEyebrow('ACADEMIC OVERVIEW'),
              ),
              const SizedBox(height: 10),
              PixelGroupedList(
                children: [
                  PixelGroupedItem(
                    index: 0,
                    total: 2,
                    padding: const EdgeInsets.symmetric(horizontal: 18),
                    child: FlatRow(
                      showDivider: false,
                      title: 'Cumulative GPA',
                      subtitle: creditsEarned > 0
                          ? '$creditsEarned credits earned'
                          : null,
                      trailing: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: colors.primaryContainer,
                          borderRadius: AppRadii.pillBorder,
                        ),
                        child: Text(
                          gpaStr,
                          style: TextStyle(
                            fontFamily: context.rowTitle.fontFamily,
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: colors.onPrimaryContainer,
                            fontFeatures: const [
                              FontFeature.tabularFigures(),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  PixelGroupedItem(
                    index: 1,
                    total: 2,
                    padding: const EdgeInsets.symmetric(horizontal: 18),
                    onTap: () {
                      HapticFeedback.lightImpact();
                      SemesterSelectionPage.showAsBottomSheet(context);
                    },
                    child: FlatRow(
                      showDivider: false,
                      title: 'Active Semester',
                      subtitle: semesterName,
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'Switch',
                            style: context.secondary.copyWith(
                              color: colors.primary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(width: 2),
                          Icon(
                            Icons.chevron_right_rounded,
                            size: 16,
                            color: colors.primary,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),

              // 3. Student Details Section
              if (profile.applicationNumber.isNotEmpty ||
                  profile.dob.isNotEmpty ||
                  profile.gender.isNotEmpty ||
                  profile.bloodGroup.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.xl),
                const Align(
                  alignment: Alignment.centerLeft,
                  child: RoundedEyebrow('STUDENT DETAILS'),
                ),
                const SizedBox(height: 10),
                Builder(
                  builder: (_) {
                    final detailEntries = <(String, String)>[
                      if (profile.applicationNumber.isNotEmpty)
                        ('Application No.', profile.applicationNumber),
                      if (profile.dob.isNotEmpty)
                        ('Date of Birth', profile.dob),
                      if (profile.gender.isNotEmpty)
                        ('Gender', profile.gender),
                      if (profile.bloodGroup.isNotEmpty)
                        ('Blood Group', profile.bloodGroup),
                    ];
                    return PixelGroupedList(
                      children: [
                        for (int i = 0; i < detailEntries.length; i++)
                          PixelGroupedItem(
                            index: i,
                            total: detailEntries.length,
                            padding: const EdgeInsets.symmetric(horizontal: 18),
                            child: FlatRow(
                              showDivider: false,
                              title: detailEntries[i].$1,
                              trailing: Text(
                                detailEntries[i].$2,
                                style: context.secondary,
                              ),
                            ),
                          ),
                      ],
                    );
                  },
                ),
              ],

              // 4. Faculty Mentor Section
              if (mentor != null && mentor.facultyName.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.xl),
                const Align(
                  alignment: Alignment.centerLeft,
                  child: RoundedEyebrow('FACULTY MENTOR'),
                ),
                const SizedBox(height: 10),
                Builder(
                  builder: (_) {
                    final mentorItems = <Widget>[
                      FlatRow(
                        showDivider: false,
                        title: mentor.facultyName,
                        subtitle: [mentor.facultyDesignation, mentor.school]
                            .where((s) => s.isNotEmpty)
                            .join(' · '),
                      ),
                      if (mentor.cabin.isNotEmpty)
                        FlatRow(
                          showDivider: false,
                          title: 'Cabin',
                          trailing:
                              Text(mentor.cabin, style: context.secondary),
                        ),
                      if (mentor.facultyEmail.isNotEmpty)
                        FlatRow(
                          showDivider: false,
                          title: 'Email',
                          trailing: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 180),
                            child: Text(
                              mentor.facultyEmail,
                              style: context.secondary,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.end,
                            ),
                          ),
                        ),
                      if (mentor.facultyMobileNumber.isNotEmpty)
                        FlatRow(
                          showDivider: false,
                          title: 'Contact',
                          trailing: Text(
                            mentor.facultyMobileNumber,
                            style: context.secondary,
                          ),
                        ),
                    ];
                    return PixelGroupedList(
                      children: [
                        for (int i = 0; i < mentorItems.length; i++)
                          PixelGroupedItem(
                            index: i,
                            total: mentorItems.length,
                            padding: const EdgeInsets.symmetric(horizontal: 18),
                            child: mentorItems[i],
                          ),
                      ],
                    );
                  },
                ),
              ],

              const SizedBox(height: AppSpacing.xl),

              // 5. Appearance / Material You Section
              const Align(
                alignment: Alignment.centerLeft,
                child: RoundedEyebrow('APPEARANCE'),
              ),
              const SizedBox(height: 10),
              PixelGroupedList(
                children: [
                  PixelGroupedItem(
                    index: 0,
                    total: 3,
                    padding: const EdgeInsets.symmetric(horizontal: 18),
                    onTap: () {
                      Haptics.lightImpact();
                      _showThemeBottomSheet(context, ref, currentThemeMode);
                    },
                    child: FlatRow(
                      showDivider: false,
                      leading: Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          color: colors.secondaryContainer,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          switch (currentThemeMode) {
                            ThemeMode.light => Icons.light_mode_outlined,
                            ThemeMode.dark => Icons.dark_mode_outlined,
                            ThemeMode.system => Icons.brightness_auto_outlined,
                          },
                          size: 18,
                          color: colors.onSecondaryContainer,
                        ),
                      ),
                      title: 'Theme',
                      subtitle: switch (currentThemeMode) {
                        ThemeMode.light => 'Light',
                        ThemeMode.dark => 'Dark',
                        ThemeMode.system => 'System default',
                      },
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            switch (currentThemeMode) {
                              ThemeMode.light => 'Light',
                              ThemeMode.dark => 'Dark',
                              ThemeMode.system => 'System',
                            },
                            style: context.secondary,
                          ),
                          const SizedBox(width: 4),
                          Icon(
                            Icons.chevron_right_rounded,
                            size: 16,
                            color: context.textMetaColor,
                          ),
                        ],
                      ),
                    ),
                  ),
                  PixelGroupedItem(
                    index: 1,
                    total: 3,
                    padding: const EdgeInsets.symmetric(horizontal: 18),
                    onTap: () {
                      Haptics.lightImpact();
                      _showPaletteBottomSheet(context, ref, currentPalette);
                    },
                    child: FlatRow(
                      showDivider: false,
                      leading: Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          color: colors.primaryContainer,
                          shape: BoxShape.circle,
                        ),
                        alignment: Alignment.center,
                        child: Container(
                          width: 18,
                          height: 18,
                          decoration: BoxDecoration(
                            color: colors.primary,
                            shape: BoxShape.circle,
                          ),
                        ),
                      ),
                      title: 'Color Palette',
                      subtitle: currentPalette.label,
                      trailing: Icon(
                        Icons.chevron_right_rounded,
                        size: 16,
                        color: context.textMetaColor,
                      ),
                    ),
                  ),
                  PixelGroupedItem(
                    index: 2,
                    total: 3,
                    padding: const EdgeInsets.symmetric(horizontal: 18),
                    onTap: () => ref
                        .read(hapticsEnabledProvider.notifier)
                        .setEnabled(!hapticsEnabled),
                    child: FlatRow(
                      showDivider: false,
                      leading: Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          color: colors.secondaryContainer,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          Icons.vibration_rounded,
                          size: 18,
                          color: colors.onSecondaryContainer,
                        ),
                      ),
                      title: 'Haptics',
                      subtitle: 'Tactile feedback on interactions',
                      trailing: Switch(
                        value: hapticsEnabled,
                        onChanged: (val) => ref
                            .read(hapticsEnabledProvider.notifier)
                            .setEnabled(val),
                      ),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: AppSpacing.xl),

              // 6. Session Actions Section
              const Align(
                alignment: Alignment.centerLeft,
                child: RoundedEyebrow('SESSION'),
              ),
              const SizedBox(height: 10),
              PixelGroupedList(
                children: [
                  PixelGroupedItem(
                    index: 0,
                    total: 2,
                    padding: const EdgeInsets.symmetric(horizontal: 18),
                    onTap: () {
                      HapticFeedback.lightImpact();
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Syncing records with VTOP...'),
                          duration: Duration(seconds: 2),
                        ),
                      );
                      ref.read(dashboardViewModelProvider.notifier).refresh();
                    },
                    child: FlatRow(
                      showDivider: false,
                      leading: Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          color: colors.secondaryContainer,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          Icons.sync_rounded,
                          size: 18,
                          color: colors.onSecondaryContainer,
                        ),
                      ),
                      title: 'Sync Records',
                      subtitle: 'Force refresh attendance, timetable & marks',
                      trailing: Icon(
                        Icons.chevron_right_rounded,
                        size: 16,
                        color: context.textMetaColor,
                      ),
                    ),
                  ),
                  PixelGroupedItem(
                    index: 1,
                    total: 2,
                    padding: const EdgeInsets.symmetric(horizontal: 18),
                    onTap: () => _confirmSignOut(context, ref),
                    child: FlatRow(
                      showDivider: false,
                      leading: Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          color: status.destructiveContainer,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          Icons.logout_rounded,
                          size: 18,
                          color: status.destructive,
                        ),
                      ),
                      titleWidget: Text(
                        'Sign Out',
                        style: TextStyle(
                          fontFamily: context.rowTitle.fontFamily,
                          fontSize: 16.5,
                          fontWeight: FontWeight.w600,
                          color: status.destructive,
                        ),
                      ),
                      subtitle: 'Log out of VTOP on this device',
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 32),
            ],
          ),
        ),
      ),
    );
  }
}
