import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

// Public client configuration for the separate eeprom-tool Supabase project
// (publishable key only — never a secret or service_role key).
const String kEepromSupabaseUrl = 'https://rkbxzklsijatukjyeznc.supabase.co';
const String kEepromPublishableKey =
    'sb_publishable_14M_cwyAphosGsi3iL1fPw_N-Ee7mVd';

class EepromDevice {
  final String id;
  final String deviceKey;
  final String name;
  final bool chip50Present;
  final bool chip51Present;
  final int? wifiRssi;
  final String? localIp;
  final String? firmwareVersion;
  final int? freeHeap;
  final bool online;
  final int? lastSeenAgoMs;

  const EepromDevice({
    required this.id,
    required this.deviceKey,
    required this.name,
    required this.chip50Present,
    required this.chip51Present,
    this.wifiRssi,
    this.localIp,
    this.firmwareVersion,
    this.freeHeap,
    required this.online,
    this.lastSeenAgoMs,
  });

  factory EepromDevice.fromJson(Map<String, dynamic> json) {
    return EepromDevice(
      id: (json['id'] ?? '').toString(),
      deviceKey: (json['device_key'] ?? '').toString(),
      name: (json['name'] ?? '').toString(),
      chip50Present: json['chip_50_present'] == true,
      chip51Present: json['chip_51_present'] == true,
      wifiRssi:
          json['wifi_rssi'] is num ? (json['wifi_rssi'] as num).toInt() : null,
      localIp: json['local_ip']?.toString(),
      firmwareVersion: json['firmware_version']?.toString(),
      freeHeap:
          json['free_heap'] is num ? (json['free_heap'] as num).toInt() : null,
      online: json['online'] == true,
      lastSeenAgoMs: json['last_seen_ago_ms'] is num
          ? (json['last_seen_ago_ms'] as num).toInt()
          : null,
    );
  }
}

class EepromJob {
  final String id;
  final String deviceId;
  final String op;
  final int chipAddr;
  final String status;
  final String? label;
  final int progressBytes;
  final String? resultCrc32;
  final String? dumpId;
  final String? errorMessage;

  const EepromJob({
    required this.id,
    required this.deviceId,
    required this.op,
    required this.chipAddr,
    required this.status,
    this.label,
    required this.progressBytes,
    this.resultCrc32,
    this.dumpId,
    this.errorMessage,
  });

  bool get isActive => status == 'pending' || status == 'in_progress';
  bool get isTerminal =>
      status == 'completed' || status == 'failed' || status == 'cancelled';

  factory EepromJob.fromJson(Map<String, dynamic> json) {
    return EepromJob(
      id: (json['id'] ?? '').toString(),
      deviceId: (json['device_id'] ?? '').toString(),
      op: (json['op'] ?? '').toString(),
      chipAddr:
          json['chip_addr'] is num ? (json['chip_addr'] as num).toInt() : 80,
      status: (json['status'] ?? '').toString(),
      label: json['label']?.toString(),
      progressBytes: json['progress_bytes'] is num
          ? (json['progress_bytes'] as num).toInt()
          : 0,
      resultCrc32: json['result_crc32']?.toString(),
      dumpId: json['dump_id']?.toString(),
      errorMessage: json['error_message']?.toString(),
    );
  }
}

class EepromDump {
  final String id;
  final String deviceId;
  final int chipAddr;
  final String direction;
  final String label;
  final int byteLength;
  final String crc32;
  final DateTime? createdAt;

  const EepromDump({
    required this.id,
    required this.deviceId,
    required this.chipAddr,
    required this.direction,
    required this.label,
    required this.byteLength,
    required this.crc32,
    this.createdAt,
  });

  factory EepromDump.fromJson(Map<String, dynamic> json) {
    return EepromDump(
      id: (json['id'] ?? '').toString(),
      deviceId: (json['device_id'] ?? '').toString(),
      chipAddr:
          json['chip_addr'] is num ? (json['chip_addr'] as num).toInt() : 80,
      direction: (json['direction'] ?? '').toString(),
      label: (json['label'] ?? 'eeprom').toString(),
      byteLength: json['byte_length'] is num
          ? (json['byte_length'] as num).toInt()
          : 32768,
      crc32: (json['crc32'] ?? '').toString(),
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'].toString())?.toLocal()
          : null,
    );
  }
}

class EepromStatusSnapshot {
  final List<EepromDevice> devices;
  final List<EepromJob> jobs;
  final List<EepromDump> dumps;

