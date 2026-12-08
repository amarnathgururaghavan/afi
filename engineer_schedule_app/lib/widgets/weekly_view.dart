import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:screenshot/screenshot.dart';

import '../models/app_theme_model.dart';
import '../models/schedule_model.dart';
import '../providers/auth_provider.dart';
import '../providers/schedule_provider.dart';
import '../providers/theme_provider.dart';
import '../utils/constants.dart';
import '../utils/file_saver.dart';

/// Displays weekly schedule data with 5 coordinated share-card formats driven
/// by the selected App Theme.
///
/// Header renders ONLY the engineer's name (no gear or tools icons), followed by:
/// Date.               | Site
/// 📅 dd-MM-yyyy, EEE  | ⛽ SITE_NAME
///
/// NOTE: Per specification, Weekly View is strictly a clean, pristine view
/// and shareable card with NO edit/delete buttons (edit/delete is in ALL view).
class WeeklyView extends StatefulWidget {
  final VoidCallback? onShareTriggered;

  const WeeklyView({super.key, this.onShareTriggered});

  @override
  State<WeeklyView> createState() => _WeeklyViewState();
}

class _WeeklyViewState extends State<WeeklyView> {
  static final DateFormat _headerStartFormat = DateFormat('dd MMM');
  static final DateFormat _headerEndFormat = DateFormat('dd MMM, yyyy');
  static final DateFormat _rowDateFormat = DateFormat('dd-MM-yyyy, EEE');
  static final DateFormat _fileTimestampFormat = DateFormat('yyyyMMdd_HHmmss');

  final ScreenshotController _cardScreenshotController = ScreenshotController();
  bool _isSharingCard = false;
  String? _selectedEngineerOverride;

  DateTime _mondayOf(DateTime date) {
    return DateTime(date.year, date.month, date.day)
        .subtract(Duration(days: date.weekday - 1));
  }

  void _previousWeek(ScheduleProvider provider) {
    provider.setFocusedDate(
      provider.focusedDate.subtract(const Duration(days: 7)),
    );
  }

  void _nextWeek(ScheduleProvider provider) {
    provider.setFocusedDate(
      provider.focusedDate.add(const Duration(days: 7)),
    );
  }

  void _goToToday(ScheduleProvider provider) {
    provider.setFocusedDate(DateTime.now());
  }

  /// Captures the weekly table card and opens device share / web download.
  Future<void> _shareWeeklyCard(String engineerName) async {
    if (_isSharingCard) return;
    setState(() => _isSharingCard = true);

    try {
      final Uint8List? imageBytes = await _cardScreenshotController.capture(
        delay: const Duration(milliseconds: 60),
        pixelRatio: 3.0,
      );

      if (imageBytes == null) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Failed to capture weekly schedule image')),
        );
        return;
      }

      final timestamp = _fileTimestampFormat.format(DateTime.now());
      final safeEng = engineerName.replaceAll(RegExp(r'\s+'), '_');
      final fileName = 'weekly_schedule_${safeEng}_$timestamp.png';

