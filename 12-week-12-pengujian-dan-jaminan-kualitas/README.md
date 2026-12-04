# 12 | Pengujian dan Jaminan Kualitas

**Nama:** Arifah Zhafirah Wikananda  
**NIM:** 244107020188  
**Mata Kuliah:** Pemrograman Mobile — Politeknik Negeri Malang  

---

## Ringkasan

| Komponen | Keterangan |
| --- | --- |
| Minggu | 12 |
| Topik | Pengujian dan Jaminan Kualitas (Unit Test, Widget Test, Fake Repository, Integration Test, Code Coverage) |
| Project dasar | `week5_offline_notes` — lanjutan aplikasi Offline Notes, Asisten AI & Optimasi Performa Minggu 5–11 |
| Stack pengujian | `flutter_test`, `integration_test` (SDK), `FakeNoteRepository`, `lcov.info` |
| Rencana skenario uji | [`docs/test-plan.md`](docs/test-plan.md) |

Praktikum Minggu 12 memperkuat keandalan `week5_offline_notes` dengan memisahkan aturan validasi dan kontrak repository agar mudah diuji tanpa ketergantungan database/jaringan, menambahkan validasi form beserta `Key` eksplisit di UI, menyusun suite unit test, widget test, integration test, serta mengevaluasi laporan cakupan kode (`flutter test --coverage`).

---

## Arsitektur Mudah Diuji (*Testable Architecture*) & Perubahan Kode

1. **Aturan Validasi Murni (`lib/domain/note_validator.dart`)**:
   - Menambahkan fungsi `isValidNoteTitle(String value)` dan `validateNoteTitle(String value)` (pure Dart) untuk menolak judul kosong atau hanya spasi.
2. **Kontrak Repository & Service (`lib/domain/note_repository_contract.dart`)**:
   - Mendefinisikan `abstract interface class NoteRepositoryContract` yang diimplementasikan oleh `NoteRepository` ([`note_repository.dart`](week5_offline_notes/lib/data/repositories/note_repository.dart)).
   - Menambahkan `NoteService(this._repository)` sehingga seluruh logika `loadNotes()`, `createNote()`, `removeNote()`, dan `countUnsynced()` dapat diuji dengan `FakeNoteRepository` tanpa SQLite maupun internet.
3. **Validasi UI & `Key` Kontrol (`lib/pages/notes_page.dart`)**:
   - Menambahkan `errorText` (`'Judul catatan tidak boleh kosong'`) di `_AddNoteDialog` ketika pengguna menekan simpan dengan judul kosong/spasi saja.
   - Menambahkan `Key` eksplisit (`add-note-fab`, `notes-search-field`, `note-title-field`, `note-body-field`, `save-note-button`) agar widget test dan integration test stabil.

---

## Daftar Suite Pengujian

| Jenis | File Test | Fokus Pengujian | Jumlah Test |
| --- | --- | --- | :---: |
| Unit Test | [`test/note_validator_test.dart`](week5_offline_notes/test/note_validator_test.dart) | Validasi judul normal, spasi tepi, kosong, spasi saja, `\n\t` | 3 |
| Unit Test | [`test/note_service_fake_repo_test.dart`](week5_offline_notes/test/note_service_fake_repo_test.dart) | `NoteService` + `FakeNoteRepository` (sukses, propagasi error, tolak judul kosong) | 3 |
| Widget Test | [`test/notes_qa_widget_test.dart`](week5_offline_notes/test/notes_qa_widget_test.dart) | Tampilan error repo, validasi form kosong di `_AddNoteDialog`, tambah catatan valid | 2 |
| Unit & Widget Regresi (Minggu 9–11) | `search_filter_test.dart`, `search_empty_state_test.dart`, `ai_guardrails_test.dart`, `chat_screen_test.dart`, `performance_optimization_test.dart`, `widget_test.dart` | Pencarian, empty state, AI guardrails/cache/fallback, pagination, `RepaintBoundary` | 20 |
| Integration Test | [`integration_test/app_test.dart`](week5_offline_notes/integration_test/app_test.dart) | Alur end-to-end: buka dialog, cek validasi kosong, tambah catatan unik, cari catatan | 1 |

