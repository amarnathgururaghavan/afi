import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/profile_model.dart';
import '../models/schedule_model.dart';
import '../models/user_permissions_model.dart';
import '../utils/constants.dart';
import 'schedule_repository.dart';

class SupabaseService implements ScheduleRepository {
  final SupabaseClient _client;

  SupabaseService({SupabaseClient? client})
      : _client = client ?? Supabase.instance.client;

  // ---------------------------------------------------------------------------
  // AUTH
  // ---------------------------------------------------------------------------

  Future<AuthResponse> signIn(String email, String password) async {
    try {
      final response = await _client.auth.signInWithPassword(
        email: email,
        password: password,
      );
      return response;
    } catch (e) {
      throw Exception('Sign-in failed: $e');
    }
  }

  Future<void> signOut() async {
    try {
      await _client.auth.signOut();
    } catch (e) {
      throw Exception('Sign-out failed: $e');
    }
  }

  User? get currentUser => _client.auth.currentUser;

  Stream<AuthState> get authStateChanges => _client.auth.onAuthStateChange;

  // ---------------------------------------------------------------------------
  // PROFILES
  // ---------------------------------------------------------------------------

  Future<ProfileModel> getProfile(String userId) async {
    try {
      final data = await _client
          .from(DbTables.profiles)
          .select()
          .eq('id', userId)
          .single();
      return ProfileModel.fromJson(data);
    } catch (e) {
      throw Exception('Failed to fetch profile: $e');
    }
  }

  Future<List<ProfileModel>> getAllProfiles() async {
    try {
      final data = await _client
          .from(DbTables.profiles)
          .select()
          .order('full_name', ascending: true);
      return (data as List).map((json) => ProfileModel.fromJson(json)).toList();
    } catch (e) {
      throw Exception('Failed to fetch profiles: $e');
    }
  }

  Future<ProfileModel> adminCreateUser({
    required String email,
    required String password,
    required String fullName,
    String role = 'user',
    UserPermissions? permissions,
  }) async {
    try {
      final params = <String, dynamic>{
        'new_email': email,
        'new_password': password,
        'new_full_name': fullName,
        'new_role': role,
        if (permissions != null) 'new_permissions': permissions.toJson(),
      };
      final res = await _client.rpc('admin_create_user', params: params);
      return ProfileModel.fromJson(Map<String, dynamic>.from(res as Map));
    } catch (e) {
      throw Exception('Failed to create user: $e');
    }
  }

  Future<ProfileModel> updateUserPermissions({
    required String userId,
    required UserPermissions permissions,
  }) async {
    try {
      final data = await _client
          .from(DbTables.profiles)
          .update({'permissions': permissions.toJson()})
          .eq('id', userId)
          .select()
          .single();
      return ProfileModel.fromJson(Map<String, dynamic>.from(data));
    } catch (e) {
      throw Exception('Failed to update user permissions: $e');
    }
  }

  Future<ProfileModel> updateUserAllowedDivisions({
    required String userId,
    required List<String> allowedDivisions,
  }) async {
    try {
      final normalized = ProfileModel.normalizeDivisions(allowedDivisions);
      final data = await _client
          .from(DbTables.profiles)
          .update({'allowed_divisions': normalized})
          .eq('id', userId)
          .select()
          .single();
      return ProfileModel.fromJson(Map<String, dynamic>.from(data));
    } catch (e) {
      throw Exception('Failed to update allowed divisions: $e');
    }
  }

  Future<ProfileModel> updateUserAllowedDivisionSites({
    required String userId,
    required List<String> allowedDivisionSites,
  }) async {
    try {
      final normalized = ProfileModel.normalizeSites(allowedDivisionSites);
      final data = await _client
          .from(DbTables.profiles)
          .update({'allowed_division_sites': normalized})
          .eq('id', userId)
          .select()
          .single();
      return ProfileModel.fromJson(Map<String, dynamic>.from(data));
    } catch (e) {
      throw Exception('Failed to update assigned division sites: $e');
    }
  }

  Future<ProfileModel> updateUserPreferences({
    required String userId,
    String? preferredTheme,
    String? defaultOpeningTab,
  }) async {
    try {
      final payload = <String, dynamic>{
        if (preferredTheme != null) 'preferred_theme': preferredTheme,
        if (defaultOpeningTab != null) 'default_opening_tab': defaultOpeningTab,
      };
      final data = await _client
          .from(DbTables.profiles)
          .update(payload)
          .eq('id', userId)
          .select()
          .single();
      return ProfileModel.fromJson(Map<String, dynamic>.from(data));
    } catch (e) {
      throw Exception('Failed to update preferences: $e');
    }
  }

  Future<void> adminDeleteUser(String userId) async {
    try {
      await _client.rpc('admin_delete_user', params: {
        'target_user_id': userId,
      });
    } catch (e) {
      throw Exception('Failed to delete user: $e');
    }
  }

  Future<void> adminResetUserPassword({
    required String userId,
    required String newPassword,
  }) async {
    try {
      await _client.rpc('admin_reset_user_password', params: {
        'target_user_id': userId,
        'new_password': newPassword,
      });
    } catch (e) {
      throw Exception('Failed to reset password: $e');
    }
  }

  // ---------------------------------------------------------------------------
  // SCHEDULES – READ
  // ---------------------------------------------------------------------------

