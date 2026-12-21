import 'package:flutter/foundation.dart';

import '../models/division_tracker_models.dart';
import '../models/site_master_model.dart';
import '../services/division_maintenance_service.dart';
import '../services/site_master_service.dart';

/// Sub-tabs for the My Data > Maintenance Tracker.
/// Region, Divisions, and Division Contacts are combined in [overview].
/// Site Masters lives under `Admin Menu > Site Masters`.
enum DivisionTrackerSection {
  complaintLog,
  siteView,
  overview,
}

extension DivisionTrackerSectionLabel on DivisionTrackerSection {
  String get label {
    switch (this) {
      case DivisionTrackerSection.complaintLog:
        return 'Complaint Log';
      case DivisionTrackerSection.siteView:
        return 'Site View';
      case DivisionTrackerSection.overview:
        return 'Overview';
    }
  }
}

/// State provider for the "My Division" Google Sheet Maintenance Tracker.
class DivisionProvider extends ChangeNotifier {
  final DivisionMaintenanceService _service;
  final SiteMasterService? _siteMasterService;

  DivisionProvider({
    DivisionMaintenanceService? service,
    SiteMasterService? siteMasterService,
  })  : _service = service ?? DivisionMaintenanceService(),
        _siteMasterService = siteMasterService;

  SiteMasterService? _resolveSiteMasterService() {
    if (_siteMasterService != null) return _siteMasterService;
    try {
      return SiteMasterService();
    } catch (_) {
      return null;
    }
  }

  TrackerSnapshot? _sheetSnapshot;
  TrackerSnapshot? _rawSnapshot;
  TrackerSnapshot? _snapshot;
  List<SiteMasterEntry> _masterSites = const [];
  List<SiteMasterEntry> _allMasterIncludingInactive = const [];
  bool _hasLoadedMasterSites = false;
  bool _isAdmin = false;
  List<String> _allowedDivisions = const [];
  List<String> _allowedDivisionSites = const [];
  bool _scopeConfigured = false;
  bool _isLoading = false;
  bool _isSaving = false;
  bool _hasLoaded = false;
  bool _needsSetup = false;
  String? _setupMessage;
  String _spreadsheetUrl = DivisionMaintenanceService.defaultSpreadsheetUrl;
  String? _error;

  DivisionTrackerSection _activeSection = DivisionTrackerSection.complaintLog;

  // Divisions section state
  String _selectedDivisionRegion = 'ALL';
  String? _focusedDivision;

  // Site View filter state
  String _svRegion = 'All';
  String _svDivision = 'All';
  String _svSite = 'All';
  String _svStatus = 'All';

  // Complaint Log filter state
  String _logSearchQuery = '';
  String _logRegionFilter = 'All';
  String _logDivisionFilter = 'All';
  String _logStatusFilter = 'All';
  bool _logActiveOnly = false;

  // Site Master filter state
  String _masterSearchQuery = '';
  String _masterRegionFilter = 'All';
  String _masterDivisionFilter = 'All';
  String _masterZoneFilter = 'All';

  // Zonal & Contacts filter state
  String _contactsSearchQuery = '';
  int _contactsSubView = 0; // 0 = All, 1 = Zonal Heads, 2 = Division Leads, 3 = Matrix

  // Memoized derived caches
  List<TrackerRegionSummary>? _cachedRegionSummaries;
  Map<String, List<TrackerDivisionSummary>> _cachedDivisionSummariesByRegion =
      {};
  List<TrackerComplaint>? _cachedSiteViewComplaints;
  TrackerStatusCounts? _cachedSiteViewCounts;
  List<TrackerComplaint>? _cachedLogComplaints;
  TrackerStatusCounts? _cachedLogCounts;

