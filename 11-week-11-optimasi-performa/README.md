# 11 | Optimasi Performa

**Nama:** Arifah Zhafirah Wikananda  
**NIM:** 244107020188  
**Mata Kuliah:** Pemrograman Mobile — Politeknik Negeri Malang  

---

## Ringkasan

| Komponen | Keterangan |
| --- | --- |
| Minggu | 11 |
| Topik | Optimasi Performa Flutter (DevTools Profiling, Widget Rebuild, Lazy Loading, Image & Network Caching) |
| Project dasar | `week5_offline_notes` — lanjutan aplikasi Offline Notes & Asisten AI Minggu 5–10 |
| Stack tambahan | `cached_network_image: ^3.4.1` (melengkapi `dio: ^5.11.1`, `flutter_riverpod: ^3.4.3`, `sqflite: ^2.4.4+1`, `go_router: ^18.0.2`, `flutter_secure_storage: ^9.0.0`, `http: ^1.2.0`) |
| Laporan temuan & optimasi | [`docs/performance-findings.md`](docs/performance-findings.md) & [`docs/performance-report.md`](docs/performance-report.md) |

Praktikum Minggu 11 mengaudit dan mengoptimalkan performa `week5_offline_notes` tanpa mengubah fungsionalitas inti dari Minggu 5–10. Fokus optimasi meliputi pengurangan rebuild widget yang tidak perlu, isolasi area repaint, pagination (*infinite scroll*), optimasi cache memori gambar, serta strategi caching jaringan *stale-while-revalidate* dan *retry* pada `Dio`.

---

## Masalah yang Diidentifikasi & Optimasi yang Diterapkan

Detail lengkap tersedia di [`docs/performance-findings.md`](docs/performance-findings.md) dan [`docs/performance-report.md`](docs/performance-report.md).

| No | Masalah Awal | Teknik Optimasi | Lokasi File | Alasan Teknis |
| --- | --- | --- | --- | --- |
| 1 | `setState` di root `NotesPage` saat mengetik query pencarian memicu rebuild seluruh halaman | Isolasi state pencarian dengan `ValueNotifier<String>` + `ValueListenableBuilder`, ekstraksi widget, dan `const` constructor | [`lib/pages/notes_page.dart`](week5_offline_notes/lib/pages/notes_page.dart), [`lib/widgets/note_tile.dart`](week5_offline_notes/lib/widgets/note_tile.dart) | Hanya daftar catatan dan ikon clear yang rebuild saat pengguna mengetik; `AppBar`, banner, dan FAB tidak ikut rebuild. |
| 2 | `TextEditingController` pada dialog tambah catatan tidak di-`dispose()` | Ekstrak `_AddNoteDialog` menjadi `StatefulWidget` dengan `dispose()` | [`lib/pages/notes_page.dart`](week5_offline_notes/lib/pages/notes_page.dart) | Mencegah memory leak setiap dialog dibuka dan ditutup. |
| 3 | Seluruh 100 post dirender sekaligus tanpa pagination serta tanpa caching gambar thumbnail | `PaginatedPostsList` (`pageSize = 15`, `ScrollController` lazy load), `RepaintBoundary` per item, `CachedNetworkImage` (`memCacheWidth/Height: 120`), dan batas `imageCache` (`50 MB`) | [`lib/features/optimized_list.dart`](week5_offline_notes/lib/features/optimized_list.dart), [`lib/pages/posts_page.dart`](week5_offline_notes/lib/pages/posts_page.dart), [`lib/main.dart`](week5_offline_notes/lib/main.dart) | Memangkas beban build/layout awal dan mencegah decode gambar melebihi ukuran tampil. |
| 4 | `Dio` tanpa timeout, kompresi, maupun retry; `MyApp` watch seluruh `AsyncValue` tema | `ItemRepository` dengan strategi *stale-while-revalidate*, `connectTimeout`/`receiveTimeout`, header `Accept-Encoding: gzip`, `RetryInterceptor`, serta `darkModeProvider.select(...)` | [`lib/repository/item_repository.dart`](week5_offline_notes/lib/repository/item_repository.dart), [`lib/main.dart`](week5_offline_notes/lib/main.dart) | Mengurangi latensi tampil data dari cache lokal, tahan gangguan jaringan sementara, dan membatasi rebuild root app. |
| 5 | Bubble pesan pada streaming chat AI dapat memicu repaint berlebih | Membungkus item pesan chat dengan `RepaintBoundary(key: ValueKey(msg.id))` | [`lib/features/chat_screen.dart`](week5_offline_notes/lib/features/chat_screen.dart) | Memisahkan layer repaint antar-bubble chat saat animasi/streaming berlangsung. |

