import 'package:flutter/foundation.dart';

import '../models/managed_site_model.dart';
import '../services/managed_sites_service.dart';

/// Provider managing per-user site configurations and module flags (Zonal, Division).
class ManagedSitesProvider extends ChangeNotifier {
  final ManagedSitesService _service;

  ManagedSitesProvider({ManagedSitesService? service})
      : _service = service ?? ManagedSitesService();

  List<ManagedSite> _sites = [];
  List<ManagedSite>? _cachedFiltered;
  bool _isLoading = false;
  bool _hasLoaded = false;
  String? _error;
  String _searchQuery = '';
  String? _currentUserId;
  final Set<String> _updatingIds = {};

  List<ManagedSite> get sites => List.unmodifiable(_sites);
  bool get isLoading => _isLoading;
  bool get hasLoaded => _hasLoaded;
  String? get error => _error;
  String get searchQuery => _searchQuery;

  bool isUpdatingSite(String id) => _updatingIds.contains(id);

  List<ManagedSite> get filteredSites {
    if (_cachedFiltered != null) return _cachedFiltered!;
    final q = _searchQuery.trim().toLowerCase();
    if (q.isEmpty) {
      _cachedFiltered = List.unmodifiable(_sites);
      return _cachedFiltered!;
    }
    _cachedFiltered = List.unmodifiable(
      _sites.where((s) {
        return s.name.toLowerCase().contains(q) ||
            s.siteCode.toLowerCase().contains(q) ||
            s.scheduleName.toLowerCase().contains(q) ||
            s.zone.toLowerCase().contains(q);
      }),
    );
    return _cachedFiltered!;
  }

  void _invalidateFilter() {
    _cachedFiltered = null;
  }

  void setSearchQuery(String query) {
    if (_searchQuery == query) return;
    _searchQuery = query;
    _invalidateFilter();
    notifyListeners();
  }

  Future<void> loadSites({bool silent = false, String? userId}) async {
    final cleanUid = userId?.trim();
    final userChanged =
        cleanUid != null && cleanUid.isNotEmpty && cleanUid != _currentUserId;
    if (userChanged) {
      _currentUserId = cleanUid;
      _sites = [];
      _cachedFiltered = null;
      _hasLoaded = false;
      _error = null;
    } else if (_currentUserId == null &&
        cleanUid != null &&
        cleanUid.isNotEmpty) {
      _currentUserId = cleanUid;
    }

    if (!silent || !_hasLoaded) {
      _isLoading = true;
      _error = null;
      notifyListeners();
    }

    try {
      _sites = await _service.fetchSites(userId: _currentUserId);
      _hasLoaded = true;
      _error = null;
      _invalidateFilter();
    } catch (e) {
      _error = e.toString().replaceAll('Exception: ', '');
      if (!silent) rethrow;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<ManagedSite> addSite({
    String? userId,
    required String siteCode,
    required String name,
    String zone = 'TN-V',
    String state = 'Tamil Nadu',
    bool isSchedule = false,
    bool isZonal = false,
    bool isDivision = false,
  }) async {
    final effectiveUserId = userId ?? _currentUserId;
    final created = await _service.addSite(
      userId: effectiveUserId,
      siteCode: siteCode,
      name: name,
      zone: zone,
      state: state,
      isSchedule: isSchedule,
      isZonal: isZonal,
      isDivision: isDivision,
    );
    _sites = [..._sites, created]
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    _hasLoaded = true;
    _invalidateFilter();
    notifyListeners();
    return created;
  }

  Future<ManagedSite> toggleModule(
    ManagedSite site, {
    bool? isSchedule,
    bool? isZonal,
    bool? isDivision,
  }) async {
    final idx = _sites.indexWhere((s) => s.id == site.id);
    final optimistic = site.copyWith(
      isSchedule: isSchedule ?? site.isSchedule,
      isZonal: isZonal ?? site.isZonal,
      isDivision: isDivision ?? site.isDivision,
    );

    _updatingIds.add(site.id);
    if (idx != -1) {
      _sites = List<ManagedSite>.from(_sites)..[idx] = optimistic;
      _invalidateFilter();
    }
    notifyListeners();

    try {
      final updated = await _service.updateSite(
        id: site.id,
        userId: _currentUserId,
        isSchedule: isSchedule,
        isZonal: isZonal,
        isDivision: isDivision,
      );
      final newIdx = _sites.indexWhere((s) => s.id == site.id);
      if (newIdx != -1) {
        _sites = List<ManagedSite>.from(_sites)..[newIdx] = updated;
        _invalidateFilter();
      }
      return updated;
    } catch (e) {
      final revertIdx = _sites.indexWhere((s) => s.id == site.id);
      if (revertIdx != -1) {
        _sites = List<ManagedSite>.from(_sites)..[revertIdx] = site;
        _invalidateFilter();
      }
      rethrow;
    } finally {
      _updatingIds.remove(site.id);
      notifyListeners();
    }
  }

  Future<ManagedSite> editSiteDetails({
    required ManagedSite site,
    required String name,
    required String zone,
    required String state,
    bool? isSchedule,
    required bool isZonal,
    required bool isDivision,
  }) async {
    _updatingIds.add(site.id);
    notifyListeners();

    try {
      final updated = await _service.updateSite(
        id: site.id,
        userId: _currentUserId,
        name: name,
        zone: zone,
        state: state,
        isSchedule: isSchedule,
        isZonal: isZonal,
        isDivision: isDivision,
      );
      final idx = _sites.indexWhere((s) => s.id == site.id);
      if (idx != -1) {
        _sites = List<ManagedSite>.from(_sites)..[idx] = updated;
        _sites.sort(
            (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
        _invalidateFilter();
      }
      return updated;
    } finally {
      _updatingIds.remove(site.id);
      notifyListeners();
    }
  }

  Future<void> deleteSite(String id) async {
    await _service.deleteSite(id, userId: _currentUserId);
    _sites = _sites.where((s) => s.id != id).toList();
    _invalidateFilter();
    notifyListeners();
  }

  /// Clears user-scoped sites and filters (e.g., on sign-out).
  void reset() {
    _sites = [];
    _cachedFiltered = null;
    _hasLoaded = false;
    _isLoading = false;
    _error = null;
    _searchQuery = '';
    _currentUserId = null;
    _updatingIds.clear();
    notifyListeners();
  }
}
