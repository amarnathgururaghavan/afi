import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:engineer_schedule_app/models/division_tracker_models.dart';
import 'package:engineer_schedule_app/models/profile_model.dart';
import 'package:engineer_schedule_app/models/site_master_model.dart';
import 'package:engineer_schedule_app/models/user_permissions_model.dart';
import 'package:engineer_schedule_app/providers/auth_provider.dart';
import 'package:engineer_schedule_app/providers/division_provider.dart';
import 'package:engineer_schedule_app/providers/schedule_provider.dart';
import 'package:engineer_schedule_app/providers/zonal_provider.dart';
import 'package:engineer_schedule_app/screens/auth/login_screen.dart';
import 'package:engineer_schedule_app/services/division_maintenance_service.dart';
import 'package:engineer_schedule_app/services/site_master_service.dart';
import 'package:engineer_schedule_app/services/supabase_service.dart';
import 'package:engineer_schedule_app/services/zonal_service.dart';
import 'package:engineer_schedule_app/widgets/maintenance_site_master_view.dart';

class _FakeAuthProvider extends ChangeNotifier implements AuthProvider {
  @override
  final ProfileModel? profile;

  @override
  bool get isAdmin => profile?.isAdmin ?? false;

  @override
  String get currentUserId => profile?.id ?? '';

  @override
  bool get isLoading => false;

  @override
  String? get error => null;

  _FakeAuthProvider(this.profile);

  @override
  bool canView(AppTab tab) => profile?.canView(tab) ?? false;

  @override
  bool canEdit(AppTab tab) => profile?.canEdit(tab) ?? false;

