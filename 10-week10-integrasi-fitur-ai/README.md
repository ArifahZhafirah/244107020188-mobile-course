# 10 | Integrasi Fitur AI

**Nama:** Arifah Zhafirah Wikananda  
**NIM:** 244107020188  
**Mata Kuliah:** Pemrograman Mobile — Politeknik Negeri Malang  

---

## Ringkasan

| Komponen | Keterangan |
| --- | --- |
| Minggu | 10 |
| Topik | Integrasi Fitur AI (LLM API, Chat Interface, Streaming UX, Privasi, Biaya & Fallback) |
| Project dasar | `week5_offline_notes` — lanjutan aplikasi Offline Notes Minggu 5–9 |
| Fitur AI yang ditambahkan | **Chat Asisten Catatan AI** (`AiService` + `ChatScreen`) |
| Stack tambahan | `http: ^1.2.0`, `flutter_secure_storage: ^9.0.0` (melengkapi `flutter_riverpod: ^3.4.3`, `sqflite`, `dio`, `go_router`, `shared_preferences`) |
| Log prompt & verifikasi | [`docs/ai-log.md`](docs/ai-log.md) |

Praktikum Minggu 10 mengintegrasikan fitur **Chat Asisten AI** ke dalam proyek `week5_offline_notes` tanpa merusak pemisahan layer Clean Architecture (`presentation -> domain <- data`). Fitur ini mencakup penyimpanan API key terenkripsi melalui `flutter_secure_storage`, penyaringan data sensitif sebelum request dikirim, pembatasan kuota harian serta cache lokal untuk menghemat biaya, respons streaming dengan indikator mengetik, dan fallback dialog **`Layanan AI Sibuk`** menuju **Mode Offline** berbasis SQLite lokal.

---

## Fitur AI & Desain Prompt

### 1. Fitur yang Diintegrasikan
- **AI Service (`lib/ai/ai_service.dart`)**: Mengelola pembacaan/penyimpanan API key di `FlutterSecureStorage` (`key: 'ai_api_key'`), memanggil Gemini API (`generateContent`), serta menyediakan `askStream(...)` untuk menampilkan respons secara bertahap.
- **Chat Screen (`lib/features/chat_screen.dart`)**:
  - *Empty state* informatif lengkap dengan pengingat privasi dan chip pertanyaan cepat.
  - Indikator status kuota harian (`Kuota 20/20`) dan banner pengingat jika API key belum diatur.
  - Indikator `"AI sedang mengetik..."` dan pembaruan bubble secara streaming + auto-scroll.
  - Tombol **Salin** (`Icons.copy`) dan **Ulangi / Regenerate** (`Icons.refresh`) pada jawaban AI.
  - Pengaturan API Key aman di halaman **Pengaturan** (`lib/pages/settings_page.dart`) dengan input `obscureText`.
- **AI Guardrails (`lib/domain/ai_guardrails.dart`)**: Pure Dart helper untuk menyamarkan data pribadi (NIK, nomor telepon, email, alamat), menyusun konteks judul catatan secara anonim, dan memvalidasi batas kuota harian.
- **Cache Lokal & Kontrol Biaya (`lib/ai/ai_cache_and_quota.dart`)**: Menyimpan jawaban lokal untuk pertanyaan identik (`Dari Cache Lokal`) dan menghitung pemakaian request harian.

### 2. Desain Prompt yang Digunakan

| Komponen | Isi / Contoh | Tujuan |
| --- | --- | --- |
| **System Prompt** | `"Kamu adalah asisten catatan dan kampus yang ramah. Jawab dalam Bahasa Indonesia yang jelas dan ringkas, maksimal 3 kalimat. Gunakan konteks daftar catatan lokal bila relevan. Jangan pernah meminta, menyimpan, atau mengulang data pribadi sensitif seperti NIK, nomor telepon, email, atau alamat."` | Menetapkan persona, bahasa, batas panjang jawaban, serta aturan keamanan privasi. |
| **User Prompt** | `"Ringkas catatan saya saat ini"` / pertanyaan pengguna | Masukan langsung dari pengguna pada `ChatScreen`. |
| **Konteks Anonim** | Maksimal 5 judul + cuplikan singkat catatan lokal yang sudah disaring (`buildSafeNotesContext`) | Membuat respons relevan dengan catatan pengguna tanpa mengirim data pribadi. |
| **Batasan** | `sanitizeUserPrompt()` menyamarkan NIK, nomor HP, email, dan alamat sebelum dikirim | Mencegah kebocoran PII ke pihak ketiga. |

---

## Struktur Folder