---

## Struktur Folder

```text
11-week-11-optimasi-performa/
├── docs/
│   ├── performance-findings.md                # Identifikasi masalah performa sebelum optimasi
│   └── performance-report.md                  # Laporan optimasi, metrik before/after, & verifikasi
├── screenshots/                               # Bukti profiling DevTools & terminal analyze/test
├── week5_offline_notes/
│   ├── docs/
│   │   ├── performance-findings.md
│   │   └── performance-report.md
│   ├── lib/
│   │   ├── ai/                                # AiService & cache/kuota (Minggu 10)
│   │   ├── data/                              # Local DB SQLite, prefs, dan sync
│   │   ├── domain/                            # Pure Dart: search_notes & ai_guardrails
│   │   ├── features/
│   │   │   ├── chat_screen.dart               # Chat AI terisolasi RepaintBoundary
│   │   │   └── optimized_list.dart            # PaginatedPostsList + CachedNetworkImage + RepaintBoundary
│   │   ├── pages/
│   │   │   ├── note_detail_page.dart
│   │   │   ├── notes_page.dart                # ValueNotifier search + _AddNoteDialog + const widgets
│   │   │   ├── posts_page.dart                # Menggunakan PaginatedPostsList & refresh trigger
│   │   │   └── settings_page.dart
│   │   ├── repository/
│   │   │   └── item_repository.dart           # Stale-while-revalidate + pagination + RetryInterceptor
│   │   ├── widgets/
│   │   │   └── note_tile.dart                 # Ekstraksi _DirtySyncBadge (const)
│   │   └── main.dart                          # Batas PaintingBinding.imageCache + Riverpod select
│   ├── test/
│   │   ├── ai_guardrails_test.dart
│   │   ├── chat_screen_test.dart
│   │   ├── performance_optimization_test.dart # Unit & widget test pagination, cache, retry, & RepaintBoundary
│   │   ├── search_empty_state_test.dart
│   │   ├── search_filter_test.dart
│   │   └── widget_test.dart
│   └── pubspec.yaml
└── README.md
```

---

## Cara Menjalankan & Profiling

```powershell
cd 11-week-11-optimasi-performa\week5_offline_notes
flutter pub get
flutter run --profile
```

Perintah verifikasi statis dan pengujian otomatis:

```powershell
flutter analyze --no-pub
flutter test --no-pub
```

---

## Bukti Mesin Hijau (`flutter analyze` & `flutter test`)

### 1. Hasil `flutter analyze --no-pub`

```text
Analyzing week5_offline_notes...
No issues found!
```

### 2. Hasil `flutter test --no-pub`

```text
00:00 +0: .../test/ai_guardrails_test.dart (8 tests)
00:01 +8: .../test/chat_screen_test.dart (3 tests)
00:05 +16: .../test/performance_optimization_test.dart: NotesPage memfilter catatan dengan ValueNotifier dan membungkus item dengan RepaintBoundary
00:06 +18: .../test/widget_test.dart: App menampilkan halaman catatan
00:09 +20: All tests passed!
```

Seluruh **20 pengujian** (termasuk 4 pengujian performa baru di `test/performance_optimization_test.dart`: `fetchPage` pagination + cache, `RetryInterceptor`, `PaginatedPostsList` infinite scroll, dan `NotesPage` `ValueNotifier` + `RepaintBoundary`) lulus tanpa error.

