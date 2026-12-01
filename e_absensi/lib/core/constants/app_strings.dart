/// Centralised string constants for the E-Absensi application.
class AppStrings {
  AppStrings._();

  // ── App ───────────────────────────────────────────────────────────────────
  static const String appName = 'E-Absensi';

  // ── Register Page ─────────────────────────────────────────────────────────
  static const String registerTitle = 'Buat Akun Baru';
  static const String registerSubtitle =
      'Isi data berikut untuk mendaftar akun E-Absensi';

  // ── Field Labels ──────────────────────────────────────────────────────────
  static const String namaLengkap = 'Nama lengkap';
  static const String surel = 'Surel';
  static const String nisn = 'NISN';
  static const String kataSandi = 'Kata sandi';
  static const String konfirmasiKataSandi = 'Konfirmasi kata sandi';

  // ── Hints ─────────────────────────────────────────────────────────────────
  static const String hintNama = 'Masukkan nama lengkap';
  static const String hintSurel = 'Masukkan surel';
  static const String hintNisn = 'Masukkan nomor induk siswa nasional';
  static const String hintKataSandi = 'Masukkan kata sandi';
  static const String hintKonfirmasiKataSandi = 'Konfirmasi kata sandi';

  // ── Buttons ───────────────────────────────────────────────────────────────
  static const String daftarSekarang = 'Daftar Sekarang';
  static const String daftarDenganGoogle = 'Daftar dengan google';
  static const String atau = 'ATAU';

  // ── Links ─────────────────────────────────────────────────────────────────
  static const String sudahPunyaAkun = 'Sudah punya akun? ';
  static const String masuk = 'Masuk';

  // ── Validation Messages ───────────────────────────────────────────────────
  static const String validasiNamaKosong = 'Nama lengkap tidak boleh kosong';
  static const String validasiSurelKosong = 'Surel tidak boleh kosong';
  static const String validasiSurelInvalid = 'Format surel tidak valid';
  static const String validasiNisnKosong = 'NISN tidak boleh kosong';
  static const String validasiNisnInvalid =
      'NISN harus 10 digit angka';
  static const String validasiSandiKosong = 'Kata sandi tidak boleh kosong';
  static const String validasiSandiPendek =
      'Kata sandi minimal 8 karakter';
  static const String validasiKonfirmasiTidakCocok =
      'Konfirmasi kata sandi tidak cocok';
}
