# 13 | CI/CD dan Otomatisasi

**Nama:** Arifah Zhafirah Wikananda  
**NIM:** 244107020188  
**Mata Kuliah:** Pemrograman Mobile — Politeknik Negeri Malang  

---

## Ringkasan

| Komponen | Keterangan |
| --- | --- |
| Minggu | 13 |
| Topik | CI/CD dan Otomatisasi (GitHub Actions, Static Checks, Automated Test, Release Build APK/AAB, Versioning & Secrets) |
| Project dasar | `week5_offline_notes` — versi `1.1.0+2` (lanjutan Minggu 5–12) |
| Workflow CI aktif | [`.github/workflows/flutter-ci.yml`](../.github/workflows/flutter-ci.yml) (salinan di [`docs/flutter-ci.yml`](docs/flutter-ci.yml)) |
| Catatan versi & keamanan | [`docs/ci-cd-notes.md`](docs/ci-cd-notes.md) |

Praktikum Minggu 13 mengotomatiskan alur verifikasi dan build aplikasi `week5_offline_notes` menggunakan **GitHub Actions**. Setiap `push` ke `main`, `pull_request` ke `main`, atau `workflow_dispatch` otomatis menjalankan format check, static analysis ketat (`--fatal-infos`), suite test dengan coverage, build Android **APK** serta **AAB**, lalu menyimpan keduanya sebagai artefak **`android-builds`** di tab **Actions**.

---

## Konfigurasi Workflow CI/CD

File workflow diletakkan pada [`.github/workflows/flutter-ci.yml`](../.github/workflows/flutter-ci.yml) dengan prinsip *least privilege* (`permissions: contents: read`) dan `concurrency` agar build usang pada branch yang sama otomatis dibatalkan:

| Tahap / Step | Perintah / Action | Fungsi |
| --- | --- | --- |
| 1. Checkout & Toolchain | `actions/checkout@v4`, `actions/setup-java@v4` (Temurin 17), `subosito/flutter-action@v2` (`3.47.8`, `stable`, `cache: true`) | Menyiapkan source code, JDK 17 (sesuai `build.gradle.kts`), dan Flutter SDK versi `3.47.8` yang konsisten dengan lokal. |
| 2. Dependensi | `flutter pub get` | Mengunduh package pada `13-week-13-cicd-dan-otomatisasi/week5_offline_notes`. |
| 3. Format Check | `dart format --output=none --set-exit-if-changed .` | Menggagalkan pipeline jika ada file Dart yang belum terformat rapi. |
| 4. Analisis Statis | `flutter analyze --fatal-infos` | Memastikan nol error, nol warning, dan nol info. |
| 5. Pengujian Otomatis | `flutter test --coverage` | Menjalankan 28 unit & widget test dan menghasilkan `coverage/lcov.info`. |
| 6. Build Android | `flutter build apk --release` & `flutter build appbundle --release` | Menghasilkan APK (uji internal) dan AAB (format distribusi Play Store). |
| 7. Simpan Artefak | `actions/upload-artifact@v4` (`name: android-builds`, `retention-days: 7`) | Mengunggah `app-release.apk` dan `app-release.aab` ke halaman run GitHub Actions. |

---

## Versioning & Catatan Keamanan

Detail lengkap tersedia di [`docs/ci-cd-notes.md`](docs/ci-cd-notes.md).

- **Versi Saat Ini (`pubspec.yaml`)**: `1.1.0+2` (naik dari `1.0.0+1` sesuai *semantic versioning* & kenaikan build number).
- **Versi Berikutnya yang Direncanakan**: `1.2.0+3` (tag rilis `v1.2.0`) dengan trigger workflow rilis terpisah pada tag `v*.*.*` di branch `main` yang dilindungi.
- **Risiko Keamanan yang Masih Perlu Ditangani**:
  1. `android/app/build.gradle.kts` saat ini masih memakai `signingConfigs.getByName("debug")` untuk `release` — sebelum rilis ke Play Store, keystore produksi harus dibuat dan disimpan di **GitHub Actions Secrets** (tidak pernah di-commit ke repository maupun di workflow `pull_request` dari fork).
  2. Nilai yang diteruskan lewat `--dart-define` dikompilasi ke aplikasi klien sehingga tidak boleh berisi secret.
  3. Untuk produksi penuh, API key LLM sebaiknya dipindahkan ke *backend proxy* di server agar tidak berada di perangkat pengguna.

