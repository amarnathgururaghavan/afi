import 'package:flutter/material.dart';
import '../models/profile_model.dart';
import '../models/schedule_model.dart';
import '../services/schedule_repository.dart';
import '../services/site_master_service.dart';
import '../services/supabase_service.dart';
import '../utils/constants.dart';

class ScheduleProvider extends ChangeNotifier {
  final ScheduleRepository _repository;
  final SupabaseService? _supabaseService;
  final SiteMasterService? _siteMasterService;

  ScheduleProvider({
    ScheduleRepository? repository,
    SupabaseService? supabaseService,
    SiteMasterService? siteMasterService,
  })  : _repository = repository ?? SupabaseService(),
        _supabaseService = supabaseService,
        _siteMasterService = siteMasterService;

  SupabaseService? _resolveSupabaseService() {
    if (_supabaseService != null) return _supabaseService;
    try {
      return SupabaseService();
    } catch (_) {
      return null;
    }
  }

  SiteMasterService? _resolveSiteMasterService() {
    if (_siteMasterService != null) return _siteMasterService;
    try {
      return SiteMasterService();
    } catch (_) {
      return null;
    }
  }

  Future<List<String>?> _fetchMasterOrScheduleSites() async {
    final master = _resolveSiteMasterService();
    if (master != null) {
      try {
        final entries = await master.fetchSites();
        final names = <String>[];
        final seen = <String>{};
        for (final entry in entries) {
          if (!entry.isActive || !entry.isSchedule) continue;
          final upper = entry.scheduleName.trim().toUpperCase();
          if (upper.isNotEmpty && seen.add(upper)) {
            names.add(upper);
          }
        }
        if (names.isNotEmpty) {
          if (!seen.contains('LEAVE')) names.add('LEAVE');
          return names;
        }
      } catch (_) {
        // Fallback to schedule_sites table when site_master is unavailable (e.g. offline/tests).
      }
    }
    final supa = _resolveSupabaseService();
    if (supa == null) return null;
    return supa
        .getScheduleSites()
        .then<List<String>?>((v) => v)
        .catchError((_) => null);
  }

  List<ScheduleModel> _schedules = [];
  List<ProfileModel> _profiles = [];
  List<String> _scheduleSites = List<String>.from(kPredefinedSites);
  List<ScheduleModel>? _cachedFilteredSchedules;
  List<String>? _cachedUniqueEngineers;
  List<String>? _cachedUniqueSites;
  bool _isLoading = false;
  String? _error;
  String? _filterEngineerName;
  String? _filterSiteName;
  DateTime _focusedDate = DateTime.now();

  // Track the last load parameters so we can reload after mutations.
  bool _lastIsAdmin = false;
  String? _lastUserId;

  void _invalidateFilterCache() {
    _cachedFilteredSchedules = null;
  }

  void _invalidateAllCaches() {
    _cachedFilteredSchedules = null;
    _cachedUniqueEngineers = null;
    _cachedUniqueSites = null;
  }

  // ── Getters ──────────────────────────────────────────────────────────────

  /// Returns the cached schedule list filtered by the current engineer-name
  /// and site-name filters so repeated per-cell lookups (e.g. TableCalendar) are O(1).
  List<ScheduleModel> get schedules {
    if (_cachedFilteredSchedules != null) {
      return _cachedFilteredSchedules!;
    }
    final engFilter = _filterEngineerName?.trim().toLowerCase();
    final siteFilter = _filterSiteName?.trim().toLowerCase();
    if ((engFilter == null || engFilter.isEmpty) &&
        (siteFilter == null || siteFilter.isEmpty)) {
      _cachedFilteredSchedules = List.unmodifiable(_schedules);
      return _cachedFilteredSchedules!;
    }

    _cachedFilteredSchedules = List.unmodifiable(
      _schedules.where((s) {
        if (engFilter != null &&
            engFilter.isNotEmpty &&
            s.engineerName.toLowerCase() != engFilter) {
          return false;
        }
        if (siteFilter != null &&
            siteFilter.isNotEmpty &&
            s.siteName.toLowerCase() != siteFilter) {
          return false;
        }
        return true;
      }),
    );
    return _cachedFilteredSchedules!;
  }

  List<ScheduleModel> get allSchedules => _schedules;