  // Getters
  TrackerSnapshot? get snapshot => _snapshot;
  List<SiteMasterEntry> get masterSites => List.unmodifiable(_masterSites);
  List<TrackerSite> get allUnscopedSites =>
      _rawSnapshot?.sites ?? _snapshot?.sites ?? const [];
  bool get isAdminScope => _isAdmin;
  List<String> get allowedDivisions => _allowedDivisions;
  List<String> get allowedDivisionSites => _allowedDivisionSites;
  bool get hasNoAssignedDivisions =>
      _scopeConfigured &&
      !_isAdmin &&
      _allowedDivisions.isEmpty &&
      _allowedDivisionSites.isEmpty;
  bool get isLoading => _isLoading;
  bool get isSaving => _isSaving;
  bool get hasLoaded => _hasLoaded;
  bool get needsSetup => _needsSetup;
  String? get setupMessage => _setupMessage;
  String get spreadsheetUrl => _spreadsheetUrl;
  String? get error => _error;
  DivisionTrackerSection get activeSection => _activeSection;

  String get selectedDivisionRegion => _selectedDivisionRegion;
  String? get focusedDivision => _focusedDivision;

  String get svRegion => _svRegion;
  String get svDivision => _svDivision;
  String get svSite => _svSite;
  String get svStatus => _svStatus;

  String get logSearchQuery => _logSearchQuery;
  String get logRegionFilter => _logRegionFilter;
  String get logDivisionFilter => _logDivisionFilter;
  String get logStatusFilter => _logStatusFilter;
  bool get logActiveOnly => _logActiveOnly;

  String get masterSearchQuery => _masterSearchQuery;
  String get masterRegionFilter => _masterRegionFilter;
  String get masterDivisionFilter => _masterDivisionFilter;
  String get masterZoneFilter => _masterZoneFilter;

  String get contactsSearchQuery => _contactsSearchQuery;
  int get contactsSubView => _contactsSubView;

  List<TrackerRegionSummary> get regionSummaries {
    final snap = _snapshot;
    if (snap == null) return const [];
    return _cachedRegionSummaries ??=
        List.unmodifiable(snap.computeRegionSummaries());
  }

  List<TrackerDivisionSummary> divisionSummariesForSelectedRegion() {
    final snap = _snapshot;
    if (snap == null) return const [];
    final key = _selectedDivisionRegion;
    return _cachedDivisionSummariesByRegion.putIfAbsent(
      key,
      () => List.unmodifiable(snap.computeDivisionSummaries(region: key)),
    );
  }

  List<TrackerComplaint> get siteViewComplaints {
    if (_cachedSiteViewComplaints != null) return _cachedSiteViewComplaints!;
    final snap = _snapshot;
    if (snap == null) return const [];

    final filtered = snap.complaints.where((c) {
      if (_svRegion != 'All' && c.region != _svRegion) return false;
      if (_svDivision != 'All' && c.division != _svDivision) return false;
      if (_svSite != 'All' && c.site != _svSite) return false;
      if (_svStatus != 'All' && c.status != _svStatus) return false;
      return true;
    }).toList();

    _cachedSiteViewComplaints = List.unmodifiable(filtered);
    return _cachedSiteViewComplaints!;
  }

  TrackerStatusCounts get siteViewCounts {
    return _cachedSiteViewCounts ??=
        TrackerStatusCounts.fromComplaints(siteViewComplaints);
  }

