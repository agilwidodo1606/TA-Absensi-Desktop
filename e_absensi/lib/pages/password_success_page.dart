import "package:flutter/material.dart";
import "package:google_fonts/google_fonts.dart";

import "../services/session.dart";
import "../widgets/layout_widgets.dart";

class PasswordSuccessPage extends StatefulWidget {
  const PasswordSuccessPage({super.key});

  @override
  State<PasswordSuccessPage> createState() => _PasswordSuccessPageState();
}

class _PasswordSuccessPageState extends State<PasswordSuccessPage> {
  /// Halaman ini hanya muncul setelah sandi berhasil diganti.
  /// Set ke false kalau mau membukanya langsung saat mengembangkan tampilan.
  static const wajibBerhasil = true;

  @override
  void initState() {
    super.initState();
    if (wajibBerhasil && !Session.sandiDiperbarui) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) Navigator.pushReplacementNamed(context, "/login");
      });
    }
  }

  void _toLogin() {
    Session.sandiDiperbarui = false;
    Navigator.pushNamedAndRemoveUntil(context, "/login", (r) => false);
  }

  @override
  Widget build(BuildContext context) {
    return StepScaffold(
      stepLabel: "Langkah 3 dari 3:",
      stepBold: "Verifikasi Akhir",
      card: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 24),
          Center(
            child: Container(
              width: 84,
              height: 84,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: const Color(0xFF12B981).withValues(alpha: 0.15),
              ),
              child: Center(
                child: Container(
                  width: 56,
                  height: 56,
                  decoration: const BoxDecoration(
                      shape: BoxShape.circle, color: Color(0xFF12B981)),
                  child: const Icon(Icons.check, color: Colors.white, size: 32),
                ),
              ),
            ),
          ),
          const SizedBox(height: 22),
          const CardHeading(
            title: "Kata Sandi Berhasil Diperbarui!",
            desc:
                "Kata sandi baru Anda telah aktif. Siap digunakan untuk masuk kembali.",
          ),
          const SizedBox(height: 28),
          SizedBox(
            height: 46,
            child: ElevatedButton(
              onPressed: _toLogin,
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF26233A),
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8)),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Flexible(
                    child: Text("Masuk ke Akun E-Absensi",
                        style: GoogleFonts.plusJakartaSans(
                            fontSize: 13, fontWeight: FontWeight.w600)),
                  ),
                  const SizedBox(width: 8),
                  const Icon(Icons.arrow_forward, size: 16),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
