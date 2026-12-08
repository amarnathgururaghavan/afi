import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/app_theme_model.dart';
import '../models/profile_model.dart';
import '../services/supabase_service.dart';
import '../utils/constants.dart';

/// Manages the selected 5-theme preset, matching Weekly Schedule share format,
/// and the user's preferred Default Opening Tab with local & Supabase sync.
class ThemeProvider extends ChangeNotifier {
  static const String _prefThemeKey = 'app_preferred_theme';
  static const String _prefDefaultTabKey = 'app_default_opening_tab';

  final SupabaseService? _supabaseService;
  final bool _enablePersistence;

  AppThemePreset _currentTheme;
  DefaultOpeningTabOption _defaultOpeningTab;
  bool _isSaving = false;

  ThemeProvider({
    AppThemePreset initialTheme = AppThemePresets.forest,
    DefaultOpeningTabOption initialDefaultTab =
        DefaultOpeningTabOption.notesMaintenance,
    SupabaseService? supabaseService,
    bool enablePersistence = true,
  })  : _currentTheme = initialTheme,
        _defaultOpeningTab = initialDefaultTab,
        _supabaseService = supabaseService,
        _enablePersistence = enablePersistence {
    AppColors.activeTheme = _currentTheme;
  }

  AppThemePreset get currentTheme => _currentTheme;
  DefaultOpeningTabOption get defaultOpeningTab => _defaultOpeningTab;
  bool get isSaving => _isSaving;

  SupabaseService _resolveService() => _supabaseService ?? SupabaseService();