---

## Struktur Folder

```text
.github/
└── workflows/
    └── flutter-ci.yml                             # Workflow GitHub Actions aktif (root repo)

13-week-13-cicd-dan-otomatisasi/
├── docs/
│   ├── ci-cd-notes.md                             # Dokumentasi versioning, trigger, & risiko keamanan
│   └── flutter-ci.yml                             # Salinan referensi workflow CI
├── screenshots/                                   # Bukti GitHub Actions run, artefak, & terminal lokal
├── week5_offline_notes/
│   ├── docs/
│   │   ├── ci-cd-notes.md
│   │   └── flutter-ci.yml
│   ├── lib/                                       # Source aplikasi Offline Notes + AI + Optimasi + QA
│   ├── test/                                      # 28 unit & widget test
│   ├── integration_test/
│   └── pubspec.yaml                               # version: 1.1.0+2
└── README.md
```

---

## Verifikasi Lokal Sebelum Push

Perintah yang dijalankan pada `13-week-13-cicd-dan-otomatisasi\week5_offline_notes`:

```powershell
flutter pub get --suppress-analytics
dart format --output=none --set-exit-if-changed .
flutter analyze --fatal-infos --no-pub
flutter test --coverage --no-pub
```

### Hasil Eksekusi Lokal

- `dart format --output=none --set-exit-if-changed .` → **31 file terformat rapi (exit code 0)**
- `flutter analyze --fatal-infos --no-pub` → **`No issues found! (ran in 9.5s)`**
- `flutter test --coverage --no-pub` → **`00:33 +28: All tests passed!`**

---

## Bukti GitHub Actions & Screenshot

> Setelah folder ini dan `.github/workflows/flutter-ci.yml` di-push ke `main` (atau melalui Pull Request), lengkapi tangkapan layar berikut di folder `screenshots/`.

- **Commit / Run GitHub Actions**: [`7044f0c` — Flutter CI #2 (Success)](https://github.com/ArifahZhafirah/244107020188-mobile-course/actions/runs/47397205372)

| Status Run Workflow (`Actions`) | Detail Step (`format`, `analyze`, `test`, `build`) |
| --- | --- |
| ![GitHub Actions Run](screenshots/github-actions-run.png) | ![GitHub Actions Steps](screenshots/github-actions-steps.png) |

| Artefak `android-builds` (APK & AAB) | Bukti Terminal Lokal (`format`, `analyze`, `test`) |
| --- | --- |
| ![GitHub Actions Artifacts](screenshots/github-actions-artifacts.png) | ![Local CI Checks](screenshots/local-ci-checks.jpg) |

---

## Refleksi

| Pertanyaan | Jawaban |
| --- | --- |
| **1. Masalah apa yang ditemukan otomatis sebelum perubahan di-merge?** | `dart format --output=none --set-exit-if-changed .` langsung mendeteksi 25 file yang format spasi/barisnya belum konsisten dengan standar Dart formatter, sehingga dapat dirapikan sebelum commit; selain itu `flutter analyze --fatal-infos` dan 28 unit/widget test otomatis mencegah regresi kode. |
| **2. Informasi apa yang Anda butuhkan untuk menyelidiki build yang gagal?** | Log detail pada step yang gagal di tab **Actions** (pesan error exact, exit code, versi Flutter/Java runner), hash commit pemicu (`github.sha`), serta hasil reproduksi perintah yang sama di terminal lokal. |
| **3. Bagian mana yang masih perlu persetujuan atau pemeriksaan manual sebelum rilis?** | Konfigurasi *release signing* dengan keystore produksi di GitHub Secrets, review izin/konfigurasi `AndroidManifest.xml`, pengujian langsung artefak `app-release.apk` pada perangkat Android nyata, serta persetujuan rilis sebelum publikasi ke Google Play Store. |

---

## Referensi Pendukung

- [Codelab Minggu 13: CI/CD dan Otomatisasi](https://jti-polinema.github.io/flutter-codelab/13-minggu-13-ci-cd-automation/)
- [GitHub Actions documentation](https://docs.github.com/actions)
- [Continuous delivery with Flutter](https://docs.flutter.dev/deployment/cd)
- [Build and release an Android app](https://docs.flutter.dev/deployment/android)
- [Using secrets in GitHub Actions](https://docs.github.com/actions/security-guides/using-secrets-in-github-actions)
- [Semantic Versioning](https://semver.org/)
