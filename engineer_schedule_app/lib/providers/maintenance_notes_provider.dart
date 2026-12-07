import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/maintenance_note_model.dart';
import '../services/maintenance_notes_service.dart';

/// Represents a grouped site cluster of maintenance notes with summary metrics.
class SiteNotesGroup {
  final String siteName;
  final List<MaintenanceNote> notes;

  const SiteNotesGroup({
    required this.siteName,
    required this.notes,
  });

  int get totalCount => notes.length;
  int get openCount => notes.where((n) => !n.isClosed).length;
  int get closedCount => notes.where((n) => n.isClosed).length;
  int get sparePendingCount => notes.where((n) => n.isSparePending).length;
  int get approvalPendingCount => notes.where((n) => n.isApprovalPending).length;
}

class MaintenanceNotesProvider extends ChangeNotifier {
  final MaintenanceNotesService _service;
  RealtimeChannel? _subscription;
  Timer? _realtimeDebounce;

  MaintenanceNotesProvider({MaintenanceNotesService? service})
      : _service = service ?? MaintenanceNotesService();

  List<MaintenanceNote> _allNotes = [];
  bool _isLoading = false;
  bool _isInitializing = false;
  bool _hasInitialized = false;
  String? _error;

  // Track the last loaded role scope
  bool _lastIsAdmin = true;
  String? _lastUserId;

  // Filters & Search
  String _filterSite = 'ALL';
  String _filterStatus = 'ALL';
  bool _hideClosed = false;
  String _searchQuery = '';

  // Cached derived views so build/expand/scroll never re-sort or re-filter
  List<String>? _cachedNoteSites;
  List<MaintenanceNote>? _cachedFilteredNotes;
  List<SiteNotesGroup>? _cachedGroupedNotes;
  int? _cachedActiveCount;
  int? _cachedClosedCount;

  // Track expanded sites — by default all sites start in COLLAPSED view per user requirement
  final Set<String> _expandedSites = {};

  void _invalidateFilterCache() {
    _cachedFilteredNotes = null;
    _cachedGroupedNotes = null;
  }

  void _invalidateAllCaches() {
    _cachedNoteSites = null;
    _cachedActiveCount = null;
    _cachedClosedCount = null;
    _invalidateFilterCache();
  }

  // ─── Getters ────────────────────────────────────────────────────────────────
  bool get isLoading => _isLoading;
  String? get error => _error;
  List<MaintenanceNote> get allNotes => _allNotes;
  String get filterSite => _filterSite;
  String get filterStatus => _filterStatus;
  bool get hideClosed => _hideClosed;
  String get searchQuery => _searchQuery;

  /// Default is collapsed: returns true only if explicitly expanded by user.
  bool isSiteExpanded(String siteName) => _expandedSites.contains(siteName);

  /// Unique site names that currently have maintenance notes.
  List<String> get noteSites {
    if (_cachedNoteSites != null) return _cachedNoteSites!;
    final sites = _allNotes.map((n) => n.siteName).toSet().toList()..sort();
    _cachedNoteSites = List.unmodifiable(sites);
    return _cachedNoteSites!;
  }

  /// Filtered flat list of notes according to active filters and search query.
  List<MaintenanceNote> get filteredNotes {
    if (_cachedFilteredNotes != null) return _cachedFilteredNotes!;
    final q = _searchQuery.toLowerCase().trim();
    final hasQuery = q.isNotEmpty;
    final filterSiteLower =
        _filterSite != 'ALL' ? _filterSite.toLowerCase() : null;

    if (filterSiteLower == null &&
        _filterStatus == 'ALL' &&
        !_hideClosed &&
        !hasQuery) {
      _cachedFilteredNotes = List.unmodifiable(_allNotes);
      return _cachedFilteredNotes!;
    }

    _cachedFilteredNotes = List.unmodifiable(
      _allNotes.where((note) {
        if (filterSiteLower != null &&
            note.siteName.toLowerCase() != filterSiteLower) {
          return false;
        }
        if (_filterStatus != 'ALL' && note.status != _filterStatus) {
          return false;
        }
        if (_hideClosed && note.isClosed) {
          return false;
        }
        if (hasQuery) {
          final matchesComplaint = note.complaint.toLowerCase().contains(q);
          final matchesSite = note.siteName.toLowerCase().contains(q);
          final matchesStatus = note.status.toLowerCase().contains(q);
          final matchesCreator = note.createdBy.toLowerCase().contains(q);
          final matchesEditor = note.updatedBy.toLowerCase().contains(q);

          if (!matchesComplaint &&
              !matchesSite &&
              !matchesStatus &&
              !matchesCreator &&
              !matchesEditor) {
            return false;
          }
        }
        return true;
      }),
    );
    return _cachedFilteredNotes!;
  }

