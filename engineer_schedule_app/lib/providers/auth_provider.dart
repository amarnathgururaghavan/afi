import 'package:flutter/material.dart';
import '../models/profile_model.dart';
import '../models/user_permissions_model.dart';
import '../services/supabase_service.dart';

class AuthProvider extends ChangeNotifier {
  final SupabaseService _supabaseService = SupabaseService();

  ProfileModel? _profile;
  bool _isLoading = false;
  String? _error;
  Future<void>? _profileLoadInFlight;

  // ── Getters ──────────────────────────────────────────────────────────────

  ProfileModel? get profile => _profile;

  bool get isLoading => _isLoading;

  String? get error => _error;

  bool get isAuthenticated => _profile != null;

  bool get isAdmin => _profile?.isAdmin ?? false;

  String get currentUserId => _supabaseService.currentUser?.id ?? '';

  bool canView(AppTab tab) => _profile?.canView(tab) ?? false;

  bool canEdit(AppTab tab) => _profile?.canEdit(tab) ?? false;

  bool canDelete(AppTab tab) => _profile?.canDelete(tab) ?? false;

  /// Updates the cached profile locally (e.g. after updating own tab permissions).
  void updateProfileLocally(ProfileModel updated) {
    if (_profile?.id == updated.id) {
      _profile = updated;
      notifyListeners();
    }
  }

  // ── Methods ──────────────────────────────────────────────────────────────

  /// Signs in with [email] and [password].
  /// Returns `true` on success, `false` on failure (error stored in [error]).
  Future<bool> signIn(String email, String password) async {
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      await _supabaseService.signIn(email, password);

      final userId = _supabaseService.currentUser?.id;
      if (userId == null) {
        _error = 'Authentication succeeded but no user ID was returned.';
        _isLoading = false;
        notifyListeners();
        return false;
      }

      _profile = await _supabaseService.getProfile(userId);
      _isLoading = false;
      notifyListeners();
      return true;
    } catch (e) {
      _error = e.toString();
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }

  /// Signs out and clears all local state.
  Future<void> signOut() async {
    _isLoading = true;
    notifyListeners();

    try {
      await _supabaseService.signOut();
    } catch (e) {
      _error = e.toString();
    } finally {
      _profile = null;
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Loads the profile for the currently authenticated user.
  /// Deduplicates concurrent calls so startup listeners never double-fetch.
  Future<void> loadProfile() {
    final inFlight = _profileLoadInFlight;
    if (inFlight != null) return inFlight;

    final userId = _supabaseService.currentUser?.id;
    if (userId == null) return Future<void>.value();

    final future = _fetchProfile(userId);
    _profileLoadInFlight = future;
    future.whenComplete(() {
      if (identical(_profileLoadInFlight, future)) {
        _profileLoadInFlight = null;
      }
    });
    return future;
  }

  Future<void> _fetchProfile(String userId) async {
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      _profile = await _supabaseService.getProfile(userId);
    } catch (e) {
      _error = e.toString();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Clears the current error message.
  void clearError() {
    _error = null;
    notifyListeners();
  }
}
