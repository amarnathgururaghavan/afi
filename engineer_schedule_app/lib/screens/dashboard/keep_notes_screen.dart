import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../models/keep_note_model.dart';
import '../../models/user_permissions_model.dart';
import '../../providers/auth_provider.dart';
import '../../providers/keep_notes_provider.dart';
import '../../utils/constants.dart';

/// Google Keep-style notes screen under Notes > Keep Notes.
class KeepNotesScreen extends StatefulWidget {
  final bool isEmbedded;

  const KeepNotesScreen({
    super.key,
    this.isEmbedded = false,
  });

  @override
  State<KeepNotesScreen> createState() => _KeepNotesScreenState();
}

class _KeepNotesScreenState extends State<KeepNotesScreen> {
  static final DateFormat _dateFormat = DateFormat('dd MMM yyyy');
  final TextEditingController _searchController = TextEditingController();
  bool _isGridView = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final auth = context.read<AuthProvider>();
      context.read<KeepNotesProvider>().initialize(userId: auth.currentUserId);
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  String _getAuthorDisplayName(AuthProvider auth) {
    if (auth.profile?.fullName.isNotEmpty == true) {
      return auth.profile!.fullName;
    }
    if (auth.profile?.email.isNotEmpty == true) {
      return auth.profile!.email.split('@').first;
    }
    return 'User';
  }