Detail skenario per kasus uji tersedia pada [`docs/test-plan.md`](docs/test-plan.md).

---

## Struktur Folder

```text
12-week-12-pengujian-dan-jaminan-kualitas/
├── docs/
│   └── test-plan.md                               # Matriks skenario unit, widget, & integration test
├── screenshots/                                   # Bukti terminal analyze, test, coverage, & integration test
├── week5_offline_notes/
│   ├── docs/
│   │   └── test-plan.md
│   ├── integration_test/
│   │   └── app_test.dart                          # Pengujian integrasi alur utama catatan
│   ├── lib/
│   │   ├── domain/
│   │   │   ├── note_repository_contract.dart      # Kontrak repository & NoteService
│   │   │   ├── note_validator.dart                # Validasi judul catatan (isValidNoteTitle)
│   │   │   ├── ai_guardrails.dart
│   │   │   └── search_notes.dart
│   │   ├── data/
│   │   │   ├── repositories/note_repository.dart  # Implements NoteRepositoryContract
│   │   │   └── sync.dart                          # Menerima NoteRepositoryContract
│   │   └── pages/
│   │       └── notes_page.dart                    # Integrasi NoteService, errorText validasi, & Keys
│   ├── test/
│   │   ├── note_service_fake_repo_test.dart       # Unit test async + FakeNoteRepository
│   │   ├── note_validator_test.dart               # Unit test logika & kasus tepi (AAA + group)
│   │   ├── notes_qa_widget_test.dart              # Widget test interaksi form, error, & empty state
│   │   └── ... (suite regresi Minggu 9-11)
│   └── pubspec.yaml                               # Tambah integration_test (sdk: flutter)
└── README.md
```

---

## Cara Menjalankan Pengujian

```powershell
cd 12-week-12-pengujian-dan-jaminan-kualitas\week5_offline_notes
flutter pub get
flutter analyze --no-pub
flutter test --coverage --no-pub
```

Untuk menjalankan pengujian integrasi pada emulator/perangkat Android aktif:

```powershell
flutter devices
flutter test integration_test/app_test.dart -d <device_id>
```

---

## Hasil Pemeriksaan (`flutter analyze`, `flutter test`, & Coverage)

### 1. Hasil `flutter analyze --no-pub`

```text
Analyzing week5_offline_notes...
No issues found!
```

### 2. Hasil `flutter test --coverage --no-pub`

```text
00:00 +0: .../test/ai_guardrails_test.dart (8 tests)
00:08 +8: .../test/chat_screen_test.dart (3 tests)
00:13 +15: .../test/notes_qa_widget_test.dart: NotesPage QA Widget Tests menampilkan pesan error saat repository gagal memuat data
00:15 +18: .../test/notes_qa_widget_test.dart: NotesPage QA Widget Tests menolak input judul kosong dan menyimpan catatan baru saat input valid
00:17 +19: .../test/performance_optimization_test.dart (4 tests)
00:21 +25: .../test/search_empty_state_test.dart
00:25 +28: .../test/widget_test.dart
00:27 +28: All tests passed!
```

Seluruh **28 pengujian** unit dan widget test lulus tanpa error.

### 3. Ringkasan Cakupan Kode (`coverage/lcov.info`)

