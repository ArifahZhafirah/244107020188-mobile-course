# Laporan Optimasi Performa (`docs/performance-report.md`)

Dokumen ini merangkum temuan baseline, teknik optimasi yang diterapkan pada `week5_offline_notes`, serta verifikasi hasil sesuai tugas Codelab Minggu 11 (*Optimasi Performa*).

---

## 1. Teknik Optimasi yang Diterapkan & Alasan Pemilihan

| No | Teknik Optimasi | File Terkait | Alasan Teknis |
| --- | --- | --- | --- |
| 1 | **`const` Constructor & Ekstraksi Widget** | `lib/pages/notes_page.dart`, `lib/pages/posts_page.dart`, `lib/widgets/note_tile.dart` | Memecah tree besar menjadi widget kecil (`_OfflineNotesBanner`, `_SyncStatusBar`, `_NotesEmptyState`, `_DirtySyncBadge`, `_OfflineToggleTile`, `_PostsStatusBar`) dengan `const` constructor agar Flutter melewati subtree statis saat parent rebuild. |
| 2 | **Granular Rebuild (`ValueNotifier` + `Riverpod select`)** | `lib/pages/notes_page.dart`, `lib/main.dart` | Mengganti `setState` root pada pencarian catatan dengan `ValueNotifier<String>` + `ValueListenableBuilder`, serta memakai `darkModeProvider.select(...)` di `MyApp` agar hanya bagian UI yang terdampak yang rebuild. |
| 3 | **`RepaintBoundary` & `ValueKey` pada Item List** | `lib/pages/notes_page.dart`, `lib/features/optimized_list.dart`, `lib/features/chat_screen.dart` | Mengisolasi lapisan paint tiap item (`NoteTile`, `PostListItem`, bubble `ChatScreen`) agar scroll cepat dan pembaruan streaming tidak memicu repaint ulang seluruh daftar. |
| 4 | **Pagination (Infinite Scroll) & Optimasi Gambar** | `lib/features/optimized_list.dart`, `lib/main.dart` | Mengimplementasikan `PaginatedPostsList` (`pageSize = 15`, trigger `maxScrollExtent - 200`), thumbnail `CachedNetworkImage` dengan `memCacheWidth: 120` & `memCacheHeight: 120`, serta membatasi `PaintingBinding.instance.imageCache` (`maximumSize = 100`, `maximumSizeBytes = 50 MB`). |
| 5 | **Stale-While-Revalidate Cache & `RetryInterceptor`** | `lib/repository/item_repository.dart` | Menyajikan data cache SQLite terlebih dahulu sambil memperbarui data di background, ditambah `BaseOptions` timeout (`10s`/`15s`), header `Accept-Encoding: gzip`, dan `RetryInterceptor` bertahap (`1s`, `2s`, `4s`). |
| 6 | **Perbaikan Memory Leak (`dispose`)** | `lib/pages/notes_page.dart` (`_AddNoteDialog`), `lib/features/optimized_list.dart` | Memindahkan `titleController` & `bodyController` ke `StatefulWidget` `_AddNoteDialog` dengan `dispose()`, serta memastikan `ScrollController` dan `ValueNotifier` dibuang saat `dispose()`. |

---

## 2. Pengukuran & Verifikasi DevTools (`--profile`)

### A. Metrik Profiling (Hasil DevTools pada perangkat Android `arm64`, Engine: Impeller)

| Metrik | Before (`screenshots/before-profile.jpg`) | After (`screenshots/after-profile.png`) | Keterangan |
| --- | --- | --- | --- |
| Rata-rata FPS | **44 FPS (average)** | **57 FPS (average)** | Kenaikan kelancaran render sebesar +13 FPS |
| Frame Time (UI / Raster) | Banyak bar merah **> 27 ms** | Sampel frame #680: **UI Layout 0,7 ms**, **Raster 9,9 ms** | Berada di bawah frame budget 16,67 ms (60 FPS) |
| Jumlah Frame Jank (Kuning / Merah) | **14** jank frame (pada 24 frame awal) | **3** jank frame (hingga frame #680) | Jank berkurang signifikan setelah pagination & `RepaintBoundary` |
| Grafik Memori (`screenshots/memory-profile.jpg`) | — | Stabil datar **~220 MB** | Tidak ada kenaikan heap terus-menerus |

### B. Tangkapan Layar DevTools (Before vs After)

| Before Optimization | After Optimization |
| --- | --- |
| ![Before Profile](../screenshots/before-profile.jpg) | ![After Profile](../screenshots/after-profile.png) |

---

## 3. Verifikasi Otomatis (`flutter analyze` & `flutter test`)

Seluruh optimasi diverifikasi dengan analisis statis dan pengujian unit/widget di `test/performance_optimization_test.dart`:
- `ItemRepository.fetchPage` (pagination & stale-while-revalidate cache)
- `RetryInterceptor` (retry otomatis pada HTTP `503`)
- `PaginatedPostsList` (lazy loading halaman awal + load halaman berikutnya saat scroll, serta `RepaintBoundary`)
- `NotesPage` (filtering lewat `ValueNotifier` dan `RepaintBoundary` per item)