  @override
  Future<List<ScheduleModel>> getSchedulesForUser(String userId) async {
    try {
      final data = await _client
          .from(DbTables.schedules)
          .select()
          .eq('user_id', userId)
          .order('schedule_date', ascending: true);
      return (data as List)
          .map((json) => ScheduleModel.fromJson(json))
          .toList();
    } catch (e) {
      throw Exception('Failed to fetch user schedules: $e');
    }
  }

  @override
  Future<List<ScheduleModel>> getAllSchedules() async {
    try {
      final data = await _client
          .from(DbTables.schedules)
          .select()
          .order('schedule_date', ascending: true);
      return (data as List)
          .map((json) => ScheduleModel.fromJson(json))
          .toList();
    } catch (e) {
      throw Exception('Failed to fetch all schedules: $e');
    }
  }

  @override
  Future<List<ScheduleModel>> getSchedulesByDateRange(
    DateTime start,
    DateTime end, {
    String? userId,
  }) async {
    try {
      final String startStr =
          '${start.year}-${start.month.toString().padLeft(2, '0')}-${start.day.toString().padLeft(2, '0')}';
      final String endStr =
          '${end.year}-${end.month.toString().padLeft(2, '0')}-${end.day.toString().padLeft(2, '0')}';

      var query = _client
          .from(DbTables.schedules)
          .select()
          .gte('schedule_date', startStr)
          .lte('schedule_date', endStr);

      if (userId != null) {
        query = query.eq('user_id', userId);
      }

      final data = await query.order('schedule_date', ascending: true);
      return (data as List)
          .map((json) => ScheduleModel.fromJson(json))
          .toList();
    } catch (e) {
      throw Exception('Failed to fetch schedules by date range: $e');
    }
  }

  @override
  Future<List<ScheduleModel>> getSchedulesByEngineerName(String name) async {
    try {
      final data = await _client
          .from(DbTables.schedules)
          .select()
          .ilike('engineer_name', '%$name%')
          .order('schedule_date', ascending: true);
      return (data as List)
          .map((json) => ScheduleModel.fromJson(json))
          .toList();
    } catch (e) {
      throw Exception('Failed to fetch schedules by engineer name: $e');
    }
  }

  @override
  Future<List<ScheduleModel>> getSchedulesBySite(String siteName) async {
    try {
      final data = await _client
          .from(DbTables.schedules)
          .select()
          .ilike('site_name', '%$siteName%')
          .order('schedule_date', ascending: true);
      return (data as List)
          .map((json) => ScheduleModel.fromJson(json))
          .toList();
    } catch (e) {
      throw Exception('Failed to fetch schedules by site: $e');
    }
  }

  // ---------------------------------------------------------------------------
  // SCHEDULES – CREATE / UPDATE / DELETE
  // ---------------------------------------------------------------------------

  @override
  Future<ScheduleModel> createSchedule(ScheduleModel schedule) async {
    try {
      final data = await _client
          .from(DbTables.schedules)
          .insert(schedule.toInsertJson())
          .select()
          .single();
      return ScheduleModel.fromJson(data);
    } catch (e) {
      throw Exception('Failed to create schedule: $e');
    }
  }

  @override
  Future<ScheduleModel> updateSchedule(ScheduleModel schedule) async {
    try {
      final data = await _client
          .from(DbTables.schedules)
          .update(schedule.toUpdateJson())
          .eq('id', schedule.id)
          .select()
          .single();
      return ScheduleModel.fromJson(data);
    } catch (e) {
      throw Exception('Failed to update schedule: $e');
    }
  }

  @override
  Future<void> deleteSchedule(String scheduleId) async {
    try {
      await _client
          .from(DbTables.schedules)
          .delete()
          .eq('id', scheduleId);
    } catch (e) {
      throw Exception('Failed to delete schedule: $e');
    }
  }

  // ---------------------------------------------------------------------------
  // SCHEDULE SITES – READ / CREATE / DELETE
  // ---------------------------------------------------------------------------

  Future<List<String>> getScheduleSites() async {
    try {
      final data = await _client
          .from(DbTables.scheduleSites)
          .select('name')
          .eq('is_active', true)
          .order('id', ascending: true);
      return (data as List)
          .map((row) => (row['name'] as String).trim().toUpperCase())
          .where((name) => name.isNotEmpty)
          .toList();
    } catch (e) {
      throw Exception('Failed to fetch schedule sites: $e');
    }
  }

  Future<String> addScheduleSite(String siteName) async {
    final normalized = siteName.trim().toUpperCase();
    if (normalized.isEmpty) {
      throw Exception('Site name cannot be empty');
    }
    try {
      final data = await _client
          .from(DbTables.scheduleSites)
          .insert({'name': normalized})
          .select('name')
          .single();
      return (data['name'] as String).trim().toUpperCase();
    } catch (e) {
      if (e.toString().toLowerCase().contains('duplicate') ||
          e.toString().contains('23505')) {
        throw Exception('Schedule site "$normalized" already exists');
      }
      throw Exception('Failed to add schedule site: $e');
    }
  }

  Future<void> deleteScheduleSite(String siteName) async {
    try {
      await _client
          .from(DbTables.scheduleSites)
          .delete()
          .eq('name', siteName.trim().toUpperCase());
    } catch (e) {
      throw Exception('Failed to delete schedule site: $e');
    }
  }
}
