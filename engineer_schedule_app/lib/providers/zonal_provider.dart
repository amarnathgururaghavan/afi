import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/site_master_model.dart';
import '../models/zonal_models.dart';
import '../services/site_master_service.dart';
import '../services/zonal_service.dart';

class SiteBreakdown {
  final String siteId;
  final String siteName;
  final int total;
  final int pending;
  final int inProgress;
  final int completed;
  final int critical;

  const SiteBreakdown({
    required this.siteId,
    required this.siteName,
    this.total = 0,
    this.pending = 0,
    this.inProgress = 0,
    this.completed = 0,
    this.critical = 0,
  });
}

class NozzleFormState {
  double openingReading = 0.0;
  double closingReading = 0.0;
  double cardAmount = 0.0;
  double upiAmount = 0.0;
  double otherExpAmount = 0.0;
  String otherExpRemark = '';
  Map<String, int> denominations = {
    '500': 0,
    '200': 0,
    '100': 0,
    '50': 0,
    '20': 0,
    '10': 0,
    'coins': 0,
  };

  double get saleAmount {
    if (closingReading >= openingReading) {
      return closingReading - openingReading;
    }
    return 0.0;
  }

  double get cashTotal {
    double total = 0;
    total += (denominations['500'] ?? 0) * 500;
    total += (denominations['200'] ?? 0) * 200;
    total += (denominations['100'] ?? 0) * 100;
    total += (denominations['50'] ?? 0) * 50;
    total += (denominations['20'] ?? 0) * 20;
    total += (denominations['10'] ?? 0) * 10;
    total += (denominations['coins'] ?? 0);
    return total;
  }

  double get totalCollected => cashTotal + cardAmount + upiAmount + otherExpAmount;

  double get difference => totalCollected - saleAmount;

  void reset() {
    openingReading = 0.0;
    closingReading = 0.0;
    cardAmount = 0.0;
    upiAmount = 0.0;
    otherExpAmount = 0.0;
    otherExpRemark = '';
    denominations = {
      '500': 0,
      '200': 0,
      '100': 0,
      '50': 0,
      '20': 0,
      '10': 0,
      'coins': 0,
    };
  }
}

class ZonalProvider extends ChangeNotifier {
  final ZonalService _service;
  final SiteMasterService? _siteMasterService;
  final bool _loadCashHistory;
  final bool _loadComplaints;
  RealtimeChannel? _subscription;
  Timer? _realtimeDebounce;
  bool _isInitializing = false;
  bool _hasInitialized = false;
  String? _currentUserId;
  bool _isAdminScope = false;
  List<String> _allowedDivisions = const [];
  List<String> _allowedDivisionSites = const [];

  ZonalProvider({
    ZonalService? service,
    SiteMasterService? siteMasterService,
    List<Site>? initialSites,
    bool loadCashHistory = true,
    bool loadComplaints = true,
  })  : _service = service ?? ZonalService(),
        _siteMasterService = siteMasterService,
        _loadCashHistory = loadCashHistory,
        _loadComplaints = loadComplaints,
        _sites = initialSites ?? const [] {
    _cashSiteId = _sites.isNotEmpty ? _sites.first.id : '';
    _initNozzles();
  }

  SiteMasterService? _resolveSiteMasterService() {
    if (_siteMasterService != null) return _siteMasterService;
    try {
      return SiteMasterService();
    } catch (_) {
      return null;
    }
  }

  List<Site> _scopeMasterSitesToZonal(List<SiteMasterEntry> entries) {
    final allowedDivSet = _allowedDivisions
        .map((d) => d.trim())
        .where((d) => d.isNotEmpty)
        .toSet();
    final allowedSiteSet = _allowedDivisionSites
        .map((s) => s.trim().toLowerCase())
        .where((s) => s.isNotEmpty)
        .toSet();

    final list = <Site>[];
    for (final e in entries) {
      if (!e.isActive || !e.isCashChecking) continue;
      if (!_isAdminScope) {
        final matchDiv =
            e.divisionName.isNotEmpty && allowedDivSet.contains(e.divisionName);
        final matchSite = allowedSiteSet.contains(e.name.trim().toLowerCase());
        if (!matchDiv && !matchSite) continue;
      }
      list.add(e.toZonalSite());
    }
    list.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    return list;
  }

