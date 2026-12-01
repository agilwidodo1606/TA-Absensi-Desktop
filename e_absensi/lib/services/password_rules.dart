class PasswordRules {
  static bool len(String v) => v.length >= 8;
  static bool mixedCase(String v) =>
      RegExp(r"[a-z]").hasMatch(v) && RegExp(r"[A-Z]").hasMatch(v);
  static bool number(String v) => RegExp(r"\d").hasMatch(v);
  static bool symbol(String v) => RegExp(r"[^A-Za-z0-9\s]").hasMatch(v);

  /// Urutan: panjang, kapital+kecil, angka, simbol.
  static List<bool> check(String v) =>
      [len(v), mixedCase(v), number(v), symbol(v)];

  static bool allOk(String v) => check(v).every((e) => e);

  /// Halaman registrasi: 0 = kosong, 1 = lemah, 2 = sedang, 3 = kuat.
  static int levelRegister(String v) {
    if (v.isEmpty) return 0;
    if (allOk(v)) return 3;
    final types = [
      RegExp(r"[A-Za-z]").hasMatch(v),
      number(v),
      symbol(v),
    ].where((e) => e).length;
    return types >= 2 ? 2 : 1;
  }

  /// Halaman reset sandi.
  static int levelReset(String v) {
    if (v.isEmpty) return 0;
    final met = check(v).where((e) => e).length;
    var level = met == 4 ? 3 : (met == 3 ? 2 : 1);
    if (!len(v)) level = 1;
    return level;
  }
}