  Future<void> _showKeepNoteDialog({KeepNote? note}) async {
    final formKey = GlobalKey<FormState>();
    final isEditing = note != null;
    final titleController = TextEditingController(text: note?.title ?? '');
    final contentController = TextEditingController(text: note?.content ?? '');
    String selectedColor = note?.color ?? KeepNoteColorStyle.defaultKey;
    bool isPinned = note?.isPinned ?? false;
    bool isShared = note?.isShared ?? true;
    bool isSaving = false;
    String? dialogError;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) {
        return StatefulBuilder(
          builder: (dialogCtx, setModalState) {
            final colorStyle = KeepNoteColorStyle.of(selectedColor);

            return Container(
              decoration: BoxDecoration(
                color: colorStyle.background,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(20),
                ),
              ),
              padding: EdgeInsets.only(
                left: 20,
                right: 20,
                top: 16,
                bottom: MediaQuery.of(dialogCtx).viewInsets.bottom + 20,
              ),
              child: Form(
                key: formKey,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Center(
                        child: Container(
                          width: 40,
                          height: 4,
                          margin: const EdgeInsets.only(bottom: 14),
                          decoration: BoxDecoration(
                            color: AppColors.silverBorder,
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                      ),
                      Row(
                        children: [
                          Container(
                            width: 36,
                            height: 36,
                            decoration: BoxDecoration(
                              color: AppColors.forestMint,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Icon(
                              isEditing
                                  ? Icons.edit_note_rounded
                                  : Icons.sticky_note_2_rounded,
                              color: AppColors.primary,
                              size: 20,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              isEditing ? 'Edit Keep Note' : 'New Keep Note',
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w700,
                                color: AppColors.primary,
                              ),
                            ),
                          ),
                          IconButton(
                            tooltip: isPinned ? 'Unpin note' : 'Pin note',
                            icon: Icon(
                              isPinned
                                  ? Icons.push_pin_rounded
                                  : Icons.push_pin_outlined,
                              color: isPinned
                                  ? AppColors.primary
                                  : AppColors.silverDark,
                            ),
                            onPressed: () {
                              setModalState(() => isPinned = !isPinned);
                            },
                          ),
                          IconButton(
                            icon: const Icon(Icons.close, size: 20),
                            onPressed: () => Navigator.of(sheetCtx).pop(),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),

                      // Title
                      TextFormField(
                        controller: titleController,
                        textCapitalization: TextCapitalization.sentences,
                        decoration: InputDecoration(
                          labelText: 'Title',
                          hintText: 'Note title...',
                          filled: true,
                          fillColor: Colors.white.withValues(alpha: 0.9),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),

                      // Note Body
                      TextFormField(
                        controller: contentController,
                        maxLines: 6,
                        minLines: 4,
                        textCapitalization: TextCapitalization.sentences,
                        decoration: InputDecoration(
                          labelText: 'Note *',
                          hintText: 'Write a quick reminder, spares list, or site note...',
                          alignLabelWithHint: true,
                          filled: true,
                          fillColor: Colors.white.withValues(alpha: 0.9),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        validator: (val) {
                          if ((val == null || val.trim().isEmpty) &&
                              titleController.text.trim().isEmpty) {
                            return 'Enter a title or note content';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 14),

                      // Color Palette
                      const Text(
                        'Note Color',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 10,
                        runSpacing: 8,
                        children: KeepNoteColorStyle.palette.map((c) {
                          final isSelected = selectedColor == c.key;
                          return Tooltip(
                            message: c.label,
                            child: InkWell(
                              onTap: () {
                                setModalState(() => selectedColor = c.key);
                              },
                              borderRadius: BorderRadius.circular(20),
                              child: Container(
                                width: 32,
                                height: 32,
                                decoration: BoxDecoration(
                                  color: c.key == KeepNoteColorStyle.defaultKey
                                      ? Colors.white
                                      : c.dotColor.withValues(alpha: 0.28),
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: isSelected
                                        ? AppColors.primary
                                        : c.border,
                                    width: isSelected ? 2.5 : 1.5,
                                  ),
                                ),
                                child: isSelected
                                    ? const Icon(
                                        Icons.check_rounded,
                                        size: 16,
                                        color: AppColors.primary,
                                      )
                                    : null,
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 12),

                      // Shared toggle
                      SwitchListTile.adaptive(
                        contentPadding: EdgeInsets.zero,
                        dense: true,
                        value: isShared,
                        activeTrackColor: AppColors.forestEmerald,
                        title: const Text(
                          'Share with Team',
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        subtitle: Text(
                          isShared
                              ? 'Visible to users with Keep Notes view access'
                              : 'Private — visible only to you',
                          style: const TextStyle(fontSize: 11.5),
                        ),
                        onChanged: (val) => setModalState(() => isShared = val),
                      ),

                      if (dialogError != null) ...[
                        const SizedBox(height: 8),
                        Text(
                          dialogError!,
                          style: const TextStyle(
                            color: AppColors.error,
                            fontSize: 12.5,
                          ),
                        ),
                      ],
                      const SizedBox(height: 14),

                      FilledButton.icon(
                        onPressed: isSaving
                            ? null
                            : () async {
                                if (!formKey.currentState!.validate()) return;
                                setModalState(() {
                                  isSaving = true;
                                  dialogError = null;
                                });

                                final auth = context.read<AuthProvider>();
                                final provider =
                                    context.read<KeepNotesProvider>();
                                final nav = Navigator.of(sheetCtx);
                                final messenger = ScaffoldMessenger.of(context);

                                try {
                                  if (isEditing) {
                                    await provider.updateNote(
                                      note.copyWith(
                                        title: titleController.text.trim(),
                                        content: contentController.text.trim(),
                                        color: selectedColor,
                                        isPinned: isPinned,
                                        isShared: isShared,
                                      ),
                                    );
                                  } else {
                                    await provider.addNote(
                                      title: titleController.text.trim(),
                                      content: contentController.text.trim(),
                                      authorName: _getAuthorDisplayName(auth),
                                      userId: auth.currentUserId,
                                      color: selectedColor,
                                      isPinned: isPinned,
                                      isShared: isShared,
                                    );
                                  }
                                  if (!mounted) return;
                                  nav.pop();
                                  messenger.showSnackBar(
                                    SnackBar(
                                      content: Text(
                                        isEditing
                                            ? 'Keep note updated'
                                            : 'Keep note saved',
                                      ),
                                      backgroundColor: AppColors.success,
                                      behavior: SnackBarBehavior.floating,
                                    ),
                                  );
                                } catch (e) {
                                  setModalState(() {
                                    isSaving = false;
                                    dialogError = e
                                        .toString()
                                        .replaceAll('Exception: ', '');
                                  });
                                }
                              },
                        icon: isSaving
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Icon(Icons.save_rounded, size: 18),
                        label: Text(
                          isEditing ? 'Update Note' : 'Save Note',
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _confirmDelete(KeepNote note) async {
    final label = note.title.trim().isNotEmpty ? note.title.trim() : 'this note';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.warning_amber_rounded, color: AppColors.error, size: 22),
            SizedBox(width: 8),
            Text('Delete Keep Note?'),
          ],
        ),
        content: Text('Are you sure you want to delete "$label"?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.error),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;
    try {
      await context.read<KeepNotesProvider>().deleteNote(note.id);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Keep note deleted'),
          backgroundColor: AppColors.success,
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to delete note: $e'),
          backgroundColor: AppColors.error,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final canEdit = auth.canEdit(AppTab.keepNotes);
    final canDelete = auth.canDelete(AppTab.keepNotes);

    final body = Consumer<KeepNotesProvider>(
      builder: (context, provider, _) {
        final pinned = provider.pinnedNotes;
        final others = provider.otherNotes;
        final hasAny = pinned.isNotEmpty || others.isNotEmpty;

        return RefreshIndicator(
          onRefresh: () => provider.loadNotes(),
          color: AppColors.primary,
          child: Column(
            children: [
              _buildHeaderBar(provider),
              _buildFilterBar(provider),
              Expanded(
                child: provider.isLoading && provider.allNotes.isEmpty
                    ? const Center(child: CircularProgressIndicator())
                    : provider.error != null && provider.allNotes.isEmpty
                        ? _buildErrorState(provider.error!, provider)
                        : !hasAny
                            ? _buildEmptyState(provider, canEdit)
                            : LayoutBuilder(
                                builder: (context, constraints) {
                                  final width = constraints.maxWidth;
                                  final columns = !_isGridView
                                      ? 1
                                      : (width >= 960
                                          ? 3
                                          : (width >= 520 ? 2 : 2));
                                  return SingleChildScrollView(
                                    physics:
                                        const AlwaysScrollableScrollPhysics(),
                                    padding: const EdgeInsets.fromLTRB(
                                      14,
                                      12,
                                      14,
                                      90,
                                    ),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        if (pinned.isNotEmpty) ...[
                                          _buildSectionLabel('PINNED'),
                                          const SizedBox(height: 8),
                                          _buildNotesGrid(
                                            pinned,
                                            columns,
                                            constraints.maxWidth - 28,
                                            canEdit,
                                            canDelete,
                                            provider,
                                          ),
                                          if (others.isNotEmpty)
                                            const SizedBox(height: 18),
                                        ],
                                        if (others.isNotEmpty) ...[
                                          if (pinned.isNotEmpty) ...[
                                            _buildSectionLabel('OTHERS'),
                                            const SizedBox(height: 8),
                                          ],
                                          _buildNotesGrid(
                                            others,
                                            columns,
                                            constraints.maxWidth - 28,
                                            canEdit,
                                            canDelete,
                                            provider,
                                          ),
                                        ],
                                      ],
                                    ),
                                  );
                                },
                              ),
              ),
            ],
          ),
        );
      },
    );

    if (widget.isEmbedded) {
      return Scaffold(
        backgroundColor: AppColors.background,
        body: body,
        floatingActionButton: canEdit
            ? FloatingActionButton.extended(
                heroTag: 'fab_add_keep_note',
                onPressed: () => _showKeepNoteDialog(),
                icon: const Icon(Icons.add_rounded),
                label: const Text(
                  'New Note',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
                elevation: 3,
              )
            : null,
      );
    }

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('Keep Notes')),
      body: body,
      floatingActionButton: canEdit
          ? FloatingActionButton.extended(
              heroTag: 'fab_add_keep_note_standalone',
              onPressed: () => _showKeepNoteDialog(),
              icon: const Icon(Icons.add_rounded),
              label: const Text(
                'New Note',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            )
          : null,
    );
  }

  Widget _buildHeaderBar(KeepNotesProvider provider) {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(
          bottom: BorderSide(color: AppColors.silverLight, width: 1),
        ),
      ),
      child: Column(
        children: [
          Row(
            children: [
              const Text(
                'Keep Notes',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: AppColors.primary,
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: AppColors.forestMint,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.silverLight),
                ),
                child: Text(
                  '${provider.pinnedTotalCount} Pinned • ${provider.totalCount} Total',
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                    color: AppColors.primary,
                  ),
                ),
              ),
              const Spacer(),
              IconButton(
                tooltip: _isGridView ? 'List View' : 'Grid View',
                icon: Icon(
                  _isGridView
                      ? Icons.view_agenda_outlined
                      : Icons.grid_view_rounded,
                  color: AppColors.primary,
                  size: 20,
                ),
                visualDensity: VisualDensity.compact,
                onPressed: () => setState(() => _isGridView = !_isGridView),
              ),
            ],
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 40,
            child: TextField(
              controller: _searchController,
              onChanged: (val) => provider.setSearchQuery(val),
              style: const TextStyle(fontSize: 13),
              decoration: InputDecoration(
                hintText: 'Search keep notes...',
                hintStyle: const TextStyle(
                  fontSize: 13,
                  color: AppColors.silverMuted,
                ),
                prefixIcon: const Icon(
                  Icons.search_rounded,
                  size: 18,
                  color: AppColors.silverDark,
                ),
                suffixIcon: _searchController.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.close, size: 16),
                        onPressed: () {
                          _searchController.clear();
                          provider.setSearchQuery('');
                        },
                      )
                    : null,
                filled: true,
                fillColor: AppColors.surfaceSilver,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 0,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: const BorderSide(color: AppColors.silverLight),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: const BorderSide(color: AppColors.silverLight),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterBar(KeepNotesProvider provider) {
    const scopes = [
      ('ALL', 'All'),
      ('PINNED', 'Pinned'),
      ('MINE', 'My Notes'),
      ('SHARED', 'Shared'),
    ];

    return Container(
      width: double.infinity,
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(14, 0, 14, 10),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            for (final item in scopes) ...[
              InkWell(
                onTap: () => provider.setFilterScope(item.$1),
                borderRadius: BorderRadius.circular(8),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: provider.filterScope == item.$1
                        ? AppColors.primary
                        : AppColors.surfaceSilver,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: provider.filterScope == item.$1
                          ? AppColors.primary
                          : AppColors.silverLight,
                    ),
                  ),
                  child: Text(
                    item.$2,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: provider.filterScope == item.$1
                          ? FontWeight.w700
                          : FontWeight.w500,
                      color: provider.filterScope == item.$1
                          ? Colors.white
                          : AppColors.textPrimary,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 6),
            ],
            const SizedBox(
              height: 20,
              child: VerticalDivider(color: AppColors.silverLight, width: 1),
            ),
            const SizedBox(width: 8),
            ...KeepNoteColorStyle.palette.map((c) {
              final isSelected = provider.filterColor == c.key;
              return Padding(
                padding: const EdgeInsets.only(right: 6),
                child: InkWell(
                  onTap: () => provider.setFilterColor(
                    isSelected ? 'ALL' : c.key,
                  ),
                  borderRadius: BorderRadius.circular(14),
                  child: Container(
                    width: 24,
                    height: 24,
                    decoration: BoxDecoration(
                      color: c.key == KeepNoteColorStyle.defaultKey
                          ? Colors.white
                          : c.dotColor.withValues(alpha: 0.35),
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: isSelected ? AppColors.primary : c.border,
                        width: isSelected ? 2 : 1.2,
                      ),
                    ),
                    child: isSelected
                        ? const Icon(
                            Icons.check,
                            size: 13,
                            color: AppColors.primary,
                          )
                        : null,
                  ),
                ),
              );
            }),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionLabel(String title) {
    return Text(
      title,
      style: const TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w800,
        color: AppColors.silverDark,
        letterSpacing: 1.0,
      ),
    );
  }

  Widget _buildNotesGrid(
    List<KeepNote> notes,
    int columns,
    double availableWidth,
    bool canEdit,
    bool canDelete,
    KeepNotesProvider provider,
  ) {
    if (columns <= 1) {
      return Column(
        children: [
          for (int i = 0; i < notes.length; i++) ...[
            if (i > 0) const SizedBox(height: 10),
            _buildKeepNoteCard(
              notes[i],
              canEdit: canEdit,
              canDelete: canDelete,
              provider: provider,
            ),
          ],
        ],
      );
    }

    const spacing = 10.0;
    final cardWidth = (availableWidth - spacing * (columns - 1)) / columns;
    return Wrap(
      spacing: spacing,
      runSpacing: spacing,
      children: notes
          .map(
            (n) => SizedBox(
              width: cardWidth,
              child: _buildKeepNoteCard(
                n,
                canEdit: canEdit,
                canDelete: canDelete,
                provider: provider,
              ),
            ),
          )
          .toList(),
    );
  }

  Widget _buildKeepNoteCard(
    KeepNote note, {
    required bool canEdit,
    required bool canDelete,
    required KeepNotesProvider provider,
  }) {
    final style = KeepNoteColorStyle.of(note.color);
    final updatedLabel = _dateFormat.format(note.updatedAt);

    return Material(
      color: style.background,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: canEdit ? () => _showKeepNoteDialog(note: note) : null,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: note.isPinned
                  ? AppColors.primary.withValues(alpha: 0.45)
                  : style.border,
              width: note.isPinned ? 1.4 : 1.0,
            ),
            boxShadow: const [
              BoxShadow(
                color: Color(0x080F172A),
                blurRadius: 5,
                offset: Offset(0, 2),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Text(
                      note.title.isNotEmpty ? note.title : 'Untitled Note',
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w800,
                        color: note.title.isNotEmpty
                            ? AppColors.textPrimary
                            : AppColors.silverDark,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  if (canEdit)
                    InkWell(
                      onTap: () => provider.togglePin(note),
                      borderRadius: BorderRadius.circular(12),
                      child: Padding(
                        padding: const EdgeInsets.all(2),
                        child: Icon(
                          note.isPinned
                              ? Icons.push_pin_rounded
                              : Icons.push_pin_outlined,
                          size: 16,
                          color: note.isPinned
                              ? AppColors.primary
                              : AppColors.silverDark,
                        ),
                      ),
                    )
                  else if (note.isPinned)
                    const Icon(
                      Icons.push_pin_rounded,
                      size: 16,
                      color: AppColors.primary,
                    ),
                ],
              ),
              if (note.content.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(
                  note.content,
                  style: const TextStyle(
                    fontSize: 13,
                    color: AppColors.textPrimary,
                    height: 1.4,
                  ),
                  maxLines: _isGridView ? 6 : 12,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
              const SizedBox(height: 10),
              Row(
                children: [
                  if (!note.isShared)
                    const Padding(
                      padding: EdgeInsets.only(right: 4),
                      child: Icon(
                        Icons.lock_outline_rounded,
                        size: 12,
                        color: AppColors.silverDark,
                      ),
                    ),
                  Expanded(
                    child: Text(
                      note.authorName.isNotEmpty
                          ? '${note.authorName} • $updatedLabel'
                          : updatedLabel,
                      style: const TextStyle(
                        fontSize: 10.5,
                        color: AppColors.textSecondary,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  IconButton(
                    icon: const Icon(
                      Icons.copy_rounded,
                      size: 16,
                      color: AppColors.silverDark,
                    ),
                    tooltip: 'Copy Note',
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.all(4),
                    constraints: const BoxConstraints(),
                    onPressed: () {
                      final fullText = [
                        if (note.title.isNotEmpty) note.title,
                        if (note.content.isNotEmpty) note.content,
                      ].join('\n');
                      Clipboard.setData(ClipboardData(text: fullText));
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Note copied to clipboard'),
                          duration: Duration(seconds: 2),
                          behavior: SnackBarBehavior.floating,
                        ),
                      );
                    },
                  ),
                  if (canEdit) ...[
                    const SizedBox(width: 6),
                    IconButton(
                      icon: const Icon(
                        Icons.edit_outlined,
                        size: 17,
                        color: AppColors.primary,
                      ),
                      tooltip: 'Edit Note',
                      visualDensity: VisualDensity.compact,
                      padding: const EdgeInsets.all(4),
                      constraints: const BoxConstraints(),
                      onPressed: () => _showKeepNoteDialog(note: note),
                    ),
                  ],
                  if (canDelete) ...[
                    const SizedBox(width: 6),
                    IconButton(
                      icon: const Icon(
                        Icons.delete_outline_rounded,
                        size: 17,
                        color: AppColors.error,
                      ),
                      tooltip: 'Delete Note',
                      visualDensity: VisualDensity.compact,
                      padding: const EdgeInsets.all(4),
                      constraints: const BoxConstraints(),
                      onPressed: () => _confirmDelete(note),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState(KeepNotesProvider provider, bool canEdit) {
    final hasFilters = provider.searchQuery.isNotEmpty ||
        provider.filterScope != 'ALL' ||
        provider.filterColor != 'ALL';

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                color: AppColors.forestMint,
                borderRadius: BorderRadius.circular(16),
              ),
              child: const Icon(
                Icons.sticky_note_2_outlined,
                size: 36,
                color: AppColors.primary,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              hasFilters ? 'No matching keep notes' : 'No keep notes yet',
              style: AppTextStyles.heading3,
            ),
            const SizedBox(height: 8),
            Text(
              hasFilters
                  ? 'Try clearing active filters or search terms.'
                  : 'Create quick reminders, parts lists, and notes.',
              style: AppTextStyles.bodySmall,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 18),
            if (hasFilters)
              OutlinedButton.icon(
                onPressed: () {
                  _searchController.clear();
                  provider.clearFilters();
                },
                icon: const Icon(Icons.clear_all_rounded, size: 18),
                label: const Text('Clear Filters'),
              )
            else if (canEdit)
              FilledButton.icon(
                onPressed: () => _showKeepNoteDialog(),
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text('Add First Keep Note'),
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.primary,
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildErrorState(String error, KeepNotesProvider provider) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(
              Icons.error_outline_rounded,
              size: 48,
              color: AppColors.error,
            ),
            const SizedBox(height: 12),
            const Text(
              'Failed to load keep notes',
              style: AppTextStyles.heading3,
            ),
            const SizedBox(height: 8),
            Text(
              error,
              style: AppTextStyles.bodySmall,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: () => provider.loadNotes(),
              icon: const Icon(Icons.refresh),
              label: const Text('Try Again'),
              style: FilledButton.styleFrom(backgroundColor: AppColors.primary),
            ),
          ],
        ),
      ),
    );
  }
}
