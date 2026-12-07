import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:engineer_schedule_app/models/maintenance_note_model.dart';
import 'package:engineer_schedule_app/models/profile_model.dart';
import 'package:engineer_schedule_app/models/schedule_model.dart';
import 'package:engineer_schedule_app/models/zonal_models.dart';
import 'package:engineer_schedule_app/providers/auth_provider.dart';
import 'package:engineer_schedule_app/providers/division_provider.dart';
import 'package:engineer_schedule_app/providers/maintenance_notes_provider.dart';
import 'package:engineer_schedule_app/providers/schedule_provider.dart';
import 'package:engineer_schedule_app/providers/zonal_provider.dart';
import 'package:engineer_schedule_app/screens/dashboard/dashboard_screen.dart';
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

Widget _buildTestApp({
  required AuthProvider auth,
  required ZonalProvider zonal,
  required DivisionProvider division,
}) {
  return MultiProvider(
    providers: [
      ChangeNotifierProvider<AuthProvider>.value(value: auth),
      ChangeNotifierProvider<ScheduleProvider>.value(
        value: _FakeScheduleProvider(),
      ),
      ChangeNotifierProvider<MaintenanceNotesProvider>.value(
        value: _FakeMaintenanceNotesProvider(),
      ),
      ChangeNotifierProvider<ZonalProvider>.value(value: zonal),
      ChangeNotifierProvider<DivisionProvider>.value(value: division),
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
        final zonal = ZonalProvider(
          service: _FakeZonalService(
            initialSites: const [Site(id: 'OWP', name: 'Old Washermanpet')],
          ),
        );
        final division = DivisionProvider(
          service: _FakeZonalService(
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
          ),
        );

        await tester.pumpWidget(
          _buildTestApp(auth: auth, zonal: zonal, division: division),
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

        expect(find.text('Admin Menu • Sites Management'), findsOneWidget);
        expect(find.text('Schedule Sites'), findsWidgets);
        expect(find.text('Zonal Sites'), findsWidgets);
        expect(find.text('Division Sites'), findsWidgets);

        // Switch to Zonal Sites
        await tester.tap(find.text('Zonal Sites').first);
        await tester.pumpAndSettle();
        expect(find.text('Add Zonal Site'), findsOneWidget);
        expect(find.text('Old Washermanpet'), findsOneWidget);

        // Switch to Division Sites and verify add/remove option
        await tester.tap(find.text('Division Sites').first);
        await tester.pumpAndSettle();
        expect(find.text('Add Division Site'), findsOneWidget);
        expect(find.text('Chennai North Division'), findsOneWidget);
        expect(find.byTooltip('Delete Division Site'), findsOneWidget);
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