  List<ProfileModel> get profiles => _profiles;

  List<String> get scheduleSites => List.unmodifiable(_scheduleSites);

  bool get isLoading => _isLoading;

  String? get error => _error;

  String? get filterEngineerName => _filterEngineerName;

  String? get filterSiteName => _filterSiteName;

  DateTime get focusedDate => _focusedDate;

  /// Distinct engineer names from both profiles (for admins) and schedules, sorted.
  List<String> get uniqueEngineerNames {
    if (_cachedUniqueEngineers != null) {
      return _cachedUniqueEngineers!;
    }
    final names = <String>{};
    for (final p in _profiles) {
      final n = p.fullName.trim();
      if (n.isNotEmpty) {
        names.add(n);
      }
    }
    for (final s in _schedules) {
      final n = s.engineerName.trim();
      if (n.isNotEmpty) {
        names.add(n);
      }
    }
    final list = names.toList()..sort();
    _cachedUniqueEngineers = List.unmodifiable(list);
    return _cachedUniqueEngineers!;
  }

  /// Distinct site names from the unfiltered schedule list, sorted.
  List<String> get uniqueSiteNames {
    if (_cachedUniqueSites != null) {
      return _cachedUniqueSites!;
    }
    final sites = _schedules.map((s) => s.siteName).toSet().toList()..sort();
    _cachedUniqueSites = List.unmodifiable(sites);
    return _cachedUniqueSites!;
  }

  /// Checks if a schedule already exists for the given [engineerId] or [engineerName] on [date].
  /// Ignores the schedule with [excludeScheduleId] (for editing).
  bool hasScheduleOnDate({
    required DateTime date,
    String? engineerId,
    String? engineerName,
    String? excludeScheduleId,
  }) {
    final targetY = date.year;
    final targetM = date.month;
    final targetD = date.day;

    return _schedules.any((s) {
      if (excludeScheduleId != null && s.id == excludeScheduleId) {
        return false;
      }
      final sDate = s.scheduleDate;
      if (sDate.year != targetY || sDate.month != targetM || sDate.day != targetD) {
        return false;
      }

      // Check match by user ID or engineer name
      if (engineerId != null && engineerId.isNotEmpty && s.userId == engineerId) {
        return true;
      }
      if (engineerName != null &&
          engineerName.trim().isNotEmpty &&
          s.engineerName.trim().toLowerCase() == engineerName.trim().toLowerCase()) {
        return true;
      }
      return false;
    });
  }

  /// Returns the existing schedule on [date] for [engineerId] or [engineerName], if any.
  ScheduleModel? getScheduleOnDate({
    required DateTime date,
    String? engineerId,
    String? engineerName,
    String? excludeScheduleId,
  }) {
    final targetY = date.year;
    final targetM = date.month;
    final targetD = date.day;

    for (final s in _schedules) {
      if (excludeScheduleId != null && s.id == excludeScheduleId) continue;
      final sDate = s.scheduleDate;
      if (sDate.year != targetY || sDate.month != targetM || sDate.day != targetD) {
        continue;
      }
      if (engineerId != null && engineerId.isNotEmpty && s.userId == engineerId) {
        return s;
      }
      if (engineerName != null &&
          engineerName.trim().isNotEmpty &&
          s.engineerName.trim().toLowerCase() == engineerName.trim().toLowerCase()) {
        return s;
      }
    }
    return null;
  }

  /// Finds the next available date (starting from [startDate]) that does NOT already have
  /// a schedule for the given [engineerId] / [engineerName].
  DateTime getNextAvailableDate({
    required DateTime startDate,
    String? engineerId,
    String? engineerName,
    String? excludeScheduleId,
  }) {
    DateTime candidate = DateTime(startDate.year, startDate.month, startDate.day);
    int iterations = 0;
    while (iterations < 365) {
      if (!hasScheduleOnDate(
        date: candidate,
        engineerId: engineerId,
        engineerName: engineerName,
        excludeScheduleId: excludeScheduleId,
      )) {
        return candidate;
      }
      candidate = candidate.add(const Duration(days: 1));
      iterations++;
    }
    return candidate;
  }

  // ── Load methods ─────────────────────────────────────────────────────────

