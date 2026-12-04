/// Aturan validasi murni untuk judul catatan (pure Dart).
bool isValidNoteTitle(String value) {
  return value.trim().isNotEmpty;
}

String? validateNoteTitle(String value) {
  if (!isValidNoteTitle(value)) {
    return 'Judul catatan tidak boleh kosong';
  }
  return null;
}