```text
10-week10-integrasi-fitur-ai/
├── docs/
│   └── ai-log.md                                  # System prompt, user prompt, output awal & verifikasi
├── screenshots/                                   # Bukti screenshot aplikasi & terminal analyze/test
├── week5_offline_notes/
│   ├── docs/
│   │   └── ai-log.md
│   ├── lib/
│   │   ├── ai/
│   │   │   ├── ai_cache_and_quota.dart           # Cache lokal & penghitung kuota harian
│   │   │   └── ai_service.dart                    # Integrasi Gemini API + FlutterSecureStorage
│   │   ├── data/                                  # Repository SQLite, prefs, dan sync offline
│   │   ├── domain/
│   │   │   ├── ai_guardrails.dart                 # Prompt config, sanitasi PII, konteks anonim, kuota
│   │   │   └── search_notes.dart                  # Pencarian catatan lokal (dipakai juga saat fallback)
│   │   ├── features/
│   │   │   └── chat_screen.dart                   # Antarmuka Chat AI (streaming, cache, fallback)
│   │   ├── pages/
│   │   │   ├── note_detail_page.dart
│   │   │   ├── notes_page.dart                    # Tombol akses cepat Asisten AI (/ai-chat)
│   │   │   ├── posts_page.dart
│   │   │   └── settings_page.dart                 # Pengaturan API Key aman & Mode Offline
│   │   ├── widgets/
│   │   │   └── note_tile.dart
│   │   └── main.dart                              # Routing GoRouter termasuk /ai-chat
│   ├── test/
│   │   ├── ai_guardrails_test.dart                # Unit test guardrails & AiService (MockClient)
│   │   ├── chat_screen_test.dart                  # Widget test ChatScreen, cache, PII & fallback
│   │   ├── search_empty_state_test.dart
│   │   ├── search_filter_test.dart
│   │   └── widget_test.dart
│   └── pubspec.yaml
└── README.md
```

---

## Cara Menjalankan & Menguji

```powershell
cd 10-week10-integrasi-fitur-ai\week5_offline_notes
flutter pub get
flutter run
```

Untuk mencoba fitur AI dengan API asli:
1. Buka halaman **Pengaturan** (ikon gerigi pada AppBar).
2. Ketuk **API Key Asisten AI**, masukkan Gemini API key Anda, lalu klik **Simpan**.
3. Kembali ke beranda, ketuk ikon **Asisten AI** (`Icons.auto_awesome`) di AppBar untuk mulai mengobrol.

Perintah verifikasi:

```powershell
flutter analyze --no-pub
flutter test --no-pub
```

---

## Tabel Risiko & Mitigasi Privasi dan Biaya

| Risiko | Dampak | Mitigasi yang Diterapkan |
| --- | --- | --- |
| **Kebocoran data pengguna (PII)** | NIK, nomor HP, email, atau alamat terkirim ke server AI eksternal | `sanitizeUserPrompt()` mendeteksi dan menyamarkan NIK, nomor telepon, email, serta alamat sebelum request dikirim; `buildSafeNotesContext()` hanya mengirim konteks catatan anonim; API key disimpan di `flutter_secure_storage` (tidak pernah di-hardcode). |
| **Biaya API melonjak / spam request** | Pemborosan kuota/biaya akibat pertanyaan berulang | Pembatasan kuota `20 request/hari` per perangkat (`AiPromptConfig.dailyRequestLimit`), `maxOutputTokens: 300`, system prompt maksimal 3 kalimat, dan cache respons lokal (`AiCacheAndQuotaStore`). |
| **API error, timeout, atau server down** | Aplikasi crash atau pengguna bingung saat jaringan bermasalah | `timeout(20 detik)`, blok `try/catch`/`onError` yang menampilkan dialog **`Layanan AI Sibuk`** dengan pilihan **Coba Lagi** dan fallback **Mode Offline** berbasis pencarian catatan SQLite lokal. |
| **Respons AI tidak relevan / halusinasi** | Jawaban melenceng dari konteks catatan pengguna | System prompt menetapkan peran & batas jelas, menyertakan konteks judul catatan lokal, serta menyediakan tombol **Ulangi (Regenerate)** dan rujukan catatan lokal saat offline. |

---

## Bukti Mesin Hijau (`flutter analyze` & `flutter test`)

### 1. Hasil `flutter analyze --no-pub`

```text
Analyzing week5_offline_notes...
No issues found! (ran in 24.3s)
```

### 2. Hasil `flutter test --no-pub`

```text
00:00 +0: .../test/ai_guardrails_test.dart: AI Guardrails (Domain) menyaring NIK, telepon, dan email dari prompt pengguna
00:00 +1: .../test/ai_guardrails_test.dart: AI Guardrails (Domain) buildSafeNotesContext menyusun konteks anonim tanpa data sensitif
00:00 +2: .../test/ai_guardrails_test.dart: AI Guardrails (Domain) pembatasan kuota harian mengizinkan < 20 dan menolak >= 20
00:00 +3: .../test/ai_guardrails_test.dart: AiService melempar AiServiceException bila API key belum tersedia
00:00 +4: .../test/ai_guardrails_test.dart: AiService mengembalikan jawaban teks pada respons 200 dan gagal pada 500
00:00 +5: .../test/ai_guardrails_test.dart: AiService askStream memancarkan potongan teks bertahap hingga selesai
00:01 +6: .../test/chat_screen_test.dart: ChatScreen menampilkan empty state, menyaring PII, dan menggunakan cache lokal
00:04 +10: .../test/chat_screen_test.dart: ChatScreen menampilkan empty state, menyaring PII, dan menggunakan cache lokal
00:04 +11: .../test/widget_test.dart: App menampilkan halaman catatan
00:04 +12: .../test/widget_test.dart: App menampilkan halaman catatan
00:04 +13: .../test/chat_screen_test.dart: SettingsPage menyimpan API key lewat dialog tanpa error animasi
00:05 +14: All tests passed!
```

