import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../services/auth_service.dart';
import '../services/password_rules.dart';
import '../services/session.dart';
import '../theme/app_colors.dart';
import '../widgets/common_widgets.dart';
import '../widgets/layout_widgets.dart';

class ResetPasswordPage extends StatefulWidget {
  const ResetPasswordPage({super.key});

  @override
  State<ResetPasswordPage> createState() => _ResetPasswordPageState();
}

class _ResetPasswordPageState extends State<ResetPasswordPage> {
  /// Halaman ini hanya boleh dibuka setelah OTP berhasil diverifikasi.
  /// Set ke false kalau mau membukanya langsung saat mengembangkan tampilan.
  static const wajibOtp = true;

  final _pwC = TextEditingController();
  final _cfC = TextEditingController();
  final _pwF = FocusNode();
  final _cfF = FocusNode();

  bool _obscurePw = true;
  bool _obscureCf = true;
  bool _submitted = false; // daftar syarat baru merah setelah klik Simpan
  bool _cfTouched = false; // pesan konfirmasi muncul setelah kolom ditinggalkan
  bool _loading = false;
  String _errCf = '';

  @override
  void initState() {
    super.initState();
    if (wajibOtp && !Session.otpTerverifikasi) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) Navigator.pushReplacementNamed(context, '/lupa-sandi');
      });
    }
    _cfF.addListener(() {
      if (!_cfF.hasFocus) {
        _cfTouched = true;
        if (_cfC.text.isNotEmpty) _checkConfirm(false);
      }
    });
  }

  @override
  void dispose() {
    _pwC.dispose();
    _cfC.dispose();
    _pwF.dispose();
    _cfF.dispose();
    super.dispose();
  }

  bool _checkConfirm(bool force) {
    final a = _pwC.text, b = _cfC.text;
    var msg = '';
    if (b.isEmpty) {
      if (force) msg = 'Konfirmasi kata sandi wajib diisi';
    } else if (a != b) {
      msg = 'Konfirmasi kata sandi tidak sesuai';
    }
    setState(() => _errCf = msg);
    return msg.isEmpty && b.isNotEmpty;
  }

  Future<void> _save() async {
    if (_loading) return; // cegah klik ganda
    _submitted = true;
    _cfTouched = true;
    final okPw = PasswordRules.allOk(_pwC.text);
    final okCf = _checkConfirm(true);
    setState(() {}); // perbarui warna daftar syarat

    if (!okPw) {
      _pwF.requestFocus();
      return;
    }
    if (!okCf) {
      _cfF.requestFocus();
      return;
    }

    setState(() => _loading = true);
    final ok = await AuthService.resetPassword(_pwC.text);
    if (!mounted) return;

    if (!ok) {
      setState(() => _loading = false);
      showToast(
        context,
        AuthService.lastError ?? 'Gagal memperbarui kata sandi.',
        success: false,
      );
      return;
    }

    Session.otpTerverifikasi = false;
    Session.surelPemulihan = null;
    Session.kodeOtp = null;
    Session.sandiDiperbarui = true;
    Navigator.pushReplacementNamed(context, '/sandi-berhasil');
  }

  @override
  Widget build(BuildContext context) {
    final pw = _pwC.text;

    return StepScaffold(
      stepLabel: 'Langkah 3 dari 3:',
      stepBold: 'Verifikasi Akhir',
      footer: Padding(
        padding: const EdgeInsets.only(top: 18),
        child: Center(
          child: GestureDetector(
            onTap: () {
              Session.otpTerverifikasi = false;
              Navigator.pushNamedAndRemoveUntil(context, '/login', (r) => false);
            },
            child: Text('Batal dan kembali ke halaman login',
                style: GoogleFonts.plusJakartaSans(
                    fontSize: 12, color: AppColors.muted)),
          ),
        ),
      ),
      card: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 8),
          Center(
            child: Container(
              width: 52,
              height: 52,
              decoration: const BoxDecoration(
                  shape: BoxShape.circle, color: Color(0xFF26233A)),
              child: const Icon(Icons.school, color: Colors.white, size: 26),
            ),
          ),
          const SizedBox(height: 16),
          const CardHeading(
            title: 'Buat Sandi Baru',
            desc: 'Masukkan Sandi Baru Untuk akun Anda',
          ),
          const SizedBox(height: 22),

          // Kata sandi baru
          AuthTextField(
            label: 'Kata Sandi Baru',
            hint: 'Masukkan Sandi Baru',
            icon: Icons.lock,
            controller: _pwC,
            focusNode: _pwF,
            enabled: !_loading,
            obscure: _obscurePw,
            onToggleObscure: () => setState(() => _obscurePw = !_obscurePw),
            textInputAction: TextInputAction.next,
            autofillHints: const [AutofillHints.newPassword],
            onChanged: (_) {
              if (_cfTouched || _cfC.text.isNotEmpty) _checkConfirm(false);
              setState(() {});
            },
          ),
          StrengthMeter(level: PasswordRules.levelReset(pw)),
          PasswordRuleList(
            results: PasswordRules.check(pw),
            showFail: _submitted,
          ),
          const SizedBox(height: 16),

          // Konfirmasi
          AuthTextField(
            label: 'Konfirmasi Kata Sandi Baru',
            hint: 'Konfirmasi Sandi Baru',
            icon: Icons.lock,
            controller: _cfC,
            focusNode: _cfF,
            enabled: !_loading,
            obscure: _obscureCf,
            onToggleObscure: () => setState(() => _obscureCf = !_obscureCf),
            errorText: _errCf,
            textInputAction: TextInputAction.done,
            autofillHints: const [AutofillHints.newPassword],
            onChanged: (_) {
              if (_cfTouched) _checkConfirm(false);
            },
            onSubmitted: (_) => _save(),
          ),
          const SizedBox(height: 22),
          PrimaryButton(
            text: 'Simpan Sandi',
            loading: _loading,
            onPressed: _save,
          ),
        ],
      ),
    );
  }
}