  /// Syncs Cash Checking sites immediately when Admin updates Site Master.
  void applyMasterSites({
    required List<SiteMasterEntry> masterSites,
    required bool isAdmin,
    required List<String> allowedDivisions,
    required List<String> allowedDivisionSites,
  }) {
    _isAdminScope = isAdmin;
    _allowedDivisions = List<String>.from(allowedDivisions);
    _allowedDivisionSites = List<String>.from(allowedDivisionSites);
    _sites = _scopeMasterSitesToZonal(masterSites);
    if (_sites.isEmpty) {
      _cashSiteId = '';
    } else if (!_sites.any((s) => s.id == _cashSiteId)) {
      _cashSiteId = _sites.first.id;
    }
    if (_filterSiteId != 'ALL' && !_sites.any((s) => s.id == _filterSiteId)) {
      _filterSiteId = 'ALL';
    }
    _invalidateComplaintsCache(includeBreakdowns: true);
    notifyListeners();
  }

  // ─── State ──────────────────────────────────────────────────────────────────
  bool _isLoading = false;
  String? _error;

  List<Site> _sites;

  List<MaintenanceComplaint> _allComplaints = [];
  List<MaintenanceComplaint>? _cachedFilteredComplaints;
  Map<String, SiteBreakdown>? _cachedBreakdowns;

  // Filters
  String _filterSiteId = 'ALL';
  String _filterPriority = 'ALL';
  String _filterStatus = 'ALL';
  String _searchQuery = '';

  // Cash Checking Form State
  String _cashSiteId = '';
  DateTime _cashEntryDate = DateTime.now();
  String _cashRemarks = '';
  int _activeNozzleIndex = 0; // 0=A1, 1=A2, 2=B1, 3=B2
  final List<String> nozzleNames = ['A1', 'A2', 'B1', 'B2'];
  final Map<String, NozzleFormState> _nozzleForms = {};

  List<CashVerification> _history = [];
  bool _isSubmittingCash = false;

  void _invalidateComplaintsCache({bool includeBreakdowns = false}) {
    _cachedFilteredComplaints = null;
    if (includeBreakdowns) {
      _cachedBreakdowns = null;
    }
  }

  void _initNozzles() {
    for (final name in nozzleNames) {
      _nozzleForms[name] = NozzleFormState();
    }
  }

  // ─── Getters ────────────────────────────────────────────────────────────────
  bool get isLoading => _isLoading;
  String? get error => _error;
  List<Site> get sites => _sites;
  String get filterSiteId => _filterSiteId;
  String get filterPriority => _filterPriority;
  String get filterStatus => _filterStatus;
  String get searchQuery => _searchQuery;

  List<MaintenanceComplaint> get filteredComplaints {
    if (_cachedFilteredComplaints != null) {
      return _cachedFilteredComplaints!;
    }
    final activeSiteIds = _sites.map((s) => s.id).toSet();
    final q = _searchQuery.toLowerCase().trim();
    final hasQuery = q.isNotEmpty;

    _cachedFilteredComplaints = List.unmodifiable(
      _allComplaints.where((c) {
        if (!activeSiteIds.contains(c.siteId)) return false;
        if (_filterSiteId != 'ALL' && c.siteId != _filterSiteId) return false;
        if (_filterPriority != 'ALL' && c.priority != _filterPriority) {
          return false;
        }
        if (_filterStatus != 'ALL' && c.status != _filterStatus) return false;

        if (hasQuery) {
          final matchEquipment = c.equipment.toLowerCase().contains(q);
          final matchCategory = c.category.toLowerCase().contains(q);
          final matchProblem = c.problem.toLowerCase().contains(q);
          final matchId = c.id.toLowerCase().contains(q);
          if (!matchEquipment &&
              !matchCategory &&
              !matchProblem &&
              !matchId) {
            return false;
          }
        }
        return true;
      }),
    );
    return _cachedFilteredComplaints!;
  }

