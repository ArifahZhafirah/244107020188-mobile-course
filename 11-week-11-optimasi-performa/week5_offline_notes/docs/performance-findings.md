# Temuan Performa (`docs/performance-findings.md`)

Dokumen ini mencatat hasil identifikasi masalah performa pada proyek `week5_offline_notes` (lanjutan Minggu 10) sebelum dilakukan optimasi pada Minggu 11, sesuai Codelab Langkah 2 (*Identifikasi Masalah*).

---

## Ringkasan Masalah yang Teridentifikasi

| No | Kategori | Lokasi Kode Sebelum Optimasi | Masalah yang Ditemukan | Dampak Performa |
| --- | --- | --- | --- | --- |
| 1 | **CPU / Widget Rebuild** | `lib/pages/notes_page.dart` (`_NotesPageState`) | Pencarian menggunakan `setState(() => _searchQuery = value)` pada root widget `NotesPage`, menyebabkan `AppBar`, banner offline, sync bar, search bar, dan `FloatingActionButton` ikut di-rebuild pada setiap ketukan huruf. | Rebuild berulang di **UI Thread** setiap `onChanged`. |
| 2 | **Memori (Leak Controller)** | `lib/pages/notes_page.dart` (`_showAddNoteDialog`) | `titleController` dan `bodyController` (`TextEditingController`) dibuat di dalam fungsi dialog tanpa pemanggilan `dispose()`. | Objek controller beserta listener-nya tertahan di heap setiap kali dialog dibuka/ditutup. |
| 3 | **Lazy Loading & Jaringan** | `lib/pages/posts_page.dart` & `lib/data/sync.dart` | Seluruh 100 post dari `jsonplaceholder.typicode.com/posts` langsung dimuat dan dirender sekaligus tanpa pagination/infinite scroll; selain itu instance `Dio()` belum memiliki `connectTimeout`, `receiveTimeout`, header `Accept-Encoding: gzip`, maupun `RetryInterceptor`. | Beban layout/render awal lebih berat dan rentan timeout/gagal saat jaringan tidak stabil. |
| 4 | **Paint & Gambar / Memcache** | `lib/widgets/note_tile.dart`, `lib/features/chat_screen.dart`, `lib/main.dart` | Item daftar catatan/post/bubble chat belum dibungkus `RepaintBoundary` dan badge statis belum diekstrak menjadi widget `const`; ukuran `PaintingBinding.instance.imageCache` juga belum dibatasi. | Area repaint lebih luas saat scroll atau streaming teks AI, serta cache gambar native tidak memiliki batas atas. |

---

## Cara Verifikasi di Flutter DevTools (`--profile`)

Untuk melengkapi verifikasi visual pada perangkat/emulator:
1. Jalankan `flutter run --profile` dari `11-week-11-optimasi-performa\week5_offline_notes`.
2. Buka DevTools → tab **Performance**, klik **Record**, lalu lakukan skenario:
   - Ketik kata kunci pada kolom pencarian di halaman **Catatan Offline**.
   - Buka dan tutup dialog **Catatan baru** beberapa kali.
   - Buka halaman **Data API (cache-first)** (`PostsPage`) lalu scroll daftar hingga bawah.
   - Buka **Asisten AI** dan kirim satu pesan.
3. Klik **Stop**, amati grafik **Frame Chart** (frame kuning/merah) dan **Flame Chart**, lalu simpan screenshot ke `screenshots/before-profile.png`.
4. Buka tab **Memory**, ambil **Heap Snapshot** sebelum dan sesudah navigasi berulang ke detail catatan (5x) untuk memastikan tidak ada penumpukan objek.
