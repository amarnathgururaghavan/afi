import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:engineer_schedule_app/models/division_tracker_models.dart';
import 'package:engineer_schedule_app/models/keep_note_model.dart';
import 'package:engineer_schedule_app/models/maintenance_note_model.dart';
import 'package:engineer_schedule_app/models/managed_site_model.dart';
import 'package:engineer_schedule_app/models/profile_model.dart';
import 'package:engineer_schedule_app/models/schedule_model.dart';
import 'package:engineer_schedule_app/models/user_permissions_model.dart';
import 'package:engineer_schedule_app/models/zonal_models.dart';
import 'package:engineer_schedule_app/providers/auth_provider.dart';
import 'package:engineer_schedule_app/providers/division_provider.dart';
import 'package:engineer_schedule_app/providers/keep_notes_provider.dart';
import 'package:engineer_schedule_app/providers/maintenance_notes_provider.dart';
import 'package:engineer_schedule_app/providers/managed_sites_provider.dart';
import 'package:engineer_schedule_app/providers/schedule_provider.dart';
import 'package:engineer_schedule_app/providers/theme_provider.dart';
import 'package:engineer_schedule_app/providers/zonal_provider.dart';
import 'package:engineer_schedule_app/screens/dashboard/dashboard_screen.dart';
import 'package:engineer_schedule_app/services/division_maintenance_service.dart';
import 'package:engineer_schedule_app/services/managed_sites_service.dart';
import 'package:engineer_schedule_app/services/zonal_service.dart';
import 'package:engineer_schedule_app/utils/constants.dart';

class _FakeAuthProvider extends ChangeNotifier implements AuthProvider {
  @override
  final ProfileModel? profile;

  @override
  final bool isAdmin;

  @override
  final String currentUserId;

  _FakeAuthProvider({
    this.profile,
    this.isAdmin = true,
    this.currentUserId = 'admin-1',
  });

  @override
  bool get isAuthenticated => profile != null;

  @override
  bool get isLoading => false;

  @override
  String? get error => null;

  @override
  Future<void> loadProfile() async {}

  @override
  bool canView(AppTab tab) => profile?.canView(tab) ?? false;

  @override
  bool canEdit(AppTab tab) => profile?.canEdit(tab) ?? false;

