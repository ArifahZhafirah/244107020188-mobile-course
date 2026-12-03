# 09 | AI-Assisted Development / Vibe Coding

**Nama:** Arifah Zhafirah Wikananda  
**NIM:** 244107020188  
**Mata Kuliah:** Pemrograman Mobile — Politeknik Negeri Malang  

---

## Ringkasan

| Komponen | Keterangan |
| --- | --- |
| Minggu | 9 |
| Topik | AI-Assisted Development / Vibe Coding (Generate, Verify, Test, Refactor, Explain) |
| Project dasar | `week5_offline_notes` — aplikasi Offline Notes lanjutan |
| Fitur yang ditambahkan | Pencarian judul catatan (*case-insensitive*) + *empty state* saat hasil kosong |
| Stack | Flutter/Dart (`sdk: ^3.13.2`), `flutter_riverpod: ^3.4.3`, `sqflite: ^2.4.4+1`, `dio: ^5.11.1`, `go_router: ^18.0.2`, `shared_preferences: ^2.5.6`, `flutter_test` |
| Log & bukti AI | [`docs/ai-log.md`](docs/ai-log.md) |

Praktikum Minggu 9 melanjutkan proyek `week5_offline_notes` dengan menambahkan **satu fitur kecil** menggunakan asisten AI secara terukur dan bertanggung jawab—bukan *vibe coding* mentah. Setiap kode usulan AI diverifikasi baris per baris, dicek terhadap API nyata di `pubspec.yaml` / `pubspec.lock`, diuji lewat `flutter analyze` serta automated test, dan dipisahkan sesuai arsitektur (`presentation -> domain <- data`).

---

## Fitur Utama & Stack Teknologi

### Fitur yang Ditambahkan
- **Pencarian Judul Catatan (`filterNotes`)**: Menyaring daftar catatan berdasarkan judul secara *case-insensitive* serta toleran terhadap spasi di awal/akhir (`trim().toLowerCase()`).
- **Clear Query Button**: Ikon `Icons.clear` pada kolom pencarian untuk menghapus kata kunci dengan cepat.
- **Empty State Pencarian**: Saat query tidak cocok dengan catatan mana pun, UI menampilkan ikon `Icons.search_off` beserta pesan `'Tidak ada catatan dengan judul "<query>"'`.

### Stack Teknologi

| Teknologi | Versi (`pubspec.yaml`) | Peran |
| --- | --- | --- |
| Flutter & Dart | `sdk: ^3.13.2` | Framework UI dan bahasa pemrograman |
| `flutter_riverpod` | `^3.4.3` | State management (`Provider`, `FutureProvider`, `NotifierProvider`, `ConsumerStatefulWidget`) |
| `sqflite` & `sqflite_common_ffi` | `^2.4.4+1` / `^2.3.0` | Penyimpanan catatan lokal SQLite & dukungan test desktop |
| `dio` | `^5.11.1` | HTTP client untuk sinkronisasi/cache posts |
| `go_router` | `^18.0.2` | Navigasi antarhalaman (`/`, `/settings`, `/posts`, `/note/:id`) |
| `shared_preferences` | `^2.5.6` | Penyimpanan preferensi tema gelap/terang dan waktu terakhir dibuka |
| `flutter_test` | SDK | Unit test dan widget test |

---

## Struktur Folder

```text
09-week-9-ai-assisted-development/
├── docs/
│   └── ai-log.md                          # Prompt 5 slot, output awal AI, verifikasi 6 langkah, bug/halusinasi, & AI Challenge
├── screenshots/                           # Bukti screenshot uji manual & terminal analyze/test
├── week5_offline_notes/
│   ├── docs/
│   │   └── ai-log.md
│   ├── lib/
│   │   ├── data/
│   │   │   ├── local/
│   │   │   │   ├── db.dart
│   │   │   │   ├── note.dart
│   │   │   │   └── post.dart
│   │   │   ├── repositories/
│   │   │   │   └── note_repository.dart
│   │   │   ├── prefs.dart
│   │   │   └── sync.dart
│   │   ├── domain/
│   │   │   └── search_notes.dart          # Fungsi murni filterNotes (pure Dart)
│   │   ├── pages/
│   │   │   ├── note_detail_page.dart
│   │   │   ├── notes_page.dart            # UI kolom pencarian & empty state
│   │   │   ├── posts_page.dart
│   │   │   └── settings_page.dart
│   │   ├── widgets/
│   │   │   └── note_tile.dart
│   │   └── main.dart
│   ├── test/
│   │   ├── search_empty_state_test.dart   # Widget test empty state & tombol clear
│   │   ├── search_filter_test.dart        # Unit test fungsi filterNotes
│   │   └── widget_test.dart               # Smoke widget test aplikasi
│   └── pubspec.yaml
└── README.md
```

