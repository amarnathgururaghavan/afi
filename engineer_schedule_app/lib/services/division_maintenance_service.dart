import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/division_tracker_models.dart';

class TrackerFetchResult {
  final TrackerSnapshot? snapshot;
  final bool needsSetup;
  final String? setupMessage;
  final String? spreadsheetUrl;

  const TrackerFetchResult._({
    this.snapshot,
    this.needsSetup = false,
    this.setupMessage,
    this.spreadsheetUrl,
  });

  factory TrackerFetchResult.connected(TrackerSnapshot snapshot) {
    return TrackerFetchResult._(snapshot: snapshot);
  }

  factory TrackerFetchResult.needsSetup({
    String? setupMessage,
    String? spreadsheetUrl,
  }) {
    return TrackerFetchResult._(
      needsSetup: true,
      setupMessage: setupMessage,
      spreadsheetUrl: spreadsheetUrl,
    );
  }
}

/// Service bridging "My Division" in the Flutter app to the live
/// "Thenpandian Group - Maintenance Complaint Tracker" Google Sheet via
/// the `maintenance-gsheet` Supabase Edge Function.
class DivisionMaintenanceService {
  static const String edgeFunctionName = 'maintenance-gsheet';
  static const String defaultSpreadsheetId =
      '1BmqLjvGAGvNZz5BmorwIE_J_WUcpQ_SXU9h-K7oFZww';
  static const String defaultSpreadsheetUrl =
      'https://docs.google.com/spreadsheets/d/$defaultSpreadsheetId/edit';

  final SupabaseClient? _client;

  DivisionMaintenanceService({SupabaseClient? client}) : _client = client;

  SupabaseClient get _supabase => _client ?? Supabase.instance.client;

  Future<Map<String, dynamic>> _invoke(
    String action, {
    Map<String, dynamic>? payload,
  }) async {
    try {
      final response = await _supabase.functions.invoke(
        edgeFunctionName,
        body: {
          'action': action,
          if (payload != null) 'payload': payload,
        },
      );

      final raw = response.data;
      if (raw is Map<String, dynamic>) {
        return raw;
      }
      if (raw is Map) {
        return Map<String, dynamic>.from(raw);
      }
      throw Exception('Unexpected response format from Google Sheet proxy.');
    } on FunctionException catch (e) {
      final details = e.details;
      if (details is Map && details['error'] != null) {
        throw Exception(details['error'].toString());
      }
      throw Exception(e.reasonPhrase ?? 'Failed to reach Google Sheet service');
    } catch (e) {
      rethrow;
    }
  }

  Future<TrackerFetchResult> fetchDashboard() async {
    final map = await _invoke('dashboard');
    if (map['ok'] == true && map['data'] is Map) {
      final snapshot = TrackerSnapshot.fromJson(
        Map<String, dynamic>.from(map['data'] as Map),
      );
      return TrackerFetchResult.connected(snapshot);
    }

    if (map['needsSetup'] == true) {
      return TrackerFetchResult.needsSetup(
        setupMessage: map['error']?.toString(),
        spreadsheetUrl:
            map['spreadsheetUrl']?.toString() ?? defaultSpreadsheetUrl,
      );
    }

    throw Exception(
      map['error']?.toString() ?? 'Failed to load Maintenance Google Sheet.',
    );
  }

  Future<void> saveWebAppUrl(String webappUrl) async {
    final map = await _invoke(
      'setConfig',
      payload: {'webappUrl': webappUrl.trim()},
    );
    if (map['ok'] != true) {
      throw Exception(
        map['error']?.toString() ?? 'Could not connect Google Apps Script URL.',
      );
    }
  }

  Future<({TrackerComplaint complaint, String nextId})> addComplaint(
    Map<String, dynamic> payload,
  ) async {
    final map = await _invoke('addComplaint', payload: payload);
    if (map['ok'] != true || map['data'] is! Map) {
      throw Exception(
        map['error']?.toString() ?? 'Failed to add complaint to Google Sheet.',
      );
    }
    final data = Map<String, dynamic>.from(map['data'] as Map);
    final complaint = TrackerComplaint.fromJson(
      Map<String, dynamic>.from(data['complaint'] as Map),
    );
    final nextId = (data['nextId']?.toString() ?? '').trim();
    return (
      complaint: complaint,
      nextId: nextId.isEmpty ? 'TPM-0001' : nextId,
    );
  }

  Future<TrackerComplaint> updateComplaint(
    Map<String, dynamic> payload,
  ) async {
    final map = await _invoke('updateComplaint', payload: payload);
    if (map['ok'] != true || map['data'] is! Map) {
      throw Exception(
        map['error']?.toString() ??
            'Failed to update complaint in Google Sheet.',
      );
    }
    final data = Map<String, dynamic>.from(map['data'] as Map);
    return TrackerComplaint.fromJson(
      Map<String, dynamic>.from(data['complaint'] as Map),
    );
  }

  Future<({String deletedId, String nextId})> deleteComplaint({
    required String id,
    int? row,
  }) async {
    final map = await _invoke(
      'deleteComplaint',
      payload: {'id': id, if (row != null) 'row': row},
    );
    if (map['ok'] != true || map['data'] is! Map) {
      throw Exception(
        map['error']?.toString() ??
            'Failed to delete complaint from Google Sheet.',
      );
    }
    final data = Map<String, dynamic>.from(map['data'] as Map);
    return (
      deletedId: (data['deletedId']?.toString() ?? id).trim(),
      nextId: (data['nextId']?.toString() ?? 'TPM-0001').trim(),
    );
  }
}
