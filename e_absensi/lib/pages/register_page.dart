import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

import '../services/auth_service.dart';
import '../services/password_rules.dart';
import '../theme/app_colors.dart';
import '../widgets/common_widgets.dart';
import '../widgets/layout_widgets.dart';

class RegisterPage extends StatefulWidget {
  const RegisterPage({super.key});

  @override
  State<RegisterPage> createState() => _RegisterPageState();
}

class _RegisterPageState extends State<RegisterPage> {
  static const _fields = ['nama', 'surel', 'nisn', 'password', 'konfirmasi'];

  late final Map<String, TextEditingController> _c = {
    for (final f in _fields) f: TextEditingController(),
  };
  late final Map<String, FocusNode> _f = {
    for (final f in _fields) f: FocusNode(),
  };
  final Map<String, bool> _touched = {};
  final Map<String, String> _err = {};

  bool _obscurePass = true;
  bool _obscureConfirm = true;
  bool _loginLoading = false;
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    for (final id in _fields) {
      _f[id]!.addListener(() {
        if (!_f[id]!.hasFocus) {
          _touched[id] = true;
          _validate(id);
        }
      });
    }
  }

  @override
  void dispose() {
    for (final c in _c.values) {
      c.dispose();
    }
    for (final f in _f.values) {
      f.dispose();
    }
    super.dispose();
  }

  String _text(String id) => _c[id]!.text;

  // ---------- Validator tiap kolom ----------
  String _msg(String id) {
    final v = _text(id);
    switch (id) {
      case 'nama':
        final t = v.trim();
        final ok =
            RegExp(r'^\p{L}+(?:\s\p{L}+)*$', unicode: true).hasMatch(t) &&
                t.replaceAll(RegExp(r'\s'), '').length >= 3;
        return ok
            ? ''
            : 'Nama hanya boleh berisi huruf dan spasi (minimal 3 karakter)';
      case 'surel':
        return RegExp(r'^[^\s@]+@[^\s@]+$').hasMatch(v.trim())
            ? ''
            : 'Surel harus mengandung @ (contoh: nama@gmail.com)';
      case 'nisn':
        return RegExp(r'^\d{10}$').hasMatch(v)
            ? ''
            : 'NISN harus terdiri dari tepat 10 digit angka';
      case 'password':
        // "invalid" = hanya border merah + daftar kriteria, tanpa teks error
        return PasswordRules.allOk(v) ? '' : 'invalid';
      case 'konfirmasi':
        return v.isNotEmpty && v == _text('password')
            ? ''
            : 'Konfirmasi kata sandi tidak cocok';
    }
    return '';
  }

  bool _validate(String id) {
    final msg = _msg(id);
    setState(() => _err[id] = msg);
    return msg.isEmpty;
  }

  void _onChanged(String id) {
    if (id == 'password') {
      if (_touched['konfirmasi'] == true || _text('konfirmasi').isNotEmpty) {
        _validate('konfirmasi');
      }
    }
    if (_touched[id] == true) _validate(id);
    setState(() {}); // perbarui bar kekuatan sandi
  }

  String _errText(String id) {
    final e = _err[id] ?? '';
    return e == 'invalid' ? '' : e;
  }

  bool _isInvalid(String id) => (_err[id] ?? '').isNotEmpty;

  // ---------- Submit ----------
  Future<void> _submit() async {
    if (_submitting) return;

    String? firstInvalid;
    for (final id in _fields) {
      _touched[id] = true;
      if (!_validate(id) && firstInvalid == null) firstInvalid = id;
    }
    if (firstInvalid != null) {
      _f[firstInvalid]!.requestFocus();
      return;
    }

    setState(() => _submitting = true);

    final ok = await AuthService.register(
      name: _text('nama'),
      email: _text('surel'),
      nisn: _text('nisn'),
      password: _text('password'),
    );

    if (!mounted) return;
    setState(() => _submitting = false);

    if (ok) {
      showToast(
        context,
        'Registrasi berhasil! Silakan masuk dengan akun Anda.',
        success: true,
      );
      await Future<void>.delayed(const Duration(milliseconds: 1200));
      if (!mounted) return;
      Navigator.pushReplacementNamed(context, '/login');
      return;
    }

    final err = AuthService.lastError ?? 'Registrasi gagal.';
    final errLower = err.toLowerCase();
    if (errLower.contains('email sudah terdaftar')) {
      setState(() => _err['surel'] = 'Surel sudah terdaftar, silakan gunakan surel lain atau masuk');
      _f['surel']!.requestFocus();
    } else if (errLower.contains('nisn sudah terdaftar')) {
      setState(() => _err['nisn'] = 'NISN sudah terdaftar pada akun lain');
      _f['nisn']!.requestFocus();
    } else {
      showToast(
        context,
        err,
        success: false,
      );
    }
  }

  // ---------- Loading saat klik "Masuk" ----------
  Future<void> _goLogin() async {
    if (_loginLoading) return;
    setState(() => _loginLoading = true);
    await Future<void>.delayed(const Duration(milliseconds: 1200));
    if (!mounted) return;
    setState(() => _loginLoading = false);
    // Kembali ke login bila ada di stack, kalau tidak buka login baru.
    if (Navigator.canPop(context)) {
      Navigator.pop(context);
    } else {
      Navigator.pushReplacementNamed(context, '/login');
    }
  }

  /// Cek apakah semua field sudah terisi (untuk mengaktifkan warna tombol).
  bool get _allFieldsFilled {
    for (final id in _fields) {
      if (_c[id]!.text.trim().isEmpty) return false;
    }
    return true;
  }

  Widget _buildForm() {
    final pass = _text('password');

    final heading = Column(
      children: [
        Text(
          'Buat Akun Baru',
          textAlign: TextAlign.center,
          style: GoogleFonts.poppins(
            fontSize: 24,
            fontWeight: FontWeight.w800,
            color: const Color(0xFF1E1B2E),
          ),
        ),
        const SizedBox(height: 2),
        Text(
          'Isi data berikut untuk mendaftar akun E-Absensi',
          textAlign: TextAlign.center,
          maxLines: 1,
          softWrap: false,
          style: GoogleFonts.poppins(
            fontSize: 16,
            fontWeight: FontWeight.w400,
            color: const Color(0xFFB5B5BA),
          ),
        ),
      ],
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        heading,
        const SizedBox(height: 32),
        AuthTextField(
          label: 'Nama lengkap',
          hint: 'Masukkan nama lengkap',
          icon: Icons.person_outline_rounded,
          controller: _c['nama']!,
          focusNode: _f['nama'],
          invalid: _isInvalid('nama'),
          errorText: _errText('nama'),
          textInputAction: TextInputAction.next,
          autofillHints: const [AutofillHints.name],
          onChanged: (_) => _onChanged('nama'),
        ),
        const SizedBox(height: 14),
        AuthTextField(
          label: 'Surel',
          hint: 'Masukkan surel',
          icon: Icons.mail_outline_rounded,
          controller: _c['surel']!,
          focusNode: _f['surel'],
          invalid: _isInvalid('surel'),
          errorText: _errText('surel'),
          keyboardType: TextInputType.emailAddress,
          textInputAction: TextInputAction.next,
          autofillHints: const [AutofillHints.email],
          onChanged: (_) => _onChanged('surel'),
        ),
        const SizedBox(height: 14),
        AuthTextField(
          label: 'NISN',
          hint: 'Masukkan nomor induk siswa nasional',
          icon: Icons.badge_outlined,
          controller: _c['nisn']!,
          focusNode: _f['nisn'],
          invalid: _isInvalid('nisn'),
          errorText: _errText('nisn'),
          keyboardType: TextInputType.number,
          inputFormatters: [
            FilteringTextInputFormatter.digitsOnly,
            LengthLimitingTextInputFormatter(10),
          ],
          textInputAction: TextInputAction.next,
          onChanged: (_) => _onChanged('nisn'),
        ),
        const SizedBox(height: 14),
        AuthTextField(
          label: 'Kata sandi',
          hint: 'Masukkan kata sandi',
          icon: Icons.lock_outline_rounded,
          controller: _c['password']!,
          focusNode: _f['password'],
          invalid: _isInvalid('password'),
          errorText: _errText('password'),
          obscure: _obscurePass,
          onToggleObscure: () => setState(() => _obscurePass = !_obscurePass),
          textInputAction: TextInputAction.next,
          autofillHints: const [AutofillHints.newPassword],
          onChanged: (_) => _onChanged('password'),
        ),
        if (pass.isNotEmpty) ...[
          StrengthMeter(level: PasswordRules.levelRegister(pass)),
          PasswordRuleList(results: PasswordRules.check(pass)),
        ],
        const SizedBox(height: 14),
        AuthTextField(
          label: 'Konfirmasi kata sandi',
          hint: 'Konfirmasi kata sandi',
          icon: Icons.lock_outline_rounded,
          controller: _c['konfirmasi']!,
          focusNode: _f['konfirmasi'],
          invalid: _isInvalid('konfirmasi'),
          errorText: _errText('konfirmasi'),
          obscure: _obscureConfirm,
          onToggleObscure: () =>
              setState(() => _obscureConfirm = !_obscureConfirm),
          textInputAction: TextInputAction.done,
          autofillHints: const [AutofillHints.newPassword],
          onChanged: (_) => _onChanged('konfirmasi'),
          onSubmitted: (_) => _submit(),
        ),
        const SizedBox(height: 24),
        PrimaryButton(
          text: 'Daftar Sekarang',
          loading: _submitting,
          onPressed: _submitting ? null : _submit,
          backgroundColor:
              _allFieldsFilled ? AppColors.navy : const Color(0xFFBDBBBE),
        ),
        const SizedBox(height: 18),
        const SeparatorOr(),
        const SizedBox(height: 14),
        const GoogleButton(text: 'Daftar dengan Google'),
        const SizedBox(height: 18),
        Center(
          child: Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                'Sudah punya akun? ',
                style: GoogleFonts.poppins(
                  fontSize: 12,
                  fontWeight: FontWeight.w400,
                  color: const Color(0xFFB5B5BA),
                ),
              ),
              TextButton(
                onPressed: _goLogin,
                style: TextButton.styleFrom(
                  foregroundColor: const Color(0xFF1E1B2E),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 4,
                    vertical: 4,
                  ),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: _loginLoading
                    ? const SizedBox(
                        width: 14,
                        height: 14,
                      )
                    : Text(
                        'Masuk',
                        style: GoogleFonts.poppins(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: const Color(0xFF1E1B2E),
                        ),
                      ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: LayoutBuilder(builder: (context, c) {
        final wide = c.maxWidth >= kWideBreakpoint;
        final u = designScale(Size(c.maxWidth, c.maxHeight));

        if (wide) {
          final leftWidth = (c.maxWidth * 0.46).clamp(380.0, 560.0);
          return ClipRect(
            child: SizedBox(
              width: c.maxWidth,
              height: c.maxHeight,
              child: Row(children: [
                SizedBox(
                  width: leftWidth,
                  height: c.maxHeight,
                  child: BrandPanel(wide: true, u: u),
                ),
                Expanded(
                  child: Align(
                    alignment: Alignment.topCenter,
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(
                        24,
                        38,
                        24,
                        24,
                      ),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(
                          maxWidth: 402,
                        ),
                        child: _buildForm(),
                      ),
                    ),
                  ),
                ),
              ]),
            ),
          );
        }

        return SingleChildScrollView(
          child: Column(children: [
            BrandPanel(wide: false, u: u),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 24, 20, 36),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 376),
                child: _buildForm(),
              ),
            ),
          ]),
        );
      }),
    );
  }
}
