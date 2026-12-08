import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:engineer_schedule_app/models/keep_note_model.dart';
import 'package:engineer_schedule_app/models/maintenance_note_model.dart';
import 'package:engineer_schedule_app/models/profile_model.dart';
import 'package:engineer_schedule_app/models/schedule_model.dart';
import 'package:engineer_schedule_app/models/user_permissions_model.dart';
import 'package:engineer_schedule_app/providers/auth_provider.dart';
import 'package:engineer_schedule_app/providers/keep_notes_provider.dart';
import 'package:engineer_schedule_app/providers/maintenance_notes_provider.dart';
import 'package:engineer_schedule_app/providers/schedule_provider.dart';
import 'package:engineer_schedule_app/screens/dashboard/dashboard_screen.dart';
import 'package:engineer_schedule_app/utils/constants.dart';
import 'package:engineer_schedule_app/widgets/weekly_view.dart';

class _FakeAuthProvider extends ChangeNotifier implements AuthProvider {
  @override
  final ProfileModel? profile;

  @override
  final bool isAdmin;

  @override
  final String currentUserId;

  _FakeAuthProvider({
    this.profile,
    this.isAdmin = false,
    this.currentUserId = 'user-1',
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
  final List<ScheduleModel> _items;
  DateTime _focused;

  _FakeScheduleProvider({
    required List<ScheduleModel> items,
    DateTime? focusedDate,
  })  : _items = items,
        _focused = focusedDate ?? DateTime(2026, 11, 26);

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
  List<ScheduleModel> getSchedulesForDate(DateTime date) {
    return _items.where((s) {
      return s.scheduleDate.year == date.year &&
          s.scheduleDate.month == date.month &&
          s.scheduleDate.day == date.day;
    }).toList();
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

void main() {
  group('Schedule LEAVE visibility & Add Schedule placement', () {
    test('ScheduleModel.isLeave detects LEAVE case-insensitively', () {
      final leaveSchedule = ScheduleModel(
        id: '1',
        userId: 'u1',
        engineerName: 'Amarnath Guru G R',
        scheduleDate: DateTime(2026, 11, 26),
        siteName: ' leave ',
      );
      final siteSchedule = ScheduleModel(
        id: '2',
        userId: 'u1',
        engineerName: 'Amarnath Guru G R',
        scheduleDate: DateTime(2026, 11, 28),
        siteName: 'NEMAM',
      );

      expect(leaveSchedule.isLeave, isTrue);
      expect(siteSchedule.isLeave, isFalse);
    });

    testWidgets(
      'WeeklyView shows entered LEAVE and site rows while hiding not-entered days',
      (WidgetTester tester) async {
        // Week of 23 Nov 2026 (Mon) - 29 Nov 2026 (Sun)
        final focused = DateTime(2026, 11, 26);
        final items = [
          ScheduleModel(
            id: 's1',
            userId: 'u1',
            engineerName: 'Amarnath Guru G R',
            scheduleDate: DateTime(2026, 11, 25),
            siteName: 'WIMCO NAGAR',
          ),
          ScheduleModel(
            id: 's2',
            userId: 'u1',
            engineerName: 'Amarnath Guru G R',
            scheduleDate: DateTime(2026, 11, 26),
            siteName: 'LEAVE',
          ),
          // Empty siteName should still be treated as not entered & hidden
          ScheduleModel(
            id: 's3',
            userId: 'u1',
            engineerName: 'Amarnath Guru G R',
            scheduleDate: DateTime(2026, 11, 27),
            siteName: '   ',
          ),
        ];

        final auth = _FakeAuthProvider(
          isAdmin: false,
          currentUserId: 'u1',
          profile: const ProfileModel(
            id: 'u1',
            email: 'eng@test.com',
            fullName: 'Amarnath Guru G R',
            role: 'user',
          ),
        );
        final schedProvider = _FakeScheduleProvider(
          items: items,
          focusedDate: focused,
        );

        await tester.pumpWidget(
          MultiProvider(
            providers: [
              ChangeNotifierProvider<AuthProvider>.value(value: auth),
              ChangeNotifierProvider<ScheduleProvider>.value(
                value: schedProvider,
              ),
            ],
            child: const MaterialApp(
              home: Scaffold(body: WeeklyView()),
            ),
          ),
        );

        await tester.pumpAndSettle();

        // Entered site and entered LEAVE must both be shown
        expect(find.text('WIMCO NAGAR'), findsOneWidget);
        expect(find.text('LEAVE'), findsOneWidget);
        expect(find.byIcon(Icons.event_busy_rounded), findsOneWidget);

        // Only 2 entered rows appear; all other days of the week are hidden
        expect(find.text('25-11-2026, Wed'), findsOneWidget);
        expect(find.text('26-11-2026, Thu'), findsOneWidget);
        expect(find.text('23-11-2026, Mon'), findsNothing);
        expect(find.text('27-11-2026, Fri'), findsNothing);
        expect(find.text('Add Schedule'), findsNothing);
      },
    );

    testWidgets(
      'DashboardScreen shows Add Schedule ONLY in All Schedules, removed from Weekly & Monthly views',
      (WidgetTester tester) async {
        final focused = DateTime(2026, 11, 26);
        final items = [
          ScheduleModel(
            id: 's1',
            userId: 'u1',
            engineerName: 'Amarnath Guru G R',
            scheduleDate: focused,
            siteName: 'LEAVE',
          ),
        ];

        final auth = _FakeAuthProvider(
          isAdmin: true,
          currentUserId: 'u1',
          profile: const ProfileModel(
            id: 'u1',
            email: 'admin@test.com',
            fullName: 'Amarnath Guru G R',
            role: 'admin',
          ),
        );
        final schedProvider = _FakeScheduleProvider(
          items: items,
          focusedDate: focused,
        );
        final notesProvider = _FakeMaintenanceNotesProvider();

        await tester.pumpWidget(
          MultiProvider(
            providers: [
              ChangeNotifierProvider<AuthProvider>.value(value: auth),
              ChangeNotifierProvider<ScheduleProvider>.value(
                value: schedProvider,
              ),
              ChangeNotifierProvider<MaintenanceNotesProvider>.value(
                value: notesProvider,
              ),
              ChangeNotifierProvider<KeepNotesProvider>.value(
                value: _FakeKeepNotesProvider(),
              ),
            ],
            child: const MaterialApp(home: DashboardScreen()),
          ),
        );
        await tester.pumpAndSettle();

        // Open drawer -> expand Schedule -> tap Weekly View
        await tester.tap(find.byTooltip('Open Menu'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Schedule'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Weekly View'));
        await tester.pumpAndSettle();

        expect(find.text('Add Schedule'), findsNothing);
        expect(find.text('LEAVE'), findsOneWidget);

        // Open drawer -> expand Schedule -> tap Monthly View
        await tester.tap(find.byTooltip('Open Menu'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Schedule'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Monthly View'));
        await tester.pumpAndSettle();

        expect(find.text('Add Schedule'), findsNothing);

        // Open drawer -> expand Schedule -> tap All Schedules
        await tester.tap(find.byTooltip('Open Menu'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Schedule'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('All Schedules'));
        await tester.pumpAndSettle();

        expect(find.text('Add Schedule'), findsWidgets);
      },
    );
  });
}