  const EepromStatusSnapshot({
    required this.devices,
    required this.jobs,
    required this.dumps,
  });
}

class EepromApiException implements Exception {
  final String message;
  final int? statusCode;

  const EepromApiException(this.message, {this.statusCode});

  @override
  String toString() => message;
}

class _EepromSession {
  final String accessToken;
  final String refreshToken;
  final int expiresAt;
  final String email;

  const _EepromSession({
    required this.accessToken,
    required this.refreshToken,
    required this.expiresAt,
    required this.email,
  });

  Map<String, dynamic> toJson() => {
        'access_token': accessToken,
        'refresh_token': refreshToken,
        'expires_at': expiresAt,
        'email': email,
      };

  static _EepromSession? fromJson(dynamic raw) {
    if (raw is! Map) return null;
    final access = raw['access_token']?.toString() ?? '';
    final refresh = raw['refresh_token']?.toString() ?? '';
    if (access.isEmpty || refresh.isEmpty) return null;
    final expiresAt = raw['expires_at'] is num
        ? (raw['expires_at'] as num).toInt()
        : 0;
    final email = raw['email']?.toString() ?? '';
    return _EepromSession(
      accessToken: access,
      refreshToken: refresh,
      expiresAt: expiresAt,
      email: email,
    );
  }
}

/// Talks directly to the `eeprom-tool` Supabase project (`eeprom-api`) using
/// a dedicated `eeprom-tool` user session stored locally in SharedPreferences.
/// Zero bridge secrets required; access in `@F!` stays gated to Project 01 admins.
class EepromService {
  static const String _baseUrl = '$kEepromSupabaseUrl/functions/v1/eeprom-api';
  static const String _prefsKey = 'eeprom_tool_direct_session_v1';

  _EepromSession? _session;

  bool get isSignedIn => _session != null && _session!.accessToken.isNotEmpty;

  String get signedInEmail => _session?.email ?? '';