---

## Cara Menjalankan & Menguji

Masuk ke direktori proyek Flutter lalu jalankan perintah berikut:

```powershell
cd 09-week-9-ai-assisted-development\week5_offline_notes
flutter pub get
flutter run
```

Perintah verifikasi (analisis statis & pengujian):

```powershell
flutter analyze
dart format --set-exit-if-changed lib test
flutter test
```

---

## Konsep Workflow AI & Halusinasi

### 1. Siklus Generate sampai Explain
1. **Prompt**: Menulis instruksi jelas lengkap dengan konteks proyek dan batasan.
2. **Generate**: AI mengusulkan kode awal.
3. **Verify**: Membaca tiap baris, cek impor lintas layer, dan cek API nyata sesuai versi package.
4. **Test**: Menjalankan `flutter analyze` serta unit/widget test.
5. **Refactor**: Merapikan logika ke layer yang tepat (*Clean Architecture*).
6. **Explain**: Mampu menjelaskan setiap keputusan teknis tanpa bergantung pada AI.

### 2. Yang AI Kuasai vs Tidak

| Area | Contoh | Sikap yang Diterapkan |
| --- | --- | --- |
| **Kuat** | *Boilerplate* widget, struktur awal test, draft dokumentasi | Dimanfaatkan, tetap dibaca dan diuji |
| **Lemah** | API versi package terbaru (`flutter_riverpod` v3), deprecated API Flutter SDK, aturan layer proyek | Verifikasi ekstra terhadap `pubspec.yaml` & `flutter analyze` |
| **Berbahaya** | Token autentikasi, API key, secret, query raw sensitif | Jangan pernah menempel secret ke prompt; tulis manual |

### 3. Tiga Pola Halusinasi Flutter yang Diwaspadai
- **Method/Simbol Fiktif**: AI mengasumsikan fungsi atau provider yang tidak ada.
- **Package Kadaluarsa**: AI memakai pola `StateProvider` dari Riverpod versi lama padahal `pubspec.yaml` menggunakan `flutter_riverpod: ^3.4.3`.
- **API Deprecated / Logika Keliru**: AI memakai `.withOpacity()` yang sudah deprecated di Flutter SDK terbaru (seharusnya `.withValues(alpha: ...)`), atau lupa menangani kasus *whitespace* dan *case-insensitivity*.

---

## Praktikum 1 — Prompt dan Context Engineering

### Formula 5 Slot yang Digunakan

Prompt inti yang digunakan (tersimpan lengkap di [`docs/ai-log.md`](docs/ai-log.md)):

| Slot | Isi Prompt |
| --- | --- |
| **Peran** | Senior Flutter developer yang paham Clean Architecture dan Riverpod. |
| **Konteks** | Project `week5_offline_notes`, arsitektur `presentation -> domain <- data`, Riverpod `^3.4.3`, SQLite `^2.4.4+1`, Dio `^5.11.1`, GoRouter `^18.0.2`. |
| **Tugas** | Tambahkan fitur pencarian berdasarkan judul notes (tidak case-sensitive), lengkap dengan empty state saat tidak ada hasil. |
| **Batas** | Jangan ubah arsitektur yang ada; widget dilarang memanggil SQLite/Dio langsung; layer `domain` dilarang mengimpor Flutter, Dio, atau SQLite; maksimal 80 baris kode baru. |
| **Output** | Daftar file, kode lengkap, 3 test case (cocok, tak cocok, beda huruf besar/kecil), serta cara uji manual. |

### Perbandingan Prompt Buruk vs Baik
- **Buruk**: `"Buatkan search notes yang keren"` → terlalu kabur, berisiko memicu AI menaruh query SQLite langsung di dalam widget atau mengubah struktur folder.
- **Baik**: Menyebutkan arsitektur (`presentation -> domain <- data`), versi package dari `pubspec.yaml`, batasan impor layer `domain`, dan format test yang diminta—tanpa menyertakan token/secret apa pun.

