import 'package:flutter_test/flutter_test.dart';
import 'package:week5_offline_notes/data/local/note.dart';
import 'package:week5_offline_notes/domain/search_notes.dart';

void main() {
  group('Search Notes Filter Tests', () {
    final list = [
      Note(title: 'Belanja sayur', updatedAt: DateTime.now()),
      Note(title: 'BELANJA bulanan', updatedAt: DateTime.now()),
      Note(title: 'Catatan kuliah mobile', updatedAt: DateTime.now()),
    ];

    test('filter abaikan huruf besar/kecil', () {
      expect(filterNotes(list, 'belanja'), hasLength(2));
    });

    test('query tak cocok kembalikan kosong', () {
      expect(filterNotes(list, 'zzz-tak-ada'), isEmpty);
    });

    test('query kosong kembalikan semua catatan', () {
      expect(filterNotes(list, ''), hasLength(3));
      expect(filterNotes(list, '   '), hasLength(3));
    });
  });
}
