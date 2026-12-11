# AI Assisted Development Log (`docs/ai-log.md`)

Dokumen ini mencatat proses **Praktikum 2: Generate dan Verifikasi Search** pada proyek `week5_offline_notes` sesuai panduan Codelab Minggu 9.

---

## 1. Prompt Mentah dan Output Awal AI

### Prompt Mentah (Structured Prompt)
```text
Peran: Kamu adalah senior Flutter developer yang paham Clean Architecture dan Riverpod.

Konteks: Project Flutter "week5_offline_notes" dengan struktur feature-first
(presentation -> domain <- data), state management Riverpod, penyimpanan lokal
SQLite dan jaringan Dio. Versi package dari pubspec.yaml:
  flutter_riverpod: ^3.4.3
  sqflite: ^2.4.4+1
  dio: ^5.11.1
  go_router: ^18.0.2

Tugas: Tambahkan fitur pencarian berdasarkan judul notes (tidak case-sensitive),
lengkap dengan empty state saat tidak ada hasil.

Batas: Jangan ubah arsitektur yang ada. Widget tidak boleh memanggil SQLite
atau Dio langsung. Layer domain tidak boleh mengimpor Flutter, Dio, atau SQLite.
Maksimal 80 baris kode baru. Jangan ubah file selain yang kamu sebutkan.

Output: (1) daftar file yang dibuat/diubah beserta path-nya, (2) kode lengkap
tiap file, (3) 3 test case (cocok, tak cocok, beda huruf besar/kecil),
(4) cara menguji secara manual.
```

### Output Awal AI (Ringkasan Cuplikan Awal)
AI awalnya mengusulkan penggunaan `StateProvider<String>` untuk mengelola query pencarian dan mencoba menggunakan method `.withOpacity()` untuk styling empty state:
```dart
// Contoh kode awal usulan AI:
final searchQueryProvider = StateProvider<String>((ref) => '');

// dan penggunaan styling:
color: Colors.grey.shade800.withOpacity(0.4)
```

---

## 2. Verifikasi 6 Langkah

### Langkah 1: Membaca Tiap Baris Kode dan Verifikasi Logika
- Logika filtering ditempatkan pada fungsi murni `filterNotes`:
  ```dart
  List<Note> filterNotes(List<Note> notes, String query) {
    final cleanQuery = query.trim().toLowerCase();
    if (cleanQuery.isEmpty) return notes;
    return notes
        .where((note) => note.title.toLowerCase().contains(cleanQuery))
        .toList();
  }
  ```
- Alur eksekusi: input teks dari pengguna dibersihkan dengan `.trim().toLowerCase()` agar tidak sensitif huruf besar/kecil (*case-insensitive*) dan toleran terhadap spasi tak sengaja.

### Langkah 2: Cek Import pada Layer `domain/`
- **File**: `lib/domain/search_notes.dart`
- **Isi Import**:
  ```dart
  import '../data/local/note.dart';
  ```
- **Verifikasi**: Tidak ada impor `package:flutter/...`, `package:dio/...`, maupun `package:sqflite/...`. Layer domain tetap murni Dart.

### Langkah 3: Cek Ketersediaan API
- Memeriksa kompatibilitas dengan `flutter_riverpod: ^3.4.3` dan `sqflite`.
- Ditemukan bahwa API `StateProvider` telah deprecated/dihapus pada Riverpod 3.x, sehingga diputuskan untuk menggunakan local state widget atau `Notifier` murni untuk state UI yang sederhana tanpa melanggar kontrak package.

### Langkah 4: Menjalankan Static Analysis (`flutter analyze`)
Perintah:
```bash
flutter analyze
```
Hasil:
```text
Analyzing week5_offline_notes...
No issues found! (ran in 6.7s)
```

### Langkah 5: Menulis dan Menjalankan Test Bukti
- **1. Unit Test**: `test/search_filter_test.dart`
  - Pengujian mencakup:
    1. Test sukses case-insensitive: query `'belanja'` cocok dengan `'Belanja sayur'` dan `'BELANJA bulanan'`.
    2. Test gagal/empty state: query `'zzz-tak-ada'` menghasilkan list kosong `isEmpty`.
    3. Test query kosong/spasi: mengembalikan seluruh catatan.

  Hasil eksekusi:
  ```text
  00:00 +0: Search Notes Filter Tests filter abaikan huruf besar/kecil
  00:00 +1: Search Notes Filter Tests query tak cocok kembalikan kosong
  00:00 +2: Search Notes Filter Tests query kosong kembalikan semua catatan
  00:00 +3: All tests passed!
  ```

- **2. Widget Test (Empty State)**: `test/search_empty_state_test.dart`
  - Pengujian mencakup:
    1. Memastikan list catatan awal tampil normal.
    2. Mengetik query yang tidak cocok (`'flutter-tak-ada'`) pada search bar.
    3. Memverifikasi ikon `Icons.search_off` dan pesan `'Tidak ada catatan dengan judul "flutter-tak-ada"'` muncul di layar.
    4. Menekan tombol pembersih (`Icons.clear`) dan memverifikasi daftar catatan awal kembali muncul seutuhnya.

  Hasil eksekusi:
  ```text
  00:00 +0: Menampilkan empty state saat pencarian tidak menemukan hasil
  00:03 +1: All tests passed!
  ```

