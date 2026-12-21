import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/app_theme_model.dart';
import '../../providers/auth_provider.dart';
import '../../providers/theme_provider.dart';
import '../../utils/constants.dart';

/// Sub-tabs shown inside the Settings menu.
enum SettingsTabSection { theme, defaultTab }

/// Settings view allowing each user to choose among 5 coordinated App Theme &
/// Weekly Schedule Share Image formats (`Theme` tab), and select their Default
/// Opening Tab (`Default Tab`).
class SettingsScreen extends StatelessWidget {
  final SettingsTabSection section;

  const SettingsScreen({
    super.key,
    this.section = SettingsTabSection.theme,
  });

  @override
  Widget build(BuildContext context) {
    final themeProvider = context.watch<ThemeProvider>();
    final auth = context.watch<AuthProvider>();
    final activeTheme = themeProvider.currentTheme;
    final defaultTab = themeProvider.defaultOpeningTab;

    final permittedTabs = DefaultOpeningTabOption.values
        .where((opt) => opt.isPermitted(auth.canView))
        .toList();

    return Scaffold(
      backgroundColor: activeTheme.background,
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.md),
        children: [
          if (section == SettingsTabSection.theme)
            // ── Theme Tab: 5 Theme Sets + Schedule Share Formats ───────────
            Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.silverLight),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x08000000),
                  blurRadius: 6,
                  offset: Offset(0, 2),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: activeTheme.softTint,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(
                        Icons.palette_rounded,
                        color: activeTheme.primary,
                        size: 22,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'App Theme & Schedule Share Format',
                            style: TextStyle(
                              fontSize: 16.5,
                              fontWeight: FontWeight.w800,
                              color: activeTheme.primaryDark,
                            ),
                          ),
                          const SizedBox(height: 2),
                          const Text(
                            'Select one of 5 theme sets. Both the app palette and Weekly Schedule share image format update automatically.',
                            style: TextStyle(
                              fontSize: 12,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                LayoutBuilder(
                  builder: (context, constraints) {
                    final isWide = constraints.maxWidth >= 680;
                    if (!isWide) {
                      return Column(
                        children: [
                          for (int i = 0; i < AppThemePresets.all.length; i++) ...[
                            if (i > 0) const SizedBox(height: 10),
                            _ThemeOptionCard(
                              preset: AppThemePresets.all[i],
                              isSelected:
                                  AppThemePresets.all[i].id == activeTheme.id,
                              onTap: () => _selectTheme(
                                context,
                                AppThemePresets.all[i],
                                themeProvider,
                                auth,
                              ),
                            ),
                          ],
                        ],
                      );
                    }
                    final cardWidth = (constraints.maxWidth - 12) / 2;
                    return Wrap(
                      spacing: 12,
                      runSpacing: 12,
                      children: AppThemePresets.all
                          .map(
                            (preset) => SizedBox(
                              width: cardWidth,
                              child: _ThemeOptionCard(
                                preset: preset,
                                isSelected: preset.id == activeTheme.id,
                                onTap: () => _selectTheme(
                                  context,
                                  preset,
                                  themeProvider,
                                  auth,
                                ),
                              ),
                            ),
                          )
                          .toList(),
                    );
                  },
                ),
              ],
            ),
          )
          else
            // ── Default Tab: Default Opening Tab Selection ─────────────────
            Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.silverLight),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x08000000),
                  blurRadius: 6,
                  offset: Offset(0, 2),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: activeTheme.softTint,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(
                        Icons.home_rounded,
                        color: activeTheme.primary,
                        size: 22,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Default Opening Tab',
                            style: TextStyle(
                              fontSize: 16.5,
                              fontWeight: FontWeight.w800,
                              color: activeTheme.primaryDark,
                            ),
                          ),
                          const SizedBox(height: 2),
                          const Text(
                            'Choose which screen opens automatically when you launch the app.',
                            style: TextStyle(
                              fontSize: 12,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                if (permittedTabs.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 12),
                    child: Text(
                      'No tabs assigned to your account yet.',
                      style: TextStyle(
                        fontSize: 13,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  )
                else
                  Column(
                    children: [
                      for (int i = 0; i < permittedTabs.length; i++) ...[
                        if (i > 0) const SizedBox(height: 8),
                        _DefaultTabOptionTile(
                          option: permittedTabs[i],
                          displayTitle: (permittedTabs[i] ==
                                      DefaultOpeningTabOption.scheduleAll &&
                                  !auth.isAdmin)
                              ? 'Schedule • My Schedules'
                              : permittedTabs[i].title,
                          isSelected: permittedTabs[i] == defaultTab,
                          theme: activeTheme,
                          onTap: () => _selectDefaultTab(
                            context,
                            permittedTabs[i],
                            themeProvider,
                            auth,
                          ),
                        ),
                      ],
                    ],
                  ),
              ],
            ),
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }

  Future<void> _selectTheme(
    BuildContext context,
    AppThemePreset preset,
    ThemeProvider themeProvider,
    AuthProvider auth,
  ) async {
    await themeProvider.setTheme(
      preset,
      userId: auth.currentUserId,
      onProfileUpdated: auth.updateProfileLocally,
    );
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Applied "${preset.name}" theme & ${preset.shareFormatName}',
        ),
        backgroundColor: preset.primary,
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  Future<void> _selectDefaultTab(
    BuildContext context,
    DefaultOpeningTabOption option,
    ThemeProvider themeProvider,
    AuthProvider auth,
  ) async {
    await themeProvider.setDefaultOpeningTab(
      option,
      userId: auth.currentUserId,
      onProfileUpdated: auth.updateProfileLocally,
    );
    if (!context.mounted) return;
    final label =
        (option == DefaultOpeningTabOption.scheduleAll && !auth.isAdmin)
            ? 'Schedule • My Schedules'
            : option.title;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Default opening tab set to "$label"'),
        backgroundColor: themeProvider.currentTheme.primary,
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 2),
      ),
    );
  }
}

