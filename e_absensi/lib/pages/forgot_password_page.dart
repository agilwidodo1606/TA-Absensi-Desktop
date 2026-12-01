import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../services/auth_service.dart';
import '../services/session.dart';
import '../theme/app_colors.dart';
import '../widgets/common_widgets.dart';
import '../widgets/layout_widgets.dart';

class ForgotPasswordPage extends StatefulWidget {
  const ForgotPasswordPage({super.key});

  @override
  State<ForgotPasswordPage> createState() => _ForgotPasswordPageState();
}

class _ForgotPasswordPageState extends State<ForgotPasswordPage> {
  static const _hint = 'Pastikan surel sudah terdaftar';

  final _surelC = TextEditingController();
  final _surelF = FocusNode();
  bool _touched = false;
  bool _loading = false;
  String _msg = ''; // pesan error; kosong = tampilkan petunjuk

  @override
  void initState() {
    super.initState();
    _surelF.addListener(() {
      if (!_surelF.hasFocus) {
        _touched = true;
        _validate();
      }
    });
  }

  @override
  void dispose() {
    _surelC.dispose();
    _surelF.dispose();
    super.dispose();
  }

  bool _validate() {
    final v = _surelC.text.trim();
    var msg = '';
    if (v.isEmpty) {
      msg = 'Surel wajib diisi';
    } else if (!RegExp(r'^[^\s@]+@[^\s@]+$').hasMatch(v)) {
      msg = 'Format surel tidak valid';
    }
    setState(() => _msg = msg);
    return msg.isEmpty;
  }

  Future<void> _submit() async {
    _touched = true;
    if (_loading) return; // cegah klik ganda
    if (!_validate()) {
      _surelF.requestFocus();
      return;
    }

    setState(() => _loading = true);
    final email = _surelC.text.trim();

    // Ganti dengan request ke backend (kirim OTP ke surel).
    await AuthService.sendOtp(email);
    if (!mounted) return;

    Session.surelPemulihan = email;
    final prefs = await SharedPreferences.getInstance();
    // cooldown 1 menit dimulai dari sini
    await prefs.setInt('otp_kirim_ulang_sampai',
        DateTime.now().millisecondsSinceEpoch + 60000);
    if (!mounted) return;

    showToast(context, 'Kode OTP telah dikirim ke $email');
    await Future<void>.delayed(const Duration(seconds: 1));
    if (!mounted) return;
    setState(() => _loading = false);
    Navigator.pushNamed(context, '/verifikasi-otp');
  }

  @override
  Widget build(BuildContext context) {
    final hasError = _msg.isNotEmpty;
    return StepScaffold(
      stepLabel: 'Langkah 1 dari 3:',
      stepBold: 'Verifikasi Surel',
      card: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () => Navigator.maybePop(context),
              icon: const Icon(Icons.chevron_left, size: 18),
              label: Text('Kembali',
                  style: GoogleFonts.plusJakartaSans(
                      fontSize: 12, fontWeight: FontWeight.w700)),
              style: TextButton.styleFrom(
                foregroundColor: AppColors.textDark,
                padding: EdgeInsets.zero,
                minimumSize: const Size(0, 32),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
            ),
          ),
          const SizedBox(height: 12),
          Center(
            child: Container(
              width: 56,
              height: 56,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: const Color(0xFFFDF8DC),
                border: Border.all(color: const Color(0xFFF3EBBF), width: 1.5),
              ),
              child: Image.asset('assets/images/kunci.png'),
            ),
          ),
          const SizedBox(height: 18),
          const CardHeading(
            title: 'Lupa kata sandi?',
            desc:
                'Masukkan Surel yang terdaftar untuk mendapatkan\nkode verifikasi (OTP) pemulihan.',
          ),
          const SizedBox(height: 28),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Surel yang terdaftar',
                    style: GoogleFonts.plusJakartaSans(
                        fontSize: 12, fontWeight: FontWeight.w600)),
                const SizedBox(height: 6),
                TextField(
                  controller: _surelC,
                  focusNode: _surelF,
                  enabled: !_loading,
                  keyboardType: TextInputType.emailAddress,
                  autofillHints: const [AutofillHints.email],
                  onChanged: (_) {
                    if (_touched) _validate();
                  },
                  onSubmitted: (_) => _submit(),
                  style: GoogleFonts.plusJakartaSans(
                      fontSize: 14, fontWeight: FontWeight.w500),
                  decoration: InputDecoration(
                    hintText: 'Masukkan surel',
                    hintStyle: GoogleFonts.plusJakartaSans(
                        fontSize: 14, color: const Color(0xFFB9B9C0)),
                    prefixIcon: const Icon(Icons.mail_outline, size: 18),
                    filled: true,
                    fillColor: Colors.white,
                    contentPadding: const EdgeInsets.symmetric(vertical: 12),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(5),
                      borderSide: BorderSide(
                          color: hasError
                              ? const Color(0xFFF0282D)
                              : const Color(0xFFD9D9DE)),
                    ),
                    disabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(5),
                      borderSide: const BorderSide(color: Color(0xFFD9D9DE)),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(5),
                      borderSide: BorderSide(
                          color: hasError
                              ? const Color(0xFFF0282D)
                              : AppColors.navy,
                          width: 1.5),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Row(children: [
                  Icon(Icons.info_outline,
                      size: 14,
                      color: hasError
                          ? const Color(0xFFF0282D)
                          : AppColors.muted),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(hasError ? _msg : _hint,
                        style: GoogleFonts.roboto(
                            fontSize: 12,
                            color: hasError
                                ? const Color(0xFFF0282D)
                                : AppColors.muted)),
                  ),
                ]),
                const SizedBox(height: 20),
                PrimaryButton(
                  text: 'Kirim kode OTP',
                  trailing: const Icon(Icons.arrow_forward, size: 16),
                  loading: _loading,
                  onPressed: _submit,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