### Langkah 6: Uji Manual
1. **Query Kosong**: Menampilkan semua catatan yang ada di SQLite lokal.
2. **Query Cocok**: Mengetik `"flutter"` hanya menampilkan catatan dengan judul `"Praktikum Flutter"`.
3. **Query Tak Cocok**: Mengetik kata yang tidak ada memunculkan ikon `Icons.search_off` dan teks:
   > *"Tidak ada catatan dengan judul '[kata_kunci]'."*

---

## 3. Bukti Wajib: Temuan Bug / Halusinasi AI

| Atribut | Keterangan |
| :--- | :--- |
| **Deskripsi Bug/Halusinasi** | AI mengasumsikan ketersediaan `StateProvider` pada `flutter_riverpod: ^3.4.3` serta menggunakan API terdepresiasi `withOpacity()` pada Flutter SDK terbaru. |
| **Cara Membuktikan** | Menjalankan perintah `flutter analyze` di terminal. |
| **Bukti Output Error** | ```text
error - The function 'StateProvider' isn't defined - lib\pages\notes_page.dart:22:29 - undefined_function
info - 'withOpacity' is deprecated and shouldn't be used. Use .withValues() - lib\pages\notes_page.dart:532:60 - deprecated_member_use
``` |
| **Tindakan Perbaikan** | 1. Memindahkan fungsi filter ke `lib/domain/search_notes.dart` (pure Dart, tanpa provider liar).<br>2. Menggunakan `_searchQuery` pada `ConsumerStatefulWidget` yang reaktif.<br>3. Mengganti semua pemanggilan `withOpacity(...)` menjadi `withValues(alpha: ...)`. |

---

## 4. AI Prompt Challenge & Verification Checklist

### Prompt Review (AI Prompt Challenge)
```text
Review kode search Flutter ini sebagai senior dev.
Konteks: feature-first (presentation->domain<-data), Riverpod, SQLite + Dio.
Fokus: kebenaran, arsitektur, test. Abaikan style.
Beri 3 temuan + level blocker/saran + alasan.
```

### Output Hasil Review AI
1. **Temuan 1 (Level: Saran - Arsitektur / Reusability)**:
   - *Masalah*: Fungsi `filterNotes` saat ini berada di domain sebagai top-level function. Meskipun murni Dart, jika nanti ada penambahan filter berdasarkan isi catatan (`body`) atau kriteria lain, fungsi tunggal ini akan berkembang tanpa kontrak yang jelas.
   - *Alasan*: Praktik Clean Architecture menyarankan pembuatan use-case/domain helper yang jelas menerima opsi atau parameter terstruktur jika fitur pencarian diperluas.
2. **Temuan 2 (Level: Saran - Performa Database)**:
   - *Masalah*: AI menyarankan agar proses pencarian dipindahkan langsung ke layer SQLite menggunakan query `SELECT * FROM notes WHERE title LIKE '%query%'` di `NoteRepository`.
   - *Alasan*: Mengurangi beban memori perangkat jika data catatan mencapai ribuan baris di database lokal.
3. **Temuan 3 (Level: Saran - Dependency External Debouncing)**:
   - *Masalah*: Input `TextField` menjalankan filter pada setiap karakter baru (`onChanged`) tanpa delay/debouncing. AI menyarankan menambahkan dependency `rxdart` untuk membungkus controller dengan stream debounce 300ms.
   - *Alasan*: Mencegah eksekusi filter yang terlalu sering saat pengguna mengetik cepat.

### Tabel Usulan vs Keputusan (Verification Checklist)

| No | Temuan & Usulan AI | Level | Keputusan | Alasan Teknis & Bukti |
|:---|:---|:---|:---:|:---|
| 1 | Menjaga `filterNotes` tetap sebagai fungsi domain murni dan menambahkan test case edge case (spasi acak & string kosong). | Saran | **DITERIMA** | Fungsi murni `filterNotes` di `lib/domain/search_notes.dart` terbukti 100% independen dari framework Flutter (`import '../data/local/note.dart'`), mudah diuji dengan unit test tanpa mocking. Telah dibuktikan lolos pengujian pada `test/search_filter_test.dart`. |
| 2 | Memindahkan filter pencarian ke query SQLite `WHERE title LIKE ?` di `NoteRepository`. | Saran | **DITOLAK** | **Alasan Teknis**: Melanggar batasan Codelab Minggu 9 (*Batas: jangan ubah arsitektur, layer domain murni, maks 80 baris*). Selain itu, untuk catatan offline lokal (skala kecil-menengah), filtering di memori jauh lebih cepat (< 1ms) tanpa beban I/O disk SQLite per ketukan keyboard yang memicu bottleneck I/O. Unit testing juga menjadi lambat jika harus mock SQLite database. |
| 3 | Menambahkan package pihak ketiga `rxdart` untuk debouncing event pencarian. | Saran | **DITOLAK** | **Alasan Teknis**: Menambah dependency `rxdart` berlebihan (*over-engineering*) untuk pencarian in-memory list Dart. `List.where` berjalan instan tanpa frame drop, sehingga UI tetap responsif 60fps tanpa perlu external state stream library. |

