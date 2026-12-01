import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'login_page.dart';

/// Entrypoint standalone: Memungkinkan file ini dijalankan langsung
/// dengan perintah: `flutter run -t lib/pages/access_denied_page.dart`
void main() {
  runApp(const _StandaloneAccessDeniedApp());
}

class _StandaloneAccessDeniedApp extends StatelessWidget {
  const _StandaloneAccessDeniedApp();

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'E-Absensi - 403 Akses Ditolak',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        textTheme: GoogleFonts.poppinsTextTheme(),
        scaffoldBackgroundColor: const Color(0xFFF5F6FA),
      ),
      home: const AccessDeniedPage(),
    );
  }
}

/// Halaman "Tidak Punya Akses" (403)
/// Sesuai Spesifikasi Dokumen "8. Halaman 'Tidak Punya Akses' (403)"
///
/// Halaman penolakan akses tunggal untuk otorisasi sistem (Epic 2 F2.7).
/// Ditampilkan saat pengguna yang tidak memiliki hak akses Administrator
/// mencoba mengakses halaman manajemen atau konfigurasi.
class AccessDeniedPage extends StatefulWidget {
  final String? customMessage;
  final VoidCallback? onBackToDashboard;

  const AccessDeniedPage({
    super.key,
    this.customMessage,
    this.onBackToDashboard,
  });

  @override
  State<AccessDeniedPage> createState() => _AccessDeniedPageState();
}

class _AccessDeniedPageState extends State<AccessDeniedPage> {
  // Warna tema konsisten dengan dashboard E-Absensi
  static const Color primaryPurple = Color(0xFF6C4AB6);
  static const Color pageBg = Color(0xFFF5F6FA);
  static const Color textDark = Color(0xFF1E1B2E);
  static const Color textMuted = Color(0xFF6B7280);
  static const Color textSubtle = Color(0xFF9CA3AF);
  static const Color cardBorderColor = Color(0xFFE5E7EB);
  static const Color dangerRed = Color(0xFFEF4444);

