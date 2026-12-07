import 'package:flutter/foundation.dart';

import '../models/managed_site_model.dart';
import '../services/managed_sites_service.dart';

/// Provider managing unified Admin site configurations and multi-module flags
/// (Schedule, Zonal, Division).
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

  Future<void> loadSites({bool silent = false}) async {
    if (!silent || !_hasLoaded) {
      _isLoading = true;
      _error = null;
      notifyListeners();
    }

    try {
      _sites = await _service.fetchSites();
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
    required String siteCode,
    required String name,
    String zone = 'TN-V',
    String state = 'Tamil Nadu',
    bool isSchedule = false,
    bool isZonal = false,
    bool isDivision = false,
  }) async {
    final created = await _service.addSite(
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
    required bool isSchedule,
    required bool isZonal,
    required bool isDivision,
  }) async {
    _updatingIds.add(site.id);
    notifyListeners();

    try {
      final updated = await _service.updateSite(
        id: site.id,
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
    await _service.deleteSite(id);
    _sites = _sites.where((s) => s.id != id).toList();
    _invalidateFilter();
    notifyListeners();
  }
}