---

## Praktikum 2 — Generate dan Verifikasi Search

### Ringkasan Verifikasi 6 Langkah
1. **Baca Tiap Baris & Logika**: Memastikan `filterNotes` di `lib/domain/search_notes.dart` membersihkan input dengan `query.trim().toLowerCase()` dan mengembalikan semua catatan bila query kosong.
2. **Cek Import Layer `domain/`**: `lib/domain/search_notes.dart` hanya mengimpor `../data/local/note.dart`—bebas dari `package:flutter`, `package:dio`, maupun `package:sqflite`.
3. **Cek Ketersediaan API**: Mengecek kompatibilitas kode usulan AI terhadap `flutter_riverpod: ^3.4.3` dan Flutter SDK.
4. **Static Analysis**: Menjalankan `flutter analyze` hingga bebas error dan warning.
5. **Menulis & Menjalankan Test Bukti**: Menulis 3 skenario unit test di `test/search_filter_test.dart` dan 1 widget test empty state di `test/search_empty_state_test.dart`.
6. **Uji Manual**: Memverifikasi perilaku untuk query kosong, query cocok, dan query tak cocok.

### Temuan Bug / Halusinasi AI yang Dibuktikan

| Atribut | Keterangan |
| --- | --- |
| **Deskripsi Bug/Halusinasi** | AI mengasumsikan tersedianya `StateProvider` pada `flutter_riverpod: ^3.4.3` dan menggunakan API deprecated `.withOpacity()` untuk warna empty state. |
| **Cara Membuktikan** | Menjalankan `flutter analyze` pada proyek. |
| **Bukti Error** | `undefined_function` pada `StateProvider` dan info `deprecated_member_use` untuk `withOpacity` (selengkapnya di [`docs/ai-log.md`](docs/ai-log.md)). |
| **Tindakan Perbaikan** | Memindahkan aturan filter murni ke `lib/domain/search_notes.dart`, memakai state lokal `_searchQuery` pada `ConsumerStatefulWidget` di `NotesPage`, dan menghindari API deprecated. |

---

## Praktikum 3 — Debug dan Refactor

### Pemisahan Layer (*Clean Architecture*)
Alur data pencarian disusun agar setiap layer hanya memegang satu tanggung jawab:

```text
widget (NotesPage: UI TextField & empty state)
  -> state lokal (_searchQuery) & provider (notesProvider)
    -> domain pure function (filterNotes di lib/domain/search_notes.dart)
      -> repository (NoteRepository di lib/data/repositories/note_repository.dart -> SQLite)
```

- `NotesPage` tidak melakukan query SQLite langsung untuk pencarian; data diambil via `notesProvider` lalu disaring melalui `filterNotes(notes, _searchQuery)`.
- Fungsi domain `filterNotes` berukuran ringkas (11 baris) sehingga mudah diuji secara terisolasi tanpa membutuhkan database SQLite maupun widget tree.

---

## AI Challenge (Review Kode & Verification Checklist)

### Prompt Review
```text
Review kode search Flutter ini sebagai senior dev.
Konteks: feature-first (presentation->domain<-data), Riverpod, SQLite + Dio.
Fokus: kebenaran, arsitektur, test. Abaikan style.
Beri 3 temuan + level blocker/saran + alasan.
```

### Tabel Terima / Tolak Saran AI

| No | Temuan & Usulan AI | Level | Keputusan | Alasan Teknis & Bukti |
| --- | --- | --- | :---: | --- |
| 1 | Pertahankan `filterNotes` di layer `domain` sebagai pure function dan pastikan edge case (spasi & query kosong) teruji. | Saran | **DITERIMA** | Terbukti dari `lib/domain/search_notes.dart` yang bebas impor Flutter/Dio/SQLite serta 3 skenario test yang lulus di `test/search_filter_test.dart`. |
| 2 | Pindahkan pencarian ke query SQLite `WHERE title LIKE '%query%'` di `NoteRepository`. | Saran | **DITOLAK** | Melanggar batas praktikum (*domain murni, jangan ubah arsitektur*). Untuk data catatan lokal berukuran kecil–menengah, *in-memory filtering* jauh lebih cepat tanpa I/O disk berulang di setiap ketukan keyboard dan tidak mempersulit unit testing. |
| 3 | Tambahkan package pihak ketiga `rxdart` untuk *debouncing* input pencarian 300ms. | Saran | **DITOLAK** | *Over-engineering* untuk filter list di memori. `List.where` berjalan instan tanpa frame drop sehingga menambah dependency eksternal tidak diperlukan. |