  @override
  bool canDelete(AppTab tab) => profile?.canDelete(tab) ?? false;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeSiteMasterService implements SiteMasterService {
  final List<SiteMasterEntry> _rows;
  int _counter = 100;

  _FakeSiteMasterService(List<SiteMasterEntry> initial)
      : _rows = List<SiteMasterEntry>.from(initial);

  @override
  Future<List<SiteMasterEntry>> fetchSites({
    bool includeInactive = false,
  }) async {
    if (includeInactive) return List<SiteMasterEntry>.from(_rows);
    return _rows.where((e) => e.isActive).toList();
  }

  @override
  Future<SiteMasterEntry> addSite({
    required String name,
    required String divisionName,
    required String zonalName,
    String? siteCode,
    String? scheduleName,
    String? region,
    String area = '',
    String inCharge = '',
    bool isSchedule = true,
    bool isCashChecking = true,
    bool isMaintenance = true,
    int? sNo,
  }) async {
    _counter++;
    final entry = SiteMasterEntry(
      id: 'sm-$_counter',
      sNo: sNo ?? _counter,
      siteCode: (siteCode ?? name.substring(0, 3)).toUpperCase(),
      name: name.trim(),
      scheduleName: (scheduleName ?? name).trim().toUpperCase(),
      region: region ??
          inferRegionFromDivisionOrZone(
            division: divisionName,
            zone: zonalName,
          ),
      divisionName: divisionName.trim(),
      zonalName: zonalName.trim(),
      inCharge: inCharge.trim(),
      area: area.trim(),
      isSchedule: isSchedule,
      isCashChecking: isCashChecking,
      isMaintenance: isMaintenance,
      isActive: true,
    );
    _rows.add(entry);
    return entry;
  }

  @override
  Future<SiteMasterEntry> updateSite({
    required String id,
    required String name,
    required String divisionName,
    required String zonalName,
    String? siteCode,
    String? scheduleName,
    String? region,
    String area = '',
    String inCharge = '',
    bool isSchedule = true,
    bool isCashChecking = true,
    bool isMaintenance = true,
    bool isActive = true,
  }) async {
    final idx = _rows.indexWhere((e) => e.id == id);
    if (idx == -1) throw Exception('Site not found');
    final updated = _rows[idx].copyWith(
      name: name.trim(),
      siteCode: (siteCode ?? _rows[idx].siteCode).toUpperCase(),
      scheduleName: (scheduleName ?? name).trim().toUpperCase(),
      region: region ?? _rows[idx].region,
      divisionName: divisionName.trim(),
      zonalName: zonalName.trim(),
      inCharge: inCharge.trim(),
      area: area.trim(),
      isSchedule: isSchedule,
      isCashChecking: isCashChecking,
      isMaintenance: isMaintenance,
      isActive: isActive,
    );
    _rows[idx] = updated;
    return updated;
  }

  @override
  Future<void> deleteSite(String id) async {
    final idx = _rows.indexWhere((e) => e.id == id);
    if (idx != -1) {
      _rows[idx] = _rows[idx].copyWith(isActive: false);
    }
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeDivisionService implements DivisionMaintenanceService {
  final TrackerSnapshot snapshot;

  _FakeDivisionService(this.snapshot);

  @override
  Future<TrackerFetchResult> fetchDashboard() async =>
      TrackerFetchResult.connected(snapshot);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeSupabaseService implements SupabaseService {
  @override
  Future<List<String>> getScheduleSites() async => const ['LEGACY SITE'];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeZonalService implements ZonalService {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  group('Unified Site Master (8 Divisions & 7 TN Zones + KA)', () {
    test('has 8 divisions, 7 TN zones, and accurate region inference', () {
      expect(kAllMaintenanceDivisions.length, 8);
      expect(kAllZonalNames.length, 7);
      expect(
        inferRegionFromDivisionOrZone(division: 'Division 2', zone: 'TN-V'),
        'Tamil Nadu',
      );
      expect(
        inferRegionFromDivisionOrZone(division: 'Division 5', zone: 'KA-I'),
        'Karnataka',
      );
      expect(
        inferRegionFromDivisionOrZone(division: 'Division 8', zone: ''),
        'Telangana',
      );
    });

    test(
      'DivisionProvider merges Site Master tags, ZonalProvider scopes Cash Checking, ScheduleProvider syncs',
      () async {
        final masterService = _FakeSiteMasterService([
          const SiteMasterEntry(
            id: 'sm-1',
            sNo: 1,
            siteCode: 'AVD',
            name: 'Avadi',
            scheduleName: 'AVADI',
            region: 'Tamil Nadu',
            divisionName: 'Division 1',
            zonalName: 'TN-II',
          ),
          const SiteMasterEntry(
            id: 'sm-2',
            sNo: 2,
            siteCode: 'OWP',
            name: 'Old Washermanpet',
            scheduleName: 'OLD WASHERMANPET',
            region: 'Tamil Nadu',
            divisionName: 'Division 2',
            zonalName: 'TN-V',
          ),
          const SiteMasterEntry(
            id: 'sm-3',
            sNo: 3,
            siteCode: 'LEAVE',
            name: 'LEAVE',
            scheduleName: 'LEAVE',
            isSchedule: true,
            isCashChecking: false,
            isMaintenance: false,
          ),
        ]);

        const sheetSnap = TrackerSnapshot(
          sites: [
            TrackerSite(
              sNo: '1',
              site: 'Avadi',
              region: 'Tamil Nadu',
              division: 'Division 1',
            ),
          ],
        );

        final division = DivisionProvider(
          service: _FakeDivisionService(sheetSnap),
          siteMasterService: masterService,
        );
        await division.initialize();

        // Merged sites include GSheet Avadi (now tagged TN-II) + DB Old Washermanpet (excluding LEAVE)
        expect(division.allUnscopedSites.length, 2);
        final avadi = division.allUnscopedSites
            .firstWhere((s) => s.site == 'Avadi');
        expect(avadi.zonalName, 'TN-II');
        expect(avadi.division, 'Division 1');

        // Cash Checking scoping for Zonal Head assigned only Avadi
        final zonal = ZonalProvider(
          service: _FakeZonalService(),
          siteMasterService: masterService,
        );
        zonal.applyMasterSites(
          masterSites: division.masterSites,
          isAdmin: false,
          allowedDivisions: const [],
          allowedDivisionSites: const ['Avadi'],
        );
        expect(zonal.sites.map((s) => s.name).toList(), ['Avadi']);

        // Admin sees both active Cash Checking sites (excluding LEAVE)
        zonal.applyMasterSites(
          masterSites: division.masterSites,
          isAdmin: true,
          allowedDivisions: const [],
          allowedDivisionSites: const [],
        );
        expect(
          zonal.sites.map((s) => s.name).toList(),
          ['Avadi', 'Old Washermanpet'],
        );

        // ScheduleProvider receives Schedule sites + LEAVE
        final sched = ScheduleProvider(
          repository: _FakeSupabaseService(),
          supabaseService: _FakeSupabaseService(),
          siteMasterService: masterService,
        );
        await sched.loadScheduleSites();
        expect(
          sched.scheduleSites,
          containsAll(['AVADI', 'OLD WASHERMANPET', 'LEAVE']),
        );
      },
    );

    testWidgets(
      'Admin can add & edit Site Master with Division Name and Zonal Name tags; non-admin is read-only',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 1200);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final masterService = _FakeSiteMasterService([
          const SiteMasterEntry(
            id: 'sm-1',
            sNo: 1,
            siteCode: 'AVD',
            name: 'Avadi',
            scheduleName: 'AVADI',
            region: 'Tamil Nadu',
            divisionName: 'Division 1',
            zonalName: 'TN-II',
            inCharge: 'Amarnath Guru',
            area: 'Chennai',
          ),
        ]);
        final division = DivisionProvider(
          service: _FakeDivisionService(
            const TrackerSnapshot(
              sites: [
                TrackerSite(
                  sNo: '1',
                  site: 'Avadi',
                  region: 'Tamil Nadu',
                  division: 'Division 1',
                ),
              ],
            ),
          ),
          siteMasterService: masterService,
        );
        final schedule = ScheduleProvider(
          repository: _FakeSupabaseService(),
          supabaseService: _FakeSupabaseService(),
          siteMasterService: masterService,
        );
        final zonal = ZonalProvider(
          service: _FakeZonalService(),
          siteMasterService: masterService,
        );

        // Admin view
        await tester.pumpWidget(
          MultiProvider(
            providers: [
              ChangeNotifierProvider<AuthProvider>.value(
                value: _FakeAuthProvider(
                  const ProfileModel(
                    id: 'admin-1',
                    email: 'admin@test.com',
                    fullName: 'Amarnath Guru G R',
                    role: 'admin',
                  ),
                ),
              ),
              ChangeNotifierProvider<DivisionProvider>.value(value: division),
              ChangeNotifierProvider<ScheduleProvider>.value(value: schedule),
              ChangeNotifierProvider<ZonalProvider>.value(value: zonal),
            ],
            child: const MaterialApp(
              home: Scaffold(body: MaintenanceSiteMasterView()),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Avadi'), findsOneWidget);
        expect(find.text('Division 1'), findsOneWidget);
        expect(find.text('TN-II'), findsOneWidget);
        expect(find.text('Add Site'), findsOneWidget);
        expect(find.byTooltip('Edit Site'), findsOneWidget);

        // Add new site with Site Name, Division Name, Zonal Name
        await tester.tap(find.text('Add Site'));
        await tester.pumpAndSettle();
        expect(find.text('Add New Site'), findsOneWidget);
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Site Name *'),
          'Tambaram East',
        );
        await tester.tap(
          find.descendant(
            of: find.byType(AlertDialog),
            matching: find.widgetWithText(FilledButton, 'Add Site'),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Tambaram East'), findsOneWidget);
        expect(schedule.scheduleSites, contains('TAMBARAM EAST'));
        expect(
          zonal.sites.map((s) => s.name),
          contains('Tambaram East'),
        );

        // Non-admin with Site Masters view permission -> NO Add Site or Edit buttons
        await tester.pumpWidget(
          MultiProvider(
            key: const ValueKey('non_admin_sm'),
            providers: [
              ChangeNotifierProvider<AuthProvider>.value(
                value: _FakeAuthProvider(
                  const ProfileModel(
                    id: 'u-1',
                    email: 'user@test.com',
                    fullName: 'Viewer',
                    role: 'user',
                    permissions: UserPermissions({
                      AppTab.adminSites: TabPermission.viewOnly,
                    }),
                  ),
                ),
              ),
              ChangeNotifierProvider<DivisionProvider>.value(value: division),
              ChangeNotifierProvider<ScheduleProvider>.value(value: schedule),
              ChangeNotifierProvider<ZonalProvider>.value(value: zonal),
            ],
            child: const MaterialApp(
              home: Scaffold(body: MaintenanceSiteMasterView()),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Add Site'), findsNothing);
        expect(find.byTooltip('Edit Site'), findsNothing);
      },
    );
  });

  group('Clean LoginScreen & Live Greeting', () {
    testWidgets(
      'removes Engineering Flow Solutions and displays Hi, Mr. <Name> as user types login ID',
      (tester) async {
        await tester.pumpWidget(
          MultiProvider(
            providers: [
              ChangeNotifierProvider<AuthProvider>.value(
                value: _FakeAuthProvider(null),
              ),
            ],
            child: const MaterialApp(home: LoginScreen()),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('ENGINEERING FLOW SOLUTIONS'), findsNothing);
        expect(find.text('Welcome'), findsOneWidget);

        await tester.enterText(
          find.widgetWithText(TextFormField, 'Login ID / Email'),
          'amarnath@company.com',
        );
        await tester.pumpAndSettle();
        expect(find.text('Hi, Mr. Amarnath'), findsOneWidget);

        await tester.enterText(
          find.widgetWithText(TextFormField, 'Login ID / Email'),
          'mramarnath@company.com',
        );
        await tester.pumpAndSettle();
        expect(find.text('Hi, Mr. Amarnath'), findsOneWidget);

        await tester.enterText(
          find.widgetWithText(TextFormField, 'Login ID / Email'),
          'mridula@company.com',
        );
        await tester.pumpAndSettle();
        expect(find.text('Hi, Mr. Mridula'), findsOneWidget);
      },
    );
  });
}
