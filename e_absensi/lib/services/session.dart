/// Padanan sessionStorage di web: hanya hidup selama aplikasi berjalan.
class Session {
  static String? surelPemulihan;
  static String? kodeOtp;
  static bool otpTerverifikasi = false;
  static bool sandiDiperbarui = false;
  static Map<String, dynamic>? currentUser;
}
