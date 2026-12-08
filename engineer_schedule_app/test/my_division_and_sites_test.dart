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
  final List<Site> _sites;
  final List<MaintenanceComplaint> _complaints;

  _FakeZonalService({
    List<Site>? initialSites,
    List<MaintenanceComplaint>? initialComplaints,
  })  : _sites = List<Site>.from(initialSites ?? const []),
        _complaints =
            List<MaintenanceComplaint>.from(initialComplaints ?? const []);

  @override
  Future<List<Site>> fetchSites() async => List.unmodifiable(_sites);

  @override
  Future<Site> addSite({
    required String id,
    required String name,
    String state = 'Tamil Nadu',
    String zone = 'Division',
  }) async {
    final created = Site(id: id, name: name, state: state, zone: zone);
    _sites.add(created);
    return created;
  }

  @override
  Future<void> deleteSite(String id) async {
    _sites.removeWhere((s) => s.id == id);
    _complaints.removeWhere((c) => c.siteId == id);
  }

  @override
  Future<List<MaintenanceComplaint>> fetchComplaints({
    String? siteId,
    String? priority,
    String? status,
  }) async =>
      List.unmodifiable(_complaints);

  @override
  Future<List<CashVerification>> fetchVerificationHistory({
    String? siteId,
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

  List<ManagedSite> get currentSites => List.unmodifiable(_sites);

  @override
  Future<List<ManagedSite>> fetchSites() async {
    final sorted = List<ManagedSite>.from(_sites)
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    return sorted;
  }

  @override
  Future<ManagedSite> addSite({
    required String siteCode,
    required String name,
    String? scheduleName,
    String zone = 'TN-V',
    String state = 'Tamil Nadu',
    bool isSchedule = false,
    bool isZonal = false,
    bool isDivision = false,
  }) async {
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
      siteCode: cleanCode,
      name: cleanName,
      scheduleName: cleanSchedule,
      zone: zone,
      state: state,
      isSchedule: isSchedule,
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
      isSchedule: isSchedule ?? _sites[idx].isSchedule,
      isZonal: isZonal ?? _sites[idx].isZonal,
      isDivision: isDivision ?? _sites[idx].isDivision,
    );
    _sites[idx] = updated;
    onChanged?.call(_sites);
    return updated;
  }

  @override
  Future<void> deleteSite(String id) async {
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
  group('My Division & Unified Sites Tab', () {
    testWidgets(
      'Admin can navigate to My Division > Maintenance Complaints and Admin Menu > Sites with 3 selectable site types',
      (WidgetTester tester) async {
        final auth = _FakeAuthProvider(
          isAdmin: true,
          profile: const ProfileModel(
            id: 'admin-1',
            email: 'admin@test.com',
            fullName: 'Admin User',
            role: 'admin',
          ),
        );
        final zonalService = _FakeZonalService(
          initialSites: const [Site(id: 'OWP', name: 'Old Washermanpet')],
        );
        final zonal = ZonalProvider(service: zonalService);
        final divisionService = _FakeZonalService(
          initialSites: const [
            Site(
              id: 'DIV1',
              name: 'Chennai North Division',
              zone: 'DIV-1',
            ),
          ],
          initialComplaints: const [
            MaintenanceComplaint(
              id: 'DIVMNT-1',
              siteId: 'DIV1',
              equipment: 'Main Breaker Panel',
              category: 'Electrical',
              problem: 'Trip fault on feeder 2',
              priority: 'P1 - Critical',
              status: 'Pending',
            ),
          ],
        );
        final division = DivisionProvider(service: divisionService);

        late final _FakeManagedSitesService managedService;
        managedService = _FakeManagedSitesService(
          initialSites: const [
            ManagedSite(
              id: 'ms-1',
              siteCode: 'DIV1',
              name: 'Chennai North Division',
              scheduleName: 'CHENNAI NORTH DIVISION',
              zone: 'DIV-1',
              isSchedule: false,
              isZonal: false,
              isDivision: true,
            ),
            ManagedSite(
              id: 'ms-2',
              siteCode: 'OWP',
              name: 'Old Washermanpet',
              scheduleName: 'OLD WASHERMANPET',
              zone: 'TN-V',
              isSchedule: false,
              isZonal: true,
              isDivision: false,
            ),
          ],
          onChanged: (sites) {
            zonalService._sites
              ..clear()
              ..addAll(
                sites
                    .where((s) => s.isZonal)
                    .map((s) => Site(id: s.siteCode, name: s.name, zone: s.zone)),
              );
            divisionService._sites
              ..clear()
              ..addAll(
                sites
                    .where((s) => s.isDivision)
                    .map((s) => Site(id: s.siteCode, name: s.name, zone: s.zone)),
              );
          },
        );
        final managedSites = ManagedSitesProvider(service: managedService);
        final schedule = _FakeScheduleProvider(
          initialSites: const [],
          onFetchSites: () async => managedService.currentSites
              .where((s) => s.isSchedule)
              .map((s) => s.scheduleName)
              .toList(),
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

        // 1. Open Drawer -> scroll down -> expand My Division -> tap Maintenance Complaints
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
        expect(find.text('Add Complaint'), findsOneWidget);

        // 2. Open Drawer -> Admin Menu -> Sites (unified Schedule / Zonal / Division)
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
        await tester.ensureVisible(find.text('Sites'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Sites'));
        await tester.pumpAndSettle();

        expect(find.text('Admin Menu • Sites'), findsOneWidget);
        expect(find.text('Sites'), findsWidgets);
        expect(find.text('Schedule Sites'), findsNothing);
        expect(find.text('Zonal Sites'), findsNothing);
        expect(find.text('Division Sites'), findsNothing);

        // Both unified sites show directly with 3 multi-select toggles
        expect(find.text('Chennai North Division'), findsOneWidget);
        expect(find.text('Old Washermanpet'), findsOneWidget);
        expect(find.text('Schedule'), findsNWidgets(2));
        expect(find.text('Zonal'), findsNWidgets(2));
        expect(find.text('Division'), findsNWidgets(2));

        // Toggle Schedule ON for Old Washermanpet (now Zonal + Schedule active)
        await tester.tap(find.text('Schedule').last);
        await tester.pumpAndSettle();

        final owpAfterSchedule =
            managedSites.sites.firstWhere((s) => s.siteCode == 'OWP');
        expect(owpAfterSchedule.isZonal, isTrue);
        expect(owpAfterSchedule.isSchedule, isTrue);
        expect(owpAfterSchedule.isDivision, isFalse);
        expect(schedule.scheduleSites, contains('OLD WASHERMANPET'));
        expect(zonal.sites.map((s) => s.id), contains('OWP'));

        // Toggle Zonal ON for Chennai North Division (now Zonal + Division active)
        await tester.tap(find.text('Zonal').first);
        await tester.pumpAndSettle();

        final div1AfterZonal =
            managedSites.sites.firstWhere((s) => s.siteCode == 'DIV1');
        expect(div1AfterZonal.isZonal, isTrue);
        expect(div1AfterZonal.isDivision, isTrue);
        expect(zonal.sites.map((s) => s.id), containsAll(['OWP', 'DIV1']));
        expect(division.sites.map((s) => s.id), contains('DIV1'));
      },
    );

    testWidgets(
      'Field Engineer does not see My Division or Admin Menu in drawer',
      (WidgetTester tester) async {
        final auth = _FakeAuthProvider(
          isAdmin: false,
          currentUserId: 'eng-1',
          profile: const ProfileModel(
            id: 'eng-1',
            email: 'eng@test.com',
            fullName: 'Field Engineer',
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

        expect(find.text('My Division'), findsNothing);
        expect(find.text('My Zonal'), findsNothing);
        expect(find.text('Admin Menu'), findsNothing);
      },
    );
  });
}
