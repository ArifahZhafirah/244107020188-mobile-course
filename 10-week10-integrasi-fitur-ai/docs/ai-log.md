# AI Feature Integration Log (`docs/ai-log.md`)

Dokumen ini mencatat perancangan **Prompt Design (System Prompt & User Prompt)**, proses verifikasi implementasi fitur Chat Asisten AI pada `week5_offline_notes`, serta keputusan teknis sesuai Codelab Minggu 10 (*Integrasi Fitur AI*).

---

## 1. Desain Prompt Fitur AI (System Prompt, User Prompt, Konteks, Batasan)

| Komponen | Isi / Implementasi | Tujuan |
| --- | --- | --- |
| **System Prompt** (`AiPromptConfig.systemPrompt`) | `"Kamu adalah asisten catatan dan kampus yang ramah. Jawab dalam Bahasa Indonesia yang jelas dan ringkas, maksimal 3 kalimat. Gunakan konteks daftar catatan lokal bila relevan. Jangan pernah meminta, menyimpan, atau mengulang data pribadi sensitif seperti NIK, nomor telepon, email, atau alamat."` | Menetapkan persona asisten, bahasa, batas panjang respons (hemat token), dan batasan keamanan privasi. |
| **User Prompt** | Contoh: `"Ringkas catatan saya saat ini"` / `"Rekomendasi prioritas belajar hari ini"` | Pertanyaan/permintaan spesifik dari pengguna pada `ChatScreen`. |
| **Konteks Anonim** (`buildSafeNotesContext`) | Maksimal 5 judul catatan + potongan isi <= 60 karakter yang sudah disaring dari pola PII. | Membuat jawaban AI relevan dengan catatan lokal tanpa membocorkan data sensitif. |
| **Batasan Privasi & Biaya** | `sanitizeUserPrompt()` menyamarkan NIK (16 digit), nomor telepon Indonesia, email, dan alamat sebelum dikirim; batas kuota `20 request/hari` + cache lokal. | Mencegah kebocoran data pribadi (PII) dan lonjakan biaya API. |

---

## 2. Prompt Pengembangan & Output Awal AI

### Prompt yang Digunakan saat Merancang Fitur
```text
Peran: Senior Flutter developer yang memahami Clean Architecture, Riverpod, dan keamanan integrasi LLM API.

Konteks: Project week5_offline_notes (Flutter Riverpod ^3.4.3, SQLite, GoRouter ^18.0.2, SharedPreferences ^2.5.6) dari Minggu 9.

Tugas: Integrasikan fitur Chat Asisten AI sesuai Codelab Minggu 10:
- Tambahkan dependensi http (^1.2.0) dan flutter_secure_storage (^9.0.0)
- Buat lib/ai/ai_service.dart (simpan API key di FlutterSecureStorage dengan key 'ai_api_key')
- Buat lib/features/chat_screen.dart dengan streaming response, indikator mengetik, copy/regenerate, cache lokal, kuota harian, dan dialog fallback 'Layanan AI Sibuk'.

Batas:
- Jangan hardcode API key di kode sumber.
- Layer domain (lib/domain/ai_guardrails.dart) harus murni Dart tanpa impor Flutter/HTTP/SQLite.
- Saring data sensitif (NIK, no HP, email, alamat) sebelum request dikirim ke API.
```

### Output Awal AI & Verifikasi API Nyata

1. **Verifikasi Endpoint Model Gemini (`gemini-pro` vs `gemini-2.5-flash`)**:
   - **Output Awal Jobsheet**: Pada contoh awal di jobsheet, URL API mengarah ke `models/gemini-pro:generateContent`.
   - **Hasil Verifikasi**: Model `gemini-pro` generasi awal sudah dihentikan (*retired*) pada endpoint `v1beta` sehingga panggilan dengan API key Gemini terbaru akan mengembalikan status `404`.
   - **Keputusan**: Mempertahankan struktur `AiService`, penyimpanan `FlutterSecureStorage` (`key: 'ai_api_key'`), serta pesan error persis seperti jobsheet, dan mengarahkan endpoint default ke `models/gemini-2.5-flash:generateContent` (serta membuat `_apiUrl`, `SecureKeyStore`, dan `http.Client` dapat di-inject untuk unit/widget testing).

2. **Verifikasi UX Streaming & Fallback**:
   - **Output Awal**: `AiService.ask(question)` hanya mengembalikan satu `Future<String>` sekaligus.
   - **Keputusan**: Menambahkan `askStream(...)` pada `AiService` untuk menampilkan teks bertahap disertai indikator `"AI sedang mengetik..."`, serta menambahkan fallback dialog **`Layanan AI Sibuk`** dengan pilihan **Mode Offline** yang memanfaatkan `filterNotes` dari Minggu 9 untuk mencari catatan SQLite lokal.

3. **Verifikasi Layer Domain & Privasi**:
   - Seluruh logika penyamaran PII (`sanitizeUserPrompt`), pembentukan konteks anonim (`buildSafeNotesContext`), dan aturan kuota harian (`canMakeAiRequest`) dipisahkan ke `lib/domain/ai_guardrails.dart` yang 100% murni Dart (hanya mengimpor `../data/local/note.dart`).

---

## 3. Contoh Output Awal Interaksi AI (Uji Simulasi & Uji Fungsional)

- **Input Pengguna**: `"Prioritas tugas? Hubungi 081234567890"`
- **Setelah Sanitasi (`sanitizeUserPrompt`)**: `"Prioritas tugas? Hubungi [TELEPON_DISAMARKAN]"`
- **Konteks Anonim yang Dikirim**:
  ```text
  Konteks judul catatan pengguna (anonim):
  - Tugas Pemrograman Mobile: Integrasi fitur AI pada week 10
  - Belanja Kebutuhan Kos: Beras, telur, kopi
  ```
- **Output AI**: `"Fokus kerjakan Tugas Pemrograman Mobile terlebih dahulu."`
- **Jika API Error / Mode Offline Aktif**: Muncul dialog `Layanan AI Sibuk` → pengguna memilih **Mode Offline** → UI menampilkan `"Mode Offline aktif. Menampilkan rujukan catatan lokal: • Tugas Pemrograman Mobile"`.
