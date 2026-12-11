import '../data/local/note.dart';
import 'note_validator.dart';

/// Kontrak abstrak sumber data catatan agar mudah diganti dengan fake
/// pada pengujian unit, widget, maupun integrasi.
abstract interface class NoteRepositoryContract {
  Future<List<Note>> fetchNotes();
  Future<Note?> getNoteById(int id);
  Future<Note> addNote({required String title, String body = ''});
  Future<void> deleteNote(int id);
  Future<int> countDirty();
  Future<void> markAllSynced();
}

/// Service domain yang memisahkan aturan validasi bisnis dari layer UI.
class NoteService {
  NoteService(this._repository);

  final NoteRepositoryContract _repository;

  Future<List<Note>> loadNotes() {
    return _repository.fetchNotes();
  }

  Future<Note> createNote({required String title, String body = ''}) async {
    final error = validateNoteTitle(title);
    if (error != null) {
      throw ArgumentError(error);
    }
    return _repository.addNote(
      title: title.trim(),
      body: body.trim(),
    );
  }

  Future<void> removeNote(int id) {
    return _repository.deleteNote(id);
  }

  Future<int> countUnsynced() {
    return _repository.countDirty();
  }
}
