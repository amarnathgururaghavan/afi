import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/keep_note_model.dart';
import '../services/keep_notes_service.dart';

/// State provider for Notes > Keep Notes with cached filters and Realtime sync.
class KeepNotesProvider extends ChangeNotifier {
  final KeepNotesService _service;
  RealtimeChannel? _subscription;
  Timer? _realtimeDebounce;

  KeepNotesProvider({KeepNotesService? service})
      : _service = service ?? KeepNotesService();

  List<KeepNote> _allNotes = [];
  bool _isLoading = false;
  bool _isInitializing = false;
  bool _hasInitialized = false;
  String? _error;
  String? _currentUserId;

  String _searchQuery = '';
  String _filterScope = 'ALL'; // ALL, PINNED, MINE, SHARED
  String _filterColor = 'ALL';

  List<KeepNote>? _cachedFiltered;
  List<KeepNote>? _cachedPinned;
  List<KeepNote>? _cachedOthers;

  bool get isLoading => _isLoading;
  String? get error => _error;
  List<KeepNote> get allNotes => List.unmodifiable(_allNotes);
  String get searchQuery => _searchQuery;
  String get filterScope => _filterScope;
  String get filterColor => _filterColor;
  int get totalCount => _allNotes.length;
  int get pinnedTotalCount => _allNotes.where((n) => n.isPinned).length;

  void _invalidateCaches() {
    _cachedFiltered = null;
    _cachedPinned = null;
    _cachedOthers = null;
  }

  List<KeepNote> get filteredNotes {
    if (_cachedFiltered != null) return _cachedFiltered!;
    final q = _searchQuery.trim().toLowerCase();

    final list = _allNotes.where((note) {
      switch (_filterScope) {
        case 'PINNED':
          if (!note.isPinned) return false;
          break;
        case 'MINE':
          if (_currentUserId != null &&
              _currentUserId!.isNotEmpty &&
              note.userId != _currentUserId) {
            return false;
          }
          break;
        case 'SHARED':
          if (!note.isShared) return false;
          break;
      }

      if (_filterColor != 'ALL' && note.color != _filterColor) {
        return false;
      }

      if (q.isNotEmpty) {
        final match = note.title.toLowerCase().contains(q) ||
            note.content.toLowerCase().contains(q) ||
            note.authorName.toLowerCase().contains(q);
        if (!match) return false;
      }
      return true;
    }).toList();

    list.sort((a, b) {
      if (a.isPinned != b.isPinned) {
        return a.isPinned ? -1 : 1;
      }
      return b.updatedAt.compareTo(a.updatedAt);
    });

    _cachedFiltered = List.unmodifiable(list);
    return _cachedFiltered!;
  }

  List<KeepNote> get pinnedNotes {
    return _cachedPinned ??=
        List.unmodifiable(filteredNotes.where((n) => n.isPinned));
  }

  List<KeepNote> get otherNotes {
    return _cachedOthers ??=
        List.unmodifiable(filteredNotes.where((n) => !n.isPinned));
  }

  Future<void> initialize({String? userId}) async {
    final userChanged = userId != null && userId != _currentUserId;
    if (userId != null) _currentUserId = userId;

    if (!userChanged && (_hasInitialized || _isInitializing)) return;

    _isInitializing = true;
    try {
      await loadNotes(silent: _hasInitialized && _allNotes.isNotEmpty);
      _hasInitialized = true;

      if (_subscription == null) {
        try {
          _subscription = _service.subscribeToNotes(() {
            _realtimeDebounce?.cancel();
            _realtimeDebounce = Timer(const Duration(milliseconds: 350), () {
              loadNotes(silent: true);
            });
          });
        } catch (e) {
          debugPrint('Keep notes realtime subscription unavailable: $e');
        }
      }
    } finally {
      _isInitializing = false;
    }
  }

  Future<void> loadNotes({bool silent = false}) async {
    if (!silent) {
      _isLoading = true;
      _error = null;
      notifyListeners();
    }

    try {
      _allNotes = await _service.fetchNotes();
      _error = null;
      _invalidateCaches();
    } catch (e) {
      _error = e.toString().replaceAll('Exception: ', '');
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> addNote({
    required String title,
    required String content,
    required String authorName,
    required String userId,
    String color = KeepNoteColorStyle.defaultKey,
    bool isPinned = false,
    bool isShared = true,
  }) async {
    final now = DateTime.now();
    final newNote = KeepNote(
      id: '',
      userId: userId,
      authorName: authorName.trim(),
      title: title.trim(),
      content: content.trim(),
      color: color,
      isPinned: isPinned,
      isShared: isShared,
      createdAt: now,
      updatedAt: now,
    );

    final created = await _service.createNote(newNote);
    _allNotes = [created, ..._allNotes];
    _invalidateCaches();
    notifyListeners();
  }

  Future<void> updateNote(KeepNote updated) async {
    final saved = await _service.updateNote(updated);
    final idx = _allNotes.indexWhere((n) => n.id == saved.id);
    if (idx != -1) {
      _allNotes = List<KeepNote>.from(_allNotes)..[idx] = saved;
    } else {
      _allNotes = [saved, ..._allNotes];
    }
    _invalidateCaches();
    notifyListeners();
  }

  Future<void> togglePin(KeepNote note) async {
    await updateNote(note.copyWith(isPinned: !note.isPinned));
  }

  Future<void> changeColor(KeepNote note, String newColor) async {
    if (note.color == newColor) return;
    await updateNote(note.copyWith(color: newColor));
  }

  Future<void> deleteNote(String id) async {
    await _service.deleteNote(id);
    _allNotes = _allNotes.where((n) => n.id != id).toList();
    _invalidateCaches();
    notifyListeners();
  }

  void setSearchQuery(String query) {
    if (_searchQuery == query) return;
    _searchQuery = query;
    _invalidateCaches();
    notifyListeners();
  }

  void setFilterScope(String scope) {
    if (_filterScope == scope) return;
    _filterScope = scope;
    _invalidateCaches();
    notifyListeners();
  }

  void setFilterColor(String colorKey) {
    if (_filterColor == colorKey) return;
    _filterColor = colorKey;
    _invalidateCaches();
    notifyListeners();
  }

  void clearFilters() {
    if (_searchQuery.isEmpty &&
        _filterScope == 'ALL' &&
        _filterColor == 'ALL') {
      return;
    }
    _searchQuery = '';
    _filterScope = 'ALL';
    _filterColor = 'ALL';
    _invalidateCaches();
    notifyListeners();
  }

  void reset() {
    _allNotes = [];
    _isLoading = false;
    _isInitializing = false;
    _hasInitialized = false;
    _error = null;
    _currentUserId = null;
    _searchQuery = '';
    _filterScope = 'ALL';
    _filterColor = 'ALL';
    _invalidateCaches();
    _realtimeDebounce?.cancel();
    _realtimeDebounce = null;
    _subscription?.unsubscribe();
    _subscription = null;
    notifyListeners();
  }

  @override
  void dispose() {
    _realtimeDebounce?.cancel();
    _subscription?.unsubscribe();
    super.dispose();
  }
}
