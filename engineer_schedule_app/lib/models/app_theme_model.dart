import 'package:flutter/material.dart';
import 'user_permissions_model.dart';

/// Identifiers for the 5 coordinated App Theme & Schedule Share Format sets.
enum AppThemeKey { forest, ocean, indigo, crimson, bronze }

/// Visual specification for one of the 5 App Theme + Schedule Share Card styles.
class AppThemePreset {
  final AppThemeKey key;
  final String id;
  final String name;
  final String subtitle;
  final String shareFormatName;
  final Color primary;
  final Color primaryDark;
  final Color primaryLight;
  final Color secondaryAccent;
  final Color softTint;
  final Color background;
  final Color accent;
  final Color accentDark;
  final Color accentLight;
  final Color todayTint;

  const AppThemePreset({
    required this.key,
    required this.id,
    required this.name,
    required this.subtitle,
    required this.shareFormatName,
    required this.primary,
    required this.primaryDark,
    required this.primaryLight,
    required this.secondaryAccent,
    required this.softTint,
    required this.background,
    required this.accent,
    required this.accentDark,
    required this.accentLight,
    required this.todayTint,
  });
}

/// Built-in 5 theme sets shared across the App UI and Weekly Schedule Share Images.
class AppThemePresets {
  AppThemePresets._();

  static const AppThemePreset forest = AppThemePreset(
    key: AppThemeKey.forest,
    id: 'forest',
    name: 'Forest Emerald',
    subtitle: 'Deep Pine Green & Silver',
    shareFormatName: 'Format 1 • Classic Warm',
    primary: Color(0xFF1B4332),
    primaryDark: Color(0xFF081C15),
    primaryLight: Color(0xFF2D6A4F),
    secondaryAccent: Color(0xFF40916C),
    softTint: Color(0xFFD8F3DC),
    background: Color(0xFFF1F5F9),
    accent: Color(0xFFD97706),
    accentDark: Color(0xFFE65100),
    accentLight: Color(0xFFFEF3C7),
    todayTint: Color(0xFFFFFBEB),
  );

  static const AppThemePreset ocean = AppThemePreset(
    key: AppThemeKey.ocean,
    id: 'ocean',
    name: 'Ocean Cobalt',
    subtitle: 'Deep Navy & Ice Blue',
    shareFormatName: 'Format 2 • Cobalt Banner',
    primary: Color(0xFF0F3460),
    primaryDark: Color(0xFF071A36),
    primaryLight: Color(0xFF1D4ED8),
    secondaryAccent: Color(0xFF0284C7),
    softTint: Color(0xFFDBEAFE),
    background: Color(0xFFF0F6FC),
    accent: Color(0xFF0284C7),
    accentDark: Color(0xFF0369A1),
    accentLight: Color(0xFFE0F2FE),
    todayTint: Color(0xFFEFF6FF),
  );

  static const AppThemePreset indigo = AppThemePreset(
    key: AppThemeKey.indigo,
    id: 'indigo',
    name: 'Royal Indigo',
    subtitle: 'Imperial Indigo & Violet',
    shareFormatName: 'Format 3 • Indigo Ribbon',
    primary: Color(0xFF3730A3),
    primaryDark: Color(0xFF1E1B4B),
    primaryLight: Color(0xFF4F46E5),
    secondaryAccent: Color(0xFF7C3AED),
    softTint: Color(0xFFE0E7FF),
    background: Color(0xFFF5F3FF),
    accent: Color(0xFF7C3AED),
    accentDark: Color(0xFF5B21B6),
    accentLight: Color(0xFFEDE9FE),
    todayTint: Color(0xFFEDE9FE),
  );

  static const AppThemePreset crimson = AppThemePreset(
    key: AppThemeKey.crimson,
    id: 'crimson',
    name: 'Crimson Slate',
    subtitle: 'Executive Crimson & Slate',
    shareFormatName: 'Format 4 • Dark Contrast',
    primary: Color(0xFF991B1B),
    primaryDark: Color(0xFF450A0A),
    primaryLight: Color(0xFFDC2626),
    secondaryAccent: Color(0xFFB91C1C),
    softTint: Color(0xFFFEE2E2),
    background: Color(0xFFF8FAFC),
    accent: Color(0xFFD97706),
    accentDark: Color(0xFFB45309),
    accentLight: Color(0xFFFEF3C7),
    todayTint: Color(0xFFFEF2F2),
  );

  static const AppThemePreset bronze = AppThemePreset(
    key: AppThemeKey.bronze,
    id: 'bronze',
    name: 'Teak & Amber',
    subtitle: 'Warm Bronze & Cream',
    shareFormatName: 'Format 5 • Framed Cream',
    primary: Color(0xFF78350F),
    primaryDark: Color(0xFF451A03),
    primaryLight: Color(0xFFB45309),
    secondaryAccent: Color(0xFF059669),
    softTint: Color(0xFFFEF3C7),
    background: Color(0xFFFAF7F2),
    accent: Color(0xFF059669),
    accentDark: Color(0xFF047857),
    accentLight: Color(0xFFD1FAE5),
    todayTint: Color(0xFFECFDF5),
  );

  static const List<AppThemePreset> all = [
    forest,
    ocean,
    indigo,
    crimson,
    bronze,
  ];

  static AppThemePreset fromId(String? id) {
    if (id == null || id.trim().isEmpty) return forest;
    final norm = id.trim().toLowerCase();
    for (final preset in all) {
      if (preset.id == norm) return preset;
    }
    return forest;
  }
}