  SiteBreakdown getSiteBreakdown(String siteId, String defaultName) {
    if (_cachedBreakdowns == null) {
      final Map<String, ({int total, int pending, int inProgress, int completed, int critical})>
          counts = {};
      for (final c in _allComplaints) {
        final prev = counts[c.siteId] ??
            (total: 0, pending: 0, inProgress: 0, completed: 0, critical: 0);
        counts[c.siteId] = (
          total: prev.total + 1,
          pending: prev.pending + (c.status == 'Pending' ? 1 : 0),
          inProgress: prev.inProgress + (c.status == 'In Progress' ? 1 : 0),
          completed: prev.completed + (c.status == 'Completed' ? 1 : 0),
          critical:
              prev.critical + (c.isCritical && c.status != 'Completed' ? 1 : 0),
        );
      }
      _cachedBreakdowns = {
        for (final entry in counts.entries)
          entry.key: SiteBreakdown(
            siteId: entry.key,
            siteName: entry.key,
            total: entry.value.total,
            pending: entry.value.pending,
            inProgress: entry.value.inProgress,
            completed: entry.value.completed,
            critical: entry.value.critical,
          ),
      };
    }

    final found = _cachedBreakdowns![siteId];
    if (found == null) {
      return SiteBreakdown(siteId: siteId, siteName: defaultName);
    }
    return SiteBreakdown(
      siteId: siteId,
      siteName: defaultName,
      total: found.total,
      pending: found.pending,
      inProgress: found.inProgress,
      completed: found.completed,
      critical: found.critical,
    );
  }

  // Cash Checking Getters
  String get cashSiteId => _cashSiteId;
  DateTime get cashEntryDate => _cashEntryDate;
  String get cashRemarks => _cashRemarks;
  int get activeNozzleIndex => _activeNozzleIndex;
  String get activeNozzleName => nozzleNames[_activeNozzleIndex];
  NozzleFormState get activeNozzleForm => _nozzleForms[activeNozzleName]!;
  Map<String, NozzleFormState> get nozzleForms => _nozzleForms;
  List<CashVerification> get history => _history;
  bool get isSubmittingCash => _isSubmittingCash;

  double get totalSales =>
      _nozzleForms.values.fold(0.0, (acc, n) => acc + n.saleAmount);

  double get totalCash =>
      _nozzleForms.values.fold(0.0, (acc, n) => acc + n.cashTotal);

  double get totalCard =>
      _nozzleForms.values.fold(0.0, (acc, n) => acc + n.cardAmount);

  double get totalUpi =>
      _nozzleForms.values.fold(0.0, (acc, n) => acc + n.upiAmount);

  double get totalOtherExp =>
      _nozzleForms.values.fold(0.0, (acc, n) => acc + n.otherExpAmount);

  double get overallNetDifference =>
      (totalCash + totalCard + totalUpi + totalOtherExp) - totalSales;

  String get computedManualStatus {
    final diff = overallNetDifference;
    if (diff.abs() < 0.01) return 'okay';
    if (diff < 0) return 'shortage';
    return 'excess';
  }

  // ─── Initialization & Loading ───────────────────────────────────────────────