  /// Loads schedules, sites, and profiles in parallel. Admins get all schedules;
  /// regular users get only their own (identified by [userId]).
  Future<void> loadSchedules({
    required bool isAdmin,
    String? userId,
    bool silent = false,
  }) async {
    if (!silent || _schedules.isEmpty) {
      _isLoading = true;
      _error = null;
      notifyListeners();
    }
    _lastIsAdmin = isAdmin;
    _lastUserId = userId;

    try {
      final sitesFuture = _fetchMasterOrScheduleSites();

      if (isAdmin) {
        final schedulesFuture = _repository.getAllSchedules();
        final supa = _resolveSupabaseService();
        final profilesFuture = supa != null
            ? supa.getAllProfiles().catchError((_) => <ProfileModel>[])
            : Future<List<ProfileModel>>.value(const []);

        final results = await Future.wait([
          sitesFuture,
          schedulesFuture,
          profilesFuture,
        ]);

        final fetchedSites = results[0] as List<String>?;
        if (fetchedSites != null) {
          _scheduleSites = fetchedSites;
        }
        _schedules = results[1] as List<ScheduleModel>;
        final fetchedProfiles = results[2] as List<ProfileModel>;
        if (fetchedProfiles.isNotEmpty) {
          _profiles = fetchedProfiles;
        }
      } else if (userId != null && userId.isNotEmpty) {
        final results = await Future.wait([
          sitesFuture,
          _repository.getSchedulesForUser(userId),
        ]);
        final fetchedSites = results[0] as List<String>?;
        if (fetchedSites != null) {
          _scheduleSites = fetchedSites;
        }
        _schedules = results[1] as List<ScheduleModel>;
        _profiles = [];
      } else {
        final fetchedSites = await sitesFuture;
        if (fetchedSites != null) {
          _scheduleSites = fetchedSites;
        }
        _schedules = [];
        _profiles = [];
      }
      _error = null;
      _invalidateAllCaches();
    } catch (e) {
      _error = e.toString();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Updates the cached Schedule site dropdown immediately from Site Master edits.
  void applyMasterScheduleSites(Iterable<String> scheduleSiteNames) {
    final next = <String>[];
    final seen = <String>{};
    for (final raw in scheduleSiteNames) {
      final upper = raw.trim().toUpperCase();
      if (upper.isNotEmpty && seen.add(upper)) {
        next.add(upper);
      }
    }
    if (next.isEmpty) return;
    if (!seen.contains('LEAVE')) next.add('LEAVE');
    _scheduleSites = next;
    if (_filterSiteName != null &&
        !_scheduleSites.any(
          (s) => s.toUpperCase() == _filterSiteName!.toUpperCase(),
        )) {
      _filterSiteName = null;
      _invalidateFilterCache();
    }
    notifyListeners();
  }

  /// Reloads active schedule sites from Site Master (falling back to schedule_sites).
  Future<void> loadScheduleSites() async {
    try {
      final fetched = await _fetchMasterOrScheduleSites();
      if (fetched != null && fetched.isNotEmpty) {
        _scheduleSites = fetched;
      }
      if (_filterSiteName != null &&
          !_scheduleSites.any(
            (s) => s.toUpperCase() == _filterSiteName!.toUpperCase(),
          )) {
        _filterSiteName = null;
        _invalidateFilterCache();
      }
      notifyListeners();
    } catch (e) {
      rethrow;
    }
  }

  /// Adds a new schedule site in Supabase and refreshes local list.
  Future<void> addScheduleSite(String siteName) async {
    final supa = _resolveSupabaseService();
    if (supa == null) {
      throw Exception('Supabase service is unavailable.');
    }
    final added = await supa.addScheduleSite(siteName);
    if (!_scheduleSites.contains(added)) {
      _scheduleSites = [..._scheduleSites, added];
      notifyListeners();
    }
  }

  /// Deletes a schedule site from Supabase and refreshes local list.
  Future<void> deleteScheduleSite(String siteName) async {
    final supa = _resolveSupabaseService();
    if (supa == null) {
      throw Exception('Supabase service is unavailable.');
    }
    final normalized = siteName.trim().toUpperCase();
    await supa.deleteScheduleSite(normalized);
    _scheduleSites = _scheduleSites.where((s) => s != normalized).toList();
    if (_filterSiteName?.toUpperCase() == normalized) {
      _filterSiteName = null;
    }
    notifyListeners();
  }

  /// Loads schedules within a date range. Admins see all; users see their own.
  Future<void> loadSchedulesByDateRange(
    DateTime start,
    DateTime end, {
    required bool isAdmin,
    String? userId,
  }) async {
    _isLoading = true;
    _error = null;
    _lastIsAdmin = isAdmin;
    _lastUserId = userId;
    notifyListeners();

    try {
      if (isAdmin) {
        _schedules = await _repository.getSchedulesByDateRange(start, end);
      } else if (userId != null && userId.isNotEmpty) {
        _schedules = await _repository.getSchedulesByDateRange(
          start,
          end,
          userId: userId,
        );
      } else {
        _schedules = [];
      }
    } catch (e) {
      _error = e.toString();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  // ── CRUD methods (admin only) ────────────────────────────────────────────

  /// Creates a new schedule entry. Returns `true` on success.
  Future<bool> addSchedule(ScheduleModel schedule) async {
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      await _repository.createSchedule(schedule);
      await loadSchedules(isAdmin: _lastIsAdmin, userId: _lastUserId);
      return true;
    } catch (e) {
      _error = e.toString();
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }

  /// Updates an existing schedule entry. Returns `true` on success.
  Future<bool> updateSchedule(ScheduleModel schedule) async {
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      await _repository.updateSchedule(schedule);
      await loadSchedules(isAdmin: _lastIsAdmin, userId: _lastUserId);
      return true;
    } catch (e) {
      _error = e.toString();
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }

  /// Deletes a schedule entry by [id]. Returns `true` on success.
  Future<bool> deleteSchedule(String id) async {
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      await _repository.deleteSchedule(id);
      await loadSchedules(isAdmin: _lastIsAdmin, userId: _lastUserId);
      return true;
    } catch (e) {
      _error = e.toString();
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }

  // ── Filter methods ───────────────────────────────────────────────────────

  void setFilterEngineerName(String? name) {
    if (_filterEngineerName == name) return;
    _filterEngineerName = name;
    _invalidateFilterCache();
    notifyListeners();
  }

  void setFilterSiteName(String? site) {
    if (_filterSiteName == site) return;
    _filterSiteName = site;
    _invalidateFilterCache();
    notifyListeners();
  }

  void setFocusedDate(DateTime date) {
    if (_focusedDate.year == date.year &&
        _focusedDate.month == date.month &&
        _focusedDate.day == date.day) {
      return;
    }
    _focusedDate = date;
    notifyListeners();
  }

  void clearFilters() {
    if (_filterEngineerName == null && _filterSiteName == null) return;
    _filterEngineerName = null;
    _filterSiteName = null;
    _invalidateFilterCache();
    notifyListeners();
  }

  /// Resets in-memory schedules and filters (e.g., on sign-out).
  void reset() {
    _schedules = [];
    _profiles = [];
    _error = null;
    _filterEngineerName = null;
    _filterSiteName = null;
    _focusedDate = DateTime.now();
    _lastIsAdmin = false;
    _lastUserId = null;
    _invalidateAllCaches();
    notifyListeners();
  }

  // ── Helpers ──────────────────────────────────────────────────────────────

  /// Returns filtered schedules whose date matches [date] (year-month-day).
  List<ScheduleModel> getSchedulesForDate(DateTime date) {
    return schedules.where((s) {
      return s.scheduleDate.year == date.year &&
          s.scheduleDate.month == date.month &&
          s.scheduleDate.day == date.day;
    }).toList();
  }

  /// Returns filtered schedules for the ISO week containing [referenceDate]
  /// (Monday through Sunday).
  List<ScheduleModel> getSchedulesForWeek(DateTime referenceDate) {
    final monday =
        referenceDate.subtract(Duration(days: referenceDate.weekday - 1));
    final startOfWeek = DateTime(monday.year, monday.month, monday.day);
    final endOfWeek = startOfWeek.add(
      const Duration(days: 6, hours: 23, minutes: 59, seconds: 59),
    );

    return schedules.where((s) {
      return !s.scheduleDate.isBefore(startOfWeek) &&
          !s.scheduleDate.isAfter(endOfWeek);
    }).toList();
  }
}
