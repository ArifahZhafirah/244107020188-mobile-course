import 'package:flutter_test/flutter_test.dart';
import 'package:week5_offline_notes/domain/note_validator.dart';

void main() {
  group('isValidNoteTitle', () {
    test('menerima judul yang berisi teks', () {
      // Arrange
      const input = 'Belajar Flutter';

      // Act
      final result = isValidNoteTitle(input);

      // Assert
      expect(result, isTrue);
      expect(validateNoteTitle(input), isNull);
    });

    test('menerima judul dengan spasi di awal/akhir selama berisi teks', () {
      const input = '  Ringkasan Materi  ';
      expect(isValidNoteTitle(input), isTrue);
      expect(validateNoteTitle(input), isNull);
    });

    test('menolak teks kosong, hanya spasi, atau baris baru', () {
      expect(isValidNoteTitle(''), isFalse);
      expect(isValidNoteTitle('   '), isFalse);
      expect(isValidNoteTitle('\n\t '), isFalse);
      expect(validateNoteTitle('   '), 'Judul catatan tidak boleh kosong');
    });
  });
}
