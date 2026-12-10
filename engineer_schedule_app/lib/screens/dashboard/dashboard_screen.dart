import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:screenshot/screenshot.dart';

import 'package:engineer_schedule_app/models/app_theme_model.dart';
import 'package:engineer_schedule_app/models/user_permissions_model.dart';
import 'package:engineer_schedule_app/providers/auth_provider.dart';
import 'package:engineer_schedule_app/providers/division_provider.dart';
import 'package:engineer_schedule_app/providers/keep_notes_provider.dart';
import 'package:engineer_schedule_app/providers/maintenance_notes_provider.dart';
import 'package:engineer_schedule_app/providers/managed_sites_provider.dart';
import 'package:engineer_schedule_app/providers/schedule_provider.dart';
import 'package:engineer_schedule_app/providers/theme_provider.dart';
import 'package:engineer_schedule_app/providers/zonal_provider.dart';
import 'package:engineer_schedule_app/screens/dashboard/add_schedule_screen.dart';
import 'package:engineer_schedule_app/screens/dashboard/keep_notes_screen.dart';
import 'package:engineer_schedule_app/screens/dashboard/maintenance_notes_screen.dart';
import 'package:engineer_schedule_app/screens/dashboard/settings_screen.dart';
import 'package:engineer_schedule_app/utils/constants.dart';
import 'package:engineer_schedule_app/utils/file_saver.dart';
import 'package:engineer_schedule_app/widgets/admin_menu_view.dart';
import 'package:engineer_schedule_app/widgets/all_schedules_view.dart';
import 'package:engineer_schedule_app/widgets/filter_bar.dart';
import 'package:engineer_schedule_app/widgets/monthly_view.dart';
import 'package:engineer_schedule_app/widgets/my_division_view.dart';
import 'package:engineer_schedule_app/widgets/my_zonal_view.dart';
import 'package:engineer_schedule_app/widgets/sites_management_view.dart';
import 'package:engineer_schedule_app/widgets/weekly_view.dart';

/// The primary menus of the application:
/// - Notes (Maintenance Notes, Keep Notes)
/// - Schedule (Weekly, Monthly, All)
/// - My Zonal (Maintenance Complaints, Cash Checking)
/// - My Division (Maintenance Complaints)
/// - Admin Menu (Users)
/// - Settings (Theme & Default Opening Tab, My Sites)
enum MainMenu { notes, schedule, myZonal, myDivision, admin, settings }

/// Sub-tabs for Menu: Schedule.
enum ScheduleSubTab { weekly, monthly, all }

