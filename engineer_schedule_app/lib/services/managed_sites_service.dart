import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/managed_site_model.dart';
import '../utils/constants.dart';

/// Service managing unified sites in `public.managed_sites`, which atomically
/// syncs target flags to `schedule_sites`, `sites` (Zonal), and `division_sites` (Division).
class ManagedSitesService {
  final SupabaseClient _client;

  ManagedSitesService({SupabaseClient? client})
      : _client = client ?? Supabase.instance.client;

  Future<List<ManagedSite>> fetchSites() async {
    final response = await _client
        .from(DbTables.managedSites)
        .select('*')
        .order('name', ascending: true);
    return (response as List)
        .map((row) => ManagedSite.fromJson(Map<String, dynamic>.from(row)))
        .toList();
  }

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
    final cleanSchedule = (scheduleName != null && scheduleName.trim().isNotEmpty
            ? scheduleName
            : cleanName)
        .trim()
        .toUpperCase();

    if (cleanCode.isEmpty || cleanName.isEmpty) {
      throw Exception('Site code and site name are required');
    }

    try {
      final response = await _client
          .from(DbTables.managedSites)
          .insert({
            'site_code': cleanCode,
            'name': cleanName,
            'schedule_name': cleanSchedule,
            'zone': zone.trim().isEmpty ? 'TN-V' : zone.trim(),
            'state': state.trim().isEmpty ? 'Tamil Nadu' : state.trim(),
            'is_schedule': isSchedule,
            'is_zonal': isZonal,
            'is_division': isDivision,
          })
          .select()
          .single();
      return ManagedSite.fromJson(Map<String, dynamic>.from(response));
    } catch (e) {
      final lower = e.toString().toLowerCase();
      if (lower.contains('duplicate') || lower.contains('23505')) {
        throw Exception('Site "$cleanName" ($cleanCode) already exists');
      }
      throw Exception('Failed to add site: $e');
    }
  }

  Future<ManagedSite> updateSite({
    required String id,
    String? name,
    String? zone,
    String? state,
    bool? isSchedule,
    bool? isZonal,
    bool? isDivision,
  }) async {
    final payload = <String, dynamic>{
      if (name != null) 'name': name.trim(),
      if (zone != null) 'zone': zone.trim().isEmpty ? 'TN-V' : zone.trim(),
      if (state != null)
        'state': state.trim().isEmpty ? 'Tamil Nadu' : state.trim(),
      if (isSchedule != null) 'is_schedule': isSchedule,
      if (isZonal != null) 'is_zonal': isZonal,
      if (isDivision != null) 'is_division': isDivision,
    };

    try {
      final response = await _client
          .from(DbTables.managedSites)
          .update(payload)
          .eq('id', id)
          .select()
          .single();
      return ManagedSite.fromJson(Map<String, dynamic>.from(response));
    } catch (e) {
      throw Exception('Failed to update site: $e');
    }
  }

  Future<void> deleteSite(String id) async {
    try {
      await _client.from(DbTables.managedSites).delete().eq('id', id);
    } catch (e) {
      throw Exception('Failed to delete site: $e');
    }
  }
}
