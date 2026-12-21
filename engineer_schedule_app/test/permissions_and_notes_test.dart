import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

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
import 'package:engineer_schedule_app/providers/zonal_provider.dart';
import 'package:engineer_schedule_app/screens/dashboard/dashboard_screen.dart';
import 'package:engineer_schedule_app/services/division_maintenance_service.dart';
import 'package:engineer_schedule_app/services/keep_notes_service.dart';
import 'package:engineer_schedule_app/services/supabase_service.dart';
import 'package:engineer_schedule_app/services/zonal_service.dart';
import 'package:engineer_schedule_app/utils/constants.dart';
import 'package:engineer_schedule_app/widgets/user_management_view.dart';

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
  @override
  List<ScheduleModel> get schedules => const [];

  @override
  List<ScheduleModel> get allSchedules => const [];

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
  DateTime get focusedDate => DateTime(2026, 12, 8);

  @override
  List<String> get uniqueEngineerNames => const [];

  @override
  List<String> get uniqueSiteNames => const [];

  @override
  Future<void> loadSchedules({
    required bool isAdmin,
    String? userId,
    bool silent = false,
  }) async {}

  @override
  Future<void> loadScheduleSites() async {}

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

class _FakeKeepNotesService implements KeepNotesService {
  final List<KeepNote> _notes;

  _FakeKeepNotesService({List<KeepNote>? initialNotes})
      : _notes = List<KeepNote>.from(initialNotes ?? const []);

  @override
  Future<List<KeepNote>> fetchNotes() async => List.unmodifiable(_notes);

  @override
  Future<KeepNote> createNote(KeepNote note) async {
    final created = note.copyWith(id: 'kn-${_notes.length + 1}');
    _notes.insert(0, created);
    return created;
  }

  @override
  Future<KeepNote> updateNote(KeepNote note) async {
    final idx = _notes.indexWhere((n) => n.id == note.id);
    if (idx != -1) {
      _notes[idx] = note.copyWith(updatedAt: DateTime.now());
    }
    return note;
  }

