import 'package:flutter_test/flutter_test.dart';
import 'package:week5_offline_notes/data/local/note.dart';
import 'package:week5_offline_notes/domain/note_repository_contract.dart';

/// Fake repository untuk mengendalikan data sukses dan error tanpa SQLite.
class FakeNoteRepository implements NoteRepositoryContract {
  FakeNoteRepository({
    List<Note> initialNotes = const [],
    this.error,
  }) : _notes = List<Note>.from(initialNotes);

  final List<Note> _notes;
  final Exception? error;
  int _nextId = 100;

  @override
  Future<Note> addNote({required String title, String body = ''}) async {
    if (error != null) throw error!;
    final created = Note(
      id: _nextId++,
      title: title,
      body: body,
      updatedAt: DateTime(2026, 11, 9),
      dirty: true,
    );
    _notes.insert(0, created);
    return created;
  }

  @override
  Future<int> countDirty() async {
    if (error != null) throw error!;
    return _notes.where((n) => n.dirty).length;
  }

  @override
  Future<void> deleteNote(int id) async {
    if (error != null) throw error!;
    _notes.removeWhere((n) => n.id == id);
  }

  @override
  Future<List<Note>> fetchNotes() async {
    if (error != null) throw error!;
    return List<Note>.unmodifiable(_notes);
  }

  @override
  Future<Note?> getNoteById(int id) async {
    if (error != null) throw error!;
    for (final note in _notes) {
      if (note.id == id) return note;
    }
    return null;
  }

  @override
  Future<void> markAllSynced() async {
    if (error != null) throw error!;
  }
}

void main() {
  group('NoteService dengan FakeNoteRepository', () {
    test('meneruskan daftar catatan dari repository ketika sukses', () async {
      final repo = FakeNoteRepository(
        initialNotes: [
          Note(
            id: 1,
            title: 'Baca materi',
            body: 'Bab pengujian',
            updatedAt: DateTime(2026, 11, 9),
          ),
        ],
      );
      final service = NoteService(repo);

      final notes = await service.loadNotes();
      expect(notes, hasLength(1));
      expect(notes.first.title, 'Baca materi');
    });

    test('tidak mengubah kegagalan repository menjadi daftar kosong', () async {
      final repo = FakeNoteRepository(
        error: Exception('Kegagalan penyimpanan lokal'),
      );
      final service = NoteService(repo);

      await expectLater(
        service.loadNotes(),
        throwsA(
          isA<Exception>().having(
            (e) => e.toString(),
            'message',
            contains('Kegagalan penyimpanan lokal'),
          ),
        ),
      );
    });

    test('createNote memangkas spasi dan menolak judul kosong tanpa memanggil repo',
        () async {
      final repo = FakeNoteRepository();
      final service = NoteService(repo);

      await expectLater(
        service.createNote(title: '   '),
        throwsA(isA<ArgumentError>()),
      );
      expect(await repo.fetchNotes(), isEmpty);

      final created = await service.createNote(
        title: '  Tugas Minggu 12  ',
        body: '  Tulis unit & widget test  ',
      );
      expect(created.title, 'Tugas Minggu 12');
      expect(created.body, 'Tulis unit & widget test');
      expect(await service.countUnsynced(), 1);
    });
  });
}