Seluruh **14 pengujian** (unit test `ai_guardrails_test.dart`, `search_filter_test.dart`, serta widget test `chat_screen_test.dart`, `search_empty_state_test.dart`, dan `widget_test.dart`) lulus tanpa error.

---

## Uji Coba Pengguna & Screenshot

### 1. Pengujian Fitur AI pada Aplikasi

| Dialog Pengaturan API Key | Status API Key Tersimpan | Empty State Chat AI |
| --- | --- | --- |
| ![Dialog Pengaturan API Key](screenshots/1_pengaturan_api_key_dialog.jpg) | ![Status API Key Tersimpan](screenshots/2_pengaturan_api_key_tersimpan.jpg) | ![Empty State Chat AI](screenshots/3_chat_empty_state.jpg) |

| Penyaringan Privasi (PII) | Dialog Fallback (`Layanan AI Sibuk`) | Hasil Fallback Mode Offline |
| --- | --- | --- |
| ![Penyaringan Privasi](screenshots/4_privasi_disamarkan.jpg) | ![Dialog Fallback AI Sibuk](screenshots/5_fallback_dialog.jpg) | ![Fallback Mode Offline](screenshots/6_fallback_mode_offline.jpg) |

| Respons Sukses Gemini AI & Cache *(opsional bila memakai key aktif)* |
| --- |
| ![Respons Streaming AI](screenshots/7.1_chat_respons_ai.jpg) |
| ![Respons Streaming AI](screenshots/7.2_chat_respons_ai.png) |


### 2. Bukti Terminal (`flutter analyze` & `flutter test`)

| Hasil `flutter analyze --no-pub` | Hasil `flutter test --no-pub` |
| --- | --- |
| ![Hasil flutter analyze](screenshots/8_flutter_analyze.png) | ![Hasil flutter test](screenshots/9_flutter_test.png) |

### Catatan Uji Coba Pengguna
- Pengguna dapat langsung memahami alur pengaturan API key dari banner peringatan pada `ChatScreen` menuju halaman Pengaturan.
- Indikator kuota di AppBar (`Kuota 20/20`) dan label `Dari Cache Lokal` membantu pengguna mengetahui apakah jawaban berasal dari pemanggilan API baru atau cache.
- Saat jaringan dimatikan (*Mode Offline*) atau terjadi kegagalan API, tombol **Mode Offline** pada dialog `Layanan AI Sibuk` tetap memberikan hasil pencarian catatan lokal sehingga aplikasi tetap bermanfaat.

---

## Refleksi

| Pertanyaan | Jawaban |
| --- | --- |
| **1. Fitur AI mana yang Anda integrasikan dan mengapa?** | **Chat Asisten Catatan AI (`ChatScreen` + `AiService`)**, karena paling sesuai dengan aplikasi `week5_offline_notes` sehingga pengguna dapat merangkum dan menanyakan prioritas dari catatan mereka secara interaktif. |
| **2. Bagaimana Anda melindungi privasi pengguna saat menggunakan AI API?** | API key disimpan di `flutter_secure_storage` (bukan di kode sumber), dan setiap input maupun konteks catatan disaring oleh `sanitizeUserPrompt()` agar NIK, nomor telepon, email, serta alamat disamarkan sebelum dikirim ke cloud API. |
| **3. Fallback apa yang Anda sediakan jika layanan AI error?** | Menampilkan `AlertDialog` **`Layanan AI Sibuk`** dengan opsi **Coba Lagi**, **Atur API Key** (bila belum diisi), serta **Mode Offline** yang langsung mencari dan menampilkan catatan relevan dari database SQLite lokal. |
| **4. Satu hal yang Anda pelajari tentang UX fitur AI di mobile?** | Pengguna membutuhkan umpan balik visual yang jelas saat menunggu LLM (indikator mengetik & respons bertahap), posisi notifikasi yang tidak menutupi kolom input, serta jalan keluar instan saat offline agar pengalaman tetap nyaman. |

---

## Referensi Pendukung

- [Codelab Minggu 10: Integrasi Fitur AI](https://jti-polinema.github.io/flutter-codelab/10-minggu-10-ai-feature-integration/)
- [Google Gemini AI API](https://ai.google.dev/)
- [flutter_secure_storage](https://pub.dev/packages/flutter_secure_storage)
- [http package](https://pub.dev/packages/http)
- [Riverpod: Getting started](https://riverpod.dev/docs/introduction/getting_started)
