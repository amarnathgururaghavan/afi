import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:engineer_schedule_app/models/maintenance_note_model.dart';
import 'package:engineer_schedule_app/models/zonal_models.dart';
import 'package:engineer_schedule_app/providers/maintenance_notes_provider.dart';
import 'package:engineer_schedule_app/providers/zonal_provider.dart';
import 'package:engineer_schedule_app/services/maintenance_notes_service.dart';
import 'package:engineer_schedule_app/services/zonal_service.dart';

class _CountingNotesService implements MaintenanceNotesService {
  int fetchCount = 0;

  @override
  Future<List<MaintenanceNote>> fetchNotes({
    String? siteName,
    String? status,
    String? userId,
    bool isAdmin = true,
  }) async {
    fetchCount++;
    final now = DateTime(2026, 12, 7);
    return [
      MaintenanceNote(
        id: 'n1',
        siteName: 'NEMAM',
        complaint: 'Valve leak',
        status: MaintenanceNoteStatus.opened,
        createdBy: 'Admin',
        updatedBy: 'Admin',
        createdAt: now,
        updatedAt: now,
      ),
      MaintenanceNote(
        id: 'n2',
        siteName: 'AVADI',
        complaint: 'Sensor replaced',
        status: MaintenanceNoteStatus.closed,
        createdBy: 'Admin',
        updatedBy: 'Admin',
        createdAt: now.subtract(const Duration(hours: 1)),
        updatedAt: now.subtract(const Duration(hours: 1)),
      ),
    ];
  }

  @override
  RealtimeChannel subscribeToNotes(void Function() onUpdate) =>
      throw UnimplementedError();

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _CountingZonalService implements ZonalService {
  int fetchSitesCount = 0;
  int fetchComplaintsCount = 0;

  @override
  Future<List<Site>> fetchSites({String? userId}) async {
    fetchSitesCount++;
    return const [
      Site(id: 'OWP', name: 'Old Washermanpet'),
      Site(id: 'TPT', name: 'Tondiarpet'),
    ];
  }

  @override
  Future<List<MaintenanceComplaint>> fetchComplaints({
    String? siteId,
    String? priority,
    String? status,
    String? userId,
  }) async {
    fetchComplaintsCount++;
    return const [
      MaintenanceComplaint(
        id: 'c1',
        siteId: 'OWP',
        equipment: 'Dispenser A1',
        category: 'Flow',
        problem: 'Slow flow',
        priority: 'P1 - Critical',
        status: 'Pending',
      ),
      MaintenanceComplaint(
        id: 'c2',
        siteId: 'TPT',
        equipment: 'Compressor',
        category: 'Air',
        problem: 'Noisy belt',
        priority: 'P3 - Medium',
        status: 'Completed',
      ),
    ];
  }

  @override
  Future<List<CashVerification>> fetchVerificationHistory({
    String? siteId,
    String? userId,
  }) async =>
      const [];

  @override
  RealtimeChannel subscribeToComplaints(void Function() onUpdate) =>
      throw UnimplementedError();

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  group('Startup deduplication & cache invalidation', () {
    test(
      'MaintenanceNotesProvider deduplicates duplicate initialize() and invalidates cache on filter change',
      () async {
        final service = _CountingNotesService();
        final provider = MaintenanceNotesProvider(service: service);

        await Future.wait([
          provider.initialize(isAdmin: true, userId: 'u1'),
          provider.initialize(isAdmin: true, userId: 'u1'),
        ]);
        await provider.initialize(isAdmin: true, userId: 'u1');

        expect(service.fetchCount, 1);
        expect(provider.groupedNotesBySite.length, 2);
        expect(provider.totalActiveCount, 1);

        provider.toggleHideClosed();
        expect(provider.groupedNotesBySite.length, 1);
        expect(provider.groupedNotesBySite.first.siteName, 'NEMAM');

        provider.setSearchQuery('valve');
        expect(provider.filteredNotes.length, 1);

        provider.clearFilters();
        expect(provider.groupedNotesBySite.length, 2);

        provider.reset();
        await provider.initialize(isAdmin: true, userId: 'u1');
        expect(service.fetchCount, 2);
      },
    );

    test(
      'ZonalProvider deduplicates initialize() unless forceRefresh and caches breakdowns/filters',
      () async {
        final service = _CountingZonalService();
        final provider = ZonalProvider(service: service, loadCashHistory: false);

        await Future.wait([
          provider.initialize(),
          provider.initialize(),
        ]);
        await provider.initialize();

        expect(service.fetchSitesCount, 1);
        expect(service.fetchComplaintsCount, 1);
        expect(provider.filteredComplaints.length, 2);
        expect(provider.getSiteBreakdown('OWP', 'Old Washermanpet').critical, 1);
        expect(provider.getSiteBreakdown('TPT', 'Tondiarpet').completed, 1);

        provider.setFilterSite('OWP');
        expect(provider.filteredComplaints.length, 1);
        expect(provider.filteredComplaints.first.id, 'c1');

        await provider.initialize(forceRefresh: true, userId: 'u1');
        expect(service.fetchSitesCount, 2);
        expect(service.fetchComplaintsCount, 2);

        // Switching user invalidates cache automatically without forceRefresh
        await provider.initialize(userId: 'u2');
        expect(service.fetchSitesCount, 3);
        expect(service.fetchComplaintsCount, 3);

        // Reset clears sites and complaints cleanly
        provider.reset();
        expect(provider.sites, isEmpty);
        expect(provider.filteredComplaints, isEmpty);
      },
    );
  });
}
