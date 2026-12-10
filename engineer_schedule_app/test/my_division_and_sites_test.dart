import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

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
import 'package:engineer_schedule_app/providers/zonal_provider.dart';
import 'package:engineer_schedule_app/screens/dashboard/dashboard_screen.dart';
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
    String zone = 'Division',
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
  final void Function(List<ManagedSite> sites)? onChanged;

  _FakeManagedSitesService({
    List<ManagedSite>? initialSites,
    this.onChanged,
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
    bool isZonal = false,
    bool isDivision = false,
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
      isDivision: isDivision,
    );
    _sites.add(created);
    onChanged?.call(_sites);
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
    bool? isDivision,
  }) async {
    final idx = _sites.indexWhere((s) => s.id == id);
    if (idx == -1) throw Exception('Site not found: $id');
    final updated = _sites[idx].copyWith(
      name: name ?? _sites[idx].name,
      zone: zone ?? _sites[idx].zone,
      state: state ?? _sites[idx].state,
      isSchedule: false,
      isZonal: isZonal ?? _sites[idx].isZonal,
      isDivision: isDivision ?? _sites[idx].isDivision,
    );
    _sites[idx] = updated;
    onChanged?.call(_sites);
    return updated;
  }

  @override
  Future<void> deleteSite(String id, {String? userId}) async {
    _sites.removeWhere((s) => s.id == id);
    onChanged?.call(_sites);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Widget _buildTestApp({
  required AuthProvider auth,
  required ZonalProvider zonal,
  required DivisionProvider division,
  ManagedSitesProvider? managedSites,
  _FakeScheduleProvider? schedule,
}) {
  return MultiProvider(
    providers: [
      ChangeNotifierProvider<AuthProvider>.value(value: auth),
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
    child: const MaterialApp(home: DashboardScreen()),
  );
}

void main() {
  group('Per-User Zonal, Division & Settings Sites Tab', () {
    testWidgets(
      'Users manage only their own Zonal & Division sites in Settings > Sites and view only their own complaints',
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
        final zonalService = _FakeZonalService(
          scopedSites: const [
            ('admin-1', Site(id: 'OWP', name: 'Old Washermanpet')),
            ('user-2', Site(id: 'MAD', name: 'Madurai')),
          ],
          scopedComplaints: const [
            (
              'admin-1',
              MaintenanceComplaint(
                id: 'MNT-OWP-1',
                siteId: 'OWP',
                equipment: 'Admin Dispenser',
                category: 'Flow',
                problem: 'Leaking nozzle',
                priority: 'P1 - Critical',
                status: 'Pending',
              ),
            ),
            (
              'user-2',
              MaintenanceComplaint(
                id: 'MNT-MAD-1',
                siteId: 'MAD',
                equipment: 'Other User Pump',
                category: 'Electrical',
                problem: 'Secret complaint from user-2',
                priority: 'P1 - Critical',
                status: 'Pending',
              ),
            ),
          ],
        );
        final zonal = ZonalProvider(service: zonalService);
        final divisionService = _FakeZonalService(
          scopedSites: const [
            (
              'admin-1',
              Site(
                id: 'DIV1',
                name: 'Chennai North Division',
                zone: 'DIV-1',
              ),
            ),
            (
              'user-2',
              Site(
                id: 'DIV2',
                name: 'Other User Division',
                zone: 'DIV-2',
              ),
            ),
          ],
          scopedComplaints: const [
            (
              'admin-1',
              MaintenanceComplaint(
                id: 'DIVMNT-1',
                siteId: 'DIV1',
                equipment: 'Main Breaker Panel',
                category: 'Electrical',
                problem: 'Trip fault on feeder 2',
                priority: 'P1 - Critical',
                status: 'Pending',
              ),
            ),
            (
              'user-2',
              MaintenanceComplaint(
                id: 'DIVMNT-2',
                siteId: 'DIV2',
                equipment: 'Other User Breaker',
                category: 'Electrical',
                problem: 'Other user complaint',
                priority: 'P2 - High',
                status: 'Pending',
              ),
            ),
          ],
        );
        final division = DivisionProvider(service: divisionService);

        late final _FakeManagedSitesService managedService;
        managedService = _FakeManagedSitesService(
          initialSites: const [
            ManagedSite(
              id: 'ms-1',
              userId: 'admin-1',
              siteCode: 'DIV1',
              name: 'Chennai North Division',
              scheduleName: 'CHENNAI NORTH DIVISION',
              zone: 'DIV-1',
              isZonal: false,
              isDivision: true,
            ),
            ManagedSite(
              id: 'ms-2',
              userId: 'admin-1',
              siteCode: 'OWP',
              name: 'Old Washermanpet',
              scheduleName: 'OLD WASHERMANPET',
              zone: 'TN-V',
              isZonal: true,
              isDivision: false,
            ),
            ManagedSite(
              id: 'ms-3',
              userId: 'user-2',
              siteCode: 'MAD',
              name: 'Madurai',
              scheduleName: 'MADURAI',
              zone: 'TN-S',
              isZonal: true,
              isDivision: false,
            ),
          ],
          onChanged: (sites) {
            zonalService._sitesByUser
              ..clear()
              ..addAll(
                sites.where((s) => s.isZonal).map(
                      (s) => (
                        s.userId ?? 'admin-1',
                        Site(id: s.siteCode, name: s.name, zone: s.zone),
                      ),
                    ),
              );
            divisionService._sitesByUser
              ..clear()
              ..addAll(
                sites.where((s) => s.isDivision).map(
                      (s) => (
                        s.userId ?? 'admin-1',
                        Site(id: s.siteCode, name: s.name, zone: s.zone),
                      ),
                    ),
              );
          },
        );
        final managedSites = ManagedSitesProvider(service: managedService);
        final schedule = _FakeScheduleProvider(
          initialSites: const ['OLD WASHERMANPET', 'REDHILLS'],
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

        // 1. Open Drawer -> expand My Division -> only own Division site & complaint visible
        await tester.tap(find.byTooltip('Open Menu'));
        await tester.pumpAndSettle();
        final drawerScrollable = find.descendant(
          of: find.byType(Drawer),
          matching: find.byType(Scrollable),
        ).first;
        await tester.scrollUntilVisible(
          find.text('My Division'),
          200,
          scrollable: drawerScrollable,
        );
        await tester.ensureVisible(find.text('My Division'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('My Division'));
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.text('Maintenance Complaints').last);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Maintenance Complaints').last);
        await tester.pumpAndSettle();

        expect(find.text('My Division • Maintenance Complaints'), findsOneWidget);
        expect(find.text('DIVISION SITES'), findsOneWidget);
        expect(find.text('Chennai North Division'), findsOneWidget);
        expect(find.text('Main Breaker Panel'), findsOneWidget);
        expect(find.text('Other User Division'), findsNothing);
        expect(find.text('Other User Breaker'), findsNothing);
        expect(find.text('Add Complaint'), findsOneWidget);

        // 2. Open Drawer -> My Zonal -> only own Zonal site & complaint visible
        await tester.tap(find.byTooltip('Open Menu'));
        await tester.pumpAndSettle();
        final drawerScrollableZonal = find.descendant(
          of: find.byType(Drawer),
          matching: find.byType(Scrollable),
        ).first;
        await tester.scrollUntilVisible(
          find.text('My Zonal'),
          200,
          scrollable: drawerScrollableZonal,
        );
        await tester.ensureVisible(find.text('My Zonal'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('My Zonal'));
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.text('Maintenance Complaints').first);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Maintenance Complaints').first);
        await tester.pumpAndSettle();

        expect(find.text('My Zonal • Maintenance Complaints'), findsOneWidget);
        expect(find.text('Old Washermanpet'), findsOneWidget);
        expect(find.text('Admin Dispenser'), findsOneWidget);
        expect(find.text('Madurai'), findsNothing);
        expect(find.text('Other User Pump'), findsNothing);

        // 3. Open Drawer -> Verify Admin Menu no longer has Sites; Settings now holds Sites
        await tester.tap(find.byTooltip('Open Menu'));
        await tester.pumpAndSettle();
        final drawerScrollable2 = find.descendant(
          of: find.byType(Drawer),
          matching: find.byType(Scrollable),
        ).first;
        await tester.scrollUntilVisible(
          find.text('Admin Menu'),
          200,
          scrollable: drawerScrollable2,
        );
        await tester.ensureVisible(find.text('Admin Menu'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Admin Menu'));
        await tester.pumpAndSettle();
        expect(find.text('Users'), findsOneWidget);
        expect(find.text('Sites'), findsNothing);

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
          find.text('Sites'),
          100,
          scrollable: drawerScrollable2,
        );
        await tester.ensureVisible(find.text('Sites'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Sites'));
        await tester.pumpAndSettle();

        expect(find.text('Settings • Sites'), findsOneWidget);
        expect(find.text('My Sites'), findsOneWidget);
        // Only own sites shown (Madurai belonging to user-2 is hidden)
        expect(find.text('Chennai North Division'), findsOneWidget);
        expect(find.text('Old Washermanpet'), findsOneWidget);
        expect(find.text('Madurai'), findsNothing);
        expect(find.text('Zonal'), findsNWidgets(2));
        expect(find.text('Division'), findsNWidgets(2));

        // Toggle Zonal ON for Chennai North Division -> updates only admin-1's Zonal sites
        await tester.tap(find.text('Zonal').first);
        await tester.pumpAndSettle();

        final div1AfterZonal =
            managedSites.sites.firstWhere((s) => s.siteCode == 'DIV1');
        expect(div1AfterZonal.isZonal, isTrue);
        expect(div1AfterZonal.isDivision, isTrue);
        expect(zonal.sites.map((s) => s.id), containsAll(['OWP', 'DIV1']));
        expect(division.sites.map((s) => s.id), contains('DIV1'));
        // Shared schedule sites list stays untouched
        expect(schedule.scheduleSites, ['OLD WASHERMANPET', 'REDHILLS']);
      },
    );

    testWidgets(
      'Regular engineer with Zonal access sees Settings > Sites for their own sites only, while Admin Menu stays hidden',
      (WidgetTester tester) async {
        const engineerPerms = UserPermissions({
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
            permissions: engineerPerms,
          ),
        );
        final zonalService = _FakeZonalService(
          scopedSites: const [
            ('admin-1', Site(id: 'OWP', name: 'Old Washermanpet')),
            ('eng-1', Site(id: 'MDU', name: 'Madurai Own')),
          ],
          scopedComplaints: const [
            (
              'admin-1',
              MaintenanceComplaint(
                id: 'MNT-OWP-1',
                siteId: 'OWP',
                equipment: 'Admin Only Equipment',
                category: 'Flow',
                problem: 'Admin problem',
                priority: 'P1 - Critical',
                status: 'Pending',
              ),
            ),
            (
              'eng-1',
              MaintenanceComplaint(
                id: 'MNT-MDU-1',
                siteId: 'MDU',
                equipment: 'Murugan Own Pump',
                category: 'Flow',
                problem: 'Seal replacement',
                priority: 'P2 - High',
                status: 'Pending',
              ),
            ),
          ],
        );
        final zonal = ZonalProvider(service: zonalService);
        final division = DivisionProvider(service: _FakeZonalService());
        final managedSites = ManagedSitesProvider(
          service: _FakeManagedSitesService(
            initialSites: const [
              ManagedSite(
                id: 'ms-admin',
                userId: 'admin-1',
                siteCode: 'OWP',
                name: 'Old Washermanpet',
                scheduleName: 'OLD WASHERMANPET',
                isZonal: true,
              ),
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

        await tester.pumpWidget(
          _buildTestApp(
            auth: auth,
            zonal: zonal,
            division: division,
            managedSites: managedSites,
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byTooltip('Open Menu'));
        await tester.pumpAndSettle();

        expect(find.text('My Division'), findsNothing);
        expect(find.text('My Zonal'), findsOneWidget);
        expect(find.text('Admin Menu'), findsNothing);

        // Open Settings -> Sites: Murugan manages own sites without needing Admin Menu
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
        expect(find.text('Settings'), findsOneWidget);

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
        expect(find.text('Old Washermanpet'), findsNothing);
        // Zonal-only user sees ONLY the Zonal option, NOT Division
        expect(find.text('Zonal'), findsOneWidget);
        expect(find.text('Division'), findsNothing);
        // Shared Schedule Sites dialog is only shown to admins
        expect(find.text('Schedule Sites'), findsNothing);

        // Open Add Site dialog: shows Schedule Sites dropdown (without LEAVE) & ONLY Zonal option
        await tester.tap(find.text('Add Site'));
        await tester.pumpAndSettle();
        expect(find.text('Select Site (Schedule Sites) *'), findsOneWidget);
        expect(find.text('Zonal'), findsNWidgets(2));
        expect(find.text('Division'), findsNothing);

        // Open Schedule Sites dropdown and pick REDHILLS
        await tester.tap(find.byType(DropdownButtonFormField<String>));
        await tester.pumpAndSettle();
        final dropdownMenuScroll = find.byType(Scrollable).last;
        expect(
          find.descendant(
            of: dropdownMenuScroll,
            matching: find.text('LEAVE'),
          ),
          findsNothing,
        );
        final redhillsOption = find.descendant(
          of: dropdownMenuScroll,
          matching: find.text('REDHILLS'),
        );
        await tester.scrollUntilVisible(
          redhillsOption,
          200,
          scrollable: dropdownMenuScroll,
        );
        await tester.ensureVisible(redhillsOption);
        await tester.pumpAndSettle();
        await tester.tap(redhillsOption);
        await tester.pumpAndSettle();

        // Suggested code RDH fills automatically and saves under Zonal only
        expect(find.text('RDH'), findsOneWidget);
        await tester.tap(
          find.descendant(
            of: find.byType(AlertDialog),
            matching: find.widgetWithText(FilledButton, 'Add Site'),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('REDHILLS'), findsOneWidget);
        final rdhSite =
            managedSites.sites.firstWhere((s) => s.siteCode == 'RDH');
        expect(rdhSite.isZonal, isTrue);
        expect(rdhSite.isDivision, isFalse);

        // Open My Zonal -> Maintenance Complaints: sees only eng-1's own site & complaint
        await tester.tap(find.byTooltip('Open Menu'));
        await tester.pumpAndSettle();
        final drawerScroll2 = find.descendant(
          of: find.byType(Drawer),
          matching: find.byType(Scrollable),
        ).first;
        await tester.scrollUntilVisible(
          find.text('My Zonal'),
          200,
          scrollable: drawerScroll2,
        );
        await tester.ensureVisible(find.text('My Zonal'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('My Zonal'));
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.text('Maintenance Complaints'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Maintenance Complaints'));
        await tester.pumpAndSettle();

        expect(find.text('My Zonal • Maintenance Complaints'), findsOneWidget);
        expect(find.text('Madurai Own'), findsOneWidget);
        expect(find.text('Murugan Own Pump'), findsOneWidget);
        expect(find.text('Old Washermanpet'), findsNothing);
        expect(find.text('Admin Only Equipment'), findsNothing);
      },
    );

    testWidgets(
      'User without Zonal or Division access does not see Sites in Settings drawer',
      (WidgetTester tester) async {
        final auth = _FakeAuthProvider(
          isAdmin: false,
          currentUserId: 'eng-notes-only',
          profile: const ProfileModel(
            id: 'eng-notes-only',
            email: 'notes@test.com',
            fullName: 'Nandakumar R',
            role: 'user',
          ),
        );
        final zonal = ZonalProvider(service: _FakeZonalService());
        final division = DivisionProvider(service: _FakeZonalService());

        await tester.pumpWidget(
          _buildTestApp(auth: auth, zonal: zonal, division: division),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byTooltip('Open Menu'));
        await tester.pumpAndSettle();

        await tester.tap(find.text('Settings'));
        await tester.pumpAndSettle();

        expect(find.text('Theme & Default Tab'), findsOneWidget);
        expect(find.text('Sites'), findsNothing);
      },
    );

    testWidgets(
      'Division-only user sees Settings > Sites with ONLY Division option and no Zonal option',
      (WidgetTester tester) async {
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
        final auth = _FakeAuthProvider(
          isAdmin: false,
          currentUserId: 'div-user-1',
          profile: const ProfileModel(
            id: 'div-user-1',
            email: 'div@test.com',
            fullName: 'Division Engineer',
            role: 'user',
            permissions: divisionOnlyPerms,
          ),
        );
        final zonal = ZonalProvider(service: _FakeZonalService());
        final division = DivisionProvider(service: _FakeZonalService());
        final managedSites = ManagedSitesProvider(
          service: _FakeManagedSitesService(
            initialSites: const [
              ManagedSite(
                id: 'ms-div',
                userId: 'div-user-1',
                siteCode: 'AVD',
                name: 'Avadi Division',
                scheduleName: 'AVADI DIVISION',
                isDivision: true,
              ),
            ],
          ),
        );

        await tester.pumpWidget(
          _buildTestApp(
            auth: auth,
            zonal: zonal,
            division: division,
            managedSites: managedSites,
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
        expect(find.text('Avadi Division'), findsOneWidget);
        expect(find.text('Division'), findsOneWidget);
        expect(find.text('Zonal'), findsNothing);
      },
    );
  });
}