  Future<bool> restoreSession() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_prefsKey);
      if (raw == null || raw.isEmpty) {
        _session = null;
        return false;
      }
      _session = _EepromSession.fromJson(jsonDecode(raw));
      return isSignedIn;
    } catch (_) {
      _session = null;
      return false;
    }
  }

  Future<void> _saveSession(_EepromSession next) async {
    _session = next;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefsKey, jsonEncode(next.toJson()));
  }

  Future<void> signOut() async {
    _session = null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_prefsKey);
  }

  Future<void> signIn(String email, String password) async {
    final resp = await http.post(
      Uri.parse('$kEepromSupabaseUrl/auth/v1/token?grant_type=password'),
      headers: {
        'apikey': kEepromPublishableKey,
        'Content-Type': 'application/json',
      },
      body: jsonEncode({
        'email': email.trim(),
        'password': password,
      }),
    );

    Map<String, dynamic> data = const {};
    try {
      final decoded = jsonDecode(utf8.decode(resp.bodyBytes));
      if (decoded is Map<String, dynamic>) data = decoded;
    } catch (_) {
      // fall through
    }

    if (resp.statusCode < 200 || resp.statusCode >= 300) {
      final msg = data['msg'] ??
          data['error_description'] ??
          data['error'] ??
          'Sign-in failed (HTTP ${resp.statusCode})';
      throw EepromApiException(msg.toString(), statusCode: resp.statusCode);
    }

    final access = data['access_token']?.toString() ?? '';
    final refresh = data['refresh_token']?.toString() ?? '';
    if (access.isEmpty || refresh.isEmpty) {
      throw const EepromApiException('Sign-in succeeded without a session token.');
    }
    final userMap = data['user'];
    final resolvedEmail = (userMap is Map ? userMap['email']?.toString() : null) ??
        email.trim();
    final expiresAt = data['expires_at'] is num
        ? (data['expires_at'] as num).toInt()
        : (DateTime.now().millisecondsSinceEpoch ~/ 1000) +
            (data['expires_in'] is num ? (data['expires_in'] as num).toInt() : 3600);

    await _saveSession(_EepromSession(
      accessToken: access,
      refreshToken: refresh,
      expiresAt: expiresAt,
      email: resolvedEmail,
    ));
  }

  Future<bool> _refreshIfNeeded({bool force = false}) async {
    final current = _session;
    if (current == null) return false;
    final nowSec = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    if (!force && current.expiresAt > 0 && nowSec < current.expiresAt - 60) {
      return true;
    }

    final resp = await http.post(
      Uri.parse('$kEepromSupabaseUrl/auth/v1/token?grant_type=refresh_token'),
      headers: {
        'apikey': kEepromPublishableKey,
        'Content-Type': 'application/json',
      },
      body: jsonEncode({'refresh_token': current.refreshToken}),
    );
    if (resp.statusCode < 200 || resp.statusCode >= 300) {
      await signOut();
      return false;
    }

    final data = jsonDecode(utf8.decode(resp.bodyBytes)) as Map<String, dynamic>;
    final access = data['access_token']?.toString() ?? '';
    if (access.isEmpty) {
      await signOut();
      return false;
    }
    final refresh = data['refresh_token']?.toString() ?? current.refreshToken;
    final expiresAt = data['expires_at'] is num
        ? (data['expires_at'] as num).toInt()
        : nowSec +
            (data['expires_in'] is num ? (data['expires_in'] as num).toInt() : 3600);
    await _saveSession(_EepromSession(
      accessToken: access,
      refreshToken: refresh,
      expiresAt: expiresAt,
      email: current.email,
    ));
    return true;
  }

  Future<http.Response> _send(
    String method,
    String path, {
    Map<String, String>? extraHeaders,
    Object? body,
    bool retried = false,
  }) async {
    if (!await _refreshIfNeeded()) {
      throw const EepromApiException(
        'Please sign in to your eeprom-tool account.',
        statusCode: 401,
      );
    }

    final headers = <String, String>{
      'apikey': kEepromPublishableKey,
      'Authorization': 'Bearer ${_session!.accessToken}',
      ...?extraHeaders,
    };
    final uri = Uri.parse('$_baseUrl$path');

    final http.Response resp;
    switch (method) {
      case 'GET':
        resp = await http.get(uri, headers: headers);
        break;
      case 'POST':
        resp = await http.post(uri, headers: headers, body: body);
        break;
      case 'DELETE':
        resp = await http.delete(uri, headers: headers);
        break;
      default:
        throw ArgumentError('Unsupported HTTP method: $method');
    }

    if (resp.statusCode == 401 && !retried) {
      final refreshed = await _refreshIfNeeded(force: true);
      if (refreshed) {
        return _send(
          method,
          path,
          extraHeaders: extraHeaders,
          body: body,
          retried: true,
        );
      }
      throw const EepromApiException(
        'Session expired. Please sign in to eeprom-tool again.',
        statusCode: 401,
      );
    }

    return resp;
  }

  String _extractError(http.Response resp) {
    try {
      final decoded = jsonDecode(utf8.decode(resp.bodyBytes));
      if (decoded is Map && decoded['error'] != null) {
        return decoded['error'].toString();
      }
    } catch (_) {
      // fall through
    }
    return 'HTTP ${resp.statusCode}';
  }

  Future<EepromStatusSnapshot> fetchStatus() async {
    final resp = await _send('GET', '/status');
    if (resp.statusCode < 200 || resp.statusCode >= 300) {
      throw EepromApiException(_extractError(resp), statusCode: resp.statusCode);
    }
    final data = jsonDecode(utf8.decode(resp.bodyBytes)) as Map<String, dynamic>;
    final devices = (data['devices'] as List? ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(EepromDevice.fromJson)
        .toList();
    final jobs = (data['jobs'] as List? ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(EepromJob.fromJson)
        .toList();
    final dumps = (data['dumps'] as List? ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(EepromDump.fromJson)
        .toList();
    return EepromStatusSnapshot(devices: devices, jobs: jobs, dumps: dumps);
  }

  Future<({EepromDevice device, String deviceToken})> createDevice({
    required String deviceKey,
    required String name,
  }) async {
    final resp = await _send(
      'POST',
      '/devices',
      extraHeaders: {'Content-Type': 'application/json'},
      body: jsonEncode({'deviceKey': deviceKey, 'name': name}),
    );
    if (resp.statusCode < 200 || resp.statusCode >= 300) {
      throw EepromApiException(_extractError(resp), statusCode: resp.statusCode);
    }
    final data = jsonDecode(utf8.decode(resp.bodyBytes)) as Map<String, dynamic>;
    return (
      device: EepromDevice.fromJson(data['device'] as Map<String, dynamic>),
      deviceToken: (data['deviceToken'] ?? '').toString(),
    );
  }

  Future<({String deviceKey, String deviceToken})> rotateDeviceToken(
      String deviceId) async {
    final resp = await _send('POST', '/devices/$deviceId/rotate-token');
    if (resp.statusCode < 200 || resp.statusCode >= 300) {
      throw EepromApiException(_extractError(resp), statusCode: resp.statusCode);
    }
    final data = jsonDecode(utf8.decode(resp.bodyBytes)) as Map<String, dynamic>;
    return (
      deviceKey: (data['deviceKey'] ?? '').toString(),
      deviceToken: (data['deviceToken'] ?? '').toString(),
    );
  }

  Future<EepromJob> queueReadJob({
    required String deviceId,
    required int chipAddr,
    required String label,
  }) async {
    final resp = await _send(
      'POST',
      '/jobs/read',
      extraHeaders: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'deviceId': deviceId,
        'chip': chipAddr,
        'label': label,
      }),
    );
    if (resp.statusCode < 200 || resp.statusCode >= 300) {
      throw EepromApiException(_extractError(resp), statusCode: resp.statusCode);
    }
    return EepromJob.fromJson(
      jsonDecode(utf8.decode(resp.bodyBytes)) as Map<String, dynamic>,
    );
  }

  Future<EepromJob> queueWriteJob({
    required String deviceId,
    required int chipAddr,
    required String label,
    required String crc32,
    required Uint8List bytes,
  }) async {
    final resp = await _send(
      'POST',
      '/jobs/write',
      extraHeaders: {
        'Content-Type': 'application/octet-stream',
        'X-Device-Id': deviceId,
        'X-Chip': chipAddr.toString(),
        'X-Label': label,
        'X-CRC32': crc32,
      },
      body: bytes,
    );
    if (resp.statusCode < 200 || resp.statusCode >= 300) {
      throw EepromApiException(_extractError(resp), statusCode: resp.statusCode);
    }
    return EepromJob.fromJson(
      jsonDecode(utf8.decode(resp.bodyBytes)) as Map<String, dynamic>,
    );
  }

  Future<EepromJob> queueVerifyJob({
    required String deviceId,
    required String dumpId,
    required int chipAddr,
  }) async {
    final resp = await _send(
      'POST',
      '/jobs/verify',
      extraHeaders: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'deviceId': deviceId,
        'dumpId': dumpId,
        'chip': chipAddr,
      }),
    );
    if (resp.statusCode < 200 || resp.statusCode >= 300) {
      throw EepromApiException(_extractError(resp), statusCode: resp.statusCode);
    }
    return EepromJob.fromJson(
      jsonDecode(utf8.decode(resp.bodyBytes)) as Map<String, dynamic>,
    );
  }

  Future<EepromJob> queueProbeJob(String deviceId) async {
    final resp = await _send(
      'POST',
      '/jobs/probe',
      extraHeaders: {'Content-Type': 'application/json'},
      body: jsonEncode({'deviceId': deviceId}),
    );
    if (resp.statusCode < 200 || resp.statusCode >= 300) {
      throw EepromApiException(_extractError(resp), statusCode: resp.statusCode);
    }
    return EepromJob.fromJson(
      jsonDecode(utf8.decode(resp.bodyBytes)) as Map<String, dynamic>,
    );
  }

  Future<EepromJob> getJob(String jobId) async {
    final resp = await _send('GET', '/jobs/$jobId');
    if (resp.statusCode < 200 || resp.statusCode >= 300) {
      throw EepromApiException(_extractError(resp), statusCode: resp.statusCode);
    }
    return EepromJob.fromJson(
      jsonDecode(utf8.decode(resp.bodyBytes)) as Map<String, dynamic>,
    );
  }

  Future<void> cancelJob(String jobId) async {
    final resp = await _send('DELETE', '/jobs/$jobId');
    if (resp.statusCode != 204 &&
        (resp.statusCode < 200 || resp.statusCode >= 300)) {
      throw EepromApiException(_extractError(resp), statusCode: resp.statusCode);
    }
  }

  Future<Uint8List> downloadDumpBytes({
    required String dumpId,
    required String format,
    required String name,
  }) async {
    final resp = await _send(
      'GET',
      '/dumps/$dumpId?format=${Uri.encodeQueryComponent(format)}&name=${Uri.encodeQueryComponent(name)}',
    );
    if (resp.statusCode < 200 || resp.statusCode >= 300) {
      throw EepromApiException(_extractError(resp), statusCode: resp.statusCode);
    }
    return resp.bodyBytes;
  }

  Future<void> deleteDump(String dumpId) async {
    final resp = await _send('DELETE', '/dumps/$dumpId');
    if (resp.statusCode != 204 &&
        (resp.statusCode < 200 || resp.statusCode >= 300)) {
      throw EepromApiException(_extractError(resp), statusCode: resp.statusCode);
    }
  }
}
