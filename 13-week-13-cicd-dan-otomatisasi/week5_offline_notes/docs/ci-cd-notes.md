# Catatan Pipeline CI/CD, Versioning & Keamanan (`docs/ci-cd-notes.md`)

Dokumen ini mencatat perancangan workflow GitHub Actions, strategi *semantic versioning*, pemeriksaan yang dijalankan sebelum rilis, serta batas keamanan secrets sesuai Codelab Minggu 13.

---

## 1. Alur Pipeline CI/CD (`.github/workflows/flutter-ci.yml`)

1. **Trigger (`on`)**:
   - `push` ke branch `main` — memverifikasi kondisi branch utama setiap ada integrasi baru.
   - `pull_request` ke branch `main` — memblokir merge sebelum pemeriksaan format, analisis, test, dan build lulus.
   - `workflow_dispatch` — memicu eksekusi manual dari tab **Actions** bila diperlukan.
2. **Keamanan & Efisiensi Runner**:
   - `permissions: contents: read` — hak akses minimum (*least privilege*) karena job hanya membaca kode dan mengunggah build artifact.
   - `concurrency` dengan `cancel-in-progress: true` — membatalkan run lama pada branch yang sama agar runner tidak terbuang saat push beruntun.
3. **Urutan Pemeriksaan (`test-and-build` di `ubuntu-latest`)**:
   - `actions/checkout@v4` → `actions/setup-java@v4` (Temurin JDK 17) → `subosito/flutter-action@v2` (channel `stable`, `cache: true`).
   - `flutter pub get` → mengambil dependensi pada `13-week-13-cicd-dan-otomatisasi/week5_offline_notes`.
   - `dart format --output=none --set-exit-if-changed .` → memastikan gaya kode seragam.
   - `flutter analyze --fatal-infos` → memastikan nol error, nol warning, dan nol info.
   - `flutter test --coverage` → menjalankan seluruh 28 unit & widget test serta menghasilkan `coverage/lcov.info`.
   - `flutter build apk --release` & `flutter build appbundle --release` → membangun APK (uji internal) dan AAB (distribusi Play Store).
   - `actions/upload-artifact@v4` (`name: android-builds`, `if-no-files-found: error`, `retention-days: 7`) → menyimpan `app-release.apk` & `app-release.aab` untuk diunduh dari tab **Actions**.

---

## 2. Semantic Versioning & Rencana Versi Berikutnya

- **Versi saat ini (`pubspec.yaml`)**: `1.1.0+2`
  - `1.1.0` (*major.minor.patch*): menandai penambahan fitur terintegrasi (Offline Notes + Asisten AI + Optimasi Performa + QA Suite) secara kompatibel.
  - `+2` (*build number*): dinaikkan dari `+1` agar setiap artefak APK/AAB memiliki identitas build unik.
- **Versi berikutnya yang direncanakan**: `1.2.0+3` (tag rilis `v1.2.0` setelah signing rilis produksi terpasang).
- **Rencana trigger rilis yang aman**: Workflow rilis produksi hanya dipicu oleh tag versi `v*.*.*` pada branch `main` yang dilindungi (*branch protection*) dan membutuhkan persetujuan reviewer (*manual approval* via GitHub Environments).

---

## 3. Batasan Keamanan, Secrets & Risiko yang Masih Perlu Ditangani

| Aspek | Kondisi Saat Ini | Risiko & Tindak Lanjut Sebelum Rilis Produksi |
| --- | --- | --- |
| **Signing Android Release** | `build.gradle.kts` masih memakai `signingConfigs.getByName("debug")` | Belum boleh diunggah ke Google Play Store. Wajib membuat keystore produksi, menyimpannya di **GitHub Actions Secrets** (`KEYSTORE_BASE64`, `KEYSTORE_PASSWORD`, `KEY_ALIAS`, `KEY_PASSWORD`), dan hanya menyuntikkannya pada workflow tag rilis terpisah (bukan workflow `pull_request`). |
| **API Key Gemini (`AiService`)** | Disimpan di `flutter_secure_storage` sisi klien (tidak di-hardcode di repo) | Untuk produksi skala publik, panggilan LLM API sebaiknya melewati *backend proxy* agar API key tidak pernah berada di perangkat pengguna dan kuota dapat dikontrol per akun secara server-side. |
| **Konfigurasi `--dart-define`** | Tidak dipakai untuk menyimpan rahasia | Nilai `--dart-define` dikompilasi ke biner aplikasi sehingga dapat diekstrak; hanya gunakan untuk URL/konfigurasi publik, bukan credential. |
| **Akses Secrets & Artefak** | Workflow memakai `contents: read`; PR dari fork tidak menerima Secrets | Pastikan *branch protection* aktif di `main` dan tinjau retensi artefak (`7` hari) agar build internal tidak tersebar bebas. |
