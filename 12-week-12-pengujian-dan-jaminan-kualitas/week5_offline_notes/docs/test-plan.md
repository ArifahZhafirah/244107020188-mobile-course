# Rencana & Skenario Pengujian (`docs/test-plan.md`)

Dokumen ini mencatat strategi pengujian, pemisahan dependensi (*testable architecture*), skenario uji (sukses, input tidak valid, kasus tepi, dan kegagalan), serta evaluasi cakupan kode sesuai Codelab Minggu 12.

---

## 1. Pemisahan Dependensi (Testable Architecture)

```text
NotesPage / _AddNoteDialog (Widget & Validasi UI + Explicit Keys)
   ↓ memanggil
NoteService (lib/domain/note_repository_contract.dart) + validateNoteTitle (lib/domain/note_validator.dart)
   ↓ bergantung pada kontrak
NoteRepositoryContract (abstract interface class)
   ↑ diimplementasikan oleh
   ├── NoteRepository (SQLite nyata untuk produksi)
   └── FakeNoteRepository (terkendali untuk unit & widget test)
```

---

## 2. Matriks Skenario Pengujian Fitur Utama (Catatan Offline)

| ID | Jenis | Skenario yang Diuji | Input / Kondisi | Hasil yang Diharapkan | File Test |
| --- | --- | --- | --- | --- | --- |
| U1 | Unit | Validasi judul berisi teks | `'Belajar Flutter'` | `isValidNoteTitle` mengembalikan `true` | `test/note_validator_test.dart` |
| U2 | Unit (Edge) | Validasi judul dengan spasi tepi | `'  Ringkasan Materi  '` | Diterima (`true`) | `test/note_validator_test.dart` |
| U3 | Unit (Invalid) | Validasi teks kosong / spasi saja / tab-newline | `''`, `'   '`, `'\n\t '` | Ditolak (`false`), pesan `'Judul catatan tidak boleh kosong'` | `test/note_validator_test.dart` |
| U4 | Unit (Async) | `NoteService.loadNotes()` sukses | `FakeNoteRepository` berisi 1 catatan | Mengembalikan 1 catatan `'Baca materi'` | `test/note_service_fake_repo_test.dart` |
| U5 | Unit (Error) | `NoteService.loadNotes()` saat repo gagal | `FakeNoteRepository` melempar `Exception` | Error tetap dilempar (tidak berubah diam-diam menjadi `[]`) | `test/note_service_fake_repo_test.dart` |
| U6 | Unit (Rule) | `NoteService.createNote()` tolak judul kosong & trim judul valid | `'   '` lalu `'  Tugas Minggu 12  '` | `'   '` melempar `ArgumentError`; judul valid disimpan dalam kondisi trimmed | `test/note_service_fake_repo_test.dart` |
| W1 | Widget (Error) | `NotesPage` menampilkan pesan error dari repository | `FakeNoteRepository(error: Exception('Database tidak tersedia'))` | Teks `'Database tidak tersedia'` tampil di UI | `test/notes_qa_widget_test.dart` |
| W2 | Widget (Invalid) | `_AddNoteDialog` menolak input spasi saja | Ketuk `add-note-fab`, isi `'   '`, ketuk `save-note-button` | Tampil `'Judul catatan tidak boleh kosong'` & dialog tetap terbuka | `test/notes_qa_widget_test.dart` |
| W3 | Widget (Success) | Tambah catatan valid melalui form | Isi `'Baca materi Minggu 12'` & body, ketuk `save-note-button` | Catatan muncul di daftar dan status sinkron menjadi `'1 catatan belum tersinkron'` | `test/notes_qa_widget_test.dart` |
| I1 | Integrasi | Alur utama: validasi kosong → tambah catatan → cari catatan | Jalankan `app.main()`, uji invalid, tambah catatan unik, lalu cari lewat `notes-search-field` | Catatan baru tampil di daftar dan ditemukan saat pencarian | `integration_test/app_test.dart` |