  /// Filtered notes grouped by Site Name, sorted with sites having most active issues first.
  List<SiteNotesGroup> get groupedNotesBySite {
    if (_cachedGroupedNotes != null) return _cachedGroupedNotes!;
    final filtered = filteredNotes;
    final Map<String, List<MaintenanceNote>> map = {};

    for (final note in filtered) {
      map.putIfAbsent(note.siteName, () => []).add(note);
    }

    // Sort notes within each group newest first
    for (final list in map.values) {
      list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    }

    final groups = map.entries
        .map((entry) => SiteNotesGroup(siteName: entry.key, notes: entry.value))
        .toList();

    // Sort groups: sites with open issues first, then alphabetically
    groups.sort((a, b) {
      final cmp = b.openCount.compareTo(a.openCount);
      if (cmp != 0) return cmp;
      return a.siteName.compareTo(b.siteName);
    });

    _cachedGroupedNotes = List.unmodifiable(groups);
    return _cachedGroupedNotes!;
  }

  int get totalActiveCount =>
      _cachedActiveCount ??= _allNotes.where((n) => !n.isClosed).length;
  int get totalClosedCount =>
      _cachedClosedCount ??= _allNotes.where((n) => n.isClosed).length;

  // ─── Initialization & Loading ───────────────────────────────────────────────

  Future<void> initialize({bool isAdmin = true, String? userId}) async {
    // Prevent duplicate concurrent or redundant initialization (e.g. Dashboard + embedded screen)
    if (_isInitializing) return;
    if (_hasInitialized &&
        _lastIsAdmin == isAdmin &&
        _lastUserId == userId) {
      return;
    }
    _isInitializing = true;
    _lastIsAdmin = isAdmin;
    _lastUserId = userId;
    try {
      await loadNotes(
        silent: _hasInitialized,
        isAdmin: isAdmin,
        userId: userId,
      );
      if (_subscription == null) {
        _setupRealtime();
      }
      _hasInitialized = true;
    } finally {
      _isInitializing = false;
    }
  }

  void _setupRealtime() {
    _subscription?.unsubscribe();
    try {
      _subscription = _service.subscribeToNotes(() {
        _realtimeDebounce?.cancel();
        _realtimeDebounce = Timer(const Duration(milliseconds: 300), () {
          loadNotes(silent: true, isAdmin: _lastIsAdmin, userId: _lastUserId);
        });
      });
    } catch (e) {
      debugPrint('Notes realtime subscription failed or unavailable: $e');
    }
  }

  /// Loads maintenance notes. If [isAdmin] is false, only loads notes for [userId].
  Future<void> loadNotes({
    bool silent = false,
    bool? isAdmin,
    String? userId,
  }) async {
    if (isAdmin != null) _lastIsAdmin = isAdmin;
    if (userId != null) _lastUserId = userId;

    if (!silent) {
      _isLoading = true;
      notifyListeners();
    }

    try {
      _allNotes = await _service.fetchNotes(
        isAdmin: _lastIsAdmin,
        userId: _lastUserId,
      );
      _error = null;
      _invalidateAllCaches();
    } catch (e) {
      _error = e.toString().replaceAll('Exception: ', '');
    } finally {
      if (!silent) {
        _isLoading = false;
      }
      notifyListeners();
    }
  }

  // ─── Filter & Search Mutators ───────────────────────────────────────────────

  void setFilterSite(String site) {
    if (_filterSite == site) return;
    _filterSite = site;
    _invalidateFilterCache();
    notifyListeners();
  }

  void setFilterStatus(String status) {
    if (_filterStatus == status) return;
    _filterStatus = status;
    _invalidateFilterCache();
    notifyListeners();
  }

  void toggleHideClosed() {
    _hideClosed = !_hideClosed;
    _invalidateFilterCache();
    notifyListeners();
  }