  // Status simulasi untuk pengujian Tabel B
  String _activeSimulationScenario = 'bukan_admin';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: pageBg,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 620),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  // Card Kontainer Utama Tengah
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 36,
                      vertical: 44,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: cardBorderColor),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFF1E1B2E).withValues(alpha: 0.04),
                          blurRadius: 24,
                          offset: const Offset(0, 10),
                        ),
                      ],
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        // Badge Kode 403 HTTP Forbidden
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFEE2E2),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(color: const Color(0xFFFECACA)),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 7,
                                height: 7,
                                decoration: const BoxDecoration(
                                  color: dangerRed,
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 7),
                              Text(
                                'ERROR 403 • FORBIDDEN',
                                style: GoogleFonts.poppins(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: dangerRed,
                                  letterSpacing: 0.8,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 28),

                        // Ikon / Ilustrasi besar di tengah halaman (Simbol gembok & tanda larangan)
                        _buildAccessDeniedIllustration(),
                        const SizedBox(height: 28),

                        // Judul: "Akses Ditolak"
                        Text(
                          'Akses Ditolak',
                          textAlign: TextAlign.center,
                          style: GoogleFonts.poppins(
                            fontSize: 26,
                            fontWeight: FontWeight.w700,
                            color: textDark,
                            letterSpacing: -0.3,
                          ),
                        ),
                        const SizedBox(height: 10),

                        // Teks deskripsi di bawah judul: "Anda tidak memiliki akses ke halaman ini"
                        Text(
                          widget.customMessage ??
                              'Anda tidak memiliki akses ke halaman ini',
                          textAlign: TextAlign.center,
                          style: GoogleFonts.poppins(
                            fontSize: 15,
                            fontWeight: FontWeight.w500,
                            color: textMuted,
                            height: 1.5,
                          ),
                        ),
                        const SizedBox(height: 6),

                        // Teks bantuan tambahan
                        Text(
                          'Halaman ini diproteksi dan hanya dapat diakses oleh Administrator sistem. '
                          'Jika Anda memerlukan izin akses, hubungi administrator sekolah.',
                          textAlign: TextAlign.center,
                          style: GoogleFonts.poppins(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w400,
                            color: textSubtle,
                            height: 1.5,
                          ),
                        ),
                        const SizedBox(height: 32),

                        // Tombol "Kembali ke Dashboard" — solid/primary, posisi di tengah di bawah deskripsi
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 320),
                          child: SizedBox(
                            width: double.infinity,
                            height: 48,
                            child: ElevatedButton.icon(
                            onPressed: () {
                              if (widget.onBackToDashboard != null) {
                                widget.onBackToDashboard!();
                              } else {
                                // Default navigasi kembali ke dashboard / route sebelumnya
                                if (Navigator.canPop(context)) {
                                  Navigator.pop(context);
                                } else {
                                  Navigator.pushReplacementNamed(
                                    context,
                                    '/manajemen-akun',
                                  );
                                }
                              }
                            },
                            icon: const Icon(
                              Icons.dashboard_rounded,
                              size: 18,
                              color: Colors.white,
                            ),
                            label: Text(
                              'Kembali ke Dashboard',
                              style: GoogleFonts.poppins(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: Colors.white,
                                letterSpacing: 0.2,
                              ),
                            ),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: primaryPurple,
                              foregroundColor: Colors.white,
                              elevation: 0,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                          ),
                        ),
                        ),
                        const SizedBox(height: 12),

                        // Opsi Masuk Ulang dengan Akun Lain
                        TextButton.icon(
                          onPressed: () {
                            Navigator.pushAndRemoveUntil(
                              context,
                              MaterialPageRoute(
                                builder: (_) => const LoginPage(),
                              ),
                              (route) => false,
                            );
                          },
                          icon: const Icon(
                            Icons.logout_rounded,
                            size: 15,
                            color: textMuted,
                          ),
                          label: Text(
                            'Masuk dengan Akun Lain',
                            style: GoogleFonts.poppins(
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                              color: textMuted,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),

                  // Panel Simulasi Validasi & Pengujian Error (Sesuai Tabel B Dokumen 8)
                  _buildTableBValidationTester(),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  // ===========================================================================
  // ILUSTRASI / IKON BESAR DI TENGAH HALAMAN
  // Simbol gembok atau tanda larangan (lingkaran dicoret), ukuran cukup besar jadi fokus utama
  // ===========================================================================

  Widget _buildAccessDeniedIllustration() {
    return Stack(
      alignment: Alignment.center,
      children: [
        // Lingkaran luar berdenyut lembut
        Container(
          width: 140,
          height: 140,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: const Color(0xFFFEE2E2).withValues(alpha: 0.45),
          ),
        ),

        // Lingkaran tengah
        Container(
          width: 110,
          height: 110,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: const Color(0xFFFEE2E2),
            border: Border.all(
              color: const Color(0xFFFECACA),
              width: 1.5,
            ),
          ),
        ),

        // Ikon gembok utama
        const Icon(
          Icons.lock_rounded,
          size: 52,
          color: dangerRed,
        ),

        // Badge larangan kecil di pojok kanan bawah gembok (lingkaran dicoret)
        Positioned(
          bottom: 12,
          right: 12,
          child: Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.1),
                  blurRadius: 6,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: const Icon(
              Icons.block_rounded,
              size: 20,
              color: dangerRed,
            ),
          ),
        ),
      ],
    );
  }

  // ===========================================================================
  // PANEL SIMULASI VALIDASI & PESAN ERROR (TABEL B DOKUMEN 8)
  // 1. Pengguna login tapi bukan Admin -> Redirect penuh ke Halaman "Tidak Punya Akses"
  // 2. Sesi tidak valid / belum login -> Redirect penuh ke Halaman Login (Epic 1)
  // 3. Akun dinonaktifkan Admin lain -> Sesi berakhir, redirect ke Halaman Login dengan pesan netral
  // ===========================================================================

  Widget _buildTableBValidationTester() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: cardBorderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.rule_rounded,
                size: 16,
                color: Color(0xFF6C4AB6),
              ),
              const SizedBox(width: 8),
              Text(
                'Simulasi Validasi & Redirect (Tabel B Dokumen 8)',
                style: GoogleFonts.poppins(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: textDark,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Pilihan skenario redirect
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _buildTesterButton(
                label: '1. Bukan Admin (Halaman Ini)',
                isSelected: _activeSimulationScenario == 'bukan_admin',
                onTap: () {
                  setState(() => _activeSimulationScenario = 'bukan_admin');
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text(
                        'Kondisi 1: Pengguna bukan Admin dialihkan ke halaman Akses Ditolak (403).',
                      ),
                      backgroundColor: Color(0xFF1E1B2E),
                    ),
                  );
                },
              ),
              _buildTesterButton(
                label: '2. Sesi Tidak Valid (Redirect Login)',
                isSelected: _activeSimulationScenario == 'sesi_invalid',
                onTap: () {
                  setState(() => _activeSimulationScenario = 'sesi_invalid');
                  // Sesuai Tabel B: Sesi tidak valid / belum login -> Redirect penuh ke Halaman Login (Epic 1)
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text(
                        'Kondisi 2: Sesi tidak valid. Mengalihkan ke Halaman Login...',
                      ),
                      backgroundColor: dangerRed,
                      duration: Duration(seconds: 2),
                    ),
                  );
                  Future.delayed(const Duration(milliseconds: 900), () {
                    if (mounted) {
                      Navigator.pushAndRemoveUntil(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const LoginPage(),
                        ),
                        (route) => false,
                      );
                    }
                  });
                },
              ),
              _buildTesterButton(
                label: '3. Akun Dinonaktifkan (Logout Pesan Netral)',
                isSelected: _activeSimulationScenario == 'akun_nonaktif',
                onTap: () {
                  setState(() => _activeSimulationScenario = 'akun_nonaktif');
                  // Sesuai Tabel B: Akun dinonaktifkan Admin lain -> Sesi berakhir, redirect Login dengan pesan netral
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text(
                        'Kondisi 3: Sesi berakhir. Akun telah dinonaktifkan. Mengalihkan ke Halaman Login...',
                      ),
                      backgroundColor: Color(0xFFD97706),
                      duration: Duration(seconds: 2),
                    ),
                  );
                  Future.delayed(const Duration(milliseconds: 900), () {
                    if (mounted) {
                      Navigator.pushAndRemoveUntil(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const LoginPage(
                            // Parameter pesan netral sesuai Epic 1 F1.2
                          ),
                        ),
                        (route) => false,
                      );
                    }
                  });
                },
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildTesterButton({
    required String label,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFF383153) : const Color(0xFFF9FAFB),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: isSelected ? const Color(0xFF383153) : cardBorderColor,
          ),
        ),
        child: Text(
          label,
          style: GoogleFonts.poppins(
            fontSize: 11.5,
            fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
            color: isSelected ? Colors.white : const Color(0xFF4B5563),
          ),
        ),
      ),
    );
  }
}
