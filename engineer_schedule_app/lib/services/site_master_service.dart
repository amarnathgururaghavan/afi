import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/division_tracker_models.dart';
import '../models/managed_site_model.dart';
import '../models/site_master_model.dart';
import '../utils/constants.dart';

/// Supabase CRUD service for the unified `public.site_master` catalog.
/// All authenticated users can read; only admins can add, edit, or deactivate sites.
class SiteMasterService {
  final SupabaseClient? _client;

  SiteMasterService({SupabaseClient? client}) : _client = client;

  SupabaseClient get _supabase => _client ?? Supabase.instance.client;

  Future<List<SiteMasterEntry>> fetchSites({
    bool includeInactive = false,
  }) async {
    var query = _supabase.from(DbTables.siteMaster).select('*');
    if (!includeInactive) {
      query = query.eq('is_active', true);
    }
    final rows = await query
        .order('s_no', ascending: true, nullsFirst: false)
        .order('name', ascending: true);
    return (rows as List)
        .map((r) => SiteMasterEntry.fromJson(Map<String, dynamic>.from(r)))
        .toList();
  }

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
    final cleanName = name.trim();
    if (cleanName.isEmpty) {
      throw Exception('Site Name is required.');
    }
    final resolvedCode = (siteCode != null && siteCode.trim().isNotEmpty)
        ? siteCode.trim().toUpperCase()
        : ManagedSite.suggestCode(cleanName);
    final resolvedSchedule =
        (scheduleName != null && scheduleName.trim().isNotEmpty
                ? scheduleName
                : cleanName)
            .trim()
            .toUpperCase();
    final resolvedRegion = (region != null && region.trim().isNotEmpty)
        ? region.trim()
        : inferRegionFromDivisionOrZone(
            division: divisionName,
            zone: zonalName,
          );

    final draft = SiteMasterEntry(
      id: '',
      sNo: sNo,
      siteCode: resolvedCode.isEmpty ? cleanName.toUpperCase() : resolvedCode,
      name: cleanName,
      scheduleName: resolvedSchedule,
      region: resolvedRegion,
      divisionName: divisionName.trim(),
      zonalName: zonalName.trim(),
      inCharge: inCharge.trim(),
      area: area.trim(),
      isSchedule: isSchedule,
      isCashChecking: isCashChecking,
      isMaintenance: isMaintenance,
      isActive: true,
    );

    try {
      final row = await _supabase
          .from(DbTables.siteMaster)
          .insert(draft.toInsertJson())
          .select()
          .single();
      final created = SiteMasterEntry.fromJson(Map<String, dynamic>.from(row));
      if (created.isSchedule) {
        await _syncScheduleSiteBestEffort(created.scheduleName);
      }
      return created;
    } catch (e) {
      final lower = e.toString().toLowerCase();
      if (lower.contains('duplicate') || lower.contains('23505')) {
        throw Exception(
          'A site with name "$cleanName" or code "${draft.siteCode}" already exists.',
        );
      }
      throw Exception('Failed to add site: $e');
    }
  }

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
    final cleanName = name.trim();
    if (cleanName.isEmpty) {
      throw Exception('Site Name is required.');
    }
    final resolvedCode = (siteCode != null && siteCode.trim().isNotEmpty)
        ? siteCode.trim().toUpperCase()
        : ManagedSite.suggestCode(cleanName);
    final resolvedSchedule =
        (scheduleName != null && scheduleName.trim().isNotEmpty
                ? scheduleName
                : cleanName)
            .trim()
            .toUpperCase();
    final resolvedRegion = (region != null && region.trim().isNotEmpty)
        ? region.trim()
        : inferRegionFromDivisionOrZone(
            division: divisionName,
            zone: zonalName,
          );

    final payload = <String, dynamic>{
      'name': cleanName,
      'site_code':
          resolvedCode.isEmpty ? cleanName.toUpperCase() : resolvedCode,
      'schedule_name': resolvedSchedule,
      'region': resolvedRegion,
      'division_name': divisionName.trim(),
      'zonal_name': zonalName.trim(),
      'in_charge': inCharge.trim(),
      'area': area.trim(),
      'is_schedule': isSchedule,
      'is_cash_checking': isCashChecking,
      'is_maintenance': isMaintenance,
      'is_active': isActive,
    };

    try {
      final row = await _supabase
          .from(DbTables.siteMaster)
          .update(payload)
          .eq('id', id)
          .select()
          .single();
      final updated = SiteMasterEntry.fromJson(Map<String, dynamic>.from(row));
      if (updated.isActive && updated.isSchedule) {
        await _syncScheduleSiteBestEffort(updated.scheduleName);
      }
      return updated;
    } catch (e) {
      final lower = e.toString().toLowerCase();
      if (lower.contains('duplicate') || lower.contains('23505')) {
        throw Exception(
          'Another site already uses name "$cleanName" or code "$resolvedCode".',
        );
      }
      throw Exception('Failed to update site: $e');
    }
  }

  /// Soft-deactivates a site so historical cash verification & complaint records remain intact.
  Future<void> deleteSite(String id) async {
    try {
      await _supabase
          .from(DbTables.siteMaster)
          .update({'is_active': false})
          .eq('id', id);
    } catch (e) {
      throw Exception('Failed to remove site: $e');
    }
  }

  Future<void> _syncScheduleSiteBestEffort(String scheduleName) async {
    final upper = scheduleName.trim().toUpperCase();
    if (upper.isEmpty) return;
    try {
      await _supabase
          .from(DbTables.scheduleSites)
          .upsert({'name': upper, 'is_active': true}, onConflict: 'name');
    } catch (_) {
      // Non-fatal: ScheduleProvider reads directly from site_master first.
    }
  }
}
