import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:engineer_schedule_app/models/app_theme_model.dart';
import 'package:engineer_schedule_app/models/division_tracker_models.dart';
import 'package:engineer_schedule_app/models/keep_note_model.dart';
import 'package:engineer_schedule_app/models/maintenance_note_model.dart';
import 'package:engineer_schedule_app/models/profile_model.dart';
import 'package:engineer_schedule_app/models/schedule_model.dart';
import 'package:engineer_schedule_app/models/user_permissions_model.dart';
import 'package:engineer_schedule_app/models/zonal_models.dart';
import 'package:engineer_schedule_app/providers/auth_provider.dart';
import 'package:engineer_schedule_app/providers/division_provider.dart';
import 'package:engineer_schedule_app/providers/keep_notes_provider.dart';
import 'package:engineer_schedule_app/providers/maintenance_notes_provider.dart';
import 'package:engineer_schedule_app/providers/schedule_provider.dart';
import 'package:engineer_schedule_app/providers/theme_provider.dart';
import 'package:engineer_schedule_app/providers/zonal_provider.dart';
import 'package:engineer_schedule_app/screens/dashboard/dashboard_screen.dart';
import 'package:engineer_schedule_app/services/division_maintenance_service.dart';
import 'package:engineer_schedule_app/services/supabase_service.dart';
import 'package:engineer_schedule_app/services/zonal_service.dart';
import 'package:engineer_schedule_app/utils/constants.dart';
import 'package:engineer_schedule_app/widgets/weekly_view.dart';

class _FakeAuthProvider extends ChangeNotifier implements AuthProvider {
  ProfileModel? _profile;

  _FakeAuthProvider({ProfileModel? profile}) : _profile = profile;

  @override
  ProfileModel? get profile => _profile;

  @override
  bool get isAdmin => _profile?.isAdmin ?? false;

  @override
  bool get isAuthenticated => _profile != null;

  @override
  bool get isLoading => false;

  @override
  String? get error => null;

  @override
  String get currentUserId => _profile?.id ?? '';

  @override
  bool canView(AppTab tab) => _profile?.canView(tab) ?? false;

  @override
  bool canEdit(AppTab tab) => _profile?.canEdit(tab) ?? false;

  @override
  bool canDelete(AppTab tab) => _profile?.canDelete(tab) ?? false;

  @override
  void updateProfileLocally(ProfileModel updated) {
    if (_profile?.id == updated.id) {
      _profile = updated;
      notifyListeners();
    }
  }

