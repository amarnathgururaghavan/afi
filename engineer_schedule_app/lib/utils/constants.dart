import 'package:flutter/material.dart';
import '../models/app_theme_model.dart';

// ─── Supabase Configuration ───────────────────────────────────────────────────
// Project: Project 01 (dxnhamtphxfehdjjuepr)
const String supabaseUrl = 'https://dxnhamtphxfehdjjuepr.supabase.co';
const String supabaseAnonKey =
    'sb_publishable_mpNENrjciuqRq4Jb4amg9A_Xe5u0rnv';

// ─── App Info ─────────────────────────────────────────────────────────────────
const String appName = '@F!';
const String appVersion = '1.0.0';

// ─── Predefined Sites List ──────────────────────────────────────────────────
const List<String> kPredefinedSites = [
  'OLD WASHERMANPET',
  'THIRUVALLUR',
  'VYASARPADI',
  'AVADI',
  'NEMAM',
  'POTHERI',
  'EGMORE',
  'SHOLINGANALLUR',
  'WIMCO NAGAR',
  'THIRUNINDRAVUR',
  'MADURAVOYAL',
  'WEST TAMBARAM',
  'KANCHEEPURAM',
  'PUDUPET',
  'SEMBIUM',
  'VALASARAVAKKAM',
  'TONDAIRPET',
  'KARNATAKA',
  'ISUZU',
  'HIGH TEMP',
  'LEAVE',
  'REDHILLS',
];

// ─── Colors (Theme-Driven Palette) ────────────────────────────────────────────
class AppColors {
  AppColors._();

  static AppThemePreset activeTheme = AppThemePresets.forest;

  // Dynamic Theme Palette
  static Color get primary => activeTheme.primary;
  static Color get primaryLight => activeTheme.primaryLight;
  static Color get primaryDark => activeTheme.primaryDark;
  static Color get forestEmerald => activeTheme.secondaryAccent;
  static Color get forestMint => activeTheme.softTint;

  // Accent Colors
  static Color get accent => activeTheme.accent;
  static Color get accentOrange => activeTheme.accentDark;
  static Color get accentLight => activeTheme.accentLight;

  // Silver & Metallic Platinum
  static Color get background => activeTheme.background;
  static const Color surface = Color(0xFFFFFFFF);        // Clean Pure White Card
  static const Color surfaceSilver = Color(0xFFF8FAFC);  // Soft Metallic Silver Tint
  static const Color silverBorder = Color(0xFFCBD5E1);   // Polished Silver Border
  static const Color silverLight = Color(0xFFE2E8F0);    // Light Silver Divider
  static const Color silverMuted = Color(0xFF94A3B8);    // Muted Metallic Slate
  static const Color silverDark = Color(0xFF64748B);     // Slate Silver
  static const Color accentSilver = Color(0xFFE2E8F0);   // Metallic Accent Silver

  // Functional Colors
  static const Color error = Color(0xFFDC2626);          // Red 600
  static const Color errorLight = Color(0xFFFEE2E2);     // Soft Red 100
  static const Color success = Color(0xFF16A34A);        // Green 600
  static const Color successLight = Color(0xFFDCFCE7);   // Soft Green 100
  static const Color warning = Color(0xFFD97706);        // Amber 600
  static const Color textPrimary = Color(0xFF0F172A);    // Deep Charcoal / Slate 900
  static const Color textSecondary = Color(0xFF475569);  // Slate 600
  static const Color divider = Color(0xFFE2E8F0);        // Silver Divider
  static const Color cardShadow = Color(0x140F172A);     // 8% Slate Shadow
}

// ─── Text Styles ──────────────────────────────────────────────────────────────
class AppTextStyles {
  AppTextStyles._();

  static const TextStyle heading1 = TextStyle(
    fontSize: 28,
    fontWeight: FontWeight.w700,
    color: AppColors.textPrimary,
    letterSpacing: -0.5,
  );

  static const TextStyle heading2 = TextStyle(
    fontSize: 22,
    fontWeight: FontWeight.w600,
    color: AppColors.textPrimary,
    letterSpacing: -0.3,
  );

  static const TextStyle heading3 = TextStyle(
    fontSize: 18,
    fontWeight: FontWeight.w600,
    color: AppColors.textPrimary,
  );

  static const TextStyle bodyLarge = TextStyle(
    fontSize: 16,
    fontWeight: FontWeight.w400,
    color: AppColors.textPrimary,
    height: 1.5,
  );

  static const TextStyle bodyMedium = TextStyle(
    fontSize: 14,
    fontWeight: FontWeight.w400,
    color: AppColors.textPrimary,
    height: 1.4,
  );

  static const TextStyle bodySmall = TextStyle(
    fontSize: 12,
    fontWeight: FontWeight.w400,
    color: AppColors.textSecondary,
    height: 1.3,
  );

  static const TextStyle button = TextStyle(
    fontSize: 14,
    fontWeight: FontWeight.w600,
    letterSpacing: 0.5,
  );

  static const TextStyle caption = TextStyle(
    fontSize: 12,
    fontWeight: FontWeight.w500,
    color: AppColors.textSecondary,
    letterSpacing: 0.2,
  );

  static const TextStyle label = TextStyle(
    fontSize: 13,
    fontWeight: FontWeight.w500,
    color: AppColors.textSecondary,
  );
}

// ─── Padding & Spacing ────────────────────────────────────────────────────────
class AppSpacing {
  AppSpacing._();

  static const double xs = 4.0;
  static const double sm = 8.0;
  static const double md = 16.0;
  static const double lg = 24.0;
  static const double xl = 32.0;
  static const double xxl = 48.0;
}

// ─── Border Radius ────────────────────────────────────────────────────────────
class AppRadius {
  AppRadius._();

  static const double sm = 8.0;
  static const double md = 12.0;
  static const double lg = 16.0;
  static const double xl = 24.0;
  static const double circular = 100.0;
}

// ─── Database Table Names ─────────────────────────────────────────────────────
class DbTables {
  DbTables._();

  static const String profiles = 'profiles';
  static const String schedules = 'schedules';
  static const String scheduleSites = 'schedule_sites';
  static const String maintenanceNotes = 'maintenance_notes';
  static const String keepNotes = 'keep_notes';
  static const String managedSites = 'managed_sites';
  static const String siteMaster = 'site_master';
}

// ─── User Roles ───────────────────────────────────────────────────────────────
class UserRoles {
  UserRoles._();

  static const String admin = 'admin';
  static const String user = 'user';
}
