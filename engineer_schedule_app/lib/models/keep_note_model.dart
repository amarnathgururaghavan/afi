import 'package:flutter/material.dart';

/// Pastel color swatches styled to pair with the Deep Forest Green & Silver UI.
class KeepNoteColorStyle {
  final String key;
  final String label;
  final Color background;
  final Color border;
  final Color dotColor;

  const KeepNoteColorStyle({
    required this.key,
    required this.label,
    required this.background,
    required this.border,
    required this.dotColor,
  });

  static const String defaultKey = 'default';
  static const String mintKey = 'mint';
  static const String amberKey = 'amber';
  static const String skyKey = 'sky';
  static const String roseKey = 'rose';
  static const String lavenderKey = 'lavender';

  static const List<KeepNoteColorStyle> palette = [
    KeepNoteColorStyle(
      key: defaultKey,
      label: 'Classic',
      background: Colors.white,
      border: Color(0xFFE2E8F0),
      dotColor: Color(0xFFCBD5E1),
    ),
    KeepNoteColorStyle(
      key: mintKey,
      label: 'Mint',
      background: Color(0xFFECFDF5),
      border: Color(0xFFA7F3D0),
      dotColor: Color(0xFF10B981),
    ),
    KeepNoteColorStyle(
      key: amberKey,
      label: 'Amber',
      background: Color(0xFFFFFBEB),
      border: Color(0xFFFDE68A),
      dotColor: Color(0xFFF59E0B),
    ),
    KeepNoteColorStyle(
      key: skyKey,
      label: 'Sky',
      background: Color(0xFFF0F9FF),
      border: Color(0xFFBAE6FD),
      dotColor: Color(0xFF0EA5E9),
    ),
    KeepNoteColorStyle(
      key: roseKey,
      label: 'Rose',
      background: Color(0xFFFFF1F2),
      border: Color(0xFFFECDD3),
      dotColor: Color(0xFFF43F5E),
    ),
    KeepNoteColorStyle(
      key: lavenderKey,
      label: 'Lavender',
      background: Color(0xFFF5F3FF),
      border: Color(0xFFDDD6FE),
      dotColor: Color(0xFF8B5CF6),
    ),
  ];

  static KeepNoteColorStyle of(String key) {
    for (final item in palette) {
      if (item.key == key) return item;
    }
    return palette.first;
  }
}

/// Quick Keep-style note model stored in `public.keep_notes`.
class KeepNote {
  final String id;
  final String userId;
  final String authorName;
  final String title;
  final String content;
  final String color;
  final bool isPinned;
  final bool isShared;
  final DateTime createdAt;
  final DateTime updatedAt;

  const KeepNote({
    required this.id,
    required this.userId,
    required this.authorName,
    required this.title,
    required this.content,
    this.color = KeepNoteColorStyle.defaultKey,
    this.isPinned = false,
    this.isShared = true,
    required this.createdAt,
    required this.updatedAt,
  });

  factory KeepNote.fromJson(Map<String, dynamic> json) {
    return KeepNote(
      id: json['id']?.toString() ?? '',
      userId: json['user_id']?.toString() ?? '',
      authorName: json['author_name']?.toString() ?? '',
      title: json['title']?.toString() ?? '',
      content: json['content']?.toString() ?? '',
      color: json['color']?.toString() ?? KeepNoteColorStyle.defaultKey,
      isPinned: json['is_pinned'] == true,
      isShared: json['is_shared'] != false,
      createdAt: json['created_at'] != null
          ? DateTime.parse(json['created_at'].toString()).toLocal()
          : DateTime.now(),
      updatedAt: json['updated_at'] != null
          ? DateTime.parse(json['updated_at'].toString()).toLocal()
          : DateTime.now(),
    );
  }

  Map<String, dynamic> toInsertJson() {
    return {
      if (userId.isNotEmpty) 'user_id': userId,
      'author_name': authorName.trim(),
      'title': title.trim(),
      'content': content.trim(),
      'color': color,
      'is_pinned': isPinned,
      'is_shared': isShared,
    };
  }

  Map<String, dynamic> toUpdateJson() {
    return {
      'title': title.trim(),
      'content': content.trim(),
      'color': color,
      'is_pinned': isPinned,
      'is_shared': isShared,
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    };
  }

  KeepNote copyWith({
    String? id,
    String? userId,
    String? authorName,
    String? title,
    String? content,
    String? color,
    bool? isPinned,
    bool? isShared,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return KeepNote(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      authorName: authorName ?? this.authorName,
      title: title ?? this.title,
      content: content ?? this.content,
      color: color ?? this.color,
      isPinned: isPinned ?? this.isPinned,
      isShared: isShared ?? this.isShared,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