      await saveOrShareImage(
        bytes: imageBytes,
        fileName: fileName,
        text: 'Dear Sir, I have enclosed the tentative schedule for this week.',
      );

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Weekly schedule card shared successfully!'),
          backgroundColor: AppColors.success,
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to share schedule: $e'),
          backgroundColor: AppColors.error,
          behavior: SnackBarBehavior.floating,
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isSharingCard = false);
      }
    }
  }

  AppThemePreset _watchThemeSafe(BuildContext context) {
    try {
      return Provider.of<ThemeProvider>(context, listen: true).currentTheme;
    } on ProviderNotFoundException {
      return AppColors.activeTheme;
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheduleProvider = context.watch<ScheduleProvider>();
    final authProvider = context.watch<AuthProvider>();
    final activeTheme = _watchThemeSafe(context);
    final isAdmin = authProvider.isAdmin;

    final focusedDate = scheduleProvider.focusedDate;
    final monday = _mondayOf(focusedDate);
    final today = DateTime.now();

    // 7 days of the week: Mon through Sun
    final weekDays = List<DateTime>.generate(
      7,
      (i) => monday.add(Duration(days: i)),
    );

    final headerStart = _headerStartFormat.format(weekDays.first);
    final headerEnd = _headerEndFormat.format(weekDays.last);
    final weekRangeText = '$headerStart – $headerEnd';

    // Schedules for this week
    final startOfWeek = DateTime(monday.year, monday.month, monday.day);
    final endOfWeek = startOfWeek.add(
      const Duration(days: 6, hours: 23, minutes: 59, seconds: 59),
    );

    final weekSchedules = scheduleProvider.allSchedules.where((s) {
      return !s.scheduleDate.isBefore(startOfWeek) &&
          !s.scheduleDate.isAfter(endOfWeek);
    }).toList();

    // Determine which engineer name to show on the card and filter schedules
    String activeEngineerName = '';
    final List<ScheduleModel> engineerSchedules;

    if (!isAdmin) {
      // Non-admins see ONLY their own data.
      // All loaded weekSchedules belong exclusively to this user.
      engineerSchedules = weekSchedules;
      if (authProvider.profile?.fullName.isNotEmpty == true) {
        activeEngineerName = authProvider.profile!.fullName;
      } else if (weekSchedules.isNotEmpty &&
          weekSchedules.first.engineerName.isNotEmpty) {
        activeEngineerName = weekSchedules.first.engineerName;
      } else {
        activeEngineerName = 'My Schedule';
      }
    } else {
      // Admin sees all engineers and can switch between them.
      if (_selectedEngineerOverride != null) {
        activeEngineerName = _selectedEngineerOverride!;
      } else if (scheduleProvider.filterEngineerName != null &&
          scheduleProvider.filterEngineerName!.isNotEmpty) {
        activeEngineerName = scheduleProvider.filterEngineerName!;
      } else if (scheduleProvider.uniqueEngineerNames.isNotEmpty) {
        activeEngineerName = scheduleProvider.uniqueEngineerNames.first;
      } else if (authProvider.profile?.fullName.isNotEmpty == true) {
        activeEngineerName = authProvider.profile!.fullName;
      } else {
        activeEngineerName = 'Amarnath Guru G R';
      }

      engineerSchedules = weekSchedules.where((s) {
        return s.engineerName.trim().toLowerCase() ==
            activeEngineerName.trim().toLowerCase();
      }).toList();
    }

    // Available engineers in system
    final availableEngineers = scheduleProvider.uniqueEngineerNames.toList();
    if (!availableEngineers.contains(activeEngineerName) &&
        activeEngineerName.isNotEmpty) {
      availableEngineers.insert(0, activeEngineerName);
    }

    return Column(
      children: [
        // ── Navigation Toolbar: Week navigation, Engineer selector & Share ───
        Container(
          padding: const EdgeInsets.symmetric(
            horizontal: 10,
            vertical: 8,
          ),
          decoration: const BoxDecoration(
            color: Colors.white,
            border: Border(
              bottom: BorderSide(color: AppColors.silverLight, width: 1),
            ),
          ),
          child: Column(
            children: [
              LayoutBuilder(
                builder: (context, constraints) {
                  final isNarrow = constraints.maxWidth < 420;

                  Widget buildWeekNav() {
                    return Row(
                      mainAxisSize:
                          isNarrow ? MainAxisSize.max : MainAxisSize.min,
                      children: [
                        // Prev week button
                        IconButton(
                          onPressed: () => _previousWeek(scheduleProvider),
                          icon: const Icon(Icons.chevron_left_rounded, size: 24),
                          tooltip: 'Previous week',
                          visualDensity: VisualDensity.compact,
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(
                            minWidth: 34,
                            minHeight: 34,
                          ),
                          color: AppColors.primary,
                        ),
                        const SizedBox(width: 4),
                        // Week Range Text (Flexible + FittedBox guarantees ZERO overflow)
                        Expanded(
                          flex: isNarrow ? 1 : 0,
                          child: Container(
                            constraints: isNarrow
                                ? null
                                : const BoxConstraints(minWidth: 170),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 6,
                            ),
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: AppColors.surfaceSilver,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: AppColors.silverLight),
                            ),
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                weekRangeText,
                                style: const TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 4),
                        // Next week button
                        IconButton(
                          onPressed: () => _nextWeek(scheduleProvider),
                          icon: const Icon(Icons.chevron_right_rounded, size: 24),
                          tooltip: 'Next week',
                          visualDensity: VisualDensity.compact,
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(
                            minWidth: 34,
                            minHeight: 34,
                          ),
                          color: AppColors.primary,
                        ),
                      ],
                    );
                  }

                  Widget buildTodayButton() {
                    return OutlinedButton.icon(
                      onPressed: () => _goToToday(scheduleProvider),
                      icon: const Icon(Icons.today_rounded, size: 15),
                      label: const Text('Today'),
                      style: OutlinedButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        side: const BorderSide(color: AppColors.silverLight),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                    );
                  }

                  Widget buildShareButton() {
                    return FilledButton.icon(
                      onPressed: _isSharingCard
                          ? null
                          : () => _shareWeeklyCard(activeEngineerName),
                      icon: _isSharingCard
                          ? const SizedBox(
                              width: 12,
                              height: 12,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.share_rounded, size: 15),
                      label: const Text(
                        'Share',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.accentOrange,
                        foregroundColor: Colors.white,
                        visualDensity: VisualDensity.compact,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 6,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                    );
                  }

                  if (isNarrow) {
                    return Column(
                      children: [
                        buildWeekNav(),
                        const SizedBox(height: 6),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            buildTodayButton(),
                            buildShareButton(),
                          ],
                        ),
                      ],
                    );
                  } else {
                    return Row(
                      children: [
                        Expanded(child: buildWeekNav()),
                        const SizedBox(width: 8),
                        buildTodayButton(),
                        const SizedBox(width: 8),
                        buildShareButton(),
                      ],
                    );
                  }
                },
              ),

              // If admin and multiple engineers exist, show an engineer switcher tab row
              if (isAdmin && availableEngineers.length > 1) ...[
                const SizedBox(height: 8),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: availableEngineers.map((eng) {
                      final isSelected =
                          eng.toLowerCase() == activeEngineerName.toLowerCase();
                      return Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: ChoiceChip(
                          selected: isSelected,
                          label: Text(eng),
                          selectedColor: AppColors.forestMint,
                          side: BorderSide(
                            color: isSelected
                                ? AppColors.primary
                                : AppColors.silverLight,
                          ),
                          labelStyle: TextStyle(
                            fontSize: 12,
                            fontWeight:
                                isSelected ? FontWeight.w700 : FontWeight.w500,
                            color: isSelected
                                ? AppColors.primary
                                : AppColors.textSecondary,
                          ),
                          onSelected: (selected) {
                            if (selected) {
                              setState(() {
                                _selectedEngineerOverride = eng;
                              });
                            }
                          },
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ],
            ],
          ),
        ),

        // ── Main Weekly View Content ───────────────────────────────────────
        Expanded(
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.symmetric(
              horizontal: 8,
              vertical: 12,
            ),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 750),
                child: Column(
                  children: [
                    // Screenshot Target: 5-Style Weekly View Card Matching Selected Theme
                    Screenshot(
                      controller: _cardScreenshotController,
                      child: _buildThemedWeeklyCard(
                        activeTheme,
                        activeEngineerName,
                        weekDays,
                        engineerSchedules,
                        today,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  /// Builds one of 5 schedule share image formats based on the active [theme].
  /// Header renders ONLY the engineer's name (no gear or tools icons).
  Widget _buildThemedWeeklyCard(
    AppThemePreset theme,
    String engineerName,
    List<DateTime> weekDays,
    List<ScheduleModel> schedules,
    DateTime today,
  ) {
    final activeSchedules = schedules.where((s) {
      return s.siteName.trim().isNotEmpty;
    }).toList()
      ..sort((a, b) => a.scheduleDate.compareTo(b.scheduleDate));

    final bool isBronze = theme.key == AppThemeKey.bronze;
    final bool isIndigo = theme.key == AppThemeKey.indigo;
    final Color cardBg = isBronze ? const Color(0xFFFFFDF9) : Colors.white;
    final Color outerBorderColor = isBronze
        ? theme.primaryLight.withValues(alpha: 0.75)
        : (theme.key == AppThemeKey.crimson
            ? const Color(0xFFCBD5E1)
            : (isIndigo ? const Color(0xFFC7D2FE) : AppColors.silverLight));

    return Container(
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: outerBorderColor,
          width: isBronze ? 1.8 : 1.2,
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0A000000),
            blurRadius: 12,
            offset: Offset(0, 4),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (isIndigo) Container(width: 5, color: theme.primary),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  // ── 1. Name-Only Header (NO gear icon) styled per theme ──
                  _buildShareCardHeader(theme, engineerName),

                  // ── 2. Column Headers: Date. | Site ──────────────────────
                  _buildShareColumnHeaders(theme),

                  // ── 3. Table Rows ────────────────────────────────────────
                  if (activeSchedules.isEmpty)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        vertical: 40,
                        horizontal: 16,
                      ),
                      alignment: Alignment.center,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.event_busy_outlined,
                            size: 38,
                            color: AppColors.silverDark.withValues(alpha: 0.5),
                          ),
                          const SizedBox(height: 12),
                          const Text(
                            'No schedules assigned for this week',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    )
                  else
                    for (int idx = 0; idx < activeSchedules.length; idx++)
                      _buildShareRow(
                        theme,
                        activeSchedules[idx],
                        today,
                        isOddRow: idx.isOdd,
                      ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Header displaying ONLY the engineer name without any gear/tools icon.
  Widget _buildShareCardHeader(AppThemePreset theme, String engineerName) {
    switch (theme.key) {
      case AppThemeKey.forest:
        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 18, 16, 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                engineerName,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF263238),
                  letterSpacing: 0.2,
                ),
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 6),
              Container(
                width: 210,
                height: 3.5,
                decoration: BoxDecoration(
                  color: theme.accentDark,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ],
          ),
        );

      case AppThemeKey.ocean:
        return Container(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [theme.primaryDark, theme.primary, theme.primaryLight],
            ),
          ),
          child: Text(
            engineerName,
            style: const TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w800,
              color: Colors.white,
              letterSpacing: 0.4,
            ),
            overflow: TextOverflow.ellipsis,
          ),
        );

      case AppThemeKey.indigo:
        return Container(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
          color: const Color(0xFFEEF2FF),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                engineerName,
                style: TextStyle(
                  fontSize: 18.5,
                  fontWeight: FontWeight.w800,
                  color: theme.primaryDark,
                  letterSpacing: 0.3,
                ),
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 6),
              Container(
                width: 180,
                height: 3,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [theme.primary, theme.accent],
                  ),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ],
          ),
        );

      case AppThemeKey.crimson:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
              color: const Color(0xFF1E293B),
              child: Text(
                engineerName,
                style: const TextStyle(
                  fontSize: 18.5,
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                  letterSpacing: 0.3,
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            Container(
              height: 4,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [theme.primary, theme.accent],
                ),
              ),
            ),
          ],
        );

      case AppThemeKey.bronze:
        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 10),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              color: theme.softTint,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: theme.primaryLight.withValues(alpha: 0.45),
              ),
            ),
            child: Text(
              engineerName,
              style: TextStyle(
                fontSize: 17.5,
                fontWeight: FontWeight.w800,
                color: theme.primaryDark,
                letterSpacing: 0.3,
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        );
    }
  }

  Widget _buildShareColumnHeaders(AppThemePreset theme) {
    final Color headerBg;
    final Color headerTextColor;
    final Color dividerColor;

    switch (theme.key) {
      case AppThemeKey.forest:
        headerBg = Colors.white;
        headerTextColor = const Color(0xFF37474F);
        dividerColor = const Color(0xFFE0E0E0);
        break;
      case AppThemeKey.ocean:
        headerBg = const Color(0xFFEFF6FF);
        headerTextColor = theme.primary;
        dividerColor = const Color(0xFFBFDBFE);
        break;
      case AppThemeKey.indigo:
        headerBg = const Color(0xFFE0E7FF);
        headerTextColor = theme.primaryDark;
        dividerColor = const Color(0xFFC7D2FE);
        break;
      case AppThemeKey.crimson:
        headerBg = const Color(0xFFF1F5F9);
        headerTextColor = const Color(0xFF1E293B);
        dividerColor = const Color(0xFFCBD5E1);
        break;
      case AppThemeKey.bronze:
        headerBg = const Color(0xFFFEF9EE);
        headerTextColor = theme.primaryDark;
        dividerColor = const Color(0xFFFDE68A);
        break;
    }

    return Container(
      decoration: BoxDecoration(
        color: headerBg,
        border: Border(
          top: BorderSide(color: dividerColor, width: 1),
          bottom: BorderSide(color: dividerColor, width: 1),
        ),
      ),
      child: IntrinsicHeight(
        child: Row(
          children: [
            Expanded(
              flex: 1,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                child: Text(
                  'Date.',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: headerTextColor,
                  ),
                ),
              ),
            ),
            Container(width: 1, color: dividerColor),
            Expanded(
              flex: 1,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                child: Text(
                  'Site',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: headerTextColor,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildShareRow(
    AppThemePreset theme,
    ScheduleModel schedule,
    DateTime today, {
    required bool isOddRow,
  }) {
    final day = schedule.scheduleDate;
    final dateText = _rowDateFormat.format(day);
    final siteName = schedule.siteName.trim().toUpperCase();
    final isLeave = schedule.isLeave;
    final isToday = day.year == today.year &&
        day.month == today.month &&
        day.day == today.day;

    final Color rowBg;
    final Color dateColor;
    final Color siteColor;
    final Color iconColor;
    final Color borderColor;

    switch (theme.key) {
      case AppThemeKey.forest:
        rowBg = isToday ? theme.todayTint : Colors.white;
        dateColor = const Color(0xFFD97706);
        siteColor = const Color(0xFFD97706);
        iconColor = const Color(0xFF546E7A);
        borderColor = const Color(0xFFEEEEEE);
        break;
      case AppThemeKey.ocean:
        rowBg = isToday
            ? theme.todayTint
            : (isOddRow ? const Color(0xFFF8FAFC) : Colors.white);
        dateColor = theme.accentDark;
        siteColor = theme.primary;
        iconColor = theme.secondaryAccent;
        borderColor = const Color(0xFFE2E8F0);
        break;
      case AppThemeKey.indigo:
        rowBg = isToday ? theme.todayTint : Colors.white;
        dateColor = theme.primary;
        siteColor = theme.primaryDark;
        iconColor = theme.accent;
        borderColor = const Color(0xFFE0E7FF);
        break;
      case AppThemeKey.crimson:
        rowBg = isToday
            ? theme.todayTint
            : (isOddRow ? const Color(0xFFF8FAFC) : Colors.white);
        dateColor = const Color(0xFF1E293B);
        siteColor = theme.primary;
        iconColor = const Color(0xFF475569);
        borderColor = const Color(0xFFCBD5E1);
        break;
      case AppThemeKey.bronze:
        rowBg = isToday ? theme.todayTint : const Color(0xFFFFFDF9);
        dateColor = theme.primary;
        siteColor = theme.accentDark;
        iconColor = theme.primaryLight;
        borderColor = const Color(0xFFFDE68A);
        break;
    }

    return Container(
      decoration: BoxDecoration(
        color: rowBg,
        border: Border(
          bottom: BorderSide(color: borderColor, width: 1),
        ),
      ),
      child: IntrinsicHeight(
        child: Row(
          children: [
            Expanded(
              flex: 1,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 11,
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.calendar_month_outlined,
                      size: 18,
                      color: iconColor,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          dateText,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: dateColor,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Container(width: 1, color: borderColor),
            Expanded(
              flex: 1,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 11,
                ),
                child: Row(
                  children: [
                    Icon(
                      isLeave
                          ? Icons.event_busy_rounded
                          : Icons.local_gas_station_rounded,
                      size: 18,
                      color: isLeave ? AppColors.error : iconColor,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          siteName,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: isLeave ? AppColors.error : siteColor,
                            letterSpacing: 0.3,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