  /// Loads saved preferences from SharedPreferences cleanly before first paint.
  Future<void> loadFromPrefs() async {
    if (!_enablePersistence) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final savedThemeId = prefs.getString(_prefThemeKey);
      final savedTabKey = prefs.getString(_prefDefaultTabKey);

      bool changed = false;
      if (savedThemeId != null) {
        final resolved = AppThemePresets.fromId(savedThemeId);
        if (resolved.id != _currentTheme.id) {
          _currentTheme = resolved;
          AppColors.activeTheme = resolved;
          changed = true;
        }
      }
      if (savedTabKey != null) {
        final resolvedTab = DefaultOpeningTabMetadata.fromKey(savedTabKey);
        if (resolvedTab != _defaultOpeningTab) {
          _defaultOpeningTab = resolvedTab;
          changed = true;
        }
      }
      if (changed) notifyListeners();
    } catch (_) {
      // Ignore storage errors (e.g. headless widget tests without platform channel).
    }
  }

  /// Hydrates preferences from the signed-in Supabase profile if stored there.
  Future<void> syncFromProfile(ProfileModel? profile) async {
    if (profile == null) return;
    bool changed = false;

    if (profile.preferredTheme != null &&
        profile.preferredTheme!.trim().isNotEmpty) {
      final resolved = AppThemePresets.fromId(profile.preferredTheme);
      if (resolved.id != _currentTheme.id) {
        _currentTheme = resolved;
        AppColors.activeTheme = resolved;
        changed = true;
      }
    }

    if (profile.defaultOpeningTab != null &&
        profile.defaultOpeningTab!.trim().isNotEmpty) {
      final resolvedTab =
          DefaultOpeningTabMetadata.fromKey(profile.defaultOpeningTab);
      if (resolvedTab != _defaultOpeningTab) {
        _defaultOpeningTab = resolvedTab;
        changed = true;
      }
    }

    if (changed) {
      notifyListeners();
    }

    if (_enablePersistence) {
      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(_prefThemeKey, _currentTheme.id);
        await prefs.setString(_prefDefaultTabKey, _defaultOpeningTab.key);
      } catch (_) {}
    }
  }

  /// Selects one of the 5 App Theme + Schedule Share Format sets and persists it.
  Future<void> setTheme(
    AppThemePreset preset, {
    String? userId,
    void Function(ProfileModel updated)? onProfileUpdated,
  }) async {
    if (_currentTheme.id == preset.id) return;
    _currentTheme = preset;
    AppColors.activeTheme = preset;
    notifyListeners();

    if (_enablePersistence) {
      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(_prefThemeKey, preset.id);
      } catch (_) {}
    }

    if (userId != null && userId.isNotEmpty) {
      _isSaving = true;
      notifyListeners();
      try {
        final updated = await _resolveService().updateUserPreferences(
          userId: userId,
          preferredTheme: preset.id,
        );
        onProfileUpdated?.call(updated);
      } catch (_) {
        // Local theme preference remains saved even if network fails.
      } finally {
        _isSaving = false;
        notifyListeners();
      }
    }
  }

  /// Selects the default opening tab and persists it locally & to Supabase profile.
  Future<void> setDefaultOpeningTab(
    DefaultOpeningTabOption tab, {
    String? userId,
    void Function(ProfileModel updated)? onProfileUpdated,
  }) async {
    if (_defaultOpeningTab == tab) return;
    _defaultOpeningTab = tab;
    notifyListeners();

    if (_enablePersistence) {
      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(_prefDefaultTabKey, tab.key);
      } catch (_) {}
    }

    if (userId != null && userId.isNotEmpty) {
      _isSaving = true;
      notifyListeners();
      try {
        final updated = await _resolveService().updateUserPreferences(
          userId: userId,
          defaultOpeningTab: tab.key,
        );
        onProfileUpdated?.call(updated);
      } catch (_) {
        // Local default tab preference remains saved even if network fails.
      } finally {
        _isSaving = false;
        notifyListeners();
      }
    }
  }

  /// Builds Material 3 ThemeData matching the selected [AppThemePreset].
  ThemeData buildThemeData() {
    final t = _currentTheme;
    final colorScheme = ColorScheme.fromSeed(
      seedColor: t.primary,
      primary: t.primary,
      secondary: t.accent,
      surface: AppColors.surface,
      surfaceContainerHighest: t.softTint,
      error: AppColors.error,
      brightness: Brightness.light,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: t.background,
      appBarTheme: AppBarTheme(
        centerTitle: true,
        elevation: 0,
        backgroundColor: t.primary,
        foregroundColor: Colors.white,
        titleTextStyle: const TextStyle(
          fontSize: 20,
          fontWeight: FontWeight.w700,
          color: Colors.white,
          letterSpacing: 0.3,
        ),
      ),
      textTheme: const TextTheme(
        headlineLarge: AppTextStyles.heading1,
        headlineMedium: AppTextStyles.heading2,
        headlineSmall: AppTextStyles.heading3,
        bodyLarge: AppTextStyles.bodyLarge,
        bodyMedium: AppTextStyles.bodyMedium,
        bodySmall: AppTextStyles.bodySmall,
        labelLarge: AppTextStyles.button,
        labelSmall: AppTextStyles.caption,
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: t.primary,
          foregroundColor: Colors.white,
          elevation: 2,
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.md),
          ),
          textStyle: AppTextStyles.button,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: t.primary,
          side: const BorderSide(color: AppColors.silverBorder, width: 1.5),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.md),
          ),
          textStyle: AppTextStyles.button,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: t.primary,
          textStyle: AppTextStyles.button,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.sm),
          borderSide: const BorderSide(color: AppColors.silverLight),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.sm),
          borderSide: const BorderSide(color: AppColors.silverLight),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.sm),
          borderSide: BorderSide(color: t.primary, width: 2),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.sm),
          borderSide: const BorderSide(color: AppColors.error),
        ),
        labelStyle: AppTextStyles.label,
        hintStyle: AppTextStyles.bodySmall,
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        color: AppColors.surface,
        shadowColor: AppColors.cardShadow,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          side: const BorderSide(color: AppColors.silverLight, width: 1.0),
        ),
        margin: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.sm,
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: t.primary,
        foregroundColor: Colors.white,
      ),
      dividerTheme: const DividerThemeData(
        color: AppColors.divider,
        thickness: 1,
        space: 1,
      ),
    );
  }
}