  @override
  Future<void> loadProfile() async {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeScheduleProvider extends ChangeNotifier implements ScheduleProvider {
  final List<ScheduleModel> _items;
  DateTime _focused;

  _FakeScheduleProvider({
    List<ScheduleModel>? items,
    DateTime? focusedDate,
  })  : _items = items ?? const [],
        _focused = focusedDate ?? DateTime(2026, 12, 8);

  @override
  List<ScheduleModel> get schedules => List.unmodifiable(_items);

  @override
  List<ScheduleModel> get allSchedules => List.unmodifiable(_items);

  @override
  List<ProfileModel> get profiles => const [];

  @override
  List<String> get scheduleSites => kPredefinedSites;

  @override
  bool get isLoading => false;

  @override
  String? get error => null;

  @override
  String? get filterEngineerName => null;

  @override
  String? get filterSiteName => null;

  @override
  DateTime get focusedDate => _focused;

  @override
  List<String> get uniqueEngineerNames =>
      _items.map((e) => e.engineerName).toSet().toList()..sort();

  @override
  List<String> get uniqueSiteNames =>
      _items.map((e) => e.siteName).toSet().toList()..sort();

  @override
  Future<void> loadSchedules({
    required bool isAdmin,
    String? userId,
    bool silent = false,
  }) async {}

  @override
  Future<void> loadScheduleSites() async {}

  @override
  void setFocusedDate(DateTime date) {
    _focused = date;
    notifyListeners();
  }

  @override
  List<ScheduleModel> getSchedulesForDate(DateTime date) => const [];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeMaintenanceNotesProvider extends ChangeNotifier
    implements MaintenanceNotesProvider {
  @override
  bool get isLoading => false;

  @override
  String? get error => null;

  @override
  List<MaintenanceNote> get allNotes => const [];

  @override
  List<SiteNotesGroup> get groupedNotesBySite => const [];

  @override
  int get totalActiveCount => 0;

  @override
  String get filterSite => 'ALL';

  @override
  String get filterStatus => 'ALL';

  @override
  bool get hideClosed => false;

  @override
  String get searchQuery => '';

  @override
  List<String> get noteSites => const [];

  @override
  Future<void> initialize({bool isAdmin = true, String? userId}) async {}

  @override
  Future<void> loadNotes({
    bool silent = false,
    bool? isAdmin,
    String? userId,
  }) async {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeKeepNotesProvider extends ChangeNotifier
    implements KeepNotesProvider {
  @override
  bool get isLoading => false;

  @override
  String? get error => null;

  @override
  List<KeepNote> get allNotes => const [];

  @override
  List<KeepNote> get filteredNotes => const [];

  @override
  List<KeepNote> get pinnedNotes => const [];

  @override
  List<KeepNote> get otherNotes => const [];

  @override
  String get searchQuery => '';

  @override
  String get filterScope => 'ALL';

  @override
  String get filterColor => 'ALL';

  @override
  int get totalCount => 0;

  @override
  int get pinnedTotalCount => 0;

  @override
  Future<void> initialize({String? userId}) async {}

  @override
  Future<void> loadNotes({bool silent = false}) async {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeZonalService implements ZonalService {
  @override
  Future<List<Site>> fetchSites({String? userId}) async => const [];

  @override
  Future<List<MaintenanceComplaint>> fetchComplaints({
    String? siteId,
    String? priority,
    String? status,
    String? userId,
  }) async =>
      const [];

  @override
  Future<List<CashVerification>> fetchVerificationHistory({
    String? siteId,
    String? userId,
  }) async =>
      const [];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeDivisionMaintenanceService implements DivisionMaintenanceService {
  @override
  Future<TrackerFetchResult> fetchDashboard() async =>
      TrackerFetchResult.connected(const TrackerSnapshot());

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _RecordingSupabaseService implements SupabaseService {
  String? lastSavedTheme;
  String? lastSavedDefaultTab;
  ProfileModel baseProfile;

  _RecordingSupabaseService(this.baseProfile);

  @override
  Future<ProfileModel> updateUserPreferences({
    required String userId,
    String? preferredTheme,
    String? defaultOpeningTab,
  }) async {
    if (preferredTheme != null) lastSavedTheme = preferredTheme;
    if (defaultOpeningTab != null) lastSavedDefaultTab = defaultOpeningTab;
    baseProfile = baseProfile.copyWith(
      preferredTheme: preferredTheme ?? baseProfile.preferredTheme,
      defaultOpeningTab: defaultOpeningTab ?? baseProfile.defaultOpeningTab,
    );
    return baseProfile;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  tearDown(() {
    AppColors.activeTheme = AppThemePresets.forest;
  });

  group('ThemePresets & ThemeProvider', () {
    test('provides 5 distinct themes and syncs theme & default tab preferences',
        () async {
      expect(AppThemePresets.all.length, 5);
      expect(
        AppThemePresets.all.map((t) => t.id).toSet(),
        {'forest', 'ocean', 'indigo', 'crimson', 'bronze'},
      );

      const profile = ProfileModel(
        id: 'u1',
        email: 'amarnath@test.com',
        fullName: 'Amarnath Guru G R',
        role: 'admin',
        preferredTheme: 'indigo',
        defaultOpeningTab: 'schedule_weekly',
      );
      final fakeService = _RecordingSupabaseService(profile);
      final themeProvider = ThemeProvider(
        supabaseService: fakeService,
        enablePersistence: false,
      );

      await themeProvider.syncFromProfile(profile);
      expect(themeProvider.currentTheme.id, 'indigo');
      expect(AppColors.primary, AppThemePresets.indigo.primary);
      expect(
        themeProvider.defaultOpeningTab,
        DefaultOpeningTabOption.scheduleWeekly,
      );

      await themeProvider.setTheme(AppThemePresets.ocean, userId: 'u1');
      expect(themeProvider.currentTheme.id, 'ocean');
      expect(AppColors.primary, AppThemePresets.ocean.primary);
      expect(fakeService.lastSavedTheme, 'ocean');

      await themeProvider.setDefaultOpeningTab(
        DefaultOpeningTabOption.notesKeep,
        userId: 'u1',
      );
      expect(
        themeProvider.defaultOpeningTab,
        DefaultOpeningTabOption.notesKeep,
      );
      expect(fakeService.lastSavedDefaultTab, 'notes_keep');
    });
  });

  group('WeeklyView 5 Share Image Formats & Name-Only Header', () {
    testWidgets(
      'all 5 theme formats display only engineer name in header with no gear or tools icons',
      (WidgetTester tester) async {
        final focused = DateTime(2026, 12, 8);
        final items = [
          ScheduleModel(
            id: 's1',
            userId: 'u1',
            engineerName: 'Amarnath Guru G R',
            scheduleDate: focused,
            siteName: 'NEMAM',
          ),
        ];

        final auth = _FakeAuthProvider(
          profile: const ProfileModel(
            id: 'u1',
            email: 'amarnath@test.com',
            fullName: 'Amarnath Guru G R',
            role: 'admin',
          ),
        );
        final schedProvider = _FakeScheduleProvider(
          items: items,
          focusedDate: focused,
        );

        for (final preset in AppThemePresets.all) {
          final themeProvider = ThemeProvider(
            initialTheme: preset,
            enablePersistence: false,
          );

          await tester.pumpWidget(
            MultiProvider(
              providers: [
                ChangeNotifierProvider<AuthProvider>.value(value: auth),
                ChangeNotifierProvider<ScheduleProvider>.value(
                  value: schedProvider,
                ),
                ChangeNotifierProvider<ThemeProvider>.value(
                  value: themeProvider,
                ),
              ],
              child: const MaterialApp(
                home: Scaffold(body: WeeklyView()),
              ),
            ),
          );
          await tester.pumpAndSettle();

          // Name appears in header cleanly across all 5 theme formats
          expect(find.text('Amarnath Guru G R'), findsOneWidget);
          expect(find.text('NEMAM'), findsOneWidget);
          expect(find.text('08-12-2026, Tue'), findsOneWidget);

          // Gear and crossed tools icons are completely removed from header
          expect(find.byIcon(Icons.settings), findsNothing);
          expect(find.byIcon(Icons.construction_rounded), findsNothing);
        }
      },
    );
  });

  group('Settings Tab & Default Opening Tab', () {
    testWidgets(
      'Dashboard opens configured Default Opening Tab, and Settings tab lets user switch 5 themes & Default Opening Tab',
      (WidgetTester tester) async {
        const profile = ProfileModel(
          id: 'u1',
          email: 'amarnath@test.com',
          fullName: 'Amarnath Guru G R',
          role: 'admin',
          preferredTheme: 'forest',
          defaultOpeningTab: 'schedule_weekly',
        );
        final fakeService = _RecordingSupabaseService(profile);
        final auth = _FakeAuthProvider(profile: profile);
        final themeProvider = ThemeProvider(
          initialTheme: AppThemePresets.forest,
          initialDefaultTab: DefaultOpeningTabOption.scheduleWeekly,
          supabaseService: fakeService,
          enablePersistence: false,
        );

        await tester.pumpWidget(
          MultiProvider(
            providers: [
              ChangeNotifierProvider<AuthProvider>.value(value: auth),
              ChangeNotifierProvider<ThemeProvider>.value(value: themeProvider),
              ChangeNotifierProvider<ScheduleProvider>.value(
                value: _FakeScheduleProvider(),
              ),
              ChangeNotifierProvider<MaintenanceNotesProvider>.value(
                value: _FakeMaintenanceNotesProvider(),
              ),
              ChangeNotifierProvider<KeepNotesProvider>.value(
                value: _FakeKeepNotesProvider(),
              ),
              ChangeNotifierProvider<ZonalProvider>.value(
                value: ZonalProvider(service: _FakeZonalService()),
              ),
              ChangeNotifierProvider<DivisionProvider>.value(
                value: DivisionProvider(service: _FakeDivisionMaintenanceService()),
              ),
            ],
            child: Consumer<ThemeProvider>(
              builder: (context, tp, _) => MaterialApp(
                theme: tp.buildThemeData(),
                home: const DashboardScreen(),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Starts on Schedule • Weekly View instead of Notes because Default Opening Tab is set to schedule_weekly
        expect(find.text('Schedule • Weekly View'), findsOneWidget);

        // Open Drawer -> Scroll to Settings -> expand -> tap Theme
        await tester.tap(find.byTooltip('Open Menu'));
        await tester.pumpAndSettle();

        final drawerScrollable = find.descendant(
          of: find.byType(Drawer),
          matching: find.byType(Scrollable),
        ).first;
        await tester.scrollUntilVisible(
          find.text('Settings'),
          200,
          scrollable: drawerScrollable,
        );
        await tester.ensureVisible(find.text('Settings'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Settings'));
        await tester.pumpAndSettle();
        await tester.scrollUntilVisible(
          find.text('Theme'),
          100,
          scrollable: drawerScrollable,
        );
        await tester.ensureVisible(find.text('Theme'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Theme'));
        await tester.pumpAndSettle();

        expect(find.text('Settings • Theme'), findsOneWidget);
        expect(find.text('App Theme & Schedule Share Format'), findsOneWidget);
        expect(find.text('Default Opening Tab'), findsNothing);
        expect(find.text('Forest Emerald'), findsOneWidget);
        expect(find.text('Ocean Cobalt'), findsOneWidget);
        expect(find.text('Royal Indigo'), findsOneWidget);
        expect(find.text('Crimson Slate'), findsOneWidget);
        expect(find.text('Teak & Amber'), findsOneWidget);

        // Switch Theme to Royal Indigo
        await tester.ensureVisible(find.text('Royal Indigo'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Royal Indigo'));
        await tester.pumpAndSettle();
        expect(themeProvider.currentTheme.id, 'indigo');
        expect(AppColors.primary, AppThemePresets.indigo.primary);
        expect(fakeService.lastSavedTheme, 'indigo');

        // Open Drawer -> Settings -> Default Tab & select Notes • Keep Notes
        await tester.tap(find.byTooltip('Open Menu'));
        await tester.pumpAndSettle();
        final drawerScrollable2 = find.descendant(
          of: find.byType(Drawer),
          matching: find.byType(Scrollable),
        ).first;
        await tester.scrollUntilVisible(
          find.text('Settings'),
          200,
          scrollable: drawerScrollable2,
        );
        await tester.ensureVisible(find.text('Settings'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Settings'));
        await tester.pumpAndSettle();
        await tester.scrollUntilVisible(
          find.text('Default Tab'),
          100,
          scrollable: drawerScrollable2,
        );
        await tester.ensureVisible(find.text('Default Tab'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Default Tab'));
        await tester.pumpAndSettle();

        expect(find.text('Settings • Default Tab'), findsOneWidget);
        expect(find.text('App Theme & Schedule Share Format'), findsNothing);
        expect(find.text('Default Opening Tab'), findsOneWidget);
        final settingsScroll = find.byType(Scrollable).first;
        await tester.scrollUntilVisible(
          find.text('Notes • Keep Notes'),
          200,
          scrollable: settingsScroll,
        );
        await tester.ensureVisible(find.text('Notes • Keep Notes'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Notes • Keep Notes'));
        await tester.pumpAndSettle();

        expect(
          themeProvider.defaultOpeningTab,
          DefaultOpeningTabOption.notesKeep,
        );
        expect(fakeService.lastSavedDefaultTab, 'notes_keep');
      },
    );

    testWidgets(
      'SettingsScreen shows only permitted Default Opening Tab choices for restricted users',
      (WidgetTester tester) async {
        const restrictedPerms = UserPermissions({
          AppTab.maintenanceNotes: TabPermission.viewOnly,
          AppTab.keepNotes: TabPermission.all,
          AppTab.schedule: TabPermission.none,
          AppTab.zonalComplaints: TabPermission.none,
          AppTab.zonalCash: TabPermission.none,
          AppTab.divisionComplaints: TabPermission.none,
          AppTab.adminUsers: TabPermission.none,
          AppTab.adminSites: TabPermission.none,
        });

        final auth = _FakeAuthProvider(
          profile: const ProfileModel(
            id: 'u2',
            email: 'user@test.com',
            fullName: 'Nandakumar R',
            role: 'user',
            permissions: restrictedPerms,
          ),
        );
        final themeProvider = ThemeProvider(enablePersistence: false);

        await tester.pumpWidget(
          MultiProvider(
            providers: [
              ChangeNotifierProvider<AuthProvider>.value(value: auth),
              ChangeNotifierProvider<ThemeProvider>.value(value: themeProvider),
              ChangeNotifierProvider<ScheduleProvider>.value(
                value: _FakeScheduleProvider(),
              ),
              ChangeNotifierProvider<MaintenanceNotesProvider>.value(
                value: _FakeMaintenanceNotesProvider(),
              ),
              ChangeNotifierProvider<KeepNotesProvider>.value(
                value: _FakeKeepNotesProvider(),
              ),
              ChangeNotifierProvider<ZonalProvider>.value(
                value: ZonalProvider(service: _FakeZonalService()),
              ),
              ChangeNotifierProvider<DivisionProvider>.value(
                value: DivisionProvider(service: _FakeDivisionMaintenanceService()),
              ),
            ],
            child: const MaterialApp(home: DashboardScreen()),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byTooltip('Open Menu'));
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.text('Settings'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Settings'));
        await tester.pumpAndSettle();
        // Settings has only Theme and Default Tab (no Sites or Site Masters)
        expect(find.text('Sites'), findsNothing);
        expect(find.text('Site Masters'), findsNothing);
        await tester.ensureVisible(find.text('Default Tab'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Default Tab'));
        await tester.pumpAndSettle();

        expect(find.text('Notes • Maintenance Notes'), findsOneWidget);
        expect(find.text('Notes • Keep Notes'), findsOneWidget);
        expect(find.text('Settings • Sites'), findsNothing);
        expect(find.text('Schedule • Weekly View'), findsNothing);
        expect(
          find.text('My Data • Maintenance Tracker • Complaint Log'),
          findsNothing,
        );
        expect(find.text('Admin Menu • Users'), findsNothing);
        expect(find.text('Admin Menu • Site Masters'), findsNothing);
      },
    );
  });
}