  List<TrackerComplaint> get filteredLogComplaints {
    if (_cachedLogComplaints != null) return _cachedLogComplaints!;
    final snap = _snapshot;
    if (snap == null) return const [];

    final q = _logSearchQuery.trim().toLowerCase();
    final filtered = snap.complaints.where((c) {
      if (_logActiveOnly && c.isClosed) return false;
      if (_logRegionFilter != 'All' && c.region != _logRegionFilter) {
        return false;
      }
      if (_logDivisionFilter != 'All' && c.division != _logDivisionFilter) {
        return false;
      }
      if (_logStatusFilter != 'All' && c.status != _logStatusFilter) {
        return false;
      }
      if (q.isNotEmpty) {
        final matches = c.id.toLowerCase().contains(q) ||
            c.site.toLowerCase().contains(q) ||
            c.division.toLowerCase().contains(q) ||
            c.region.toLowerCase().contains(q) ||
            c.department.toLowerCase().contains(q) ||
            c.brand.toLowerCase().contains(q) ||
            c.description.toLowerCase().contains(q) ||
            c.attendedBy.toLowerCase().contains(q) ||
            c.remarks.toLowerCase().contains(q);
        if (!matches) return false;
      }
      return true;
    }).toList();

    _cachedLogComplaints = List.unmodifiable(filtered);
    return _cachedLogComplaints!;
  }

  TrackerStatusCounts get filteredLogCounts {
    return _cachedLogCounts ??=
        TrackerStatusCounts.fromComplaints(filteredLogComplaints);
  }

  bool canAccessDivision(String division) {
    if (!_scopeConfigured || _isAdmin) return true;
    final clean = division.trim();
    if (clean.isEmpty) return false;
    return _allowedDivisions.contains(clean);
  }

  /// Only Admins and Division Leads (whose `allowedDivisions` includes [division])
  /// may add, edit, or delete complaints. Zonal Heads assigned only via
  /// `allowedDivisionSites` have strictly READ-ONLY (view) access.
  bool canMutateDivision(String division) => canAccessDivision(division);

  bool get canCreateComplaints =>
      !_scopeConfigured || _isAdmin || _allowedDivisions.isNotEmpty;

  bool canAccessSiteOrDivision({
    required String division,
    String? site,
  }) {
    if (!_scopeConfigured || _isAdmin) return true;
    if (canAccessDivision(division)) return true;
    final targetSite = (site ?? '').trim().toLowerCase();
    if (targetSite.isEmpty) return false;
    return _allowedDivisionSites.any(
      (s) => s.trim().toLowerCase() == targetSite,
    );
  }