  Future<void> initialize({
    bool forceRefresh = false,
    String? userId,
    bool? isAdmin,
    List<String>? allowedDivisions,
    List<String>? allowedDivisionSites,
  }) async {
    if (isAdmin != null) _isAdminScope = isAdmin;
    if (allowedDivisions != null) {
      _allowedDivisions = List<String>.from(allowedDivisions);
    }
    if (allowedDivisionSites != null) {
      _allowedDivisionSites = List<String>.from(allowedDivisionSites);
    }

    final cleanUid = userId?.trim();
    final userChanged =
        cleanUid != null && cleanUid.isNotEmpty && cleanUid != _currentUserId;
    if (userChanged) {
      _currentUserId = cleanUid;
      _sites = const [];
      _allComplaints = [];
      _history = [];
      _filterSiteId = 'ALL';
      _cashSiteId = '';
      _hasInitialized = false;
      _invalidateComplaintsCache(includeBreakdowns: true);
      _realtimeDebounce?.cancel();
      _subscription?.unsubscribe();
      _subscription = null;
    } else if (_currentUserId == null &&
        cleanUid != null &&
        cleanUid.isNotEmpty) {
      _currentUserId = cleanUid;
    }

    if (_isInitializing) return;
    if (_hasInitialized && !forceRefresh) return;
    _isInitializing = true;

    if (!_hasInitialized && _allComplaints.isEmpty) {
      _isLoading = true;
      _error = null;
      notifyListeners();
    }

    try {
      final masterService = _resolveSiteMasterService();
      final masterFuture = masterService != null
          ? masterService
              .fetchSites()
              .then<List<SiteMasterEntry>?>((v) => v)
              .catchError((_) => null)
          : Future<List<SiteMasterEntry>?>.value(null);
      final complaintsFuture = _loadComplaints
          ? _service.fetchComplaints(userId: _currentUserId)
          : Future<List<MaintenanceComplaint>>.value(const []);
      final historyFuture = _loadCashHistory
          ? _service
              .fetchVerificationHistory(userId: _currentUserId)
              .catchError((_) => <CashVerification>[])
          : Future.value(<CashVerification>[]);

      final results = await Future.wait([
        masterFuture,
        complaintsFuture,
        historyFuture,
      ]);

      final fetchedMaster = results[0] as List<SiteMasterEntry>?;
      if (fetchedMaster != null && fetchedMaster.isNotEmpty) {
        _sites = _scopeMasterSitesToZonal(fetchedMaster);
      } else {
        // Only fall back to legacy public.sites when site_master is unavailable/empty.
        _sites = await _service.fetchSites(userId: _currentUserId);
      }
      if (_sites.isEmpty) {
        _cashSiteId = '';
      } else if (!_sites.any((s) => s.id == _cashSiteId)) {
        _cashSiteId = _sites.first.id;
      }
      if (_filterSiteId != 'ALL' &&
          !_sites.any((s) => s.id == _filterSiteId)) {
        _filterSiteId = 'ALL';
      }
      if (_loadComplaints) {
        _allComplaints = results[1] as List<MaintenanceComplaint>;
        _invalidateComplaintsCache(includeBreakdowns: true);
        if (_subscription == null) {
          _setupRealtime();
        }
      }
      if (_loadCashHistory) {
        _history = results[2] as List<CashVerification>;
      }
      _error = null;
      _hasInitialized = true;
    } catch (e) {
      _error = e.toString();
    } finally {
      _isInitializing = false;
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> loadSites({String? userId}) async {
    final effectiveUid = (userId != null && userId.trim().isNotEmpty)
        ? userId.trim()
        : _currentUserId;
    if (effectiveUid != null && effectiveUid != _currentUserId) {
      _currentUserId = effectiveUid;
    }
    try {
      final fetchedSites = await _service.fetchSites(userId: _currentUserId);
      _sites = fetchedSites;
      if (_sites.isEmpty) {
        _cashSiteId = '';
      } else if (!_sites.any((s) => s.id == _cashSiteId)) {
        _cashSiteId = _sites.first.id;
      }
      if (_filterSiteId != 'ALL' &&
          !_sites.any((s) => s.id == _filterSiteId)) {
        _filterSiteId = 'ALL';
      }
      _invalidateComplaintsCache(includeBreakdowns: true);
      notifyListeners();
    } catch (e) {
      rethrow;
    }
  }

  Future<void> addSite({
    required String id,
    required String name,
    String state = 'Tamil Nadu',
    String zone = 'TN-V',
  }) async {
    final created = await _service.addSite(
      id: id,
      name: name,
      state: state,
      zone: zone,
      userId: _currentUserId,
    );
    _sites = [..._sites, created]..sort((a, b) => a.id.compareTo(b.id));
    if (_sites.length == 1) {
      _cashSiteId = created.id;
    }
    notifyListeners();
  }

  Future<void> deleteSite(String id) async {
    final normalized = id.trim().toUpperCase();
    await _service.deleteSite(normalized, userId: _currentUserId);
    _sites = _sites.where((s) => s.id != normalized).toList();
    if (_filterSiteId == normalized) {
      _filterSiteId = 'ALL';
    }
    if (_cashSiteId == normalized) {
      _cashSiteId = _sites.isNotEmpty ? _sites.first.id : '';
    }
    _allComplaints.removeWhere((c) => c.siteId == normalized);
    _invalidateComplaintsCache(includeBreakdowns: true);
    _history.removeWhere((h) => h.siteId == normalized);
    notifyListeners();
  }

  void _setupRealtime() {
    _subscription?.unsubscribe();
    try {
      _subscription = _service.subscribeToComplaints(() {
        _realtimeDebounce?.cancel();
        _realtimeDebounce = Timer(const Duration(milliseconds: 300), () {
          loadComplaints(silent: true);
        });
      });
    } catch (e) {
      debugPrint('Realtime subscription not available or failed: $e');
    }
  }

  Future<void> loadComplaints({bool silent = false}) async {
    if (!silent) {
      _isLoading = true;
      notifyListeners();
    }

    try {
      _allComplaints = await _service.fetchComplaints(userId: _currentUserId);
      _invalidateComplaintsCache(includeBreakdowns: true);
      _error = null;
    } catch (e) {
      _error = e.toString();
    } finally {
      if (!silent) {
        _isLoading = false;
      }
      notifyListeners();
    }
  }

  Future<void> loadHistory() async {
    try {
      _history = await _service.fetchVerificationHistory(userId: _currentUserId);
      notifyListeners();
    } catch (e) {
      debugPrint('Error loading verification history: $e');
    }
  }

  // ─── Filter Mutators ────────────────────────────────────────────────────────

  void setFilterSite(String siteId) {
    if (_filterSiteId == siteId) return;
    _filterSiteId = siteId;
    _invalidateComplaintsCache();
    notifyListeners();
  }

  void setFilterPriority(String priority) {
    if (_filterPriority == priority) return;
    _filterPriority = priority;
    _invalidateComplaintsCache();
    notifyListeners();
  }

  void setFilterStatus(String status) {
    if (_filterStatus == status) return;
    _filterStatus = status;
    _invalidateComplaintsCache();
    notifyListeners();
  }

  void setSearchQuery(String query) {
    if (_searchQuery == query) return;
    _searchQuery = query;
    _invalidateComplaintsCache();
    notifyListeners();
  }

  void clearFilters() {
    if (_filterSiteId == 'ALL' &&
        _filterPriority == 'ALL' &&
        _filterStatus == 'ALL' &&
        _searchQuery.isEmpty) {
      return;
    }
    _filterSiteId = 'ALL';
    _filterPriority = 'ALL';
    _filterStatus = 'ALL';
    _searchQuery = '';
    _invalidateComplaintsCache();
    notifyListeners();
  }

  // ─── Complaint CRUD & Cycling ───────────────────────────────────────────────

  /// Quick one-click status cycling (Pending -> In Progress -> Completed).
  Future<void> cycleComplaintStatus(MaintenanceComplaint complaint) async {
    final next = complaint.nextStatus;
    // Optimistic UI update
    final index = _allComplaints.indexWhere((c) => c.id == complaint.id);
    if (index != -1) {
      _allComplaints[index] = MaintenanceComplaint(
        id: complaint.id,
        siteId: complaint.siteId,
        sNo: complaint.sNo,
        equipment: complaint.equipment,
        category: complaint.category,
        problem: complaint.problem,
        priority: complaint.priority,
        reportedBy: complaint.reportedBy,
        responsiblePerson: complaint.responsiblePerson,
        actionTaken: complaint.actionTaken,
        vendor: complaint.vendor,
        complaintDate: complaint.complaintDate,
        dueDate: complaint.dueDate,
        completedDate: next == 'Completed' ? DateTime.now() : null,
        status: next,
        remarks: complaint.remarks,
        createdAt: complaint.createdAt,
        updatedAt: DateTime.now(),
      );
      _invalidateComplaintsCache(includeBreakdowns: true);
      notifyListeners();
    }

    try {
      final updated = await _service.updateComplaintStatus(
        complaint.id,
        next,
        userId: _currentUserId,
      );
      if (index != -1) {
        _allComplaints[index] = updated;
        _invalidateComplaintsCache(includeBreakdowns: true);
        notifyListeners();
      }
    } catch (e) {
      _error = 'Failed to cycle status: $e';
      await loadComplaints(silent: true);
    }
  }

  Future<void> addComplaint(Map<String, dynamic> data) async {
    _isLoading = true;
    notifyListeners();
    try {
      final newComplaint = await _service.insertComplaint(
        data,
        userId: _currentUserId,
      );
      _allComplaints.insert(0, newComplaint);
      _invalidateComplaintsCache(includeBreakdowns: true);
      _error = null;
    } catch (e) {
      _error = 'Failed to add complaint: $e';
      rethrow;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> editComplaint(String id, Map<String, dynamic> data) async {
    _isLoading = true;
    notifyListeners();
    try {
      final updated = await _service.updateComplaint(
        id,
        data,
        userId: _currentUserId,
      );
      final idx = _allComplaints.indexWhere((c) => c.id == id);
      if (idx != -1) {
        _allComplaints[idx] = updated;
        _invalidateComplaintsCache(includeBreakdowns: true);
      }
      _error = null;
    } catch (e) {
      _error = 'Failed to edit complaint: $e';
      rethrow;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> deleteComplaint(String id) async {
    _allComplaints.removeWhere((c) => c.id == id);
    _invalidateComplaintsCache(includeBreakdowns: true);
    notifyListeners();

    try {
      await _service.deleteComplaint(id, userId: _currentUserId);
    } catch (e) {
      _error = 'Failed to delete complaint: $e';
      await loadComplaints(silent: true);
      rethrow;
    }
  }

  // ─── Cash Checking Form Mutators ────────────────────────────────────────────

  void setCashSiteId(String siteId) {
    if (_cashSiteId == siteId) return;
    _cashSiteId = siteId;
    notifyListeners();
  }

  void setCashEntryDate(DateTime date) {
    if (_cashEntryDate.year == date.year &&
        _cashEntryDate.month == date.month &&
        _cashEntryDate.day == date.day) {
      return;
    }
    _cashEntryDate = date;
    notifyListeners();
  }

  void setCashRemarks(String remarks) {
    if (_cashRemarks == remarks) return;
    _cashRemarks = remarks;
    notifyListeners();
  }

  void setActiveNozzleIndex(int index) {
    if (index == _activeNozzleIndex) return;
    if (index >= 0 && index < nozzleNames.length) {
      _activeNozzleIndex = index;
      notifyListeners();
    }
  }

  void updateNozzleReadings({
    required String nozzleName,
    required double opening,
    required double closing,
  }) {
    final form = _nozzleForms[nozzleName];
    if (form != null) {
      form.openingReading = opening;
      form.closingReading = closing;
      notifyListeners();
    }
  }

  void updateNozzleNonCash({
    required String nozzleName,
    double? card,
    double? upi,
    double? otherExp,
    String? remark,
  }) {
    final form = _nozzleForms[nozzleName];
    if (form != null) {
      if (card != null) form.cardAmount = card;
      if (upi != null) form.upiAmount = upi;
      if (otherExp != null) form.otherExpAmount = otherExp;
      if (remark != null) form.otherExpRemark = remark;
      notifyListeners();
    }
  }

  void updateNozzleDenomination({
    required String nozzleName,
    required String denomKey,
    required int count,
  }) {
    final form = _nozzleForms[nozzleName];
    if (form != null) {
      form.denominations[denomKey] = count;
      notifyListeners();
    }
  }

  void resetCashForm() {
    _cashRemarks = '';
    for (final form in _nozzleForms.values) {
      form.reset();
    }
    _activeNozzleIndex = 0;
    notifyListeners();
  }

  Future<void> submitCashVerification() async {
    if (_cashSiteId.trim().isEmpty ||
        !_sites.any((s) => s.id == _cashSiteId)) {
      throw Exception(
        'No outlet site assigned. Ask Admin to add/assign sites in Admin Menu > Site Masters and Users.',
      );
    }
    _isSubmittingCash = true;
    _error = null;
    notifyListeners();

    try {
      final selectedSite = _sites.firstWhere((s) => s.id == _cashSiteId);
      try {
        await _service.ensureUserSiteExists(
          selectedSite,
          userId: _currentUserId,
        );
      } catch (_) {
        // Ignore on offline/mocked services where site row already exists.
      }

      final now = DateTime.now();
      final timeStr =
          '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}:${now.second.toString().padLeft(2, '0')}';

      final header = {
        'site_id': _cashSiteId,
        'entry_date': _cashEntryDate.toIso8601String().split('T').first,
        'entry_time': timeStr,
        'manual_status': computedManualStatus,
        'total_sales': totalSales,
        'total_cash': totalCash,
        'total_card': totalCard,
        'total_upi': totalUpi,
        'total_other_exp': totalOtherExp,
        'net_difference': overallNetDifference,
        'remarks': _cashRemarks.isNotEmpty ? _cashRemarks : null,
      };

      final List<Map<String, dynamic>> nozzlesList = [];
      for (final name in nozzleNames) {
        final form = _nozzleForms[name]!;
        nozzlesList.add({
          'nozzle_name': name,
          'opening_reading': form.openingReading,
          'closing_reading': form.closingReading,
          'card_amount': form.cardAmount,
          'upi_amount': form.upiAmount,
          'other_exp_amount': form.otherExpAmount,
          'other_exp_remark': form.otherExpRemark.isNotEmpty ? form.otherExpRemark : null,
          'denominations': form.denominations,
          'cash_total': form.cashTotal,
          'difference': form.difference,
        });
      }

      final created = await _service.submitCashVerification(
        header,
        nozzlesList,
        userId: _currentUserId,
      );
      _history.insert(0, created);
      resetCashForm();
    } catch (e) {
      _error = 'Failed to submit cash verification: $e';
      rethrow;
    } finally {
      _isSubmittingCash = false;
      notifyListeners();
    }
  }

  Future<void> deleteVerification(String id) async {
    try {
      await _service.deleteVerification(id, userId: _currentUserId);
      _history = _history.where((v) => v.id != id).toList();
      notifyListeners();
    } catch (e) {
      _error = 'Failed to delete verification: $e';
      rethrow;
    }
  }

  /// Clears all user-scoped sites, complaints, cash history, and subscriptions (e.g., on sign-out).
  void reset() {
    _realtimeDebounce?.cancel();
    _subscription?.unsubscribe();
    _subscription = null;
    _sites = const [];
    _allComplaints = [];
    _history = [];
    _hasInitialized = false;
    _isInitializing = false;
    _isLoading = false;
    _isSubmittingCash = false;
    _error = null;
    _currentUserId = null;
    _cashSiteId = '';
    _filterSiteId = 'ALL';
    _filterPriority = 'ALL';
    _filterStatus = 'ALL';
    _searchQuery = '';
    _invalidateComplaintsCache(includeBreakdowns: true);
    resetCashForm();
  }

  @override
  void dispose() {
    _realtimeDebounce?.cancel();
    _subscription?.unsubscribe();
    super.dispose();
  }
}