| File / Modul | Baris Teruji (`LH/LF`) | Persentase |
| --- | :---: | :---: |
| **Total Proyek (`lib/`)** | **898 / 1288** | **69,7%** |
| `lib/domain/note_validator.dart` | 4 / 4 | 100,0% |
| `lib/domain/search_notes.dart` | 5 / 5 | 100,0% |
| `lib/widgets/note_tile.dart` | 40 / 40 | 100,0% |
| `lib/ai/ai_cache_and_quota.dart` | 35 / 36 | 97,2% |
| `lib/domain/ai_guardrails.dart` | 34 / 37 | 91,9% |
| `lib/features/chat_screen.dart` | 238 / 270 | 88,1% |
| `lib/ai/ai_service.dart` | 116 / 134 | 86,6% |
| `lib/pages/notes_page.dart` | 152 / 176 | 86,4% |
| `lib/domain/note_repository_contract.dart` | 11 / 13 | 84,6% |

> **Evaluasi Cakupan:** Logika domain kritis (`note_validator.dart`, `search_notes.dart`, `ai_guardrails.dart`, `note_repository_contract.dart`) serta UI inti (`notes_page.dart`, `chat_screen.dart`, `note_tile.dart`) sudah tercakup tinggi (> 84%–100%). File dengan cakupan rendah seperti `posts_page.dart` (1,6%) dan `note_detail_page.dart` (0,0%) serta `sync.dart` (3,1%) menjadi catatan tindak lanjut agar diuji pada iterasi berikutnya.

### 4. Status Integration Test (`integration_test/app_test.dart`)

- **Berhasil dijalankan pada perangkat Android `V2029`**:
  ```powershell
  flutter test integration_test/app_test.dart -d V2029
  ```
  ```text
  01:25 +1: All tests passed!
  ```
- *(Catatan: eksekusi via `-d windows` memerlukan Visual Studio C++ toolchain, sehingga pengujian integrasi dilakukan langsung pada perangkat Android `V2029`.)*

---

## Screenshot Bukti Pengujian

| Validasi Input Kosong pada Dialog | Hasil `flutter analyze --no-pub` |
| --- | --- |
| ![Validasi Judul Kosong](screenshots/invalid-title-validation.png) | ![Flutter Analyze](screenshots/flutter-analyze.png) |

| Hasil `flutter test --coverage` | Hasil Integration Test (`-d V2029`) |
| --- | --- |
| ![Flutter Test](screenshots/flutter-test.png) | ![Integration Test](screenshots/integration-test.jpg) |

---

## Refleksi

| Pertanyaan | Jawaban |
| --- | --- |
| **1. Bug apa yang paling mungkin terlewat tanpa pengujian yang Anda tulis?** | Dialog tambah catatan yang diam-diam menerima atau gagal tanpa pesan saat judul hanya berisi spasi (`'   '`), serta bug di mana error repository SQLite/API diam-diam dianggap sebagai daftar catatan kosong oleh UI. |
| **2. Bagian mana yang perlu fake, dan bagaimana fake itu membuat pengujian lebih konsisten?** | Layer akses data di belakang `NoteRepositoryContract` (diganti `FakeNoteRepository`) serta `AiService`/`ItemRepository`. Dengan fake, test berjalan dalam milidetik tanpa SQLite nyata atau jaringan internet, dan skenario error (`Exception`) dapat dipicu secara deterministik. |
| **3. Apa perbedaan nilai yang diberikan pengujian widget dan pengujian integrasi pada fitur Anda?** | Pengujian widget memverifikasi tampilan, validasi input, dan interaksi form secara cepat dan terisolasi dengan fake repository; sedangkan pengujian integrasi memverifikasi keterhubungan seluruh alur nyata mulai dari `main()`, SQLite/DI asli, navigasi/dialog, hingga pembaruan daftar pada perangkat aktif. |

---

## Referensi Pendukung

- [Codelab Minggu 12: Pengujian dan Jaminan Kualitas](https://jti-polinema.github.io/flutter-codelab/12-minggu-12-testing-quality-assurance/)
- [Testing Flutter apps](https://docs.flutter.dev/testing/overview)
- [Introduction to widget testing](https://docs.flutter.dev/cookbook/testing/widget/introduction)
- [Integration testing](https://docs.flutter.dev/testing/integration-tests)
- [Dart test package](https://pub.dev/packages/test)
