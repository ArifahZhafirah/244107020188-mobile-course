import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/local/note.dart';
import '../data/repositories/note_repository.dart';
import '../data/sync.dart';
import '../domain/note_repository_contract.dart';
import '../domain/note_validator.dart';
import '../domain/search_notes.dart';
import '../widgets/note_tile.dart';

final noteRepositoryProvider = Provider<NoteRepositoryContract>(
  (ref) => NoteRepository(),
);

final noteServiceProvider = Provider<NoteService>(
  (ref) => NoteService(ref.watch(noteRepositoryProvider)),
);

final notesProvider = FutureProvider<List<Note>>((ref) async {
  return ref.watch(noteServiceProvider).loadNotes();
});

final dirtyCountProvider = FutureProvider<int>((ref) async {
  return ref.watch(noteServiceProvider).countUnsynced();
});

class NotesPage extends ConsumerStatefulWidget {
  const NotesPage({super.key});

  @override
  ConsumerState<NotesPage> createState() => _NotesPageState();
}

class _NotesPageState extends ConsumerState<NotesPage> {
  final TextEditingController _searchController = TextEditingController();
  final ValueNotifier<String> _searchQueryNotifier = ValueNotifier<String>('');

  @override
  void dispose() {
    _searchController.dispose();
    _searchQueryNotifier.dispose();
    super.dispose();
  }

  void _showAddNoteDialog(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (_) => _AddNoteDialog(
        onSave: (title, body) async {
          await ref
              .read(noteServiceProvider)
              .createNote(title: title, body: body);
          ref.invalidate(notesProvider);
          ref.invalidate(dirtyCountProvider);
        },
      ),
    );
  }

  void _openAiChat() => context.push('/ai-chat');
  void _openPosts() => context.push('/posts');
  void _openSettings() => context.push('/settings');

  void _clearSearch() {
    _searchController.clear();
    _searchQueryNotifier.value = '';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Catatan Offline'),
        actions: [
          IconButton(
            icon: const Icon(Icons.auto_awesome),
            tooltip: 'Asisten AI',
            onPressed: _openAiChat,
          ),
          IconButton(
            icon: const Icon(Icons.cloud_queue),
            tooltip: 'Catatan Tersinkronkan',
            onPressed: _openPosts,
          ),
          const SizedBox(width: 8),
          IconButton(
            icon: const Icon(Icons.settings),
            onPressed: _openSettings,
          ),
        ],
      ),
      body: Column(
        children: [
          const _OfflineNotesBanner(),
          const _SyncStatusBar(),
          const Divider(height: 1),
          _NotesSearchBar(
            controller: _searchController,
            searchQueryNotifier: _searchQueryNotifier,
            onClear: _clearSearch,
          ),
          Expanded(
            child: _NotesListSection(searchQueryNotifier: _searchQueryNotifier),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        key: const Key('add-note-fab'),
        onPressed: () => _showAddNoteDialog(context),
        icon: const Icon(Icons.add),
        label: const Text('Catatan'),
      ),
    );
  }
}

class _OfflineNotesBanner extends ConsumerWidget {
  const _OfflineNotesBanner();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isOffline = ref.watch(forceOfflineProvider);
    if (!isOffline) return const SizedBox.shrink();

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 12.0),
      color: Colors.deepOrange.shade50,
      child: const Row(
        children: [
          Icon(Icons.airplanemode_active, color: Colors.deepOrange, size: 20),
          SizedBox(width: 12),
          Expanded(
            child: Text(
              'Mode offline aktif - catatan tetap bisa dibaca & ditulis.',
              style: TextStyle(color: Colors.deepOrange, fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }
}

class _SyncStatusBar extends ConsumerWidget {
  const _SyncStatusBar();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dirtyCountAsync = ref.watch(dirtyCountProvider);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
      child: Row(
        children: [
          dirtyCountAsync.when(
            data: (count) {
              final isAllSynced = count == 0;
              return Expanded(
                child: Row(
                  children: [
                    Icon(
                      isAllSynced
                          ? Icons.cloud_done_outlined
                          : Icons.cloud_queue,
                      color: isAllSynced ? Colors.green : Colors.orange,
                      size: 20,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        isAllSynced
                            ? 'Semua catatan sudah tersinkron'
                            : '$count catatan belum tersinkron',
                        style: TextStyle(
                          color: isAllSynced ? Colors.green : Colors.orange,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
            loading: () => const Expanded(child: Text('Menghitung...')),
            error: (_, _) => const Expanded(child: Text('Error')),
          ),
          TextButton.icon(
            onPressed: () async {
              try {
                final syncRepo = ref.read(syncRepositoryProvider);
                final noteRepo = ref.read(noteRepositoryProvider);

                final synced = await syncRepo.syncNotes(noteRepo);
                if (context.mounted && synced > 0) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('$synced catatan berhasil disinkronkan.'),
                    ),
                  );
                }
                ref.invalidate(dirtyCountProvider);
                ref.invalidate(notesProvider);
              } catch (e) {
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Sinkronisasi gagal: $e')),
                  );
                }
              }
            },
            icon: const Icon(Icons.sync, size: 18),
            label: const Text('Sync'),
          ),
        ],
      ),
    );
  }
}

class _NotesSearchBar extends StatelessWidget {
  const _NotesSearchBar({
    required this.controller,
    required this.searchQueryNotifier,
    required this.onClear,
  });

  final TextEditingController controller;
  final ValueNotifier<String> searchQueryNotifier;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
      child: ValueListenableBuilder<String>(
        valueListenable: searchQueryNotifier,
        builder: (context, query, _) {
          return TextField(
            key: const Key('notes-search-field'),
            controller: controller,
            decoration: InputDecoration(
              hintText: 'Cari judul catatan...',
              prefixIcon: const Icon(Icons.search),
              suffixIcon: query.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.clear),
                      onPressed: onClear,
                    )
                  : null,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 0,
              ),
            ),
            onChanged: (value) => searchQueryNotifier.value = value,
          );
        },
      ),
    );
  }
}