  @override
  Future<void> deleteNote(String id) async {
    _notes.removeWhere((n) => n.id == id);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeZonalService implements ZonalService {
  final List<Site> _sites;
  final List<MaintenanceComplaint> _complaints;

  _FakeZonalService({
    List<Site>? initialSites,
    List<MaintenanceComplaint>? initialComplaints,
  })  : _sites = List<Site>.from(initialSites ?? const []),
        _complaints =
            List<MaintenanceComplaint>.from(initialComplaints ?? const []);

  @override
  Future<List<Site>> fetchSites({String? userId}) async =>
      List.unmodifiable(_sites);

  @override
  Future<List<MaintenanceComplaint>> fetchComplaints({
    String? siteId,
    String? priority,
    String? status,
    String? userId,
  }) async =>
      List.unmodifiable(_complaints);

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
  final TrackerSnapshot _snapshot;

  _FakeDivisionMaintenanceService({TrackerSnapshot? snapshot})
      : _snapshot = snapshot ??
            const TrackerSnapshot(
              sites: [
                TrackerSite(
                  sNo: '1',
                  site: 'Avadi',
                  region: 'Tamil Nadu',
                  division: 'Division 1',
                  inCharge: 'Amarnath Guru',
                  area: 'Chennai',
                ),
              ],
            );

  @override
  Future<TrackerFetchResult> fetchDashboard() async =>
      TrackerFetchResult.connected(_snapshot);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeSupabaseService implements SupabaseService {
  final List<ProfileModel> _profiles;

  _FakeSupabaseService(this._profiles);

  @override
  Future<List<ProfileModel>> getAllProfiles() async =>
      List.unmodifiable(_profiles);

  @override
  Future<ProfileModel> updateUserPermissions({
    required String userId,
    required UserPermissions permissions,
  }) async {
    final idx = _profiles.indexWhere((p) => p.id == userId);
    if (idx == -1) throw Exception('User not found');
    final updated = _profiles[idx].copyWith(permissions: permissions);
    _profiles[idx] = updated;
    return updated;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  group('UserPermissions model', () {
    test('toggling edit/delete enforces view invariant and round-trips JSON', () {
      final base = UserPermissions.standardDefault();
      expect(base.canView(AppTab.divisionComplaints), isFalse);
      expect(base.canEdit(AppTab.divisionComplaints), isFalse);

      // Enabling Edit automatically turns View ON
      final withDivEdit =
          base.toggleAction(AppTab.divisionComplaints, edit: true);
      expect(withDivEdit.canView(AppTab.divisionComplaints), isTrue);
      expect(withDivEdit.canEdit(AppTab.divisionComplaints), isTrue);
      expect(withDivEdit.canDelete(AppTab.divisionComplaints), isFalse);

      // Turning View OFF clears Edit & Delete
      final viewOff =
          withDivEdit.toggleAction(AppTab.divisionComplaints, view: false);
      expect(viewOff.canView(AppTab.divisionComplaints), isFalse);
      expect(viewOff.canEdit(AppTab.divisionComplaints), isFalse);
      expect(viewOff.canDelete(AppTab.divisionComplaints), isFalse);

      // JSON round-trip preserves all 8 tabs
      final roundTrip = UserPermissions.fromJson(withDivEdit.toJson());
      expect(roundTrip, equals(withDivEdit));
    });
  });

  group('KeepNotesProvider', () {
    test('loads, filters, pins, creates, and deletes Keep Notes with cache', () async {
      final now = DateTime(2026, 12, 8);
      final service = _FakeKeepNotesService(
        initialNotes: [
          KeepNote(
            id: 'k1',
            userId: 'u1',
            authorName: 'Amarnath Guru G R',
            title: 'Gate Pass Reminder',
            content: 'Carry safety boots for Tondiarpet',
            color: KeepNoteColorStyle.mintKey,
            isPinned: true,
            isShared: true,
            createdAt: now,
            updatedAt: now,
          ),
          KeepNote(
            id: 'k2',
            userId: 'u2',
            authorName: 'Nandakumar R',
            title: 'Spares Stock',
            content: 'Order 2 pressure gauges',
            color: KeepNoteColorStyle.amberKey,
            isPinned: false,
            isShared: true,
            createdAt: now,
            updatedAt: now.subtract(const Duration(hours: 1)),
          ),
        ],
      );

      final provider = KeepNotesProvider(service: service);
      await provider.initialize(userId: 'u1');

      expect(provider.totalCount, 2);
      expect(provider.pinnedNotes.length, 1);
      expect(provider.otherNotes.length, 1);

      provider.setFilterScope('MINE');
      expect(provider.filteredNotes.length, 1);
      expect(provider.filteredNotes.first.id, 'k1');

      provider.clearFilters();
      provider.setSearchQuery('gauges');
      expect(provider.filteredNotes.length, 1);
      expect(provider.filteredNotes.first.id, 'k2');

      provider.clearFilters();
      await provider.addNote(
        title: 'Valve Check',
        content: 'Inspect non-return valve',
        authorName: 'Amarnath Guru G R',
        userId: 'u1',
      );
      expect(provider.totalCount, 3);

      await provider.deleteNote('k2');
      expect(provider.totalCount, 2);
    });
  });

  group('Notes Drawer Tab, Branding Removal & Tab Permissions UI', () {
    testWidgets(
      'Drawer removes company & position labels, shows user name only, and nests Maintenance Notes & Keep Notes inside Notes tab',
      (WidgetTester tester) async {
        final auth = _FakeAuthProvider(
          profile: const ProfileModel(
            id: 'u1',
            email: 'amarnath@test.com',
            fullName: 'Amarnath Guru G R',
            role: 'admin',
          ),
        );
        final keepProvider = KeepNotesProvider(
          service: _FakeKeepNotesService(
            initialNotes: [
              KeepNote(
                id: 'k1',
                userId: 'u1',
                authorName: 'Amarnath Guru G R',
                title: 'Weekly Checklist',
                content: 'Verify flow meters at OWP',
                color: KeepNoteColorStyle.mintKey,
                isPinned: true,
                isShared: true,
                createdAt: DateTime(2026, 12, 8),
                updatedAt: DateTime(2026, 12, 8),
              ),
            ],
          ),
        );

        await tester.pumpWidget(
          MultiProvider(
            providers: [
              ChangeNotifierProvider<AuthProvider>.value(value: auth),
              ChangeNotifierProvider<ScheduleProvider>.value(
                value: _FakeScheduleProvider(),
              ),
              ChangeNotifierProvider<MaintenanceNotesProvider>.value(
                value: _FakeMaintenanceNotesProvider(),
              ),
              ChangeNotifierProvider<KeepNotesProvider>.value(
                value: keepProvider,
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

        expect(find.text('Notes • Maintenance Notes'), findsOneWidget);

        // Open Drawer
        await tester.tap(find.byTooltip('Open Menu'));
        await tester.pumpAndSettle();

        // Name only; no branding & no ADMINISTRATOR / FIELD ENGINEER labels
        expect(find.text('Amarnath Guru G R'), findsOneWidget);
        expect(find.text('AADHYA FLUID INDUSTRIES'), findsNothing);
        expect(find.text('ADMINISTRATOR'), findsNothing);
        expect(find.text('FIELD ENGINEER'), findsNothing);

        // Expand Notes tab -> reveals Maintenance Notes & Keep Notes
        expect(find.text('Notes'), findsOneWidget);
        await tester.tap(find.text('Notes'));
        await tester.pumpAndSettle();

        expect(find.text('Maintenance Notes'), findsWidgets);
        expect(find.text('Keep Notes'), findsOneWidget);

        await tester.tap(find.text('Keep Notes'));
        await tester.pumpAndSettle();

        expect(find.text('Notes • Keep Notes'), findsOneWidget);
        expect(find.text('Weekly Checklist'), findsOneWidget);
        expect(find.text('New Note'), findsOneWidget);
      },
    );

    testWidgets(
      'Admin Menu > Users displays user names without position tags and lets every user toggle View/Edit/Delete across all tabs',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(1280, 1600);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final adminUser = ProfileModel(
          id: 'u1',
          email: 'admin@test.com',
          fullName: 'Amarnath Guru G R',
          role: 'admin',
          permissions: UserPermissions.allAccess(),
        );
        final userOne = ProfileModel(
          id: 'u2',
          email: 'nanda@test.com',
          fullName: 'Nandakumar R',
          role: 'user',
          permissions: UserPermissions.standardDefault(),
        );

        final fakeService = _FakeSupabaseService([adminUser, userOne]);
        final auth = _FakeAuthProvider(profile: adminUser);

        await tester.pumpWidget(
          MultiProvider(
            providers: [
              ChangeNotifierProvider<AuthProvider>.value(value: auth),
              ChangeNotifierProvider<ScheduleProvider>.value(
                value: _FakeScheduleProvider(),
              ),
            ],
            child: MaterialApp(
              home: UserManagementView(supabaseService: fakeService),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Names shown cleanly with ZERO position badges
        expect(find.text('Amarnath Guru G R'), findsOneWidget);
        expect(find.text('Nandakumar R'), findsOneWidget);
        expect(find.text('ADMIN'), findsNothing);
        expect(find.text('ENGINEER'), findsNothing);
        expect(find.text('ADMINISTRATOR'), findsNothing);
        expect(find.text('FIELD ENGINEER'), findsNothing);

        // Both users display all 7 configurable permission tabs (everything except Settings)
        expect(find.text('Maintenance Notes'), findsNWidgets(2));
        expect(find.text('Keep Notes'), findsNWidgets(2));
        expect(find.text('Site Masters'), findsNWidgets(2));
        expect(find.text('Zonal Complaints'), findsNothing);
        expect(find.text('View'), findsNWidgets(14));
        expect(find.text('Edit'), findsNWidgets(14));
        expect(find.text('Delete'), findsNWidgets(14));

        // Scroll down to Nandakumar R's permission rows inside ListView
        final scrollable = find.byType(Scrollable).first;
        final maintEditFinder = find.text('Edit').at(7);
        await tester.scrollUntilVisible(
          maintEditFinder,
          150,
          scrollable: scrollable,
        );
        await tester.ensureVisible(maintEditFinder);
        await tester.pumpAndSettle();
        await tester.tap(maintEditFinder);
        await tester.pumpAndSettle();

        // Grant View & Edit on Nandakumar's Maintenance Tracker tab (index 4 on 2nd user = 7 + 4 = 11)
        final divViewFinder = find.text('Edit').at(11);
        await tester.scrollUntilVisible(
          divViewFinder,
          150,
          scrollable: scrollable,
        );
        await tester.ensureVisible(divViewFinder);
        await tester.pumpAndSettle();
        await tester.tap(divViewFinder);
        await tester.pumpAndSettle();

        final updatedUserOne =
            (await fakeService.getAllProfiles()).firstWhere((p) => p.id == 'u2');
        expect(
          updatedUserOne.canView(AppTab.maintenanceNotes),
          isTrue,
        );
        expect(
          updatedUserOne.canEdit(AppTab.maintenanceNotes),
          isFalse,
        );
        expect(
          updatedUserOne.canView(AppTab.divisionComplaints),
          isTrue,
        );
        expect(
          updatedUserOne.canEdit(AppTab.divisionComplaints),
          isTrue,
        );
      },
    );

    testWidgets(
      'User with View-only permissions on Maintenance Notes & My Division sees tabs read-only and hides unpermitted tabs',
      (WidgetTester tester) async {
        const customPerms = UserPermissions({
          AppTab.maintenanceNotes: TabPermission.viewOnly,
          AppTab.keepNotes:
              TabPermission(view: true, edit: true, delete: false),
          AppTab.schedule: TabPermission.none,
          AppTab.zonalComplaints: TabPermission.none,
          AppTab.zonalCash: TabPermission.none,
          AppTab.divisionComplaints: TabPermission.viewOnly,
          AppTab.adminUsers: TabPermission.none,
          AppTab.adminSites: TabPermission.none,
        });

        final auth = _FakeAuthProvider(
          profile: const ProfileModel(
            id: 'u2',
            email: 'user1@test.com',
            fullName: 'Nandakumar R',
            role: 'user',
            permissions: customPerms,
          ),
        );

        await tester.pumpWidget(
          MultiProvider(
            providers: [
              ChangeNotifierProvider<AuthProvider>.value(value: auth),
              ChangeNotifierProvider<ScheduleProvider>.value(
                value: _FakeScheduleProvider(),
              ),
              ChangeNotifierProvider<MaintenanceNotesProvider>.value(
                value: _FakeMaintenanceNotesProvider(),
              ),
              ChangeNotifierProvider<KeepNotesProvider>.value(
                value: KeepNotesProvider(service: _FakeKeepNotesService()),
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

        // Maintenance Notes is View-only -> Add Note FAB is hidden
        expect(find.text('Notes • Maintenance Notes'), findsOneWidget);
        expect(find.text('Add Note'), findsNothing);

        // Open Drawer -> only Notes & My Data appear; Schedule/Cash Checking/Admin Menu hidden
        await tester.tap(find.byTooltip('Open Menu'));
        await tester.pumpAndSettle();

        expect(find.text('Notes'), findsOneWidget);
        expect(find.text('My Data'), findsOneWidget);
        expect(find.text('Schedule'), findsNothing);
        expect(find.text('Admin Menu'), findsNothing);

        // Navigate to My Data -> Maintenance Tracker -> Complaint Log (View-only hides Log Complaint button)
        await tester.tap(find.text('My Data'));
        await tester.pumpAndSettle();
        expect(find.text('Cash Checking'), findsNothing);
        await tester.tap(find.text('Maintenance Tracker').last);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Complaint Log'));
        await tester.pumpAndSettle();

        expect(
          find.text('My Data • Maintenance Tracker • Complaint Log'),
          findsOneWidget,
        );
        expect(find.text('Log Complaint'), findsNothing);
      },
    );
  });
}
