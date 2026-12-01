# E-Absensi (Flutter)

Konversi dari HTML/CSS/JS (TA Absensi) ke Flutter.

## Cara menjalankan
1. Pastikan Flutter SDK terpasang (`flutter --version`).
2. Di folder ini, buat file platform (sekali saja):
   `flutter create . --project-name e_absensi --org com.example`
   (perintah ini tidak menimpa folder `lib/`, `assets/`, dan `pubspec.yaml` yang sudah ada;
   kalau pubspec berubah, pastikan bagian `assets` dan dependency masih ada)
3. `flutter pub get`
4. `flutter run`

## Akun & kode uji coba
- Login: `siswa@gmail.com` / `Siswa@123`
- OTP: `111111`

## Struktur
- `lib/pages/` : 6 halaman (login, registrasi, lupa sandi, OTP, reset sandi, sandi berhasil)
- `lib/widgets/` : komponen bersama (field, tombol, panel brand, kerangka langkah)
- `lib/services/auth_service.dart` : GANTI dengan request ke backend Anda
- `lib/services/password_rules.dart` : aturan & level kekuatan sandi
- `localStorage` di web -> `shared_preferences`; `sessionStorage` -> `lib/services/session.dart`

## Android: izin internet untuk google_fonts
google_fonts mengunduh font saat pertama dijalankan. Pastikan
`android/app/src/main/AndroidManifest.xml` memuat
`<uses-permission android:name="android.permission.INTERNET"/>`.
Untuk offline penuh, taruh file font di `assets/fonts/` dan daftarkan di pubspec.
