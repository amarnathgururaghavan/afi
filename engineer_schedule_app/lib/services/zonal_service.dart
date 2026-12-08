import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/zonal_models.dart';

/// Service managing API calls to Supabase for "My Zonal" and "My Division" modules:
/// - Retail Outlet / Division Sites
/// - Maintenance Complaints
/// - 4-Nozzle Cash Verifications & Reconciliations
class ZonalService {
  final SupabaseClient _client;
  final String sitesTable;
  final String complaintsTable;
  final String realtimeChannelName;
  final String siteLabel;
  final String complaintIdPrefix;

  ZonalService({
    SupabaseClient? client,
    this.sitesTable = 'sites',
    this.complaintsTable = 'maintenance_complaints',
    this.realtimeChannelName = 'complaints-changes',
    this.siteLabel = 'Zonal',
    this.complaintIdPrefix = 'MNT',
  }) : _client = client ?? Supabase.instance.client;

  /// Creates a service instance scoped to "My Division" Supabase tables.
  factory ZonalService.division({SupabaseClient? client}) => ZonalService(
        client: client,
        sitesTable: 'division_sites',
        complaintsTable: 'division_maintenance_complaints',
        realtimeChannelName: 'division-complaints-changes',
        siteLabel: 'Division',
        complaintIdPrefix: 'DIVMNT',
      );

  // ─── Sites ──────────────────────────────────────────────────────────────────

  Future<List<Site>> fetchSites() async {
    final response = await _client
        .from(sitesTable)
        .select('*')
        .eq('is_active', true)
        .order('id', ascending: true);
    return (response as List)
        .map((row) => Site.fromMap(Map<String, dynamic>.from(row)))
        .toList();
  }

  Future<Site> addSite({
    required String id,
    required String name,
    String state = 'Tamil Nadu',
    String zone = 'TN-V',
  }) async {
    final cleanId = id.trim().toUpperCase();
    final cleanName = name.trim();
    if (cleanId.isEmpty || cleanName.isEmpty) {
      throw Exception('Site code and site name are required');
    }
    try {
      final response = await _client
          .from(sitesTable)
          .insert({
            'id': cleanId,
            'name': cleanName,
            'state': state.trim().isEmpty ? 'Tamil Nadu' : state.trim(),
            'zone': zone.trim().isEmpty
                ? (sitesTable == 'division_sites' ? 'Division' : 'TN-V')
                : zone.trim(),
          })
          .select()
          .single();
      return Site.fromMap(Map<String, dynamic>.from(response));
    } catch (e) {
      if (e.toString().toLowerCase().contains('duplicate') ||
          e.toString().contains('23505')) {
        throw Exception('$siteLabel site code "$cleanId" already exists');
      }
      throw Exception('Failed to add ${siteLabel.toLowerCase()} site: $e');
    }
  }

  Future<void> deleteSite(String id) async {
    try {
      await _client
          .from(sitesTable)
          .delete()
          .eq('id', id.trim().toUpperCase());
    } catch (e) {
      throw Exception('Failed to delete ${siteLabel.toLowerCase()} site: $e');
    }
  }

  // ─── Maintenance Complaints ─────────────────────────────────────────────────

  /// Fetches complaints with optional filters for site, priority, and status.
  Future<List<MaintenanceComplaint>> fetchComplaints({
    String? siteId,
    String? priority,
    String? status,
  }) async {
    var query = _client.from(complaintsTable).select('*');

    if (siteId != null && siteId.isNotEmpty && siteId != 'ALL') {
      query = query.eq('site_id', siteId);
    }
    if (priority != null && priority.isNotEmpty && priority != 'ALL') {
      query = query.eq('priority', priority);
    }
    if (status != null && status.isNotEmpty && status != 'ALL') {
      query = query.eq('status', status);
    }

    final response = await query
        .order('site_id', ascending: true)
        .order('s_no', ascending: true);

    return (response as List)
        .map((row) => MaintenanceComplaint.fromMap(Map<String, dynamic>.from(row)))
        .toList();
  }

  /// Updates complaint status. If status is 'Completed', automatically sets
  /// completed_date = CURRENT_DATE.
  Future<MaintenanceComplaint> updateComplaintStatus(
    String id,
    String status,
  ) async {
    final Map<String, dynamic> updateData = {
      'status': status,
      'updated_at': DateTime.now().toIso8601String(),
    };

    if (status == 'Completed') {
      updateData['completed_date'] =
          DateTime.now().toIso8601String().split('T').first;
    } else {
      updateData['completed_date'] = null;
    }

    final response = await _client
        .from(complaintsTable)
        .update(updateData)
        .eq('id', id)
        .select()
        .single();

    return MaintenanceComplaint.fromMap(Map<String, dynamic>.from(response));
  }