  /// Applies the authenticated user's division & assigned-site access scope.
  /// Admins always see all 8 divisions & all sites; non-admin users see the
  /// UNION of [allowedDivisions] and [allowedDivisionSites].
  void applyAccessScope({
    required bool isAdmin,
    required List<String> allowedDivisions,
    List<String> allowedDivisionSites = const [],
    bool notify = true,
  }) {
    final normalizedDivs = <String>[];
    final seenDivs = <String>{};
    for (final raw in allowedDivisions) {
      final clean = raw.trim();
      if (clean.isNotEmpty && seenDivs.add(clean)) normalizedDivs.add(clean);
    }
    normalizedDivs.sort();

    final normalizedSites = <String>[];
    final seenSites = <String>{};
    for (final raw in allowedDivisionSites) {
      final clean = raw.trim();
      if (clean.isNotEmpty && seenSites.add(clean.toLowerCase())) {
        normalizedSites.add(clean);
      }
    }
    normalizedSites.sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));

    final changed = !_scopeConfigured ||
        _isAdmin != isAdmin ||
        !listEquals(_allowedDivisions, normalizedDivs) ||
        !listEquals(_allowedDivisionSites, normalizedSites);
    if (!changed) return;

    _scopeConfigured = true;
    _isAdmin = isAdmin;
    _allowedDivisions = List.unmodifiable(normalizedDivs);
    _allowedDivisionSites = List.unmodifiable(normalizedSites);
    _recomputeScopedSnapshot();
    if (notify) {
      notifyListeners();
    }
  }

  void _rebuildMergedSnapshot() {
    final sheet = _sheetSnapshot;
    if (sheet == null) {
      if (_masterSites.isEmpty) {
        _rawSnapshot = null;
        return;
      }
      _rawSnapshot = TrackerSnapshot(
        sites: _masterSites
            .where((e) => e.isActive && e.isMaintenance)
            .map((e) => e.toTrackerSite())
            .toList(),
      );
      return;
    }

    // Build fallback zone lookup from Google Sheet siteContactMatrix.
    final matrixZoneBySite = <String, String>{};
    for (final row in sheet.siteContactMatrix) {
      final key = row.trackerSite.trim().toLowerCase();
      if (key.isNotEmpty && row.zone.trim().isNotEmpty) {
        matrixZoneBySite[key] = row.zone.trim();
      }
    }

    if (!_hasLoadedMasterSites || _allMasterIncludingInactive.isEmpty) {
      final enriched = sheet.sites
          .map(
            (s) => s.zonalName.isNotEmpty
                ? s
                : s.copyWith(
                    zonalName: matrixZoneBySite[s.site.trim().toLowerCase()] ?? '',
                  ),
          )
          .toList();
      _rawSnapshot = sheet.copyWith(sites: enriched);
      return;
    }

    final masterByName = <String, SiteMasterEntry>{
      for (final e in _allMasterIncludingInactive) e.name.trim().toLowerCase(): e,
    };

    final merged = <TrackerSite>[];
    final seenNames = <String>{};

    for (final s in sheet.sites) {
      final key = s.site.trim().toLowerCase();
      final db = masterByName[key];
      if (db != null) {
        if (!db.isActive || !db.isMaintenance) {
          seenNames.add(key);
          continue;
        }
        merged.add(
          s.copyWith(
            dbId: db.id,
            sNo: db.sNo?.toString() ?? s.sNo,
            site: db.name,
            siteCode: db.siteCode,
            scheduleName: db.scheduleName,
            region: db.region.isNotEmpty ? db.region : s.region,
            division: db.divisionName.isNotEmpty ? db.divisionName : s.division,
            zonalName: db.zonalName.isNotEmpty
                ? db.zonalName
                : (matrixZoneBySite[key] ?? s.zonalName),
            inCharge: db.inCharge.isNotEmpty ? db.inCharge : s.inCharge,
            area: db.area.isNotEmpty ? db.area : s.area,
            isSchedule: db.isSchedule,
            isCashChecking: db.isCashChecking,
            isMaintenance: db.isMaintenance,
          ),
        );
        seenNames.add(key);
      } else {
        merged.add(
          s.zonalName.isNotEmpty
              ? s
              : s.copyWith(zonalName: matrixZoneBySite[key] ?? ''),
        );
        seenNames.add(key);
      }
    }

    // Append active maintenance sites added in Site Master that aren't in GSheet yet.
    for (final db in _masterSites) {
      if (!db.isActive || !db.isMaintenance) continue;
      final key = db.name.trim().toLowerCase();
      if (key.isEmpty || seenNames.contains(key)) continue;
      merged.add(db.toTrackerSite());
      seenNames.add(key);
    }

    _rawSnapshot = sheet.copyWith(sites: merged);
  }

  void _recomputeScopedSnapshot() {
    final raw = _rawSnapshot;
    if (raw == null) {
      _snapshot = null;
      _invalidateCaches();
      return;
    }
    if (!_scopeConfigured || _isAdmin) {
      _snapshot = raw;
    } else {
      _snapshot = raw.filteredByScope(
        allowedDivisions: _allowedDivisions,
        allowedSites: _allowedDivisionSites,
      );
    }
    _invalidateCaches();
  }

  void _invalidateCaches() {
    _cachedRegionSummaries = null;
    _cachedDivisionSummariesByRegion = {};
    _cachedSiteViewComplaints = null;
    _cachedSiteViewCounts = null;
    _cachedLogComplaints = null;
    _cachedLogCounts = null;
  }

  Future<void> initialize({bool forceRefresh = false}) async {
    if (_isLoading) return;
    if (_hasLoaded && !forceRefresh && _snapshot != null) return;

    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      final masterService = _resolveSiteMasterService();
      final masterFuture = masterService != null
          ? masterService
              .fetchSites(includeInactive: true)
              .then<List<SiteMasterEntry>?>((v) => v)
              .catchError((_) => null)
          : Future<List<SiteMasterEntry>?>.value(null);

      final results = await Future.wait([
        _service.fetchDashboard(),
        masterFuture,
      ]);
      final result = results[0] as TrackerFetchResult;
      final fetchedMaster = results[1] as List<SiteMasterEntry>?;
      if (fetchedMaster != null) {
        _allMasterIncludingInactive = fetchedMaster;
        _masterSites = fetchedMaster.where((e) => e.isActive).toList();
        _hasLoadedMasterSites = true;
      }

      if (result.needsSetup) {
        _needsSetup = true;
        _setupMessage = result.setupMessage;
        if (result.spreadsheetUrl != null &&
            result.spreadsheetUrl!.isNotEmpty) {
          _spreadsheetUrl = result.spreadsheetUrl!;
        }
        _sheetSnapshot = null;
        _rawSnapshot = null;
        _snapshot = null;
        _hasLoaded = false;
      } else {
        _needsSetup = false;
        _setupMessage = null;
        _sheetSnapshot = result.snapshot;
        if (_sheetSnapshot?.spreadsheetUrl.isNotEmpty == true) {
          _spreadsheetUrl = _sheetSnapshot!.spreadsheetUrl;
        }
        _hasLoaded = true;
        _rebuildMergedSnapshot();
        _recomputeScopedSnapshot();
      }
      _error = null;
    } catch (e) {
      _error = e.toString().replaceAll('Exception: ', '');
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Adds a new site to `public.site_master` (Admin only) and refreshes merged snapshot.
  Future<SiteMasterEntry> addMasterSite({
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
  }) async {
    final masterService = _resolveSiteMasterService();
    if (masterService == null) {
      throw Exception('Site Master service is unavailable.');
    }
    _isSaving = true;
    notifyListeners();
    try {
      final nextNo = (_allMasterIncludingInactive
              .map((e) => e.sNo ?? 0)
              .fold<int>(0, (m, v) => v > m ? v : m)) +
          1;
      final created = await masterService.addSite(
        name: name,
        divisionName: divisionName,
        zonalName: zonalName,
        siteCode: siteCode,
        scheduleName: scheduleName,
        region: region,
        area: area,
        inCharge: inCharge,
        isSchedule: isSchedule,
        isCashChecking: isCashChecking,
        isMaintenance: isMaintenance,
        sNo: nextNo,
      );
      _allMasterIncludingInactive = [..._allMasterIncludingInactive, created];
      _masterSites = _allMasterIncludingInactive.where((e) => e.isActive).toList();
      _hasLoadedMasterSites = true;
      _rebuildMergedSnapshot();
      _recomputeScopedSnapshot();
      return created;
    } finally {
      _isSaving = false;
      notifyListeners();
    }
  }

  /// Updates an existing site (or creates its DB record if it originated only from GSheet).
  Future<SiteMasterEntry> updateMasterSite({
    String? id,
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
  }) async {
    final masterService = _resolveSiteMasterService();
    if (masterService == null) {
      throw Exception('Site Master service is unavailable.');
    }
    _isSaving = true;
    notifyListeners();
    try {
      final existingId = (id ?? '').trim();
      final saved = existingId.isEmpty
          ? await masterService.addSite(
              name: name,
              divisionName: divisionName,
              zonalName: zonalName,
              siteCode: siteCode,
              scheduleName: scheduleName,
              region: region,
              area: area,
              inCharge: inCharge,
              isSchedule: isSchedule,
              isCashChecking: isCashChecking,
              isMaintenance: isMaintenance,
            )
          : await masterService.updateSite(
              id: existingId,
              name: name,
              divisionName: divisionName,
              zonalName: zonalName,
              siteCode: siteCode,
              scheduleName: scheduleName,
              region: region,
              area: area,
              inCharge: inCharge,
              isSchedule: isSchedule,
              isCashChecking: isCashChecking,
              isMaintenance: isMaintenance,
            );
      final list = List<SiteMasterEntry>.from(_allMasterIncludingInactive);
      final idx = list.indexWhere((e) => e.id == saved.id);
      if (idx != -1) {
        list[idx] = saved;
      } else {
        list.add(saved);
      }
      _allMasterIncludingInactive = list;
      _masterSites = _allMasterIncludingInactive.where((e) => e.isActive).toList();
      _hasLoadedMasterSites = true;
      _rebuildMergedSnapshot();
      _recomputeScopedSnapshot();
      return saved;
    } finally {
      _isSaving = false;
      notifyListeners();
    }
  }

  /// Soft-deactivates a site in `public.site_master` (Admin only).
  Future<void> deleteMasterSite(String id) async {
    final masterService = _resolveSiteMasterService();
    if (masterService == null) {
      throw Exception('Site Master service is unavailable.');
    }
    _isSaving = true;
    notifyListeners();
    try {
      await masterService.deleteSite(id);
      _allMasterIncludingInactive = _allMasterIncludingInactive
          .map((e) => e.id == id ? e.copyWith(isActive: false) : e)
          .toList();
      _masterSites = _allMasterIncludingInactive.where((e) => e.isActive).toList();
      _hasLoadedMasterSites = true;
      _rebuildMergedSnapshot();
      _recomputeScopedSnapshot();
    } finally {
      _isSaving = false;
      notifyListeners();
    }
  }

  Future<void> connectWebAppUrl(String url) async {
    _isSaving = true;
    _error = null;
    notifyListeners();
    try {
      await _service.saveWebAppUrl(url);
      _isSaving = false;
      await initialize(forceRefresh: true);
    } catch (e) {
      _isSaving = false;
      _error = e.toString().replaceAll('Exception: ', '');
      notifyListeners();
      rethrow;
    }
  }

  Future<TrackerComplaint> addComplaint(Map<String, dynamic> payload) async {
    final siteName = payload['site']?.toString().trim() ?? '';
    final siteMeta = _snapshot?.findSiteByName(siteName) ??
        _rawSnapshot?.findSiteByName(siteName);
    if (siteMeta != null && !canMutateDivision(siteMeta.division)) {
      throw Exception(
        'Assigned zonal sites are view-only. Only the division lead or admin can add complaints for ${siteMeta.site} (${siteMeta.division}).',
      );
    }
    _isSaving = true;
    notifyListeners();
    try {
      final res = await _service.addComplaint(payload);
      if (_rawSnapshot != null) {
        final nextList = [res.complaint, ..._rawSnapshot!.complaints];
        _rawSnapshot = _rawSnapshot!.copyWith(
          complaints: nextList,
          nextId: res.nextId,
        );
        _recomputeScopedSnapshot();
      }
      return res.complaint;
    } finally {
      _isSaving = false;
      notifyListeners();
    }
  }

  Future<TrackerComplaint> updateComplaint(
    Map<String, dynamic> payload,
  ) async {
    final targetId = payload['id']?.toString().trim() ?? '';
    final existing = _rawSnapshot?.complaints.firstWhere(
      (c) => c.id == targetId,
      orElse: () => const TrackerComplaint(id: '', site: '', description: ''),
    );
    if (existing != null &&
        existing.id.isNotEmpty &&
        !canMutateDivision(existing.division)) {
      throw Exception(
        'Assigned zonal sites are view-only. Only the division lead or admin can edit complaints for ${existing.site} (${existing.division}).',
      );
    }
    _isSaving = true;
    notifyListeners();
    try {
      final updated = await _service.updateComplaint(payload);
      if (_rawSnapshot != null) {
        final list = List<TrackerComplaint>.from(_rawSnapshot!.complaints);
        final idx = list.indexWhere((c) => c.id == updated.id);
        if (idx != -1) {
          list[idx] = updated;
        } else {
          list.insert(0, updated);
        }
        _rawSnapshot = _rawSnapshot!.copyWith(complaints: list);
        _recomputeScopedSnapshot();
      }
      return updated;
    } finally {
      _isSaving = false;
      notifyListeners();
    }
  }

  Future<void> deleteComplaint(TrackerComplaint complaint) async {
    if (!canMutateDivision(complaint.division)) {
      throw Exception(
        'Assigned zonal sites are view-only. Only the division lead or admin can delete complaints for ${complaint.site} (${complaint.division}).',
      );
    }
    _isSaving = true;
    notifyListeners();
    try {
      final res = await _service.deleteComplaint(
        id: complaint.id,
        row: complaint.row > 0 ? complaint.row : null,
      );
      if (_rawSnapshot != null) {
        final remaining =
            _rawSnapshot!.complaints.where((c) => c.id != res.deletedId).toList();
        _rawSnapshot = _rawSnapshot!.copyWith(
          complaints: remaining,
          nextId: res.nextId,
        );
        _recomputeScopedSnapshot();
      }
    } finally {
      _isSaving = false;
      notifyListeners();
    }
  }

  // Navigation & filter actions mirroring Google Sheet macros in Code.gs
  void setActiveSection(
    DivisionTrackerSection section, {
    bool notify = true,
  }) {
    if (_activeSection == section) return;
    _activeSection = section;
    if (notify) {
      notifyListeners();
    }
  }

  void openRegion(String region) {
    _selectedDivisionRegion = region;
    _focusedDivision = null;
    _activeSection = DivisionTrackerSection.overview;
    notifyListeners();
  }

  void openDivisionSites(String division, {String? region}) {
    if (region != null && region.isNotEmpty) {
      _selectedDivisionRegion = region;
    } else {
      _selectedDivisionRegion = 'ALL';
    }
    _focusedDivision = division;
    _activeSection = DivisionTrackerSection.overview;
    notifyListeners();
  }

  void openDivisionLog(String division, {String? region}) {
    _logRegionFilter = (region != null && region.isNotEmpty) ? region : 'All';
    _logDivisionFilter = division;
    _logStatusFilter = 'All';
    _logActiveOnly = false;
    _cachedLogComplaints = null;
    _cachedLogCounts = null;
    _activeSection = DivisionTrackerSection.complaintLog;
    notifyListeners();
  }

  void openActiveComplaints() {
    _logRegionFilter = 'All';
    _logDivisionFilter = 'All';
    _logStatusFilter = 'All';
    _logActiveOnly = true;
    _cachedLogComplaints = null;
    _cachedLogCounts = null;
    _activeSection = DivisionTrackerSection.complaintLog;
    notifyListeners();
  }

  void openSiteView({
    String region = 'All',
    String division = 'All',
    String site = 'All',
    String status = 'All',
  }) {
    _svRegion = region;
    _svDivision = division;
    _svSite = site;
    _svStatus = status;
    _cachedSiteViewComplaints = null;
    _cachedSiteViewCounts = null;
    _activeSection = DivisionTrackerSection.siteView;
    notifyListeners();
  }

  void setSelectedDivisionRegion(String region) {
    if (_selectedDivisionRegion == region) return;
    _selectedDivisionRegion = region;
    _focusedDivision = null;
    notifyListeners();
  }

  void setSiteViewFilters({
    String? region,
    String? division,
    String? site,
    String? status,
  }) {
    bool changed = false;
    if (region != null && region != _svRegion) {
      _svRegion = region;
      _svDivision = 'All';
      _svSite = 'All';
      changed = true;
    }
    if (division != null && division != _svDivision) {
      _svDivision = division;
      _svSite = 'All';
      changed = true;
    }
    if (site != null && site != _svSite) {
      _svSite = site;
      changed = true;
    }
    if (status != null && status != _svStatus) {
      _svStatus = status;
      changed = true;
    }
    if (!changed) return;
    _cachedSiteViewComplaints = null;
    _cachedSiteViewCounts = null;
    notifyListeners();
  }

  void clearSiteViewFilters() {
    openSiteView();
  }

  void setLogSearchQuery(String query) {
    if (_logSearchQuery == query) return;
    _logSearchQuery = query;
    _cachedLogComplaints = null;
    _cachedLogCounts = null;
    notifyListeners();
  }

  void setLogFilters({
    String? region,
    String? division,
    String? status,
    bool? activeOnly,
  }) {
    bool changed = false;
    if (region != null && region != _logRegionFilter) {
      _logRegionFilter = region;
      _logDivisionFilter = 'All';
      changed = true;
    }
    if (division != null && division != _logDivisionFilter) {
      _logDivisionFilter = division;
      changed = true;
    }
    if (status != null && status != _logStatusFilter) {
      _logStatusFilter = status;
      changed = true;
    }
    if (activeOnly != null && activeOnly != _logActiveOnly) {
      _logActiveOnly = activeOnly;
      changed = true;
    }
    if (!changed) return;
    _cachedLogComplaints = null;
    _cachedLogCounts = null;
    notifyListeners();
  }

  void clearLogFilters() {
    _logSearchQuery = '';
    _logRegionFilter = 'All';
    _logDivisionFilter = 'All';
    _logStatusFilter = 'All';
    _logActiveOnly = false;
    _cachedLogComplaints = null;
    _cachedLogCounts = null;
    notifyListeners();
  }

  void setMasterFilters({
    String? searchQuery,
    String? region,
    String? division,
    String? zone,
  }) {
    bool changed = false;
    if (searchQuery != null && searchQuery != _masterSearchQuery) {
      _masterSearchQuery = searchQuery;
      changed = true;
    }
    if (region != null && region != _masterRegionFilter) {
      _masterRegionFilter = region;
      _masterDivisionFilter = 'All';
      changed = true;
    }
    if (division != null && division != _masterDivisionFilter) {
      _masterDivisionFilter = division;
      changed = true;
    }
    if (zone != null && zone != _masterZoneFilter) {
      _masterZoneFilter = zone;
      changed = true;
    }
    if (!changed) return;
    notifyListeners();
  }

  void setContactsFilters({
    String? searchQuery,
    int? subView,
  }) {
    if (searchQuery != null) _contactsSearchQuery = searchQuery;
    if (subView != null) _contactsSubView = subView;
    notifyListeners();
  }

  void reset() {
    _sheetSnapshot = null;
    _rawSnapshot = null;
    _snapshot = null;
    _masterSites = const [];
    _allMasterIncludingInactive = const [];
    _hasLoadedMasterSites = false;
    _isAdmin = false;
    _allowedDivisions = const [];
    _allowedDivisionSites = const [];
    _scopeConfigured = false;
    _isLoading = false;
    _isSaving = false;
    _hasLoaded = false;
    _needsSetup = false;
    _setupMessage = null;
    _error = null;
    _activeSection = DivisionTrackerSection.complaintLog;
    _selectedDivisionRegion = 'ALL';
    _focusedDivision = null;
    _svRegion = 'All';
    _svDivision = 'All';
    _svSite = 'All';
    _svStatus = 'All';
    _logSearchQuery = '';
    _logRegionFilter = 'All';
    _logDivisionFilter = 'All';
    _logStatusFilter = 'All';
    _logActiveOnly = false;
    _masterSearchQuery = '';
    _masterRegionFilter = 'All';
    _masterDivisionFilter = 'All';
    _masterZoneFilter = 'All';
    _contactsSearchQuery = '';
    _contactsSubView = 0;
    _invalidateCaches();
    notifyListeners();
  }
}