Detail lengkap tersedia pada bagian 4 di [`docs/ai-log.md`](docs/ai-log.md).

---

## Testing & Bukti Mesin Hijau

### Daftar Pengujian
1. **Unit Test (`test/search_filter_test.dart`)**:
   - `filter abaikan huruf besar/kecil` — query `'belanja'` cocok dengan `'Belanja sayur'` dan `'BELANJA bulanan'`.
   - `query tak cocok kembalikan kosong` — query `'zzz-tak-ada'` menghasilkan list kosong.
   - `query kosong kembalikan semua catatan` — query `''` dan `'   '` mengembalikan seluruh catatan.
2. **Widget Test Empty State (`test/search_empty_state_test.dart`)**:
   - Memastikan daftar catatan awal tampil normal (menggunakan `ProviderScope` overrides untuk `notesProvider` dan `dirtyCountProvider`).
   - Mengetik `'flutter-tak-ada'` memunculkan `Icons.search_off` dan teks `'Tidak ada catatan dengan judul "flutter-tak-ada"'`.
   - Menekan tombol `Icons.clear` mengembalikan seluruh catatan awal dan menghilangkan empty state.
3. **Widget Test Aplikasi (`test/widget_test.dart`)**:
   - Memastikan `MyApp` menampilkan halaman `'Catatan Offline'` dan tombol `'Catatan'`.

### Hasil Eksekusi Lokal (`flutter analyze` & `flutter test`)

```text
Analyzing week5_offline_notes...
No issues found! (ran in 82.5s)
```

```text
00:00 +0: loading .../test/search_empty_state_test.dart
00:00 +0: .../test/search_filter_test.dart: Search Notes Filter Tests filter abaikan huruf besar/kecil
00:00 +1: .../test/search_filter_test.dart: Search Notes Filter Tests query tak cocok kembalikan kosong
00:00 +2: .../test/search_filter_test.dart: Search Notes Filter Tests query kosong kembalikan semua catatan
00:00 +3: .../test/search_empty_state_test.dart: Menampilkan empty state saat pencarian tidak menemukan hasil
00:02 +4: .../test/widget_test.dart: App menampilkan halaman catatan
00:02 +5: .../test/widget_test.dart: (tearDownAll)
00:02 +5: All tests passed!
```

*(Catatan: Untuk pemeriksaan format, jalankan `dart format lib test` agar tidak memindai folder `build/` di Windows.)*

---

## Error Umum dan Solusinya

| Gejala | Penyebab Umum | Solusi |
| --- | --- | --- |
| Method / Provider tidak ditemukan (`StateProvider`) | Halusinasi API AI yang mengacu versi package lama | Cek `pubspec.yaml` / `pub.dev` dan autocomplete IDE; gunakan `NotifierProvider` atau state lokal widget |
| API deprecated (`withOpacity`) | AI memakai pola Flutter SDK lama | Ganti dengan `.withValues(alpha: ...)` sesuai saran `flutter analyze` |
| Import lintas layer di `domain/` | Konteks arsitektur tidak ditegaskan pada prompt | Tegaskan batas pada prompt dan ekstrak fungsi murni ke `lib/domain/` |
| Banyak test merah sekaligus | Prompt terlalu besar dalam satu kali generate | Batasi prompt ke 1 fitur kecil + 1 test bukti |
| `dart format .` gagal di folder `build/` | Formatter ikut memindai artefak build Windows yang path-nya panjang | Targetkan folder sumber secara spesifik: `dart format --set-exit-if-changed lib test` |

---

## Checklist Verifikasi Mandiri