/// Main dashboard screen structured around role/permission-controlled menus.
class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  static final DateFormat _shareTimestampFormat = DateFormat('yyyyMMdd_HHmmss');

  MainMenu _mainMenu = MainMenu.notes;
  int _notesSubTab = 0; // 0 = Maintenance Notes, 1 = Keep Notes
  ScheduleSubTab _scheduleSubTab = ScheduleSubTab.weekly;
  int _zonalSubTab = 0;
  int _adminSubTab = 0;
  int _settingsSubTab = 0; // 0 = Theme & Default Tab, 1 = Sites
  bool _isSharing = false;
  bool _hasAppliedDefaultTab = false;
  bool _hasUserNavigated = false;
  final ScreenshotController _screenshotController = ScreenshotController();

  KeepNotesProvider? _readKeepNotesSafe() {
    try {
      return Provider.of<KeepNotesProvider>(context, listen: false);
    } on ProviderNotFoundException {
      return null;
    }
  }

  ThemeProvider? _readThemeSafe({bool listen = false}) {
    try {
      return Provider.of<ThemeProvider>(context, listen: listen);
    } on ProviderNotFoundException {
      return null;
    }
  }

  ZonalProvider? _readZonalSafe() {
    try {
      return Provider.of<ZonalProvider>(context, listen: false);
    } on ProviderNotFoundException {
      return null;
    }
  }

  DivisionProvider? _readDivisionSafe() {
    try {
      return Provider.of<DivisionProvider>(context, listen: false);
    } on ProviderNotFoundException {
      return null;
    }
  }

  ManagedSitesProvider? _readManagedSitesSafe() {
    try {
      return Provider.of<ManagedSitesProvider>(context, listen: false);
    } on ProviderNotFoundException {
      return null;
    }
  }

  void _applyDefaultOpeningTab(
    DefaultOpeningTabOption option,
    AuthProvider auth,
  ) {
    if (!option.isPermitted(auth.canView)) return;
    switch (option) {
      case DefaultOpeningTabOption.notesMaintenance:
        _mainMenu = MainMenu.notes;
        _notesSubTab = 0;
        break;
      case DefaultOpeningTabOption.notesKeep:
        _mainMenu = MainMenu.notes;
        _notesSubTab = 1;
        break;
      case DefaultOpeningTabOption.scheduleWeekly:
        _mainMenu = MainMenu.schedule;
        _scheduleSubTab = ScheduleSubTab.weekly;
        break;
      case DefaultOpeningTabOption.scheduleMonthly:
        _mainMenu = MainMenu.schedule;
        _scheduleSubTab = ScheduleSubTab.monthly;
        break;
      case DefaultOpeningTabOption.scheduleAll:
        _mainMenu = MainMenu.schedule;
        _scheduleSubTab = ScheduleSubTab.all;
        break;
      case DefaultOpeningTabOption.zonalComplaints:
        _mainMenu = MainMenu.myZonal;
        _zonalSubTab = 0;
        break;
      case DefaultOpeningTabOption.zonalCash:
        _mainMenu = MainMenu.myZonal;
        _zonalSubTab = 1;
        break;
      case DefaultOpeningTabOption.divisionComplaints:
        _mainMenu = MainMenu.myDivision;
        break;
      case DefaultOpeningTabOption.adminUsers:
        _mainMenu = MainMenu.admin;
        _adminSubTab = 0;
        break;
      case DefaultOpeningTabOption.settingsSites:
        _mainMenu = MainMenu.settings;
        _settingsSubTab = 1;
        break;
    }
  }

  ({MainMenu menu, int notesSub, int zonalSub, int adminSub, int settingsSub})
      _resolvePermittedSelection(AuthProvider auth) {
    final canSites = UserPermissions.canAccessSettingsSites(auth.canView);
    bool isCurrentValid() {
      switch (_mainMenu) {
        case MainMenu.settings:
          return _settingsSubTab == 0 || canSites;
        case MainMenu.notes:
          if (_notesSubTab == 0) {
            return auth.canView(AppTab.maintenanceNotes);
          }
          return auth.canView(AppTab.keepNotes);
        case MainMenu.schedule:
          return auth.canView(AppTab.schedule);
        case MainMenu.myZonal:
          if (_zonalSubTab == 0) {
            return auth.canView(AppTab.zonalComplaints);
          }
          return auth.canView(AppTab.zonalCash);
        case MainMenu.myDivision:
          return auth.canView(AppTab.divisionComplaints);
        case MainMenu.admin:
          return auth.canView(AppTab.adminUsers);
      }
    }

    if (isCurrentValid()) {
      return (
        menu: _mainMenu,
        notesSub: _notesSubTab,
        zonalSub: _zonalSubTab,
        adminSub: _adminSubTab,
        settingsSub: _settingsSubTab,
      );
    }

    // Fallback within the same group first
    if (_mainMenu == MainMenu.settings) {
      return (
        menu: MainMenu.settings,
        notesSub: _notesSubTab,
        zonalSub: _zonalSubTab,
        adminSub: _adminSubTab,
        settingsSub: 0,
      );
    } else if (_mainMenu == MainMenu.notes) {
      if (auth.canView(AppTab.maintenanceNotes)) {
        return (
          menu: MainMenu.notes,
          notesSub: 0,
          zonalSub: _zonalSubTab,
          adminSub: _adminSubTab,
          settingsSub: _settingsSubTab,
        );
      }
      if (auth.canView(AppTab.keepNotes)) {
        return (
          menu: MainMenu.notes,
          notesSub: 1,
          zonalSub: _zonalSubTab,
          adminSub: _adminSubTab,
          settingsSub: _settingsSubTab,
        );
      }
    } else if (_mainMenu == MainMenu.myZonal) {
      if (auth.canView(AppTab.zonalComplaints)) {
        return (
          menu: MainMenu.myZonal,
          notesSub: _notesSubTab,
          zonalSub: 0,
          adminSub: _adminSubTab,
          settingsSub: _settingsSubTab,
        );
      }
      if (auth.canView(AppTab.zonalCash)) {
        return (
          menu: MainMenu.myZonal,
          notesSub: _notesSubTab,
          zonalSub: 1,
          adminSub: _adminSubTab,
          settingsSub: _settingsSubTab,
        );
      }
    } else if (_mainMenu == MainMenu.admin) {
      if (auth.canView(AppTab.adminUsers)) {
        return (
          menu: MainMenu.admin,
          notesSub: _notesSubTab,
          zonalSub: _zonalSubTab,
          adminSub: 0,
          settingsSub: _settingsSubTab,
        );
      }
    }

    // Global fallback to the first permitted tab
    if (auth.canView(AppTab.maintenanceNotes)) {
      return (
        menu: MainMenu.notes,
        notesSub: 0,
        zonalSub: 0,
        adminSub: 0,
        settingsSub: _settingsSubTab,
      );
    }
    if (auth.canView(AppTab.keepNotes)) {
      return (
        menu: MainMenu.notes,
        notesSub: 1,
        zonalSub: 0,
        adminSub: 0,
        settingsSub: _settingsSubTab,
      );
    }
    if (auth.canView(AppTab.schedule)) {
      return (
        menu: MainMenu.schedule,
        notesSub: 0,
        zonalSub: 0,
        adminSub: 0,
        settingsSub: _settingsSubTab,
      );
    }
    if (auth.canView(AppTab.zonalComplaints)) {
      return (
        menu: MainMenu.myZonal,
        notesSub: 0,
        zonalSub: 0,
        adminSub: 0,
        settingsSub: _settingsSubTab,
      );
    }
    if (auth.canView(AppTab.zonalCash)) {
      return (
        menu: MainMenu.myZonal,
        notesSub: 0,
        zonalSub: 1,
        adminSub: 0,
        settingsSub: _settingsSubTab,
      );
    }
    if (auth.canView(AppTab.divisionComplaints)) {
      return (
        menu: MainMenu.myDivision,
        notesSub: 0,
        zonalSub: 0,
        adminSub: 0,
        settingsSub: _settingsSubTab,
      );
    }
    if (auth.canView(AppTab.adminUsers)) {
      return (
        menu: MainMenu.admin,
        notesSub: 0,
        zonalSub: 0,
        adminSub: 0,
        settingsSub: _settingsSubTab,
      );
    }

    return (
      menu: _mainMenu,
      notesSub: _notesSubTab,
      zonalSub: _zonalSubTab,
      adminSub: _adminSubTab,
      settingsSub: _settingsSubTab == 1 && !canSites ? 0 : _settingsSubTab,
    );
  }

  bool _hasAnyPermittedTab(AuthProvider auth) {
    return UserPermissions.configurableTabs.any((t) => auth.canView(t));
  }

  @override
  void initState() {
    super.initState();
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final themeProvider = _readThemeSafe(listen: false);
    if (themeProvider != null && authProvider.profile != null) {
      _applyDefaultOpeningTab(themeProvider.defaultOpeningTab, authProvider);
      _hasAppliedDefaultTab = true;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) => _initializeData());
  }

  /// Ensures user profile & preferences are hydrated, then loads initial data.
  Future<void> _initializeData() async {
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final themeProvider = _readThemeSafe(listen: false);
    if (authProvider.profile == null) {
      await authProvider.loadProfile();
    }
    if (!mounted) return;

    if (themeProvider != null) {
      await themeProvider.syncFromProfile(authProvider.profile);
      if (!mounted) return;
      if (!_hasUserNavigated) {
        setState(() {
          _applyDefaultOpeningTab(themeProvider.defaultOpeningTab, authProvider);
          _hasAppliedDefaultTab = true;
        });
      }
    }

    final futures = <Future<void>>[];

    if (authProvider.canView(AppTab.maintenanceNotes)) {
      final notesProvider =
          Provider.of<MaintenanceNotesProvider>(context, listen: false);
      futures.add(
        notesProvider.initialize(
          isAdmin: authProvider.isAdmin,
          userId: authProvider.currentUserId,
        ),
      );
    }

    if (authProvider.canView(AppTab.keepNotes)) {
      final keepNotesProvider = _readKeepNotesSafe();
      if (keepNotesProvider != null) {
        futures.add(
          keepNotesProvider.initialize(userId: authProvider.currentUserId),
        );
      }
    }

    if (authProvider.canView(AppTab.schedule)) {
      futures.add(_loadSchedules());
    }

    if (futures.isNotEmpty) {
      await Future.wait(futures);
    }
  }

  /// Loads schedules from the provider based on the user's role.
  Future<void> _loadSchedules() async {
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final scheduleProvider =
        Provider.of<ScheduleProvider>(context, listen: false);

    await scheduleProvider.loadSchedules(
      isAdmin: authProvider.isAdmin,
      userId: authProvider.currentUserId,
    );
  }

  /// Captures a high-resolution screenshot of the active schedule view and
  /// opens the native device share sheet.
  Future<void> _captureAndShare() async {
    if (_isSharing) return;
    setState(() => _isSharing = true);

    try {
      final Uint8List? imageBytes = await _screenshotController.capture(
        delay: const Duration(milliseconds: 50),
        pixelRatio: 3.0,
      );

      if (imageBytes == null) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not capture schedule image')),
        );
        return;
      }

      final timestamp = _shareTimestampFormat.format(DateTime.now());
      final viewLabel =
          _scheduleSubTab == ScheduleSubTab.weekly ? 'weekly' : 'monthly';
      final fileName = 'engineer_schedule_${viewLabel}_$timestamp.png';

      await saveOrShareImage(
        bytes: imageBytes,
        fileName: fileName,
        text: 'Dear Sir, I have enclosed the tentative schedule for this week.',
      );

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Schedule screenshot captured successfully'),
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
        setState(() => _isSharing = false);
      }
    }
  }

  /// Signs the user out, clears local state, and returns to the auth wrapper.
  Future<void> _handleLogout() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Sign Out'),
        content: const Text('Are you sure you want to sign out?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Sign Out'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final scheduleProvider =
        Provider.of<ScheduleProvider>(context, listen: false);
    final notesProvider =
        Provider.of<MaintenanceNotesProvider>(context, listen: false);
    final keepNotesProvider = _readKeepNotesSafe();
    final zonalProvider = _readZonalSafe();
    final divisionProvider = _readDivisionSafe();
    final managedSitesProvider = _readManagedSitesSafe();

    await authProvider.signOut();
    scheduleProvider.reset();
    notesProvider.reset();
    keepNotesProvider?.reset();
    zonalProvider?.reset();
    divisionProvider?.reset();
    managedSitesProvider?.reset();

    if (!mounted) return;
    Navigator.of(context).pushNamedAndRemoveUntil('/', (_) => false);
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final themeProvider = _readThemeSafe(listen: true);
    if (!_hasAppliedDefaultTab &&
        !_hasUserNavigated &&
        themeProvider != null &&
        auth.profile != null) {
      _applyDefaultOpeningTab(themeProvider.defaultOpeningTab, auth);
      _hasAppliedDefaultTab = true;
    }
    final hasAnyTab = _hasAnyPermittedTab(auth) || _mainMenu == MainMenu.settings;
    final resolved = _resolvePermittedSelection(auth);
    _mainMenu = resolved.menu;
    _notesSubTab = resolved.notesSub;
    _zonalSubTab = resolved.zonalSub;
    _adminSubTab = resolved.adminSub;
    _settingsSubTab = resolved.settingsSub;

    final displayName = auth.profile?.fullName.isNotEmpty == true
        ? auth.profile!.fullName
        : (auth.profile?.email ?? '');

    final bool canShare = hasAnyTab &&
        _mainMenu == MainMenu.schedule &&
        (_scheduleSubTab == ScheduleSubTab.weekly ||
            _scheduleSubTab == ScheduleSubTab.monthly);

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        leading: Builder(
          builder: (ctx) => IconButton(
            icon: const Icon(Icons.menu_rounded),
            tooltip: 'Open Menu',
            onPressed: () => Scaffold.of(ctx).openDrawer(),
          ),
        ),
        title: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: const Color(0xFF0B0F0D),
                border: Border.all(
                  color: AppColors.accentSilver.withValues(alpha: 0.6),
                  width: 1.2,
                ),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x33000000),
                    blurRadius: 4,
                    offset: Offset(0, 1.5),
                  ),
                ],
              ),
              child: ClipOval(
                child: Image.asset(
                  'assets/images/app_logo.jpg',
                  fit: BoxFit.cover,
                  cacheWidth: 128,
                  cacheHeight: 128,
                  errorBuilder: (_, __, ___) => const Icon(
                    Icons.precision_manufacturing_rounded,
                    color: AppColors.accentSilver,
                    size: 22,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    appName,
                    style: TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.2,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (displayName.isNotEmpty)
                    Text(
                      _getViewTitle(auth.isAdmin),
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w400,
                        color: Colors.white70,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            visualDensity: VisualDensity.compact,
            constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
            padding: const EdgeInsets.all(6),
            icon: const Icon(Icons.refresh, size: 22),
            tooltip: _getRefreshTooltip(),
            onPressed: () {
              switch (_mainMenu) {
                case MainMenu.notes:
                  if (_notesSubTab == 0) {
                    context.read<MaintenanceNotesProvider>().loadNotes();
                  } else {
                    _readKeepNotesSafe()?.loadNotes();
                  }
                  break;
                case MainMenu.schedule:
                  final sched = context.read<ScheduleProvider>();
                  if (!sched.isLoading) _loadSchedules();
                  break;
                case MainMenu.myZonal:
                  context.read<ZonalProvider>().initialize(
                        forceRefresh: true,
                        userId: context.read<AuthProvider>().currentUserId,
                      );
                  break;
                case MainMenu.myDivision:
                  context.read<DivisionProvider>().initialize(
                        forceRefresh: true,
                        userId: context.read<AuthProvider>().currentUserId,
                      );
                  break;
                case MainMenu.admin:
                  final sched = context.read<ScheduleProvider>();
                  if (!sched.isLoading) _loadSchedules();
                  break;
                case MainMenu.settings:
                  final authProv = context.read<AuthProvider>();
                  if (_settingsSubTab == 1) {
                    _readManagedSitesSafe()
                        ?.loadSites(userId: authProv.currentUserId)
                        .catchError((_) {});
                    _readZonalSafe()
                        ?.loadSites(userId: authProv.currentUserId)
                        .catchError((_) {});
                    _readDivisionSafe()
                        ?.loadSites(userId: authProv.currentUserId)
                        .catchError((_) {});
                    context
                        .read<ScheduleProvider>()
                        .loadScheduleSites()
                        .catchError((_) {});
                  } else {
                    authProv.loadProfile().then((_) {
                      if (!mounted) return;
                      _readThemeSafe()?.syncFromProfile(authProv.profile);
                    });
                  }
                  break;
              }
            },
          ),
          if (canShare)
            Selector<ScheduleProvider, bool>(
              selector: (_, s) => s.isLoading,
              builder: (context, isScheduleLoading, _) => IconButton(
                visualDensity: VisualDensity.compact,
                constraints:
                    const BoxConstraints(minWidth: 36, minHeight: 36),
                padding: const EdgeInsets.all(6),
                icon: _isSharing
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.share_outlined, size: 22),
                tooltip: 'Share Schedule',
                onPressed: (isScheduleLoading || _isSharing)
                    ? null
                    : _captureAndShare,
              ),
            ),
          const SizedBox(width: 8),
        ],
      ),
      drawer: _buildDrawer(context, auth),
      body: hasAnyTab ? _buildBodyContent(auth) : _buildNoAccessView(),

      // Floating Action Button: Add Schedule (shown ONLY in Schedule > All Schedules when Edit permitted)
      floatingActionButton: (hasAnyTab &&
              _mainMenu == MainMenu.schedule &&
              _scheduleSubTab == ScheduleSubTab.all &&
              auth.canEdit(AppTab.schedule))
          ? FloatingActionButton.extended(
              heroTag: 'fab_add_schedule_action',
              onPressed: () async {
                final focusedDate =
                    context.read<ScheduleProvider>().focusedDate;
                await AddScheduleScreen.show(
                  context,
                  initialDate: focusedDate,
                );
              },
              icon: const Icon(Icons.add_rounded, size: 20),
              label: const Text(
                'Add Schedule',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
              elevation: 3,
            )
          : null,
    );
  }

  String _getRefreshTooltip() {
    switch (_mainMenu) {
      case MainMenu.notes:
        return _notesSubTab == 0
            ? 'Refresh Maintenance Notes'
            : 'Refresh Keep Notes';
      case MainMenu.myZonal:
        return 'Refresh My Zonal';
      case MainMenu.myDivision:
        return 'Refresh My Division';
      case MainMenu.admin:
        return 'Refresh Admin Data';
      case MainMenu.schedule:
        return 'Refresh Schedules';
      case MainMenu.settings:
        return _settingsSubTab == 1 ? 'Refresh My Sites' : 'Refresh Preferences';
    }
  }

  String _getViewTitle(bool isAdmin) {
    switch (_mainMenu) {
      case MainMenu.notes:
        return _notesSubTab == 0
            ? 'Notes • Maintenance Notes'
            : 'Notes • Keep Notes';
      case MainMenu.schedule:
        switch (_scheduleSubTab) {
          case ScheduleSubTab.weekly:
            return 'Schedule • Weekly View';
          case ScheduleSubTab.monthly:
            return 'Schedule • Monthly View';
          case ScheduleSubTab.all:
            return isAdmin
                ? 'Schedule • All Schedules'
                : 'Schedule • My Schedules';
        }
      case MainMenu.myZonal:
        return _zonalSubTab == 0
            ? 'My Zonal • Maintenance Complaints'
            : 'My Zonal • Cash Checking';
      case MainMenu.myDivision:
        return 'My Division • Maintenance Complaints';
      case MainMenu.admin:
        return 'Admin Menu • Users';
      case MainMenu.settings:
        return _settingsSubTab == 1
            ? 'Settings • Sites'
            : 'Settings • Theme & Startup';
    }
  }

  /// Builds the main body content based on the selected Menu & user permissions.
  Widget _buildBodyContent(AuthProvider auth) {
    switch (_mainMenu) {
      case MainMenu.notes:
        if (_notesSubTab == 0 && auth.canView(AppTab.maintenanceNotes)) {
          return const MaintenanceNotesScreen(isEmbedded: true);
        }
        if (_notesSubTab == 1 && auth.canView(AppTab.keepNotes)) {
          return const KeepNotesScreen(isEmbedded: true);
        }
        return _buildRestrictedView(
          Icons.note_alt_outlined,
          'Access Restricted',
          'You do not have view permission for Notes.',
        );

      case MainMenu.schedule:
        if (!auth.canView(AppTab.schedule)) {
          return _buildRestrictedView(
            Icons.calendar_today_outlined,
            'Access Restricted',
            'You do not have view permission for Schedule.',
          );
        }
        final bool useScreenshot = _scheduleSubTab == ScheduleSubTab.weekly ||
            _scheduleSubTab == ScheduleSubTab.monthly;
        return Consumer<ScheduleProvider>(
          builder: (context, schedule, _) {
            final scheduleChild = Container(
              color: AppColors.background,
              child: Column(
                children: [
                  _buildCaptureBanner(auth, schedule),
                  Expanded(child: _buildActiveScheduleSubView()),
                ],
              ),
            );

            return Column(
              children: [
                if (auth.isAdmin && _scheduleSubTab == ScheduleSubTab.monthly)
                  const FilterBar(),
                Expanded(
                  child: schedule.isLoading
                      ? const Center(child: CircularProgressIndicator())
                      : schedule.error != null
                          ? _buildErrorView(schedule.error!)
                          : useScreenshot
                              ? Screenshot(
                                  controller: _screenshotController,
                                  child: scheduleChild,
                                )
                              : scheduleChild,
                ),
              ],
            );
          },
        );

      case MainMenu.myZonal:
        final canComplaints = auth.canView(AppTab.zonalComplaints);
        final canCash = auth.canView(AppTab.zonalCash);
        if ((_zonalSubTab == 0 && canComplaints) ||
            (_zonalSubTab == 1 && canCash)) {
          return MyZonalView(
            key: ValueKey('zonal_view_$_zonalSubTab'),
            initialTabIndex: _zonalSubTab,
          );
        }
        return _buildRestrictedView(
          Icons.store_mall_directory_outlined,
          'Access Restricted',
          'You do not have view permission for this My Zonal section.',
        );

      case MainMenu.myDivision:
        if (auth.canView(AppTab.divisionComplaints)) {
          return const MyDivisionView();
        }
        return _buildRestrictedView(
          Icons.domain_disabled_outlined,
          'Access Restricted',
          'You do not have view permission for My Division.',
        );

      case MainMenu.admin:
        if (auth.canView(AppTab.adminUsers)) {
          return const AdminMenuView(initialTabIndex: 0);
        }
        return _buildRestrictedView(
          Icons.admin_panel_settings_outlined,
          'Access Restricted',
          'You do not have view permission for Admin Menu.',
        );

      case MainMenu.settings:
        if (_settingsSubTab == 1 &&
            UserPermissions.canAccessSettingsSites(auth.canView)) {
          return const SitesManagementView();
        }
        return const SettingsScreen();
    }
  }

  Widget _buildNoAccessView() {
    return _buildRestrictedView(
      Icons.lock_outline_rounded,
      'No Tabs Assigned',
      'No modules are enabled for your account yet. Please contact your administrator.',
    );
  }

  Widget _buildRestrictedView(IconData icon, String title, String message) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 64, color: AppColors.silverDark),
            const SizedBox(height: 16),
            Text(title, style: AppTextStyles.heading3),
            const SizedBox(height: 8),
            Text(
              message,
              style: AppTextStyles.bodySmall,
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  /// Builds the active sub-view for Menu 1 (Schedule).
  Widget _buildActiveScheduleSubView() {
    switch (_scheduleSubTab) {
      case ScheduleSubTab.weekly:
        return const WeeklyView();
      case ScheduleSubTab.monthly:
        return const MonthlyView();
      case ScheduleSubTab.all:
        return const AllSchedulesView();
    }
  }

  /// Navigation drawer showing app logo, user name only, and collapsed permission-based sections.
  Widget _buildDrawer(BuildContext context, AuthProvider auth) {
    final displayName = auth.profile?.fullName.isNotEmpty == true
        ? auth.profile!.fullName
        : (auth.profile?.email ?? 'User');
    final initial =
        displayName.isNotEmpty ? displayName[0].toUpperCase() : 'U';

    final showMaintNotes = auth.canView(AppTab.maintenanceNotes);
    final showKeepNotes = auth.canView(AppTab.keepNotes);
    final showNotesGroup = showMaintNotes || showKeepNotes;

    final showSchedule = auth.canView(AppTab.schedule);

    final showZonalComplaints = auth.canView(AppTab.zonalComplaints);
    final showZonalCash = auth.canView(AppTab.zonalCash);
    final showZonalGroup = showZonalComplaints || showZonalCash;

    final showDivisionGroup = auth.canView(AppTab.divisionComplaints);

    final showAdminUsers = auth.canView(AppTab.adminUsers);
    final showAdminGroup = showAdminUsers;
    final showSettingsSites = UserPermissions.canAccessSettingsSites(auth.canView);

    return Drawer(
      backgroundColor: Colors.white,
      child: Column(
        children: [
          // Drawer Header with @F! Logo and User Name ONLY (no company text, no role badge)
          Container(
            width: double.infinity,
            padding: EdgeInsets.only(
              top: MediaQuery.of(context).padding.top + 20,
              bottom: 20,
              left: 20,
              right: 20,
            ),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  AppColors.primaryDark,
                  AppColors.primary,
                  AppColors.primaryLight,
                ],
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 52,
                      height: 52,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: AppColors.accentLight,
                          width: 2,
                        ),
                        boxShadow: const [
                          BoxShadow(
                            color: Color(0x33000000),
                            blurRadius: 8,
                            offset: Offset(0, 3),
                          ),
                        ],
                      ),
                      child: ClipOval(
                        child: Image.asset(
                          'assets/images/app_logo.jpg',
                          fit: BoxFit.cover,
                          cacheWidth: 160,
                          cacheHeight: 160,
                          errorBuilder: (_, __, ___) => CircleAvatar(
                            backgroundColor: AppColors.forestMint,
                            child: Text(
                              initial,
                              style: TextStyle(
                                fontSize: 22,
                                fontWeight: FontWeight.w700,
                                color: AppColors.primary,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 14),
                    const Expanded(
                      child: Text(
                        appName,
                        style: TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                          letterSpacing: 1.5,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Text(
                  displayName,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),

          // Drawer Navigation Items (All sections collapsed by default, gated by per-tab View permission)
          Expanded(
            child: ListView(
              padding:
                  const EdgeInsets.symmetric(vertical: 8, horizontal: 10),
              children: [
                // ── 1. NOTES (COLLAPSED VIEW: MAINTENANCE NOTES & KEEP NOTES) ─
                if (showNotesGroup) ...[
                  const Padding(
                    padding: EdgeInsets.only(left: 14, bottom: 4, top: 4),
                    child: Text(
                      'NOTES',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: AppColors.silverDark,
                        letterSpacing: 1.0,
                      ),
                    ),
                  ),
                  _buildDrawerExpansionTile(
                    icon: Icons.sticky_note_2_rounded,
                    title: 'Notes',
                    subtitle: 'Maintenance Notes & Keep Notes',
                    isAnyChildSelected: _mainMenu == MainMenu.notes,
                    children: [
                      if (showMaintNotes)
                        _buildDrawerSubItem(
                          icon: Icons.assignment_outlined,
                          title: 'Maintenance Notes',
                          isSelected:
                              _mainMenu == MainMenu.notes && _notesSubTab == 0,
                          onTap: () {
                            Navigator.of(context).pop();
                            setState(() {
                              _hasUserNavigated = true;
                              _mainMenu = MainMenu.notes;
                              _notesSubTab = 0;
                            });
                          },
                        ),
                      if (showKeepNotes)
                        _buildDrawerSubItem(
                          icon: Icons.lightbulb_outline_rounded,
                          title: 'Keep Notes',
                          isSelected:
                              _mainMenu == MainMenu.notes && _notesSubTab == 1,
                          onTap: () {
                            Navigator.of(context).pop();
                            setState(() {
                              _hasUserNavigated = true;
                              _mainMenu = MainMenu.notes;
                              _notesSubTab = 1;
                            });
                          },
                        ),
                    ],
                  ),
                ],

                // ── 2. SCHEDULE (COLLAPSED VIEW) ─────────────────────────────
                if (showSchedule) ...[
                  if (showNotesGroup)
                    const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                      child: Divider(color: AppColors.silverLight),
                    ),
                  const Padding(
                    padding: EdgeInsets.only(left: 14, bottom: 4),
                    child: Text(
                      'SCHEDULE',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: AppColors.silverDark,
                        letterSpacing: 1.0,
                      ),
                    ),
                  ),
                  _buildDrawerExpansionTile(
                    icon: Icons.calendar_today_rounded,
                    title: 'Schedule',
                    subtitle: auth.isAdmin
                        ? 'Weekly, Monthly & All Schedules'
                        : 'Weekly, Monthly & My Schedules',
                    isAnyChildSelected: _mainMenu == MainMenu.schedule,
                    children: [
                      _buildDrawerSubItem(
                        icon: Icons.view_week_rounded,
                        title: 'Weekly View',
                        isSelected: _mainMenu == MainMenu.schedule &&
                            _scheduleSubTab == ScheduleSubTab.weekly,
                        onTap: () {
                          Navigator.of(context).pop();
                          setState(() {
                            _hasUserNavigated = true;
                            _mainMenu = MainMenu.schedule;
                            _scheduleSubTab = ScheduleSubTab.weekly;
                          });
                        },
                      ),
                      _buildDrawerSubItem(
                        icon: Icons.calendar_month_rounded,
                        title: 'Monthly View',
                        isSelected: _mainMenu == MainMenu.schedule &&
                            _scheduleSubTab == ScheduleSubTab.monthly,
                        onTap: () {
                          Navigator.of(context).pop();
                          setState(() {
                            _hasUserNavigated = true;
                            _mainMenu = MainMenu.schedule;
                            _scheduleSubTab = ScheduleSubTab.monthly;
                          });
                        },
                      ),
                      _buildDrawerSubItem(
                        icon: Icons.table_rows_rounded,
                        title: auth.isAdmin ? 'All Schedules' : 'My Schedules',
                        isSelected: _mainMenu == MainMenu.schedule &&
                            _scheduleSubTab == ScheduleSubTab.all,
                        onTap: () {
                          Navigator.of(context).pop();
                          setState(() {
                            _hasUserNavigated = true;
                            _mainMenu = MainMenu.schedule;
                            _scheduleSubTab = ScheduleSubTab.all;
                          });
                        },
                      ),
                    ],
                  ),
                ],

                // ── 3. MY ZONAL (COLLAPSED VIEW) ─────────────────────────────
                if (showZonalGroup) ...[
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                    child: Divider(color: AppColors.silverLight),
                  ),
                  const Padding(
                    padding: EdgeInsets.only(left: 14, bottom: 4),
                    child: Text(
                      'MY ZONAL',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: AppColors.silverDark,
                        letterSpacing: 1.0,
                      ),
                    ),
                  ),
                  _buildDrawerExpansionTile(
                    icon: Icons.store_mall_directory_rounded,
                    title: 'My Zonal',
                    subtitle: 'Complaints & Cash Checking',
                    isAnyChildSelected: _mainMenu == MainMenu.myZonal,
                    children: [
                      if (showZonalComplaints)
                        _buildDrawerSubItem(
                          icon: Icons.build_circle_outlined,
                          title: 'Maintenance Complaints',
                          isSelected: _mainMenu == MainMenu.myZonal &&
                              _zonalSubTab == 0,
                          onTap: () {
                            Navigator.of(context).pop();
                            setState(() {
                              _hasUserNavigated = true;
                              _mainMenu = MainMenu.myZonal;
                              _zonalSubTab = 0;
                            });
                          },
                        ),
                      if (showZonalCash)
                        _buildDrawerSubItem(
                          icon: Icons.point_of_sale_rounded,
                          title: 'Cash Checking',
                          isSelected: _mainMenu == MainMenu.myZonal &&
                              _zonalSubTab == 1,
                          onTap: () {
                            Navigator.of(context).pop();
                            setState(() {
                              _hasUserNavigated = true;
                              _mainMenu = MainMenu.myZonal;
                              _zonalSubTab = 1;
                            });
                          },
                        ),
                    ],
                  ),
                ],

                // ── 4. MY DIVISION (COLLAPSED VIEW) ──────────────────────────
                if (showDivisionGroup) ...[
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                    child: Divider(color: AppColors.silverLight),
                  ),
                  const Padding(
                    padding: EdgeInsets.only(left: 14, bottom: 4),
                    child: Text(
                      'MY DIVISION',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: AppColors.silverDark,
                        letterSpacing: 1.0,
                      ),
                    ),
                  ),
                  _buildDrawerExpansionTile(
                    icon: Icons.domain_rounded,
                    title: 'My Division',
                    subtitle: 'Maintenance Complaints',
                    isAnyChildSelected: _mainMenu == MainMenu.myDivision,
                    children: [
                      _buildDrawerSubItem(
                        icon: Icons.build_circle_outlined,
                        title: 'Maintenance Complaints',
                        isSelected: _mainMenu == MainMenu.myDivision,
                        onTap: () {
                          Navigator.of(context).pop();
                          setState(() {
                            _hasUserNavigated = true;
                            _mainMenu = MainMenu.myDivision;
                          });
                        },
                      ),
                    ],
                  ),
                ],

                // ── 5. ADMIN MENU (COLLAPSED VIEW) ───────────────────────────
                if (showAdminGroup) ...[
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                    child: Divider(color: AppColors.silverLight),
                  ),
                  const Padding(
                    padding: EdgeInsets.only(left: 14, bottom: 4),
                    child: Text(
                      'ADMIN MENU',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: AppColors.silverDark,
                        letterSpacing: 1.0,
                      ),
                    ),
                  ),
                  _buildDrawerExpansionTile(
                    icon: Icons.admin_panel_settings_rounded,
                    title: 'Admin Menu',
                    subtitle: 'Users & Tab Permissions',
                    isAnyChildSelected: _mainMenu == MainMenu.admin,
                    children: [
                      _buildDrawerSubItem(
                        icon: Icons.manage_accounts_rounded,
                        title: 'Users',
                        isSelected: _mainMenu == MainMenu.admin,
                        onTap: () {
                          Navigator.of(context).pop();
                          setState(() {
                            _hasUserNavigated = true;
                            _mainMenu = MainMenu.admin;
                            _adminSubTab = 0;
                          });
                        },
                      ),
                    ],
                  ),
                ],

                // ── 6. SETTINGS (COLLAPSED VIEW: THEME, DEFAULT TAB & OWN SITES) ─
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                  child: Divider(color: AppColors.silverLight),
                ),
                const Padding(
                  padding: EdgeInsets.only(left: 14, bottom: 4),
                  child: Text(
                    'SETTINGS',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: AppColors.silverDark,
                      letterSpacing: 1.0,
                    ),
                  ),
                ),
                _buildDrawerExpansionTile(
                  icon: Icons.tune_rounded,
                  title: 'Settings',
                  subtitle: showSettingsSites
                      ? 'Theme, Default Tab & Sites'
                      : 'Theme & Default Opening Tab',
                  isAnyChildSelected: _mainMenu == MainMenu.settings,
                  children: [
                    _buildDrawerSubItem(
                      icon: Icons.palette_outlined,
                      title: 'Theme & Default Tab',
                      isSelected: _mainMenu == MainMenu.settings &&
                          _settingsSubTab == 0,
                      onTap: () {
                        Navigator.of(context).pop();
                        setState(() {
                          _hasUserNavigated = true;
                          _mainMenu = MainMenu.settings;
                          _settingsSubTab = 0;
                        });
                      },
                    ),
                    if (showSettingsSites)
                      _buildDrawerSubItem(
                        icon: Icons.location_city_rounded,
                        title: 'Sites',
                        isSelected: _mainMenu == MainMenu.settings &&
                            _settingsSubTab == 1,
                        onTap: () {
                          Navigator.of(context).pop();
                          setState(() {
                            _hasUserNavigated = true;
                            _mainMenu = MainMenu.settings;
                            _settingsSubTab = 1;
                          });
                        },
                      ),
                  ],
                ),
              ],
            ),
          ),

          // Logout Item at bottom
          const Divider(color: AppColors.silverLight, height: 1),
          ListTile(
            leading:
                const Icon(Icons.logout_rounded, color: AppColors.error),
            title: const Text(
              'Sign Out',
              style: TextStyle(
                color: AppColors.error,
                fontWeight: FontWeight.w600,
                fontSize: 14,
              ),
            ),
            onTap: () {
              Navigator.of(context).pop();
              _handleLogout();
            },
          ),
          const SizedBox(height: 8),
        ],
      ),
    );
  }

  Widget _buildDrawerExpansionTile({
    required IconData icon,
    required String title,
    required String subtitle,
    required bool isAnyChildSelected,
    required List<Widget> children,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Material(
        color: isAnyChildSelected
            ? AppColors.forestMint.withValues(alpha: 0.35)
            : Colors.transparent,
        borderRadius: BorderRadius.circular(10),
        clipBehavior: Clip.antiAlias,
        child: Theme(
        data: Theme.of(context).copyWith(
          dividerColor: Colors.transparent,
          splashColor: Colors.transparent,
        ),
        child: ExpansionTile(
          initiallyExpanded: false,
          tilePadding:
              const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
          childrenPadding:
              const EdgeInsets.only(left: 12, right: 8, bottom: 6),
          leading: Icon(
            icon,
            color:
                isAnyChildSelected ? AppColors.primary : AppColors.silverDark,
            size: 22,
          ),
          title: Text(
            title,
            style: TextStyle(
              fontSize: 14,
              fontWeight:
                  isAnyChildSelected ? FontWeight.w700 : FontWeight.w600,
              color: isAnyChildSelected
                  ? AppColors.primary
                  : AppColors.textPrimary,
            ),
          ),
          subtitle: Text(
            subtitle,
            style: TextStyle(
              fontSize: 11,
              color: isAnyChildSelected
                  ? AppColors.primary
                  : AppColors.textSecondary,
            ),
          ),
          iconColor: AppColors.primary,
          collapsedIconColor: AppColors.silverDark,
          shape: const Border(),
          collapsedShape: const Border(),
          children: children,
          ),
        ),
      ),
    );
  }

  Widget _buildDrawerSubItem({
    required IconData icon,
    required String title,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Material(
        color: isSelected ? AppColors.primary : Colors.transparent,
        borderRadius: BorderRadius.circular(8),
        clipBehavior: Clip.antiAlias,
        child: ListTile(
        dense: true,
        visualDensity: const VisualDensity(horizontal: -2, vertical: -2),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 10, vertical: 0),
        leading: Icon(
          icon,
          size: 18,
          color: isSelected ? Colors.white : AppColors.silverDark,
        ),
        title: Text(
          title,
          style: TextStyle(
            fontSize: 13,
            fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
            color: isSelected ? Colors.white : AppColors.textPrimary,
          ),
        ),
        trailing: isSelected
            ? const Icon(Icons.check_rounded, color: Colors.white, size: 16)
            : null,
        onTap: onTap,
        ),
      ),
    );
  }

  /// Context header included in the captured screenshot.
  Widget _buildCaptureBanner(AuthProvider auth, ScheduleProvider schedule) {
    if (_scheduleSubTab == ScheduleSubTab.weekly ||
        _scheduleSubTab == ScheduleSubTab.all) {
      return const SizedBox.shrink();
    }
    final List<String> tags = [];
    if (auth.isAdmin) {
      tags.add(schedule.filterEngineerName ?? 'All Engineers');
      if (schedule.filterSiteName != null) {
        tags.add(schedule.filterSiteName!);
      }
    } else if (auth.profile?.fullName.isNotEmpty == true) {
      tags.add(auth.profile!.fullName);
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.xs,
      ),
      color: AppColors.surface,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Flexible(
            child: Text(
              tags.isEmpty ? 'Schedule Overview' : tags.join('  •  '),
              style: AppTextStyles.caption.copyWith(
                color: AppColors.primaryDark,
                fontWeight: FontWeight.w600,
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const Text(
            'Monthly View',
            style: AppTextStyles.caption,
          ),
        ],
      ),
    );
  }

  /// Builds an error view with retry action.
  Widget _buildErrorView(String error) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.error_outline, size: 56, color: AppColors.error),
            const SizedBox(height: AppSpacing.md),
            const Text(
              'Something went wrong',
              style: AppTextStyles.heading3,
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              error,
              style: AppTextStyles.bodySmall,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: AppSpacing.lg),
            OutlinedButton.icon(
              onPressed: _loadSchedules,
              icon: const Icon(Icons.refresh),
              label: const Text('Retry'),
            ),
          ],
        ),
      ),
    );
  }
}
