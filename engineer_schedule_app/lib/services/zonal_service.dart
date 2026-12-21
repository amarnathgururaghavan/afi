import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/zonal_models.dart';

/// Service managing API calls to Supabase for the "My Zonal" module:
/// - Retail Outlet Sites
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

  String? _resolveUserId([String? userId]) {
    final clean = userId?.trim();
    if (clean != null && clean.isNotEmpty) return clean;
    try {
      return _client.auth.currentUser?.id;
    } catch (_) {
      return null;
    }
  }

  // ─── Sites ──────────────────────────────────────────────────────────────────

  Future<List<Site>> fetchSites({String? userId}) async {
    var query = _client
        .from(sitesTable)
        .select('*')
        .eq('is_active', true);
    final uid = _resolveUserId(userId);
    if (uid != null && uid.isNotEmpty) {
      query = query.eq('user_id', uid);
    }
    final response = await query.order('id', ascending: true);
    return (response as List)
        .map((row) => Site.fromMap(Map<String, dynamic>.from(row)))
        .toList();
  }

  Future<Site> addSite({
    required String id,
    required String name,
    String state = 'Tamil Nadu',
    String zone = 'TN-V',
    String? userId,
  }) async {
    final cleanId = id.trim().toUpperCase();
    final cleanName = name.trim();
    final uid = _resolveUserId(userId);
    if (cleanId.isEmpty || cleanName.isEmpty) {
      throw Exception('Site code and site name are required');
    }
    try {
      final response = await _client
          .from(sitesTable)
          .insert({
            if (uid != null && uid.isNotEmpty) 'user_id': uid,
            'id': cleanId,
            'name': cleanName,
            'state': state.trim().isEmpty ? 'Tamil Nadu' : state.trim(),
            'zone': zone.trim().isEmpty ? 'TN-V' : zone.trim(),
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

  /// Ensures the selected Site Master outlet exists in `public.sites` for [userId]
  /// so `cash_verifications_user_site_fkey` always passes.
  Future<void> ensureUserSiteExists(Site site, {String? userId}) async {
    final uid = _resolveUserId(userId);
    final cleanId = site.id.trim().toUpperCase();
    final cleanName = site.name.trim();
    if (uid == null || uid.isEmpty || cleanId.isEmpty || cleanName.isEmpty) {
      return;
    }
    await _client.from(sitesTable).upsert(
      {
        'user_id': uid,
        'id': cleanId,
        'name': cleanName,
        'state': site.state.trim().isEmpty ? 'Tamil Nadu' : site.state.trim(),
        'zone': site.zone.trim().isEmpty ? 'TN-V' : site.zone.trim(),
        'is_active': true,
      },
      onConflict: 'user_id,id',
    );
  }

  Future<void> deleteSite(String id, {String? userId}) async {
    final uid = _resolveUserId(userId);
    try {
      var query = _client
          .from(sitesTable)
          .delete()
          .eq('id', id.trim().toUpperCase());
      if (uid != null && uid.isNotEmpty) {
        query = query.eq('user_id', uid);
      }
      await query;
    } catch (e) {
      throw Exception('Failed to delete ${siteLabel.toLowerCase()} site: $e');
    }
  }

  // ─── Maintenance Complaints ─────────────────────────────────────────────────

  /// Fetches the current user's complaints with optional filters for site, priority, and status.
  Future<List<MaintenanceComplaint>> fetchComplaints({
    String? siteId,
    String? priority,
    String? status,
    String? userId,
  }) async {
    var query = _client.from(complaintsTable).select('*');
    final uid = _resolveUserId(userId);
    if (uid != null && uid.isNotEmpty) {
      query = query.eq('user_id', uid);
    }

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
    String status, {
    String? userId,
  }) async {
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

    final uid = _resolveUserId(userId);
    var query = _client.from(complaintsTable).update(updateData).eq('id', id);
    if (uid != null && uid.isNotEmpty) {
      query = query.eq('user_id', uid);
    }
    final response = await query.select().single();

    return MaintenanceComplaint.fromMap(Map<String, dynamic>.from(response));
  }

  /// Updates an entire complaint with edited fields.
  Future<MaintenanceComplaint> updateComplaint(
    String id,
    Map<String, dynamic> data, {
    String? userId,
  }) async {
    final updateData = Map<String, dynamic>.from(data);
    updateData.remove('user_id');
    updateData['updated_at'] = DateTime.now().toIso8601String();
    if (updateData['status'] == 'Completed') {
      updateData['completed_date'] =
          DateTime.now().toIso8601String().split('T').first;
    }

    final uid = _resolveUserId(userId);
    var query = _client.from(complaintsTable).update(updateData).eq('id', id);
    if (uid != null && uid.isNotEmpty) {
      query = query.eq('user_id', uid);
    }
    final response = await query.select().single();

    return MaintenanceComplaint.fromMap(Map<String, dynamic>.from(response));
  }

  /// Inserts a new maintenance complaint record owned by the current user.
  Future<MaintenanceComplaint> insertComplaint(
    Map<String, dynamic> complaintData, {
    String? userId,
  }) async {
    final Map<String, dynamic> data = Map<String, dynamic>.from(complaintData);
    final uid = _resolveUserId(userId ?? data['user_id']?.toString());
    if (uid != null && uid.isNotEmpty) {
      data['user_id'] = uid;
    }
    if (!data.containsKey('id') || data['id'] == null || data['id'].toString().isEmpty) {
      final site = data['site_id'] ?? 'GEN';
      final stamp = DateTime.now().microsecondsSinceEpoch;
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
  Future<void> deleteComplaint(String id, {String? userId}) async {
    final uid = _resolveUserId(userId);
    var query = _client.from(complaintsTable).delete().eq('id', id);
    if (uid != null && uid.isNotEmpty) {
      query = query.eq('user_id', uid);
    }
    await query;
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
    List<Map<String, dynamic>> nozzlesArray, {
    String? userId,
  }) async {
    final uid = _resolveUserId(userId ?? headerData['user_id']?.toString());
    final headerPayload = Map<String, dynamic>.from(headerData);
    if (uid != null && uid.isNotEmpty) {
      headerPayload['user_id'] = uid;
    }

    // 1. Insert header record and retrieve ID
    final headerResponse = await _client
        .from('cash_verifications')
        .insert(headerPayload)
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
      if (uid != null && uid.isNotEmpty) {
        row['user_id'] = uid;
      }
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

  /// Fetches verification history joined with nozzle details for the current user.
  Future<List<CashVerification>> fetchVerificationHistory({
    String? siteId,
    String? userId,
  }) async {
    var query = _client.from('cash_verifications').select(
      '*, cash_verification_nozzles(*)',
    );
    final uid = _resolveUserId(userId);
    if (uid != null && uid.isNotEmpty) {
      query = query.eq('user_id', uid);
    }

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
  Future<void> deleteVerification(String id, {String? userId}) async {
    final uid = _resolveUserId(userId);
    var query = _client.from('cash_verifications').delete().eq('id', id);
    if (uid != null && uid.isNotEmpty) {
      query = query.eq('user_id', uid);
    }
    await query;
  }
}