- [x] Prompt 5 slot + konteks proyek terdokumentasi di [`docs/ai-log.md`](docs/ai-log.md).
- [x] Logika pencarian diisolasi ke fungsi murni `lib/domain/search_notes.dart` tanpa impor Flutter/Dio/SQLite.
- [x] `flutter analyze` bersih (`No issues found!`) dan seluruh test (`flutter test`, 5 test) hijau.
- [x] Minimal 1 temuan AI dibuktikan dan diterima, serta minimal 1 saran AI ditolak dengan alasan teknis tertulis.
- [x] Widget test empty state (`test/search_empty_state_test.dart`) tersedia dan lulus.
- [x] Screenshot uji manual kondisi query (kosong, cocok, *case-insensitive*, dan *empty state*) serta bukti terminal `flutter analyze` & `flutter test` tersimpan di folder `screenshots/`.

---

## Refleksi

| Pertanyaan | Jawaban |
| --- | --- |
| **1. Satu halusinasi AI apa yang Anda temukan dan bagaimana membuktikannya?** | AI mengusulkan `StateProvider` yang sudah tidak tersedia pada setup `flutter_riverpod: ^3.4.3` serta memakai `.withOpacity()` yang telah deprecated. Keduanya dibuktikan langsung lewat output error/info dari `flutter analyze`. |
| **2. Prompt mana yang paling membantu dan apa yang Anda ubah?** | Prompt berstruktur **5 slot** (Peran, Konteks + versi package dari `pubspec.yaml`, Tugas, Batas arsitektur, dan Output). Penambahan batas larangan impor Flutter/SQLite/Dio di layer `domain` dan batas maksimal 80 baris membuat kode AI jauh lebih fokus dan mudah diverifikasi. |
| **3. Satu refactor apa yang Anda lakukan pada kode AI?** | Memisahkan logika filtering dari UI/provider ke fungsi murni `filterNotes` di `lib/domain/search_notes.dart` dan mengganti `StateProvider` dengan state lokal `_searchQuery` di `NotesPage` sehingga `domain` tetap pure Dart dan mudah diuji dengan unit test. |
| **4. Keputusan terima/tolak mana yang paling sulit?** | Menolak saran AI untuk memindahkan pencarian ke query SQLite (`WHERE title LIKE ?`). Secara teori SQLite lebih hemat memori untuk puluhan ribu baris, namun untuk skala aplikasi catatan offline ini akan melanggar batasan arsitektur praktikum, menambah latensi I/O per ketukan keyboard, serta membuat unit test menjadi bergantung pada mock database. |

---

## Screenshot Uji Manual

### 1. Pengujian Fitur Pencarian pada Aplikasi

| Kondisi Query Kosong | Query Cocok (`"bulanan"`) | Query *Case-Insensitive* (`"BELANJA"`) | Query Tak Cocok (*Empty State*) |
| --- | --- | --- | --- |
| ![Query kosong](screenshots/1_query_kosong.jpg) | ![Query cocok](screenshots/2_query_cocok.jpg) | ![Query case-insensitive](screenshots/3_query_case_insensitive.jpg) | ![Empty state pencarian](screenshots/4_query_tak_cocok_empty_state.jpg) |

- **Query Kosong**: Menampilkan seluruh 3 catatan (`tugas PCVK`, `belanja sayur`, `Belanja bulanan`) dari SQLite lokal.
- **Query Cocok (`"bulanan"`)**: Menyaring dan hanya menampilkan catatan `Belanja bulanan`.
- **Query *Case-Insensitive* (`"BELANJA"`)**: Tetap menemukan `belanja sayur` dan `Belanja bulanan` meskipun query diketik dengan huruf kapital semua.
- **Query Tak Cocok (`"tugas pemmob"`)**: Menampilkan ikon `Icons.search_off` dan teks `Tidak ada catatan dengan judul "tugas pemmob"`.

### 2. Bukti Terminal (`flutter analyze` & `flutter test`)

| Hasil `flutter analyze` | Hasil `flutter test` |
| --- | --- |
| ![Hasil flutter analyze](screenshots/5_flutter_analyze.png) | ![Hasil flutter test](screenshots/6_flutter_test.png) |

---

## Referensi Pendukung

- [Codelab Minggu 9: AI-Assisted Development / Vibe Coding](https://jti-polinema.github.io/flutter-codelab/09-minggu-9-ai-assisted-development-vibe-coding/)
- [Flutter: Using IDEs and static analysis](https://docs.flutter.dev/tools/devtools/overview)
- [Dart: Linter rules](https://dart.dev/tools/linter-rules)
- [Riverpod: Getting started](https://riverpod.dev/docs/introduction/getting_started)