/// Selectable startup opening destination configured in Settings.
enum DefaultOpeningTabOption {
  notesMaintenance,
  notesKeep,
  scheduleWeekly,
  scheduleMonthly,
  scheduleAll,
  zonalComplaints,
  zonalCash,
  divisionComplaints,
  maintenanceSiteView,
  maintenanceOverview,
  adminUsers,
  adminSiteMasters,
  settingsSites,
}

extension DefaultOpeningTabMetadata on DefaultOpeningTabOption {
  String get key {
    switch (this) {
      case DefaultOpeningTabOption.notesMaintenance:
        return 'notes_maintenance';
      case DefaultOpeningTabOption.notesKeep:
        return 'notes_keep';
      case DefaultOpeningTabOption.scheduleWeekly:
        return 'schedule_weekly';
      case DefaultOpeningTabOption.scheduleMonthly:
        return 'schedule_monthly';
      case DefaultOpeningTabOption.scheduleAll:
        return 'schedule_all';
      case DefaultOpeningTabOption.zonalComplaints:
        return 'zonal_complaints';
      case DefaultOpeningTabOption.zonalCash:
        return 'zonal_cash';
      case DefaultOpeningTabOption.divisionComplaints:
        return 'division_complaints';
      case DefaultOpeningTabOption.maintenanceSiteView:
        return 'maintenance_site_view';
      case DefaultOpeningTabOption.maintenanceOverview:
        return 'maintenance_overview';
      case DefaultOpeningTabOption.adminUsers:
        return 'admin_users';
      case DefaultOpeningTabOption.adminSiteMasters:
        return 'admin_site_masters';
      case DefaultOpeningTabOption.settingsSites:
        return 'settings_sites';
    }
  }

  String get title {
    switch (this) {
      case DefaultOpeningTabOption.notesMaintenance:
        return 'Notes • Maintenance Notes';
      case DefaultOpeningTabOption.notesKeep:
        return 'Notes • Keep Notes';
      case DefaultOpeningTabOption.scheduleWeekly:
        return 'Schedule • Weekly View';
      case DefaultOpeningTabOption.scheduleMonthly:
        return 'Schedule • Monthly View';
      case DefaultOpeningTabOption.scheduleAll:
        return 'Schedule • All Schedules';
      case DefaultOpeningTabOption.zonalComplaints:
        return 'My Data • Maintenance Tracker • Complaint Log';
      case DefaultOpeningTabOption.zonalCash:
        return 'My Data • Cash Checking';
      case DefaultOpeningTabOption.divisionComplaints:
        return 'My Data • Maintenance Tracker • Complaint Log';
      case DefaultOpeningTabOption.maintenanceSiteView:
        return 'My Data • Maintenance Tracker • Site View';
      case DefaultOpeningTabOption.maintenanceOverview:
        return 'My Data • Maintenance Tracker • Overview';
      case DefaultOpeningTabOption.adminUsers:
        return 'Admin Menu • Users';
      case DefaultOpeningTabOption.adminSiteMasters:
        return 'Admin Menu • Site Masters';
      case DefaultOpeningTabOption.settingsSites:
        return 'Admin Menu • Site Masters';
    }
  }

  AppTab? get requiredPermissionTab {
    switch (this) {
      case DefaultOpeningTabOption.notesMaintenance:
        return AppTab.maintenanceNotes;
      case DefaultOpeningTabOption.notesKeep:
        return AppTab.keepNotes;
      case DefaultOpeningTabOption.scheduleWeekly:
      case DefaultOpeningTabOption.scheduleMonthly:
      case DefaultOpeningTabOption.scheduleAll:
        return AppTab.schedule;
      case DefaultOpeningTabOption.zonalComplaints:
        return AppTab.zonalComplaints;
      case DefaultOpeningTabOption.zonalCash:
        return AppTab.zonalCash;
      case DefaultOpeningTabOption.divisionComplaints:
      case DefaultOpeningTabOption.maintenanceSiteView:
      case DefaultOpeningTabOption.maintenanceOverview:
        return AppTab.divisionComplaints;
      case DefaultOpeningTabOption.adminUsers:
        return AppTab.adminUsers;
      case DefaultOpeningTabOption.adminSiteMasters:
        return AppTab.adminSites;
      case DefaultOpeningTabOption.settingsSites:
        return null;
    }
  }

  bool isPermitted(bool Function(AppTab) canView) {
    if (this == DefaultOpeningTabOption.zonalComplaints ||
        this == DefaultOpeningTabOption.settingsSites) {
      return false;
    }
    final tab = requiredPermissionTab;
    return tab == null || canView(tab);
  }

  IconData get icon {
    switch (this) {
      case DefaultOpeningTabOption.maintenanceSiteView:
        return Icons.manage_search_rounded;
      case DefaultOpeningTabOption.maintenanceOverview:
        return Icons.dashboard_outlined;
      case DefaultOpeningTabOption.adminSiteMasters:
        return Icons.table_chart_outlined;
      default:
        return requiredPermissionTab?.icon ?? Icons.location_city_rounded;
    }
  }

  static DefaultOpeningTabOption fromKey(String? raw) {
    if (raw == null || raw.trim().isEmpty) {
      return DefaultOpeningTabOption.notesMaintenance;
    }
    final norm = raw.trim().toLowerCase();
    if (norm == 'zonal_complaints') {
      return DefaultOpeningTabOption.divisionComplaints;
    }
    if (norm == 'admin_sites' || norm == 'settings_sites') {
      return DefaultOpeningTabOption.adminSiteMasters;
    }
    for (final opt in DefaultOpeningTabOption.values) {
      if (opt.key == norm) return opt;
    }
    return DefaultOpeningTabOption.notesMaintenance;
  }
}