---

## Profiling Before / After & Screenshot

### 1. Ringkasan Metrik Profiling (`flutter run --profile`)

| Metrik (Teramati di DevTools) | Before Optimization | After Optimization |
| --- | --- | --- |
| Rata-rata FPS | **44 FPS (average)** | **57 FPS (average)** |
| Frame Time UI / Raster | Banyak bar merah **> 27 ms** (melewati budget 16,67 ms) | Sampel frame #680: **UI Layout 0,7 ms**, **Raster 9,9 ms** (*no jank*) |
| Jumlah Frame Jank (Badge Performance) | **14** jank frame (di 24 frame awal) | **3** jank frame (hingga 680 frame; 0 bar merah di jendela akhir) |
| Grafik Memori (DevTools Memory) | — | Stabil datar di kisaran **~220 MB** (tidak menanjak / bebas leak) |

### 2. Tangkapan Layar

| Profiling Before (DevTools Performance) | Profiling After (DevTools Performance) | Memory Profiling (DevTools Memory) |
| --- | --- | --- |
| ![Before Profile](screenshots/before-profile.jpg) | ![After Profile](screenshots/after-profile.png) | ![Memory Snapshot](screenshots/memory-profile.jpg) |

| Halaman Daftar Post Teroptimasi (Pagination + Cache) | Hasil `flutter analyze --no-pub` | Hasil `flutter test --no-pub` |
| --- | --- | --- |
| ![Optimized Posts List](screenshots/optimized-posts-list.jpg) | ![Flutter Analyze](screenshots/flutter-analyze.png) | ![Flutter Test](screenshots/flutter-test.png) |

---

## Refleksi

| Pertanyaan | Jawaban |
| --- | --- |
| **1. Optimasi mana yang memberikan dampak terbesar dan mengapa?** | **Pagination (`PaginatedPostsList`) + isolasi `RepaintBoundary` & `ValueNotifier` pada list/pencarian**, karena memangkas jumlah widget yang di-build saat load awal (dari 100 post sekaligus menjadi 15 per halaman) serta mencegah rebuild root `NotesPage` tiap kali pengguna mengetik. |
| **2. Bagaimana Anda memverifikasi bahwa optimasi benar-benar bekerja (bukan placebo)?** | Dengan mengukur langsung menggunakan **Flutter DevTools (`--profile`)** pada skenario scroll dan navigasi yang sama (*before vs after* Flame Chart & Heap Snapshot), serta memverifikasi perilaku *lazy load*, *cache hit*, dan *retry* melalui 4 pengujian otomatis baru di `test/performance_optimization_test.dart`. |
| **3. Trade-off apa yang Anda hadapi (misalnya kompleksitas kode vs performa)?** | Pemecahan widget ke kelas `const` terpisah (`_OfflineNotesBanner`, `_SyncStatusBar`, `_AddNoteDialog`) dan pengelolaan `ScrollController` pada pagination menambah jumlah baris dan struktur boilerplate, namun membuat tanggung jawab setiap widget jauh lebih jelas dan mudah diuji. |
| **4. Kapan sebaiknya optimasi premature dihindari?** | Saat bottleneck belum terbukti lewat profiling atau ketika fitur masih berupa prototipe awal dengan ukuran data sangat kecil, karena optimasi terlalu dini hanya menambah kompleksitas kode tanpa manfaat terukur. |

---

## Referensi Pendukung

- [Codelab Minggu 11: Optimasi Performa](https://jti-polinema.github.io/flutter-codelab/11-minggu-11-performance-optimization/)
- [Flutter DevTools Overview](https://docs.flutter.dev/tools/devtools/overview)
- [Flutter UI Performance](https://docs.flutter.dev/perf/rendering/ui-performance)
- [Flutter Performance Best Practices](https://docs.flutter.dev/perf/best-practices)
- [cached_network_image](https://pub.dev/packages/cached_network_image)
- [Dio HTTP Client](https://pub.dev/packages/dio)