  void setSearchQuery(String query) {
    if (_searchQuery == query) return;
    _searchQuery = query;
    _invalidateFilterCache();
    notifyListeners();
  }

  void clearFilters() {
    if (_filterSite == 'ALL' &&
        _filterStatus == 'ALL' &&
        !_hideClosed &&
        _searchQuery.isEmpty) {
      return;
    }
    _filterSite = 'ALL';
    _filterStatus = 'ALL';
    _hideClosed = false;
    _searchQuery = '';
    _invalidateFilterCache();
    notifyListeners();
  }

  void toggleSiteExpanded(String siteName) {
    if (_expandedSites.contains(siteName)) {
      _expandedSites.remove(siteName);
    } else {
      _expandedSites.add(siteName);
    }
    notifyListeners();
  }

  void expandAll() {
    for (final note in _allNotes) {
      _expandedSites.add(note.siteName);
    }
    notifyListeners();
  }

  void collapseAll() {
    if (_expandedSites.isEmpty) return;
    _expandedSites.clear();
    notifyListeners();
  }

  // ─── CRUD Operations ────────────────────────────────────────────────────────

  Future<MaintenanceNote> addNote({
    required String siteName,
    required String complaint,
    required String status,
    required String userName,
    String? userId,
    int? siteId,
  }) async {
    _isLoading = true;
    notifyListeners();

    try {
      final now = DateTime.now();
      final newNote = MaintenanceNote(
        id: '',
        userId: userId ?? _lastUserId,
        siteId: siteId,
        siteName: siteName.trim().toUpperCase(),
        complaint: complaint.trim(),
        status: status,
        createdBy: userName.isNotEmpty ? userName : 'Engineer',
        updatedBy: userName.isNotEmpty ? userName : 'Engineer',
        createdAt: now,
        updatedAt: now,
      );

      final inserted = await _service.createNote(newNote);
      _allNotes.insert(0, inserted);
      _error = null;
      _invalidateAllCaches();
      return inserted;
    } catch (e) {
      _error = e.toString().replaceAll('Exception: ', '');
      rethrow;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<MaintenanceNote> updateNote({
    required String id,
    required String siteName,
    required String complaint,
    required String status,
    required String userName,
    String? userId,
    int? siteId,
    DateTime? createdAt,
    String? createdBy,
  }) async {
    _isLoading = true;
    notifyListeners();

    try {
      final noteToUpdate = MaintenanceNote(
        id: id,
        userId: userId ?? _lastUserId,
        siteId: siteId,
        siteName: siteName.trim().toUpperCase(),
        complaint: complaint.trim(),
        status: status,
        createdBy: createdBy ?? userName,
        updatedBy: userName.isNotEmpty ? userName : 'Engineer',
        createdAt: createdAt ?? DateTime.now(),
        updatedAt: DateTime.now(),
      );

      final updated = await _service.updateNote(noteToUpdate);
      final index = _allNotes.indexWhere((n) => n.id == id);
      if (index != -1) {
        _allNotes[index] = updated;
      }
      _error = null;
      _invalidateAllCaches();
      return updated;
    } catch (e) {
      _error = e.toString().replaceAll('Exception: ', '');
      rethrow;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> deleteNote(String id) async {
    final previousList = List<MaintenanceNote>.from(_allNotes);
    _allNotes.removeWhere((n) => n.id == id);
    _invalidateAllCaches();
    notifyListeners();

    try {
      await _service.deleteNote(id);
    } catch (e) {
      _allNotes = previousList;
      _error = e.toString().replaceAll('Exception: ', '');
      _invalidateAllCaches();
      notifyListeners();
      rethrow;
    }
  }

  /// Resets in-memory notes and subscription on sign-out.
  void reset() {
    _realtimeDebounce?.cancel();
    _subscription?.unsubscribe();
    _subscription = null;
    _allNotes = [];
    _expandedSites.clear();
    _error = null;
    _hasInitialized = false;
    _isInitializing = false;
    _filterSite = 'ALL';
    _filterStatus = 'ALL';
    _hideClosed = false;
    _searchQuery = '';
    _invalidateAllCaches();
    notifyListeners();
  }

  @override
  void dispose() {
    _realtimeDebounce?.cancel();
    _subscription?.unsubscribe();
    super.dispose();
  }
}
