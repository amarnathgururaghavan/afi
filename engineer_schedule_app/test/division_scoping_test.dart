import 'package:engineer_schedule_app/models/division_tracker_models.dart';
import 'package:engineer_schedule_app/models/profile_model.dart';
import 'package:engineer_schedule_app/models/user_permissions_model.dart';
import 'package:engineer_schedule_app/providers/auth_provider.dart';
import 'package:engineer_schedule_app/providers/division_provider.dart';
import 'package:engineer_schedule_app/services/division_maintenance_service.dart';
import 'package:engineer_schedule_app/services/supabase_service.dart';
import 'package:engineer_schedule_app/widgets/my_division_view.dart';
import 'package:engineer_schedule_app/widgets/user_management_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

class _FakeAuthProvider extends ChangeNotifier implements AuthProvider {
  ProfileModel? _profile;

  _FakeAuthProvider(this._profile);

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

  UserPermissions get permissions =>
      _profile?.effectivePermissions ?? UserPermissions.standardDefault();

  @override
  bool canView(AppTab tab) => permissions.canView(tab);

  @override
  bool canEdit(AppTab tab) => permissions.canEdit(tab);

  @override
  bool canDelete(AppTab tab) => permissions.canDelete(tab);

  @override
  void updateProfileLocally(ProfileModel updated) {
    _profile = updated;
    notifyListeners();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeDivisionService extends DivisionMaintenanceService {
  final TrackerSnapshot _snapshot;
  int addCalls = 0;
  int updateCalls = 0;
  int deleteCalls = 0;

  _FakeDivisionService(this._snapshot);

  @override
  Future<TrackerFetchResult> fetchDashboard() async {
    return TrackerFetchResult.connected(_snapshot);
  }

  @override
  Future<({TrackerComplaint complaint, String nextId})> addComplaint(
    Map<String, dynamic> payload,
  ) async {
    addCalls++;
    final site = payload['site']?.toString() ?? '';
    final meta = _snapshot.findSiteByName(site);
    return (
      complaint: TrackerComplaint(
        id: 'TPM-0099',
        site: site,
        region: meta?.region ?? '',
        division: meta?.division ?? '',
        description: payload['description']?.toString() ?? '',
      ),
      nextId: 'TPM-0100',
    );
  }

  @override
  Future<TrackerComplaint> updateComplaint(Map<String, dynamic> payload) async {
    updateCalls++;
    return TrackerComplaint(
      id: payload['id']?.toString() ?? '',
      site: 'Avadi',
      division: 'Division 1',
      description: 'Updated issue',
      status: payload['status']?.toString() ?? 'Open',
    );
  }

  @override
  Future<({String deletedId, String nextId})> deleteComplaint({
    required String id,
    int? row,
  }) async {
    deleteCalls++;
    return (deletedId: id, nextId: 'TPM-0100');
  }
}

class _FakeSupabaseService implements SupabaseService {
  List<ProfileModel> profiles;
  final List<({String userId, List<String> divisions})> divisionUpdates = [];
  final List<({String userId, List<String> sites})> siteUpdates = [];

  _FakeSupabaseService(this.profiles);

  @override
  Future<List<ProfileModel>> getAllProfiles() async => profiles;

  @override
  Future<ProfileModel> updateUserAllowedDivisions({
    required String userId,
    required List<String> allowedDivisions,
  }) async {
    divisionUpdates.add((userId: userId, divisions: allowedDivisions));
    final idx = profiles.indexWhere((p) => p.id == userId);
    final updated = profiles[idx].copyWith(allowedDivisions: allowedDivisions);
    profiles = List<ProfileModel>.from(profiles)..[idx] = updated;
    return updated;
  }

  @override
  Future<ProfileModel> updateUserAllowedDivisionSites({
    required String userId,
    required List<String> allowedDivisionSites,
  }) async {
    siteUpdates.add((userId: userId, sites: allowedDivisionSites));
    final idx = profiles.indexWhere((p) => p.id == userId);
    final updated = profiles[idx].copyWith(
      allowedDivisionSites: allowedDivisionSites,
    );
    profiles = List<ProfileModel>.from(profiles)..[idx] = updated;
    return updated;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

TrackerSnapshot _buildSampleSnapshot() {
  return const TrackerSnapshot(
    spreadsheetTitle: 'Thenpandian Group - Maintenance Complaint Tracker',
    nextId: 'TPM-0003',
    sites: [
      TrackerSite(site: 'Avadi', region: 'Tamil Nadu', division: 'Division 1'),
      TrackerSite(site: 'Nagasandra', region: 'Karnataka', division: 'Division 5'),
      TrackerSite(site: 'Hyderabad', region: 'Telangana', division: 'Division 8'),
    ],
    regionsMeta: [
      TrackerRegionMeta(region: 'Tamil Nadu', divisionsCovered: 'Division 1–4'),
      TrackerRegionMeta(region: 'Karnataka', divisionsCovered: 'Division 5–7'),
      TrackerRegionMeta(region: 'Telangana', divisionsCovered: 'Division 8'),
    ],
    divisionsMeta: [
      TrackerDivisionMeta(division: 'Division 1', region: 'Tamil Nadu'),
      TrackerDivisionMeta(division: 'Division 5', region: 'Karnataka'),
      TrackerDivisionMeta(division: 'Division 8', region: 'Telangana'),
    ],
    kaRotation: [
      TrackerKaRotationEntry(
        month: 'Jan 2027',
        division: 'Division 5',
        area: 'North KA',
        visitedBy: 'Engineer A',
      ),
    ],
    complaints: [
      TrackerComplaint(
        id: 'TPM-0001',
        site: 'Avadi',
        region: 'Tamil Nadu',
        division: 'Division 1',
        description: 'TN Pump issue',
      ),
      TrackerComplaint(
        id: 'TPM-0002',
        site: 'Nagasandra',
        region: 'Karnataka',
        division: 'Division 5',
        description: 'KA Valve issue',
      ),
    ],
    tgNote: 'Status: Upcoming TG division',
  );
}

void main() {
  group('ProfileModel allowedDivisions', () {
    test('parses, normalizes, and checks division access accurately', () {
      final user = ProfileModel.fromJson({
        'id': 'u1',
        'email': 'u1@test.com',
        'full_name': 'Ravi',
        'role': 'user',
        'allowed_divisions': ['Division 5', 'Division 1', 'Division 1', ''],
      });
      expect(user.allowedDivisions, ['Division 1', 'Division 5']);
      expect(user.canAccessDivision('Division 1'), isTrue);
      expect(user.canAccessDivision('Division 5'), isTrue);
      expect(user.canAccessDivision('Division 2'), isFalse);
      expect(user.divisionAccessSummary, '2/8 Div');
      expect(user.toJson()['allowed_divisions'], ['Division 1', 'Division 5']);

      final admin = ProfileModel.fromJson({
        'id': 'a1',
        'email': 'a1@test.com',
        'full_name': 'Admin',
        'role': 'admin',
        'allowed_divisions': [],
      });
      expect(admin.canAccessDivision('Division 8'), isTrue);
      expect(admin.canAccessMaintenance(division: 'Division 8', site: 'Any'), isTrue);
      expect(admin.divisionAccessSummary, 'All 8 Div');

      final zonalHead = ProfileModel.fromJson({
        'id': 'z1',
        'email': 'z1@test.com',
        'full_name': 'Zonal Head',
        'role': 'user',
        'allowed_divisions': [],
        'allowed_division_sites': ['Nagasandra', 'Avadi', 'avadi', ''],
      });
      expect(zonalHead.allowedDivisionSites, ['Avadi', 'Nagasandra']);
      expect(zonalHead.canAccessMaintenance(division: 'Division 5', site: 'nagasandra'), isTrue);
      expect(zonalHead.canAccessMaintenance(division: 'Division 1', site: 'Avadi'), isTrue);
      expect(zonalHead.canAccessMaintenance(division: 'Division 1', site: 'Redhills'), isFalse);
      expect(zonalHead.canMutateMaintenanceDivision('Division 5'), isFalse);
      expect(zonalHead.canMutateMaintenanceDivision('Division 1'), isFalse);
      expect(zonalHead.divisionAccessSummary, '2 Sites');
      expect(zonalHead.toJson()['allowed_division_sites'], ['Avadi', 'Nagasandra']);
    });
  });

  group('DivisionProvider scoping', () {
    test('filters snapshot and blocks mutations outside assigned divisions', () async {
      final service = _FakeDivisionService(_buildSampleSnapshot());
      final provider = DivisionProvider(service: service);

      provider.applyAccessScope(
        isAdmin: false,
        allowedDivisions: const ['Division 1'],
      );
      await provider.initialize();

      final snap = provider.snapshot!;
      expect(snap.sites.map((s) => s.division).toList(), ['Division 1']);
      expect(snap.complaints.map((c) => c.id).toList(), ['TPM-0001']);
      expect(snap.regionsMeta.map((r) => r.region).toList(), ['Tamil Nadu']);
      expect(snap.kaRotation, isEmpty);
      expect(snap.tgNote, isEmpty);

      // Adding inside Division 1 succeeds
      await provider.addComplaint({
        'site': 'Avadi',
        'description': 'Allowed issue',
      });
      expect(service.addCalls, 1);

      // Adding inside Division 5 is blocked
      await expectLater(
        () => provider.addComplaint({
          'site': 'Nagasandra',
          'description': 'Blocked issue',
        }),
        throwsException,
      );
      expect(service.addCalls, 1);

      // Updating/deleting complaint from Division 5 is blocked
      await expectLater(
        () => provider.updateComplaint({'id': 'TPM-0002', 'status': 'Closed'}),
        throwsException,
      );
      await expectLater(
        () => provider.deleteComplaint(
          const TrackerComplaint(
            id: 'TPM-0002',
            site: 'Nagasandra',
            division: 'Division 5',
            description: 'KA Valve issue',
          ),
        ),
        throwsException,
      );
      expect(service.updateCalls, 0);
      expect(service.deleteCalls, 0);

      // Admin sees all 8 divisions' data (2 initial + 1 added above)
      provider.applyAccessScope(isAdmin: true, allowedDivisions: const []);
      expect(provider.snapshot!.sites.length, 3);
      expect(provider.snapshot!.complaints.length, 3);
      expect(provider.snapshot!.tgNote, isNotEmpty);
    });

    test('scopes non-admin Zonal Head strictly to assigned sites (VIEW ONLY)', () async {
      final service = _FakeDivisionService(_buildSampleSnapshot());
      final provider = DivisionProvider(service: service);

      provider.applyAccessScope(
        isAdmin: false,
        allowedDivisions: const [],
        allowedDivisionSites: const ['Nagasandra'],
      );
      await provider.initialize();

      expect(provider.hasNoAssignedDivisions, isFalse);
      expect(provider.canCreateComplaints, isFalse);
      expect(provider.canMutateDivision('Division 5'), isFalse);
      expect(provider.snapshot!.sites.map((s) => s.site).toList(), ['Nagasandra']);
      expect(provider.snapshot!.complaints.map((c) => c.id).toList(), ['TPM-0002']);

      // Zonal Head CANNOT add, update, or delete complaints for view-only site
      await expectLater(
        () => provider.addComplaint({
          'site': 'Nagasandra',
          'description': 'Blocked site add',
        }),
        throwsException,
      );
      await expectLater(
        () => provider.updateComplaint({'id': 'TPM-0002', 'status': 'Closed'}),
        throwsException,
      );
      await expectLater(
        () => provider.deleteComplaint(
          const TrackerComplaint(
            id: 'TPM-0002',
            site: 'Nagasandra',
            division: 'Division 5',
            description: 'KA Valve issue',
          ),
        ),
        throwsException,
      );
      expect(service.addCalls, 0);
      expect(service.updateCalls, 0);
      expect(service.deleteCalls, 0);
    });
  });

  group('MyDivisionView & UserManagementView division widgets', () {
    testWidgets('shows No Divisions Assigned for non-admin with empty list',
        (tester) async {
      final auth = _FakeAuthProvider(
        const ProfileModel(
          id: 'u-empty',
          email: 'empty@test.com',
          fullName: 'Empty User',
          role: 'user',
          permissions: UserPermissions({
            AppTab.divisionComplaints: TabPermission.all,
          }),
          allowedDivisions: [],
        ),
      );
      final division = DivisionProvider(
        service: _FakeDivisionService(_buildSampleSnapshot()),
      );

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<AuthProvider>.value(value: auth),
            ChangeNotifierProvider<DivisionProvider>.value(value: division),
          ],
          child: const MaterialApp(home: Scaffold(body: MyDivisionView())),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('No Divisions or Sites Assigned'), findsOneWidget);
      expect(find.text('Division 1'), findsNothing);
      expect(find.text('Zonal & Contacts'), findsNothing);
    });

    testWidgets('Zonal Head sees assigned site complaints and no Zonal & Contacts tab',
        (tester) async {
      final auth = _FakeAuthProvider(
        const ProfileModel(
          id: 'u-zonal',
          email: 'zonal@test.com',
          fullName: 'Zonal Head',
          role: 'user',
          permissions: UserPermissions({
            AppTab.divisionComplaints: TabPermission.all,
          }),
          allowedDivisions: [],
          allowedDivisionSites: ['Nagasandra'],
        ),
      );
      final division = DivisionProvider(
        service: _FakeDivisionService(_buildSampleSnapshot()),
      );

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<AuthProvider>.value(value: auth),
            ChangeNotifierProvider<DivisionProvider>.value(value: division),
          ],
          child: const MaterialApp(home: Scaffold(body: MyDivisionView())),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Zonal & Contacts'), findsNothing);
      expect(find.text('Site Master'), findsNothing);
      expect(find.text('Thenpandian Group - Maintenance Complaint Tracker'),
          findsNothing);
      // Opens directly on Complaint Log with no top tab bar
      expect(find.byType(ChoiceChip), findsNothing);
      expect(find.text('Log Complaint'), findsNothing);
      expect(find.text('TPM-0002'), findsOneWidget);
      expect(find.text('TPM-0001'), findsNothing);
      expect(find.text('View Only (Zonal)'), findsOneWidget);
      expect(find.text('Update / Close'), findsNothing);
      expect(find.byTooltip('Delete Complaint'), findsNothing);

      // Switching section programmatically (as Drawer menu does) shows scoped Overview
      division.setActiveSection(DivisionTrackerSection.overview);
      await tester.pumpAndSettle();
      expect(find.text('New Complaint'), findsNothing);
      expect(find.text('Karnataka'), findsWidgets);
      expect(find.text('Tamil Nadu'), findsNothing);
    });

    testWidgets('UserManagementView lets admin toggle Division 1..8 and assign sites per user',
        (tester) async {
      tester.view.physicalSize = const Size(1280, 1600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      const admin = ProfileModel(
        id: 'admin-1',
        email: 'admin@test.com',
        fullName: 'Admin User',
        role: 'admin',
        permissions: UserPermissions({
          AppTab.adminUsers: TabPermission.all,
        }),
      );
      const user = ProfileModel(
        id: 'eng-1',
        email: 'eng1@test.com',
        fullName: 'Field Engineer',
        role: 'user',
        permissions: UserPermissions({
          AppTab.divisionComplaints: TabPermission.all,
        }),
        allowedDivisions: ['Division 1'],
      );
      final fakeSupabase = _FakeSupabaseService([admin, user]);
      final auth = _FakeAuthProvider(admin);

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<AuthProvider>.value(value: auth),
          ],
          child: MaterialApp(
            home: UserManagementView(
              supabaseService: fakeSupabase,
              availableDivisionSites: _buildSampleSnapshot().sites,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('All 8 Div'), findsOneWidget);
      expect(find.text('1/8 Div'), findsOneWidget);

      await tester.ensureVisible(find.text('Division 3'));
      await tester.tap(find.text('Division 3'));
      await tester.pumpAndSettle();

      expect(fakeSupabase.divisionUpdates.length, 1);
      expect(fakeSupabase.divisionUpdates.first.userId, 'eng-1');
      expect(
        fakeSupabase.divisionUpdates.first.divisions,
        ['Division 1', 'Division 3'],
      );

      // Open Select Sites dialog and assign Nagasandra (for Zonal Head / extra site)
      await tester.tap(find.text('Select Sites'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Nagasandra'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save Sites'));
      await tester.pumpAndSettle();

      expect(fakeSupabase.siteUpdates.length, 1);
      expect(fakeSupabase.siteUpdates.first.userId, 'eng-1');
      expect(fakeSupabase.siteUpdates.first.sites, ['Nagasandra']);
      expect(find.text('Nagasandra'), findsOneWidget);
    });
  });
}