class _NotesListSection extends ConsumerWidget {
  const _NotesListSection({required this.searchQueryNotifier});

  final ValueNotifier<String> searchQueryNotifier;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notesAsync = ref.watch(notesProvider);

    return notesAsync.when(
      data: (notes) {
        return ValueListenableBuilder<String>(
          valueListenable: searchQueryNotifier,
          builder: (context, query, _) {
            final filteredNotes = filterNotes(notes, query);

            if (filteredNotes.isEmpty) {
              return _NotesEmptyState(query: query);
            }

            return ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: filteredNotes.length,
              separatorBuilder: (_, _) => const SizedBox(height: 12),
              itemBuilder: (context, index) {
                final note = filteredNotes[index];
                return RepaintBoundary(
                  key: ValueKey('note-${note.id ?? index}'),
                  child: NoteTile(
                    note: note,
                    onTap: () => context.push('/note/${note.id}'),
                    onDelete: () async {
                      await ref
                          .read(noteRepositoryProvider)
                          .deleteNote(note.id!);
                      ref.invalidate(notesProvider);
                      ref.invalidate(dirtyCountProvider);
                    },
                  ),
                );
              },
            );
          },
        );
      },
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (error, stack) => Center(child: Text('Error: $error')),
    );
  }
}

class _NotesEmptyState extends StatelessWidget {
  const _NotesEmptyState({required this.query});

  final String query;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            query.isNotEmpty ? Icons.search_off : Icons.note_outlined,
            size: 56,
            color: Colors.grey.shade400,
          ),
          const SizedBox(height: 8),
          Text(
            query.isNotEmpty
                ? 'Tidak ada catatan dengan judul "$query"'
                : 'Belum ada catatan.',
            style: TextStyle(color: Colors.grey.shade600, fontSize: 16),
          ),
        ],
      ),
    );
  }
}

/// Dialog tambah catatan dengan dispose controller yang benar agar bebas memory leak.
class _AddNoteDialog extends StatefulWidget {
  const _AddNoteDialog({required this.onSave});

  final Future<void> Function(String title, String body) onSave;

  @override
  State<_AddNoteDialog> createState() => _AddNoteDialogState();
}

class _AddNoteDialogState extends State<_AddNoteDialog> {
  final TextEditingController _titleController = TextEditingController();
  final TextEditingController _bodyController = TextEditingController();
  String? _titleError;
  bool _isSaving = false;

  @override
  void dispose() {
    _titleController.dispose();
    _bodyController.dispose();
    super.dispose();
  }

  Future<void> _handleSave() async {
    if (_isSaving) return;
    final validationError = validateNoteTitle(_titleController.text);
    if (validationError != null) {
      setState(() => _titleError = validationError);
      return;
    }

    setState(() {
      _titleError = null;
      _isSaving = true;
    });
    FocusScope.of(context).unfocus();
    await widget.onSave(
      _titleController.text.trim(),
      _bodyController.text.trim(),
    );
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Catatan baru'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            key: const Key('note-title-field'),
            controller: _titleController,
            enabled: !_isSaving,
            onChanged: (_) {
              if (_titleError != null) {
                setState(() => _titleError = null);
              }
            },
            decoration: InputDecoration(
              labelText: 'Judul',
              errorText: _titleError,
              border: const OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 16),
          TextField(
            key: const Key('note-body-field'),
            controller: _bodyController,
            enabled: !_isSaving,
            decoration: const InputDecoration(
              labelText: 'Isi (opsional)',
              border: OutlineInputBorder(),
            ),
            maxLines: 3,
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: _isSaving ? null : () => Navigator.pop(context),
          child: const Text('Batal'),
        ),
        ElevatedButton(
          key: const Key('save-note-button'),
          onPressed: _isSaving ? null : _handleSave,
          child: const Text('Simpan'),
        ),
      ],
    );
  }
}
