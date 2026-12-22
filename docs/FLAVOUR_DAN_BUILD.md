# Flavour, role, dan build di PC

Terakhir diperbarui: 2026-12-22 (versi 1.4.1).

Dokumen ini berisi dua hal: cara menjalankan proyek di PC baru, dan rencana memisahkan aplikasi menjadi
versi **distributor** dan versi **toko**.

| Bagian | Status |
| --- | --- |
| Run dan build **web** | Bisa sekarang |
| Run dan build **Android** | Perlu langkah [Daftarkan Android ke Firebase](#2-daftarkan-android-ke-firebase-sekali) dulu |
| Flavour `distributor` dan `toko` | **Rencana, belum ada di kode.** `--flavor` belum bisa dipakai |
| Notifikasi chat | Rencana, setelah flavour |

## Bagian A: menjalankan di PC

### 1. Siapkan PC

Pasang:

- **Git**.
- **Flutter 3.47.7** (Dart 3.13.5), versi yang dipakai saat ini. `pubspec.yaml` meminta Dart minimal 3.12.2.
- **Android Studio** beserta Android SDK, SDK Command-line Tools, dan JDK 17 atau lebih baru (bawaan Android Studio cukup).
- **Chrome** untuk menjalankan versi web.
- **Node.js** dan Firebase CLI (`npm install -g firebase-tools`), hanya untuk deploy dan langkah 2.

Lalu:

```bash
flutter doctor
flutter doctor --android-licenses
git clone -b feat_mpos_casheer https://github.com/krisna-achmad31/mPos.git
cd mPos
flutter pub get
flutter analyze
flutter test
```

Catatan:

- Simpan proyek di path pendek tanpa spasi, misalnya `C:\dev\mPos`.
- Build Android pertama mengunduh Gradle dan NDK (beberapa GB). Sediakan ruang kosong minimal 15 GB.
- `android/gradle.properties` memberi Gradle memori sampai 8 GB (`-Xmx8G`). Bila RAM PC 8 GB atau kurang, turunkan ke `-Xmx4G`.
- `android/local.properties` dan `gradlew` tidak ada di git; Flutter membuatnya sendiri.
- Aplikasi iOS tidak bisa di-build di Windows atau Linux, harus memakai Mac.

### 2. Daftarkan Android ke Firebase (sekali)

Di `lib/firebase_options.dart` baru bagian `web` yang terisi. Bagian `android` dan `ios` masih `TODO`, sehingga
aplikasi Android hanya menampilkan layar "Firebase belum dikonfigurasi".

```bash
firebase login
firebase apps:create ANDROID "mPOS Distributor" --package-name com.mpos.mpos --project mpos-da4b9
firebase apps:sdkconfig ANDROID <APP_ID> --project mpos-da4b9
```

`<APP_ID>` ditampilkan oleh perintah `apps:create`. Salin hasil perintah terakhir ke `FirebaseOptions android`:

| Dari hasil perintah | Ke `firebase_options.dart` |
| --- | --- |
| `current_key` | `apiKey` |
| `mobilesdk_app_id` | `appId` |
| `project_number` | `messagingSenderId` |

Commit perubahan itu supaya semua komputer memakai konfigurasi yang sama.

> Jangan memakai `flutterfire configure` untuk proyek ini. Perintah itu menimpa `firebase_options.dart` dan
> menghapus `isConfigured` yang dipakai `lib/main.dart`, sehingga aplikasi gagal di-compile.

### 3. Run

```bash
flutter run -d chrome
flutter devices
flutter run -d <ID_PERANGKAT>
```

Mode debug pun memakai **database produksi** `mpos-da4b9`. Untuk mencoba, pilih distributor **Mitra Groceries (Test)**,
jangan Mitra Groceries.

### 4. Build

```bash
flutter build web --release
flutter build apk --release
```

| Hasil | Lokasi |
| --- | --- |
| Web | `build/web` |
| APK | `build/app/outputs/flutter-apk/app-release.apk` |

Deploy web (langsung tayang di https://mpos-da4b9.web.app):

```bash
firebase deploy --only hosting
```

Selalu sertakan `--only hosting`. `firebase deploy` saja ikut men-deploy `firestore.rules` dan memutus akses aplikasi
yang masih mode pilot.

Sebelum rilis, naikkan `version` di `pubspec.yaml` dan isi `CHANGELOG.md`. Angka setelah `+` harus selalu naik,
karena Android menolak memasang versi yang lebih rendah.

### 5. Kunci tanda tangan APK

Build release saat ini ditandatangani **kunci debug**, dan kunci debug berbeda di tiap komputer. APK dari PC tidak bisa
memperbarui APK dari Mac: aplikasi lama harus dihapus dulu dari HP, dan backup lokal di perangkat ikut hilang.

Sebelum APK dibagikan ke Owner dan toko, buat satu keystore rilis dan pakai di semua komputer:

1. Buat keystore dengan `keytool` dan simpan salinannya di tempat aman. Bila hilang, aplikasi terpasang tidak bisa diperbarui lagi.
2. Simpan passwordnya di `android/key.properties`. File ini dan `*.jks` sudah diabaikan git; pindahkan manual antar komputer.
3. Ganti `signingConfigs.getByName("debug")` di `android/app/build.gradle.kts` dengan konfigurasi keystore rilis (belum dikerjakan).

## Bagian B: rencana flavour

Tujuan: Owner menerima APK distributor dan toko menerima APK toko. Pengguna toko tidak melihat pilihan Owner atau SPV.

### Dua versi

| | `distributor` | `toko` |
| --- | --- | --- |
| Pengguna | Owner, SPV | Toko pelanggan |
| Nama aplikasi (usulan) | mPOS Distributor | mPOS Toko |
| Application ID | `com.mpos.mpos` (tetap) | `com.mpos.toko` (usulan) |
| Layar pertama | Pilih distributor, lalu Owner atau SPV | Langsung nomor HP + password |
| Distributor | Dipilih di aplikasi | Ditentukan saat build lewat `DISTRIBUTOR_ID` |
| Web | https://mpos-da4b9.web.app | Situs hosting kedua, alamat belum ditentukan |

Application ID berbeda membuat keduanya bisa terpasang di satu HP. ID toko harus final sebelum APK pertama dibagikan,
karena menggantinya berarti pengguna harus memasang ulang.

### Role per flavour

| Role | `distributor` | `toko` | Halaman | Cara masuk |
| --- | --- | --- | --- | --- |
| Owner | Ya | Tidak | `/owner` | Password Owner |
| SPV | Ya | Tidak | `/spv` | Password SPV, dibuat Owner |
| Customer (toko) | Tidak | Ya | `/shop` | Nomor HP + password, dibuat Owner di Akun toko |
| Owner Kopi, Kasir | Tidak | Belum diputuskan | `/cafe` | Saat ini disembunyikan dari layar masuk dan menu |

Penolakan role dipasang di router dan proses masuk, bukan hanya dengan menyembunyikan tombol.

### Perubahan kode

1. **`lib/core/config/app_flavor.dart`** (baru): enum `AppFlavor { semua, distributor, toko }`. Nilainya dari
   `--dart-define=APP_FLAVOR`; bila kosong, dari `appFlavor` Flutter (`--flavor`); bila keduanya kosong, `semua`
   (perilaku sekarang, untuk pengembangan).
2. **`role_picker_view.dart`**: flavour `distributor` tidak menampilkan kartu Toko.
3. **Layar masuk toko** (baru): isi `StoreLoginDialog` sebagai halaman penuh untuk distributor `DISTRIBUTOR_ID`.
   Bila ID kosong atau tidak ditemukan, tampilkan pesan yang jelas.
4. **`app_router.dart`**: `/login` memilih layar menurut flavour; `resolveRedirect` menolak role di luar flavour.
5. **`app_shell.dart`**: di flavour toko, tombol "Ganti role" menjadi "Keluar".
6. **`android/app/build.gradle.kts`**: `productFlavors` `distributor` dan `toko`; nama aplikasi lewat `manifestPlaceholders`.
7. **Ikon toko** di `android/app/src/toko/res`.
8. **Firebase**: daftarkan `com.mpos.toko` dan pilih `FirebaseOptions` Android menurut flavour.
9. **`firebase.json`**: dua target hosting, masing-masing dengan folder build sendiri.
10. **Tes**: role yang diizinkan per flavour, layar masuk per flavour, dan `DISTRIBUTOR_ID` kosong.

iOS (scheme per flavour) menyusul bila dibutuhkan.

### Perintah setelah flavour selesai

Belum bisa dijalankan sekarang.

```bash
flutter run --flavor distributor
flutter run --flavor toko --dart-define=DISTRIBUTOR_ID=pilot

flutter build apk --release --flavor distributor
flutter build apk --release --flavor toko --dart-define=DISTRIBUTOR_ID=<ID_DISTRIBUTOR>

flutter build web --release --dart-define=APP_FLAVOR=distributor
flutter build web --release --dart-define=APP_FLAVOR=toko --dart-define=DISTRIBUTOR_ID=<ID_DISTRIBUTOR> --output build/web_toko
```

- `pilot` adalah ID distributor Test. ID lain ada di Firebase Console → Firestore → `distributors`.
- Web tidak mendukung `--flavor`, jadi memakai `APP_FLAVOR`.
- Setelah flavour ada, build Android harus selalu menyertakan `--flavor`.
- APK keluar sebagai `app-distributor-release.apk` dan `app-toko-release.apk`.

### Batas keamanan

Flavour hanya memisahkan tampilan. Selama mode pilot (`AppConfig.demoMode = true`) rules Firestore terbuka, sehingga data
tetap bisa diakses langsung tanpa aplikasi. Sebelum APK toko dibagikan luas, login perlu pindah ke Firebase Auth dan
`firestore.rules` di-deploy. Uji dulu di project terpisah: men-deploy rules itu selama mode pilot akan memutus akses aplikasi.

### Notifikasi (setelah flavour)

- Chat atau request dari toko → notifikasi ke Owner; balasan Owner → notifikasi ke toko.
- Memakai Firebase Cloud Messaging dan Cloud Functions. Cloud Functions memerlukan **paket Blaze**, yang diaktifkan pemilik project.
- Aplikasi menyimpan token perangkat saat masuk dan menghapusnya saat keluar. Android 13 ke atas perlu izin notifikasi.

### Urutan kerja

- [ ] Daftarkan Android ke Firebase, lalu pastikan APK bisa masuk dan membaca data
- [ ] Keystore rilis
- [ ] Flavour di Dart: layar masuk, router, dan tes
- [ ] Flavour di Android: ID, nama, ikon
- [ ] Situs hosting toko
- [ ] Notifikasi
- [ ] Firebase Auth dan rules produksi

### Perlu diputuskan

1. Nama aplikasi dan application ID toko (usulan: mPOS Toko, `com.mpos.toko`).
2. Satu APK toko khusus satu distributor (rencana di atas), atau satu APK untuk banyak distributor dengan kode distributor.
3. Alamat web toko.
4. Apakah POS Kopi ikut di aplikasi toko.
