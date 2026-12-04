import '../data/local/note.dart';

/// Pure domain function to filter notes by title (case-insensitive).
/// Free from Flutter, Dio, or SQLite imports to respect Clean Architecture.
List<Note> filterNotes(List<Note> notes, String query) {
  final cleanQuery = query.trim().toLowerCase();
  if (cleanQuery.isEmpty) return notes;
  return notes
      .where((note) => note.title.toLowerCase().contains(cleanQuery))
      .toList();
}