  @override
  bool canDelete(AppTab tab) => profile?.canDelete(tab) ?? false;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeScheduleProvider extends ChangeNotifier implements ScheduleProvider {
  List<String> _scheduleSites;
  final Future<List<String>> Function()? _onFetchSites;

  _FakeScheduleProvider({
    List<String>? initialSites,
    Future<List<String>> Function()? onFetchSites,
  })  : _scheduleSites = List<String>.from(initialSites ?? kPredefinedSites),
        _onFetchSites = onFetchSites;

  @override
  List<ScheduleModel> get schedules => const [];

  @override
  List<ScheduleModel> get allSchedules => const [];

  @override
  List<ProfileModel> get profiles => const [];

  @override
  List<String> get scheduleSites => List.unmodifiable(_scheduleSites);

  @override
  bool get isLoading => false;

  @override
  String? get error => null;

  @override
  String? get filterEngineerName => null;

  @override
  String? get filterSiteName => null;

  @override
  DateTime get focusedDate => DateTime(2026, 12, 4);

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
  Future<void> loadScheduleSites() async {
    if (_onFetchSites != null) {
      _scheduleSites = await _onFetchSites();
      notifyListeners();
    }
  }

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
  final List<(String userId, Site site)> _sitesByUser;
  final List<(String userId, MaintenanceComplaint complaint)> _complaintsByUser;

  _FakeZonalService({
    List<Site>? initialSites,
    List<MaintenanceComplaint>? initialComplaints,
    List<(String, Site)>? scopedSites,
    List<(String, MaintenanceComplaint)>? scopedComplaints,
    String defaultOwnerId = 'admin-1',
  })  : _sitesByUser = List<(String, Site)>.from(
          scopedSites ??
              (initialSites ?? const [])
                  .map((s) => (defaultOwnerId, s))
                  .toList(),
        ),
        _complaintsByUser = List<(String, MaintenanceComplaint)>.from(
          scopedComplaints ??
              (initialComplaints ?? const [])
                  .map((c) => (defaultOwnerId, c))
                  .toList(),
        );

  String _uid(String? userId) =>
      (userId != null && userId.trim().isNotEmpty) ? userId.trim() : 'admin-1';

  @override
  Future<List<Site>> fetchSites({String? userId}) async {
    final target = _uid(userId);
    return List.unmodifiable(
      _sitesByUser.where((e) => e.$1 == target).map((e) => e.$2).toList(),
    );
  }

  @override
  Future<Site> addSite({
    required String id,
    required String name,
    String state = 'Tamil Nadu',
    String zone = 'TN-V',
    String? userId,
  }) async {
    final target = _uid(userId);
    final created = Site(id: id, name: name, state: state, zone: zone);
    _sitesByUser.add((target, created));
    return created;
  }

  @override
  Future<void> deleteSite(String id, {String? userId}) async {
    final target = _uid(userId);
    _sitesByUser.removeWhere((e) => e.$1 == target && e.$2.id == id);
    _complaintsByUser
        .removeWhere((e) => e.$1 == target && e.$2.siteId == id);
  }

  @override
  Future<List<MaintenanceComplaint>> fetchComplaints({
    String? siteId,
    String? priority,
    String? status,
    String? userId,
  }) async {
    final target = _uid(userId);
    return List.unmodifiable(
      _complaintsByUser
          .where((e) => e.$1 == target)
          .map((e) => e.$2)
          .toList(),
    );
  }

  @override
  Future<List<CashVerification>> fetchVerificationHistory({
    String? siteId,
    String? userId,
  }) async =>
      const [];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeManagedSitesService implements ManagedSitesService {
  final List<ManagedSite> _sites;

  _FakeManagedSitesService({
    List<ManagedSite>? initialSites,
  }) : _sites = List<ManagedSite>.from(initialSites ?? const []);

  List<ManagedSite> currentSitesFor(String? userId) {
    final clean = userId?.trim();
    if (clean == null || clean.isEmpty) return List.unmodifiable(_sites);
    return List.unmodifiable(
      _sites.where((s) => (s.userId ?? 'admin-1') == clean),
    );
  }

  @override
  Future<List<ManagedSite>> fetchSites({String? userId}) async {
    final sorted = List<ManagedSite>.from(currentSitesFor(userId))
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    return sorted;
  }

  @override
  Future<ManagedSite> addSite({
    String? userId,
    required String siteCode,
    required String name,
    String? scheduleName,
    String zone = 'TN-V',
    String state = 'Tamil Nadu',
    bool isSchedule = false,
    bool isZonal = true,
  }) async {
    final uid =
        (userId != null && userId.trim().isNotEmpty) ? userId.trim() : 'admin-1';
    final cleanCode = siteCode.trim().toUpperCase();
    final cleanName = name.trim();
    final cleanSchedule =
        (scheduleName != null && scheduleName.trim().isNotEmpty
                ? scheduleName
                : cleanName)
            .trim()
            .toUpperCase();
    final created = ManagedSite(
      id: 'ms-${_sites.length + 1}',
      userId: uid,
      siteCode: cleanCode,
      name: cleanName,
      scheduleName: cleanSchedule,
      zone: zone,
      state: state,
      isSchedule: false,
      isZonal: isZonal,
    );
    _sites.add(created);
    return created;
  }

  @override
  Future<ManagedSite> updateSite({
    required String id,
    String? userId,
    String? name,
    String? zone,
    String? state,
    bool? isSchedule,
    bool? isZonal,
  }) async {
    final idx = _sites.indexWhere((s) => s.id == id);
    if (idx == -1) throw Exception('Site not found: $id');
    final updated = _sites[idx].copyWith(
      name: name ?? _sites[idx].name,
      zone: zone ?? _sites[idx].zone,
      state: state ?? _sites[idx].state,
      isSchedule: false,
      isZonal: isZonal ?? _sites[idx].isZonal,
    );
    _sites[idx] = updated;
    return updated;
  }

  @override
  Future<void> deleteSite(String id, {String? userId}) async {
    _sites.removeWhere((s) => s.id == id);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeDivisionMaintenanceService implements DivisionMaintenanceService {
  TrackerSnapshot _snapshot;
  final bool needsSetup;
  int nextNum = 2;

  _FakeDivisionMaintenanceService({
    TrackerSnapshot? snapshot,
    this.needsSetup = false,
  }) : _snapshot = snapshot ?? _sampleSnapshot();

  static TrackerSnapshot _sampleSnapshot() {
    return const TrackerSnapshot(
      spreadsheetTitle: 'Thenpandian Group - Maintenance Complaint Tracker',
      spreadsheetId: '1BmqLjvGAGvNZz5BmorwIE_J_WUcpQ_SXU9h-K7oFZww',
      nextId: 'TPM-0002',
      tgNote:
          'Status: Engineer Not Assigned — No Visits Scheduled Now (Future Allocation).',
      sites: [
        TrackerSite(
          sNo: '1',
          site: 'Avadi',
          region: 'Tamil Nadu',
          division: 'Division 1',
          inCharge: 'Amarnath Guru',
          area: 'Chennai',
        ),
        TrackerSite(
          sNo: '32',
          site: 'Nagasandra',
          region: 'Karnataka',
          division: 'Division 5',
          inCharge: 'Team Rotation (Vendor)',
          area: 'Bangalore',
        ),
      ],
      dropdowns: TrackerDropdowns(),
      regionsMeta: [
        TrackerRegionMeta(
          region: 'Tamil Nadu',
          divisionsCovered: 'Divisions 1 – 4 (Chennai & Outstation)',
        ),
        TrackerRegionMeta(
          region: 'Karnataka',
          divisionsCovered: 'Divisions 5 – 7 (Interim Rotation)',
        ),
        TrackerRegionMeta(
          region: 'Telangana',
          divisionsCovered: 'Division 8 (Future · Not Assigned)',
        ),
      ],
      divisionsMeta: [
        TrackerDivisionMeta(
          division: 'Division 1',
          region: 'Tamil Nadu',
          area: 'Chennai',
          inCharge: 'Amarnath Guru',
        ),
        TrackerDivisionMeta(
          division: 'Division 5',
          region: 'Karnataka',
          area: 'Bangalore',
          inCharge: 'Team Rotation (Vendor)',
        ),
        TrackerDivisionMeta(
          division: 'Division 8',
          region: 'Telangana',
          area: 'Future Projects',
          inCharge: 'Not Assigned (No Visit Now)',
        ),
      ],
      kaRotation: [
        TrackerKaRotationEntry(
          month: 'Jan 2027',
          division: 'Division 5',
          area: 'Bangalore',
          visitedBy: 'Venkatesh',
        ),
      ],
      zonalDirectory: [
        TrackerZonalZone(
          sNo: '6',
          state: 'Tamil Nadu',
          zone: 'TN-II',
          zonalHead: 'Mr. Murugan',
          sitesCovered: 'Avadi, Thiruvallur',
          maintenanceDivisions: 'Div 1 (Amarnath Guru)',
        ),
      ],
      divisionLeads: [
        TrackerDivisionLead(
          sNo: '1',
          region: 'Tamil Nadu',
          division: 'Division 1',
          divisionLead: 'Amarnath Guru',
          sitesCount: '6',
          areaScope: 'Chennai (Avadi)',
          statusMode: 'Assigned',
          remarks: 'TN-I, TN-II Zones',
        ),
      ],
      siteContactMatrix: [
        TrackerSiteContactRow(
          sNo: '22',
          stateRegion: 'Tamil Nadu',
          zone: 'TN-II',
          zonalHead: 'Mr. Murugan',
          aldsRoSite: 'Avadi',
          trackerSite: 'Avadi',
          division: 'Division 1',
          divisionLead: 'Amarnath Guru',
        ),
      ],
      complaints: [
        TrackerComplaint(
          row: 5,
          id: 'TPM-0001',
          date: '2026-12-11',
          region: 'Tamil Nadu',
          division: 'Division 1',
          inCharge: 'Amarnath Guru',
          site: 'Avadi',
          brand: 'GASPLUS',
          department: 'Mechanical',
          description: 'Nozzle A2 switch not working',
          priority: 'High',
          status: 'Open',
          spareReq: 'Switch 1 no',
        ),
      ],
    );
  }

  @override
  Future<TrackerFetchResult> fetchDashboard() async {
    if (needsSetup) {
      return TrackerFetchResult.needsSetup(
        setupMessage: 'Web App URL not connected yet.',
      );
    }
    return TrackerFetchResult.connected(_snapshot);
  }

  @override
  Future<({TrackerComplaint complaint, String nextId})> addComplaint(
    Map<String, dynamic> payload,
  ) async {
    final siteName = payload['site']?.toString() ?? 'Avadi';
    final siteMeta = _snapshot.findSiteByName(siteName);
    final newId = 'TPM-${nextNum.toString().padLeft(4, '0')}';
    nextNum++;
    final created = TrackerComplaint(
      row: 5 + _snapshot.complaints.length,
      id: newId,
      date: payload['complaintDate']?.toString() ?? '2026-12-11',
      region: siteMeta?.region ?? 'Tamil Nadu',
      division: siteMeta?.division ?? 'Division 1',
      inCharge: siteMeta?.inCharge ?? 'Amarnath Guru',
      site: siteName,
      brand: payload['brand']?.toString() ?? '',
      department: payload['department']?.toString() ?? 'Mechanical',
      description: payload['description']?.toString() ?? '',
      priority: payload['priority']?.toString() ?? 'Medium',
      status: payload['status']?.toString() ?? 'Open',
      spareReq: payload['spareReq']?.toString() ?? '',
      attendedBy: payload['attendedBy']?.toString() ?? '',
      remarks: payload['remarks']?.toString() ?? '',
    );
    final nextId = 'TPM-${nextNum.toString().padLeft(4, '0')}';
    _snapshot = _snapshot.copyWith(
      complaints: [created, ..._snapshot.complaints],
      nextId: nextId,
    );
    return (complaint: created, nextId: nextId);
  }

  @override
  Future<TrackerComplaint> updateComplaint(
    Map<String, dynamic> payload,
  ) async {
    final id = payload['id']?.toString() ?? '';
    final list = List<TrackerComplaint>.from(_snapshot.complaints);
    final idx = list.indexWhere((c) => c.id == id);
    if (idx == -1) throw Exception('Not found');
    final prev = list[idx];
    final updated = TrackerComplaint(
      row: prev.row,
      id: prev.id,
      date: prev.date,
      region: prev.region,
      division: prev.division,
      inCharge: prev.inCharge,
      site: prev.site,
      brand: prev.brand,
      department: prev.department,
      description: payload['description']?.toString() ?? prev.description,
      priority: payload['priority']?.toString() ?? prev.priority,
      status: payload['status']?.toString() ?? prev.status,
      spareReq: payload['spareReq']?.toString() ?? prev.spareReq,
      spareUsed: payload['spareUsed']?.toString() ?? prev.spareUsed,
      attendedBy: payload['attendedBy']?.toString() ?? prev.attendedBy,
      completedDate:
          payload['completedDate']?.toString() ?? prev.completedDate,
      closedBy: payload['closedBy']?.toString() ?? prev.closedBy,
      amountSpent: double.tryParse(payload['amountSpent']?.toString() ?? '') ??
          prev.amountSpent,
      remarks: payload['remarks']?.toString() ?? prev.remarks,
    );
    list[idx] = updated;
    _snapshot = _snapshot.copyWith(complaints: list);
    return updated;
  }

  @override
  Future<({String deletedId, String nextId})> deleteComplaint({
    required String id,
    int? row,
  }) async {
    final remaining = _snapshot.complaints.where((c) => c.id != id).toList();
    _snapshot = _snapshot.copyWith(complaints: remaining);
    return (deletedId: id, nextId: _snapshot.nextId);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Widget _buildTestApp({
  Key? dashboardKey,
  required AuthProvider auth,
  required ZonalProvider zonal,
  required DivisionProvider division,
  ManagedSitesProvider? managedSites,
  _FakeScheduleProvider? schedule,
}) {
  return MultiProvider(
    providers: [
      ChangeNotifierProvider<AuthProvider>.value(value: auth),
      ChangeNotifierProvider<ThemeProvider>.value(
        value: ThemeProvider(enablePersistence: false),
      ),
      ChangeNotifierProvider<ScheduleProvider>.value(
        value: schedule ?? _FakeScheduleProvider(),
      ),
      ChangeNotifierProvider<MaintenanceNotesProvider>.value(
        value: _FakeMaintenanceNotesProvider(),
      ),
      ChangeNotifierProvider<KeepNotesProvider>.value(
        value: _FakeKeepNotesProvider(),
      ),
      ChangeNotifierProvider<ZonalProvider>.value(value: zonal),
      ChangeNotifierProvider<DivisionProvider>.value(value: division),
      ChangeNotifierProvider<ManagedSitesProvider>.value(
        value: managedSites ??
            ManagedSitesProvider(service: _FakeManagedSitesService()),
      ),
    ],
    child: MaterialApp(home: DashboardScreen(key: dashboardKey)),
  );
}

void main() {
  group('My Division GSheet Maintenance Tracker & Zonal-Only Settings Sites', () {
    testWidgets(
      'My Division renders GSheet Maintenance Tracker tabs and logs/updates complaints',
      (WidgetTester tester) async {
        final auth = _FakeAuthProvider(
          isAdmin: true,
          currentUserId: 'admin-1',
          profile: const ProfileModel(
            id: 'admin-1',
            email: 'admin@test.com',
            fullName: 'Amarnath Guru G R',
            role: 'admin',
          ),
        );
        final zonal = ZonalProvider(service: _FakeZonalService());
        final division = DivisionProvider(
          service: _FakeDivisionMaintenanceService(),
        );

        await tester.pumpWidget(
          _buildTestApp(auth: auth, zonal: zonal, division: division),
        );
        await tester.pumpAndSettle();

        // Navigate to My Division -> Maintenance Tracker
        await tester.tap(find.byTooltip('Open Menu'));
        await tester.pumpAndSettle();
        final drawerScroll = find.descendant(
          of: find.byType(Drawer),
          matching: find.byType(Scrollable),
        ).first;
        await tester.scrollUntilVisible(
          find.text('My Division'),
          200,
          scrollable: drawerScroll,
        );
        await tester.ensureVisible(find.text('My Division'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('My Division'));
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.text('Maintenance Tracker').last);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Maintenance Tracker').last);
        await tester.pumpAndSettle();

        expect(find.text('My Division • Maintenance Tracker'), findsOneWidget);
        expect(find.text('Thenpandian Group - Maintenance Complaint Tracker'),
            findsOneWidget);
        // Combined Overview tab (no standalone Zonal & Contacts or Site Master tabs)
        expect(find.text('Overview'), findsOneWidget);
        expect(find.text('Site View'), findsWidgets);
        expect(find.text('Complaint Log'), findsOneWidget);
        expect(find.text('Zonal & Contacts'), findsNothing);
        expect(find.text('Site Master'), findsNothing);
        expect(find.text('Tamil Nadu'), findsWidgets);

        final overviewScroll = find.descendant(
          of: find.byKey(const PageStorageKey<String>('div_tab_overview')),
          matching: find.byType(Scrollable),
        ).first;
        await tester.scrollUntilVisible(
          find.text('Avadi'),
          100,
          scrollable: overviewScroll,
        );
        expect(find.text('Avadi'), findsOneWidget);
        await tester.scrollUntilVisible(
          find.text('Nagasandra'),
          100,
          scrollable: overviewScroll,
        );
        expect(find.text('Nagasandra'), findsOneWidget);
        await tester.scrollUntilVisible(
          find.text('Jan 2027'),
          100,
          scrollable: overviewScroll,
        );
        expect(find.text('Jan 2027'), findsOneWidget);
        await tester.scrollUntilVisible(
          find.text('Division 1'),
          100,
          scrollable: overviewScroll,
        );
        expect(find.text('Division 1'), findsWidgets);
        await tester.scrollUntilVisible(
          find.text('Site Contact Mapping (1)'),
          100,
          scrollable: overviewScroll,
        );
        expect(find.text('Site Contact Mapping (1)'), findsOneWidget);
        expect(find.text('Mr. Murugan'), findsNothing);

        // Open Complaint Log -> Log new complaint -> verify immediate update
        await tester.ensureVisible(find.text('Complaint Log'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Complaint Log'));
        await tester.pumpAndSettle();
        expect(find.text('TPM-0001'), findsOneWidget);
        expect(find.text('Nozzle A2 switch not working'), findsOneWidget);

        await tester.tap(find.text('Log Complaint'));
        await tester.pumpAndSettle();
        expect(find.text('LOG MAINTENANCE COMPLAINT'), findsOneWidget);
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Complaint Description *'),
          'Dispenser display dim at Avadi',
        );
        await tester.tap(find.text('Submit Complaint'));
        await tester.pumpAndSettle();

        expect(find.text('TPM-0002'), findsOneWidget);
        expect(find.text('Dispenser display dim at Avadi'), findsOneWidget);

        // Admin opens Settings -> Site Master
        await tester.tap(find.byTooltip('Open Menu'));
        await tester.pumpAndSettle();
        final settingsDrawerScroll = find.descendant(
          of: find.byType(Drawer),
          matching: find.byType(Scrollable),
        ).first;
        await tester.scrollUntilVisible(
          find.text('Settings'),
          100,
          scrollable: settingsDrawerScroll,
        );
        await tester.ensureVisible(find.text('Settings'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Settings'));
        await tester.pumpAndSettle();
        await tester.scrollUntilVisible(
          find.text('Site Master'),
          100,
          scrollable: settingsDrawerScroll,
        );
        await tester.ensureVisible(find.text('Site Master'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Site Master'));
        await tester.pumpAndSettle();
        expect(find.text('Settings • Site Master'), findsOneWidget);
        expect(find.text('GSheet Dropdown Reference Lists'), findsOneWidget);
        expect(find.text('Avadi'), findsOneWidget);
      },
    );

    testWidgets(
      'My Division shows Google Sheet setup view when Apps Script URL is not configured',
      (WidgetTester tester) async {
        final auth = _FakeAuthProvider(
          isAdmin: true,
          currentUserId: 'admin-1',
          profile: const ProfileModel(
            id: 'admin-1',
            email: 'admin@test.com',
            fullName: 'Amarnath Guru G R',
            role: 'admin',
          ),
        );
        final division = DivisionProvider(
          service: _FakeDivisionMaintenanceService(needsSetup: true),
        );
        final zonal = ZonalProvider(service: _FakeZonalService());

        await tester.pumpWidget(
          _buildTestApp(auth: auth, zonal: zonal, division: division),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byTooltip('Open Menu'));
        await tester.pumpAndSettle();
        final drawerScroll = find.descendant(
          of: find.byType(Drawer),
          matching: find.byType(Scrollable),
        ).first;
        await tester.scrollUntilVisible(
          find.text('My Division'),
          200,
          scrollable: drawerScroll,
        );
        await tester.ensureVisible(find.text('My Division'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('My Division'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Maintenance Tracker').last);
        await tester.pumpAndSettle();

        expect(find.text('Connect Maintenance Google Sheet'), findsOneWidget);
        expect(find.text('Connect Apps Script URL'), findsOneWidget);
      },
    );

    testWidgets(
      'Settings > Sites is Zonal-only (no Division toggle) and hidden for Division-only users',
      (WidgetTester tester) async {
        const zonalOnlyPerms = UserPermissions({
          AppTab.maintenanceNotes: TabPermission.all,
          AppTab.keepNotes: TabPermission.all,
          AppTab.schedule: TabPermission.all,
          AppTab.zonalComplaints: TabPermission.all,
          AppTab.zonalCash: TabPermission.all,
          AppTab.divisionComplaints: TabPermission.none,
          AppTab.adminUsers: TabPermission.none,
          AppTab.adminSites: TabPermission.none,
        });
        final auth = _FakeAuthProvider(
          isAdmin: false,
          currentUserId: 'eng-1',
          profile: const ProfileModel(
            id: 'eng-1',
            email: 'eng@test.com',
            fullName: 'Murugan',
            role: 'user',
            permissions: zonalOnlyPerms,
          ),
        );
        final zonal = ZonalProvider(
          service: _FakeZonalService(
            scopedSites: const [('eng-1', Site(id: 'MDU', name: 'Madurai Own'))],
          ),
        );
        final division = DivisionProvider(
          service: _FakeDivisionMaintenanceService(),
        );
        final managedSites = ManagedSitesProvider(
          service: _FakeManagedSitesService(
            initialSites: const [
              ManagedSite(
                id: 'ms-eng',
                userId: 'eng-1',
                siteCode: 'MDU',
                name: 'Madurai Own',
                scheduleName: 'MADURAI OWN',
                isZonal: true,
              ),
            ],
          ),
        );
        final schedule = _FakeScheduleProvider(
          initialSites: const ['OLD WASHERMANPET', 'REDHILLS', 'LEAVE'],
        );

        await tester.pumpWidget(
          _buildTestApp(
            auth: auth,
            zonal: zonal,
            division: division,
            managedSites: managedSites,
            schedule: schedule,
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byTooltip('Open Menu'));
        await tester.pumpAndSettle();
        final drawerScroll = find.descendant(
          of: find.byType(Drawer),
          matching: find.byType(Scrollable),
        ).first;
        await tester.scrollUntilVisible(
          find.text('Settings'),
          200,
          scrollable: drawerScroll,
        );
        await tester.ensureVisible(find.text('Settings'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Settings'));
        await tester.pumpAndSettle();
        await tester.scrollUntilVisible(
          find.text('Sites'),
          100,
          scrollable: drawerScroll,
        );
        await tester.ensureVisible(find.text('Sites'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Sites'));
        await tester.pumpAndSettle();

        expect(find.text('Settings • Sites'), findsOneWidget);
        expect(find.text('Madurai Own'), findsOneWidget);
        expect(find.text('Zonal'), findsOneWidget);
        expect(find.text('Division'), findsNothing);

        // Open Add Site -> Schedule Sites dropdown excludes LEAVE and auto-fills RDH for REDHILLS
        await tester.tap(find.text('Add Site'));
        await tester.pumpAndSettle();
        await tester.tap(find.byType(DropdownButtonFormField<String>));
        await tester.pumpAndSettle();
        final menuScroll = find.byType(Scrollable).last;
        expect(
          find.descendant(of: menuScroll, matching: find.text('LEAVE')),
          findsNothing,
        );
        await tester.tap(
          find.descendant(of: menuScroll, matching: find.text('REDHILLS')),
        );
        await tester.pumpAndSettle();
        expect(find.text('RDH'), findsOneWidget);
        await tester.tap(
          find.descendant(
            of: find.byType(AlertDialog),
            matching: find.widgetWithText(FilledButton, 'Add Site'),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('REDHILLS'), findsOneWidget);

        // Division-only user (without Zonal access) does NOT see Settings > Sites
        const divisionOnlyPerms = UserPermissions({
          AppTab.maintenanceNotes: TabPermission.all,
          AppTab.keepNotes: TabPermission.all,
          AppTab.schedule: TabPermission.all,
          AppTab.zonalComplaints: TabPermission.none,
          AppTab.zonalCash: TabPermission.none,
          AppTab.divisionComplaints: TabPermission.all,
          AppTab.adminUsers: TabPermission.none,
          AppTab.adminSites: TabPermission.none,
        });
        await tester.pumpWidget(
          _buildTestApp(
            dashboardKey: const ValueKey('div_only_dash'),
            auth: _FakeAuthProvider(
              isAdmin: false,
              currentUserId: 'div-user',
              profile: const ProfileModel(
                id: 'div-user',
                email: 'div@test.com',
                fullName: 'Division Engineer',
                role: 'user',
                permissions: divisionOnlyPerms,
              ),
            ),
            zonal: zonal,
            division: division,
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byTooltip('Open Menu'));
        await tester.pumpAndSettle();
        final drawerScroll2 = find.descendant(
          of: find.byType(Drawer),
          matching: find.byType(Scrollable),
        ).first;
        await tester.scrollUntilVisible(
          find.text('Settings'),
          200,
          scrollable: drawerScroll2,
        );
        await tester.ensureVisible(find.text('Settings'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Settings'));
        await tester.pumpAndSettle();
        expect(find.text('Theme & Default Tab'), findsOneWidget);
        expect(find.text('Sites'), findsNothing);
      },
    );
  });
}