class _ThemeOptionCard extends StatelessWidget {
  final AppThemePreset preset;
  final bool isSelected;
  final VoidCallback onTap;

  const _ThemeOptionCard({
    required this.preset,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: isSelected
          ? preset.softTint.withValues(alpha: 0.35)
          : AppColors.surfaceSilver,
      borderRadius: BorderRadius.circular(12),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: isSelected ? preset.primary : AppColors.silverLight,
              width: isSelected ? 2 : 1,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  // Theme swatch dots
                  Container(
                    width: 20,
                    height: 20,
                    decoration: BoxDecoration(
                      color: preset.primary,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 4),
                  Container(
                    width: 14,
                    height: 14,
                    decoration: BoxDecoration(
                      color: preset.accentDark,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 4),
                  Container(
                    width: 14,
                    height: 14,
                    decoration: BoxDecoration(
                      color: preset.softTint,
                      shape: BoxShape.circle,
                      border: Border.all(color: preset.primary, width: 1),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          preset.name,
                          style: TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w800,
                            color: preset.primaryDark,
                          ),
                        ),
                        Text(
                          '${preset.subtitle} • ${preset.shareFormatName}',
                          style: const TextStyle(
                            fontSize: 11,
                            color: AppColors.textSecondary,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  Icon(
                    isSelected
                        ? Icons.check_circle_rounded
                        : Icons.radio_button_unchecked_rounded,
                    color: isSelected ? preset.primary : AppColors.silverMuted,
                    size: 22,
                  ),
                ],
              ),
              const SizedBox(height: 10),
              // Miniature Share Card Format Preview (Name-only header)
              _MiniSharePreview(preset: preset),
            ],
          ),
        ),
      ),
    );
  }
}

class _MiniSharePreview extends StatelessWidget {
  final AppThemePreset preset;

  const _MiniSharePreview({required this.preset});

