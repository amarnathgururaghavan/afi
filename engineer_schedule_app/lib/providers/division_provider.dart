import 'package:flutter/foundation.dart';

import '../models/division_tracker_models.dart';
import '../services/division_maintenance_service.dart';

/// Sub-tabs mirroring the Google Sheet Maintenance Complaint Tracker sheets.
enum DivisionTrackerSection {
  region,
  divisions,
  siteView,
  complaintLog,
  siteMaster,
  zonalContacts,
}

extension DivisionTrackerSectionLabel on DivisionTrackerSection {
  String get label {
    switch (this) {
      case DivisionTrackerSection.region:
        return 'Region';
      case DivisionTrackerSection.divisions:
        return 'Divisions';
      case DivisionTrackerSection.siteView:
        return 'Site View';
      case DivisionTrackerSection.complaintLog:
        return 'Complaint Log';
      case DivisionTrackerSection.siteMaster:
        return 'Site Master';
      case DivisionTrackerSection.zonalContacts:
        return 'Zonal & Contacts';
    }
  }
}

/// State provider for the "My Division" Google Sheet Maintenance Tracker.
class DivisionProvider extends ChangeNotifier {
  final DivisionMaintenanceService _service;

  DivisionProvider({DivisionMaintenanceService? service})
      : _service = service ?? DivisionMaintenanceService();

  TrackerSnapshot? _snapshot;
  bool _isLoading = false;
  bool _isSaving = false;
  bool _hasLoaded = false;
  bool _needsSetup = false;
  String? _setupMessage;
  String _spreadsheetUrl = DivisionMaintenanceService.defaultSpreadsheetUrl;
  String? _error;

  DivisionTrackerSection _activeSection = DivisionTrackerSection.region;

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

  // Zonal & Contacts filter state
  String _contactsSearchQuery = '';
  int _contactsSubView = 0; // 0 = All, 1 = Zonal Heads, 2 = Division Leads, 3 = Matrix

  // Memoized derived caches
  List<TrackerRegionSummary>? _cachedRegionSummaries;
  List<TrackerComplaint>? _cachedSiteViewComplaints;
  TrackerStatusCounts? _cachedSiteViewCounts;
  List<TrackerComplaint>? _cachedLogComplaints;
  TrackerStatusCounts? _cachedLogCounts;

  // Getters
  TrackerSnapshot? get snapshot => _snapshot;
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
    return snap.computeDivisionSummaries(
      region: _selectedDivisionRegion,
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

  void _invalidateCaches() {
    _cachedRegionSummaries = null;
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
      final result = await _service.fetchDashboard();
      if (result.needsSetup) {
        _needsSetup = true;
        _setupMessage = result.setupMessage;
        if (result.spreadsheetUrl != null &&
            result.spreadsheetUrl!.isNotEmpty) {
          _spreadsheetUrl = result.spreadsheetUrl!;
        }
        _snapshot = null;
        _hasLoaded = false;
      } else {
        _needsSetup = false;
        _setupMessage = null;
        _snapshot = result.snapshot;
        if (_snapshot?.spreadsheetUrl.isNotEmpty == true) {
          _spreadsheetUrl = _snapshot!.spreadsheetUrl;
        }
        _hasLoaded = true;
        _invalidateCaches();
      }
      _error = null;
    } catch (e) {
      _error = e.toString().replaceAll('Exception: ', '');
    } finally {
      _isLoading = false;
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
    _isSaving = true;
    notifyListeners();
    try {
      final res = await _service.addComplaint(payload);
      if (_snapshot != null) {
        final nextList = [res.complaint, ..._snapshot!.complaints];
        _snapshot = _snapshot!.copyWith(
          complaints: nextList,
          nextId: res.nextId,
        );
        _invalidateCaches();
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
    _isSaving = true;
    notifyListeners();
    try {
      final updated = await _service.updateComplaint(payload);
      if (_snapshot != null) {
        final list = List<TrackerComplaint>.from(_snapshot!.complaints);
        final idx = list.indexWhere((c) => c.id == updated.id);
        if (idx != -1) {
          list[idx] = updated;
        } else {
          list.insert(0, updated);
        }
        _snapshot = _snapshot!.copyWith(complaints: list);
        _invalidateCaches();
      }
      return updated;
    } finally {
      _isSaving = false;
      notifyListeners();
    }
  }

  Future<void> deleteComplaint(TrackerComplaint complaint) async {
    _isSaving = true;
    notifyListeners();
    try {
      final res = await _service.deleteComplaint(
        id: complaint.id,
        row: complaint.row > 0 ? complaint.row : null,
      );
      if (_snapshot != null) {
        final remaining =
            _snapshot!.complaints.where((c) => c.id != res.deletedId).toList();
        _snapshot = _snapshot!.copyWith(
          complaints: remaining,
          nextId: res.nextId,
        );
        _invalidateCaches();
      }
    } finally {
      _isSaving = false;
      notifyListeners();
    }
  }

  // Navigation & filter actions mirroring Google Sheet macros in Code.gs
  void setActiveSection(DivisionTrackerSection section) {
    if (_activeSection == section) return;
    _activeSection = section;
    notifyListeners();
  }

  void openRegion(String region) {
    _selectedDivisionRegion = region;
    _focusedDivision = null;
    _activeSection = DivisionTrackerSection.divisions;
    notifyListeners();
  }

  void openDivisionSites(String division, {String? region}) {
    if (region != null && region.isNotEmpty) {
      _selectedDivisionRegion = region;
    } else {
      _selectedDivisionRegion = 'ALL';
    }
    _focusedDivision = division;
    _activeSection = DivisionTrackerSection.divisions;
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
    if (region != null) {
      _svRegion = region;
      _svDivision = 'All';
      _svSite = 'All';
    }
    if (division != null) {
      _svDivision = division;
      _svSite = 'All';
    }
    if (site != null) {
      _svSite = site;
    }
    if (status != null) {
      _svStatus = status;
    }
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
    if (region != null) {
      _logRegionFilter = region;
      _logDivisionFilter = 'All';
    }
    if (division != null) _logDivisionFilter = division;
    if (status != null) _logStatusFilter = status;
    if (activeOnly != null) _logActiveOnly = activeOnly;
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
  }) {
    if (searchQuery != null) _masterSearchQuery = searchQuery;
    if (region != null) {
      _masterRegionFilter = region;
      _masterDivisionFilter = 'All';
    }
    if (division != null) _masterDivisionFilter = division;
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
    _snapshot = null;
    _isLoading = false;
    _isSaving = false;
    _hasLoaded = false;
    _needsSetup = false;
    _setupMessage = null;
    _error = null;
    _activeSection = DivisionTrackerSection.region;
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
    _contactsSearchQuery = '';
    _contactsSubView = 0;
    _invalidateCaches();
    notifyListeners();
  }
}
