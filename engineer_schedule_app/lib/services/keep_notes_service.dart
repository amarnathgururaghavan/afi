import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/keep_note_model.dart';
import '../utils/constants.dart';

/// Service handling Supabase CRUD and Realtime subscriptions for Keep Notes.
class KeepNotesService {
  final SupabaseClient _client;

  KeepNotesService({SupabaseClient? client})
      : _client = client ?? Supabase.instance.client;

  Future<List<KeepNote>> fetchNotes() async {
    try {
      final response = await _client
          .from(DbTables.keepNotes)
          .select('*')
          .order('is_pinned', ascending: false)
          .order('updated_at', ascending: false);

      return (response as List)
          .map((row) => KeepNote.fromJson(Map<String, dynamic>.from(row)))
          .toList();
    } catch (e) {
      debugPrint('Error fetching keep notes: $e');
      throw Exception('Failed to fetch keep notes: $e');
    }
  }

  Future<KeepNote> createNote(KeepNote note) async {
    try {
      final response = await _client
          .from(DbTables.keepNotes)
          .insert(note.toInsertJson())
          .select()
          .single();
      return KeepNote.fromJson(Map<String, dynamic>.from(response));
    } catch (e) {
      debugPrint('Error creating keep note: $e');
      throw Exception('Failed to create keep note: $e');
    }
  }

  Future<KeepNote> updateNote(KeepNote note) async {
    try {
      final response = await _client
          .from(DbTables.keepNotes)
          .update(note.toUpdateJson())
          .eq('id', note.id)
          .select()
          .single();
      return KeepNote.fromJson(Map<String, dynamic>.from(response));
    } catch (e) {
      debugPrint('Error updating keep note: $e');
      throw Exception('Failed to update keep note: $e');
    }
  }

  Future<void> deleteNote(String id) async {
    try {
      await _client.from(DbTables.keepNotes).delete().eq('id', id);
    } catch (e) {
      debugPrint('Error deleting keep note: $e');
      throw Exception('Failed to delete keep note: $e');
    }
  }

  RealtimeChannel subscribeToNotes(void Function() onUpdate) {
    final channel = _client.channel('keep-notes-realtime');
    channel.onPostgresChanges(
      event: PostgresChangeEvent.all,
      schema: 'public',
      table: DbTables.keepNotes,
      callback: (payload) {
        onUpdate();
      },
    );
    channel.subscribe();
    return channel;
  }
}