  /// Updates an entire complaint with edited fields.
  Future<MaintenanceComplaint> updateComplaint(
    String id,
    Map<String, dynamic> data,
  ) async {
    final updateData = Map<String, dynamic>.from(data);
    updateData['updated_at'] = DateTime.now().toIso8601String();
    if (updateData['status'] == 'Completed') {
      updateData['completed_date'] =
          DateTime.now().toIso8601String().split('T').first;
    }

    final response = await _client
        .from(complaintsTable)
        .update(updateData)
        .eq('id', id)
        .select()
        .single();

    return MaintenanceComplaint.fromMap(Map<String, dynamic>.from(response));
  }

  /// Inserts a new maintenance complaint record.
  Future<MaintenanceComplaint> insertComplaint(
    Map<String, dynamic> complaintData,
  ) async {
    final Map<String, dynamic> data = Map<String, dynamic>.from(complaintData);
    if (!data.containsKey('id') || data['id'] == null || data['id'].toString().isEmpty) {
      final site = data['site_id'] ?? 'GEN';
      final stamp = DateTime.now().millisecondsSinceEpoch.toString().substring(7);
      data['id'] = '$complaintIdPrefix-$site-$stamp';
    }

    final response = await _client
        .from(complaintsTable)
        .insert(data)
        .select()
        .single();

    return MaintenanceComplaint.fromMap(Map<String, dynamic>.from(response));
  }

  /// Deletes a maintenance complaint by ID.
  Future<void> deleteComplaint(String id) async {
    await _client.from(complaintsTable).delete().eq('id', id);
  }

  /// Subscribes to realtime Postgres changes for complaints.
  RealtimeChannel subscribeToComplaints(void Function() onUpdate) {
    final channel = _client.channel(realtimeChannelName);
    channel.onPostgresChanges(
      event: PostgresChangeEvent.all,
      schema: 'public',
      table: complaintsTable,
      callback: (payload) {
        onUpdate();
      },
    );
    channel.subscribe();
    return channel;
  }

  // ─── Cash Verification Functions ────────────────────────────────────────────

  /// Submits a full cash verification with header and 4 nozzle records.
  Future<CashVerification> submitCashVerification(
    Map<String, dynamic> headerData,
    List<Map<String, dynamic>> nozzlesArray,
  ) async {
    // 1. Insert header record and retrieve ID
    final headerResponse = await _client
        .from('cash_verifications')
        .insert(headerData)
        .select()
        .single();

    final verificationId = headerResponse['id']?.toString();
    if (verificationId == null) {
      throw Exception('Failed to obtain verification ID');
    }

    // 2. Prepare and insert nozzle records with linked verificationId
    final List<Map<String, dynamic>> nozzleRows = [];
    for (final nozzle in nozzlesArray) {
      final row = Map<String, dynamic>.from(nozzle);
      row['verification_id'] = verificationId;
      // generated column sale_amount is computed by postgres, omit if present
      row.remove('sale_amount');
      row.remove('id');
      nozzleRows.add(row);
    }

    final nozzlesResponse = await _client
        .from('cash_verification_nozzles')
        .insert(nozzleRows)
        .select();

    final nozzles = (nozzlesResponse as List)
        .map((n) => CashVerificationNozzle.fromMap(Map<String, dynamic>.from(n)))
        .toList();

    return CashVerification.fromMap(
      Map<String, dynamic>.from(headerResponse),
      nozzles,
    );
  }

  /// Fetches verification history joined with nozzle details.
  Future<List<CashVerification>> fetchVerificationHistory({
    String? siteId,
  }) async {
    var query = _client.from('cash_verifications').select(
      '*, cash_verification_nozzles(*)',
    );

    if (siteId != null && siteId.isNotEmpty && siteId != 'ALL') {
      query = query.eq('site_id', siteId);
    }

    final response = await query.order('created_at', ascending: false).limit(50);

    return (response as List).map((row) {
      final map = Map<String, dynamic>.from(row);
      final rawNozzles = map['cash_verification_nozzles'] as List? ?? [];
      final nozzles = rawNozzles
          .map((n) => CashVerificationNozzle.fromMap(Map<String, dynamic>.from(n)))
          .toList()
        ..sort((a, b) => a.nozzleName.compareTo(b.nozzleName));

      return CashVerification.fromMap(map, nozzles);
    }).toList();
  }

  /// Deletes a cash verification entry by ID (cascades to nozzle rows).
  Future<void> deleteVerification(String id) async {
    await _client.from('cash_verifications').delete().eq('id', id);
  }
}