  @override
  Widget build(BuildContext context) {
    Widget headerWidget;
    switch (preset.key) {
      case AppThemeKey.forest:
        headerWidget = Padding(
          padding: const EdgeInsets.fromLTRB(8, 6, 8, 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Engineer Name',
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF263238),
                ),
              ),
              const SizedBox(height: 2),
              Container(
                width: 72,
                height: 2,
                color: preset.accentDark,
              ),
            ],
          ),
        );
        break;
      case AppThemeKey.ocean:
        headerWidget = Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [preset.primaryDark, preset.primary, preset.primaryLight],
            ),
          ),
          child: const Text(
            'Engineer Name',
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
              color: Colors.white,
            ),
          ),
        );
        break;
      case AppThemeKey.indigo:
        headerWidget = Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
          decoration: BoxDecoration(
            color: const Color(0xFFEEF2FF),
            border: Border(left: BorderSide(color: preset.primary, width: 4)),
          ),
          child: Text(
            'Engineer Name',
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w800,
              color: preset.primaryDark,
            ),
          ),
        );
        break;
      case AppThemeKey.crimson:
        headerWidget = Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
              color: const Color(0xFF1E293B),
              child: const Text(
                'Engineer Name',
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                ),
              ),
            ),
            Container(height: 2.5, color: preset.primaryLight),
          ],
        );
        break;
      case AppThemeKey.bronze:
        headerWidget = Padding(
          padding: const EdgeInsets.fromLTRB(8, 5, 8, 4),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: preset.softTint,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: preset.primaryLight.withValues(alpha: 0.5)),
            ),
            child: Text(
              'Engineer Name',
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w800,
                color: preset.primaryDark,
              ),
            ),
          ),
        );
        break;
    }

    return Container(
      decoration: BoxDecoration(
        color: preset.key == AppThemeKey.bronze
            ? const Color(0xFFFFFDF9)
            : Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: preset.key == AppThemeKey.bronze
              ? preset.primaryLight.withValues(alpha: 0.7)
              : AppColors.silverLight,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          headerWidget,
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: preset.todayTint,
              border: const Border(
                top: BorderSide(color: AppColors.silverLight, width: 0.8),
              ),
            ),
            child: Row(
              children: [
                Text(
                  '08-12-2026, Tue',
                  maxLines: 1,
                  style: TextStyle(
                    fontSize: 9.5,
                    fontWeight: FontWeight.w700,
                    color: preset.key == AppThemeKey.crimson
                        ? const Color(0xFF1E293B)
                        : preset.accent,
                  ),
                ),
                const SizedBox(width: 6),
                const Text(
                  '|',
                  style: TextStyle(fontSize: 9.5, color: AppColors.silverBorder),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'OLD WASHERMANPET',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 9.5,
                      fontWeight: FontWeight.w700,
                      color: preset.key == AppThemeKey.crimson
                          ? preset.primary
                          : preset.accentDark,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _DefaultTabOptionTile extends StatelessWidget {
  final DefaultOpeningTabOption option;
  final String displayTitle;
  final bool isSelected;
  final AppThemePreset theme;
  final VoidCallback onTap;

  const _DefaultTabOptionTile({
    required this.option,
    required this.displayTitle,
    required this.isSelected,
    required this.theme,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: isSelected
          ? theme.softTint.withValues(alpha: 0.45)
          : AppColors.surfaceSilver,
      borderRadius: BorderRadius.circular(10),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: isSelected ? theme.primary : AppColors.silverLight,
              width: isSelected ? 1.5 : 1,
            ),
          ),
          child: Row(
            children: [
              Icon(
                option.icon,
                size: 19,
                color: isSelected ? theme.primary : AppColors.silverDark,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  displayTitle,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                    color: isSelected
                        ? theme.primaryDark
                        : AppColors.textPrimary,
                  ),
                ),
              ),
              Icon(
                isSelected
                    ? Icons.check_circle_rounded
                    : Icons.radio_button_unchecked_rounded,
                size: 20,
                color: isSelected ? theme.primary : AppColors.silverMuted,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
