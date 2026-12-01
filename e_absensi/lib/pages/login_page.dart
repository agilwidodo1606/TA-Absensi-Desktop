import 'dart:async';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../services/auth_service.dart';
import '../theme/app_colors.dart';
import '../widgets/common_widgets.dart';
import '../widgets/layout_widgets.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  // ====== Pengaturan ======
  static const maxPercobaan = 5;
  static const durasiKunci = Duration(minutes: 15);
  static const keyGagal = 'login_jumlah_gagal';
  static const keyKunci = 'login_kunci_sampai';

  final _surelC = TextEditingController();
  final _passC = TextEditingController();
  final _surelF = FocusNode();
  final _passF = FocusNode();

  SharedPreferences? _prefs;
  Timer? _timer;

  bool _touchedSurel = false;
  bool _touchedPass = false;
  String _errSurel = '';
  String _errPass = '';
  bool _invSurel = false;
  bool _invPass = false;
  bool _obscure = true;
  bool _loading = false;
  bool _locked = false;
  int _sisaMs = 0;

  @override
  void initState() {
    super.initState();
    _surelF.addListener(() {
      if (!_surelF.hasFocus) {
        _touchedSurel = true;
        if (!_locked) _validateSurel();
      }
    });
    _passF.addListener(() {
      if (!_passF.hasFocus) {
        _touchedPass = true;
        if (!_locked) _validatePass();
      }
    });
    _init();
  }

  Future<void> _init() async {
    _prefs = await SharedPreferences.getInstance();
    if (_kunci > _now) {
      _mulaiKunci();
    } else if (_kunci != 0) {
      _bukaKunci();
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _surelC.dispose();
    _passC.dispose();
    _surelF.dispose();
    _passF.dispose();
    super.dispose();
  }

  int get _now => DateTime.now().millisecondsSinceEpoch;
  int get _kunci => _prefs?.getInt(keyKunci) ?? 0;
  int get _gagal => _prefs?.getInt(keyGagal) ?? 0;

  // ====== Kunci akun ======
  void _tampilKunci() {
    if (!mounted) return;
    final sisa = _kunci - _now;
    if (sisa <= 0) {
      _bukaKunci();
      return;
    }
    setState(() {
      _locked = true;
      _sisaMs = sisa;
      _invSurel = true;
      _invPass = true;
    });
  }

  void _mulaiKunci() {
    _timer?.cancel();
    _tampilKunci();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => _tampilKunci());
  }

  void _bukaKunci() {
    _timer?.cancel();
    _prefs?.remove(keyKunci);
    _prefs?.remove(keyGagal);
    if (!mounted) return;
    setState(() {
      _locked = false;
      _sisaMs = 0;
      _invSurel = false;
      _invPass = false;
      _errSurel = '';
      _errPass = '';
    });
  }

  // ====== Validasi ======
  String _surelMsg(String v) {
    final t = v.trim();
    if (t.isEmpty) return 'Surel wajib diisi';
    return RegExp(r'^[^\s@]+@[^\s@]+$').hasMatch(t)
        ? ''
        : 'Surel harus mengandung @ (contoh: nama@gmail.com)';
  }

  String _passMsg(String v) => v.isEmpty ? 'Kata sandi wajib diisi' : '';

  bool _validateSurel() {
    final msg = _surelMsg(_surelC.text);
    setState(() {
      _errSurel = msg;
      _invSurel = msg.isNotEmpty;
    });
    return msg.isEmpty;
  }

  bool _validatePass() {
    final msg = _passMsg(_passC.text);
    setState(() {
      _errPass = msg;
      _invPass = msg.isNotEmpty;
    });
    return msg.isEmpty;
  }

  // ====== Kirim form ======

  Future<void> _submit() async {
    if (_loading) return;

    if (_kunci > _now) {
      _tampilKunci();
      return;
    }

    _touchedSurel = true;
    _touchedPass = true;

    final okSurel = _validateSurel();
    final okPass = _validatePass();

    if (!okSurel) {
      _surelF.requestFocus();
      return;
    }

    if (!okPass) {
      _passF.requestFocus();
      return;
    }

    setState(() => _loading = true);

    final berhasil = await AuthService.verifyLogin(
      _surelC.text.trim(),
      _passC.text,
    );

    if (!mounted) return;

    setState(() => _loading = false);

    if (berhasil) {
      await _prefs?.remove(keyGagal);
      await _prefs?.remove(keyKunci);

      if (!mounted) return;
      showToast(
        context,
        'Berhasil masuk.',
        success: true,
      );

      Navigator.pushReplacementNamed(context, '/beranda');
      return;
    }

    final statusCode = AuthService.lastStatusCode;

    // Jika masalah koneksi atau server, jangan hitung sebagai
    // kesalahan memasukkan kata sandi.
    if (statusCode == null ||
        statusCode >= 500 ||
        (statusCode != 401 && statusCode != 403)) {
      showToast(
        context,
        AuthService.lastError ?? 'Terjadi kesalahan.',
        success: false,
      );
      return;
    }

    // Login ditolak oleh backend.
    final gagal = _gagal + 1;
    await _prefs?.setInt(keyGagal, gagal);

    setState(() {
      _invSurel = true;
      _invPass = true;
    });

    if (gagal >= maxPercobaan) {
      await _prefs?.setInt(
        keyKunci,
        _now + durasiKunci.inMilliseconds,
      );

      setState(() {
        _errSurel = '';
        _errPass = '';
      });

      _mulaiKunci();
      return;
    }

    setState(() {
      _errPass =
          'Surel atau kata sandi salah. Sisa percobaan: ${maxPercobaan - gagal}';
    });
  }

  // ====== UI ======
  Widget _buildForm({required bool wide}) {
    final heading = Column(
      children: [
        Text(
          'Selamat datang',
          textAlign: TextAlign.center,
          style: GoogleFonts.poppins(
            fontSize: 26,
            fontWeight: FontWeight.w900,
            color: const Color(0xFF1E1B2E),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'Masuk ke akun Anda untuk melanjutkan',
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

    final bool hasInput =
        _surelC.text.trim().isNotEmpty && _passC.text.isNotEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        heading,
        const SizedBox(height: 36),
        if (_locked) ...[
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: const Color(0xFFFBECEB),
              border: Border.all(color: const Color(0xFFE4605B)),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              children: [
                const Icon(Icons.info_outline,
                    size: 18, color: Color(0xFF8A3B12)),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Terlalu banyak percobaan gagal. Akun dikunci sementara selama 15 menit',
                    style: GoogleFonts.poppins(
                        fontSize: 12, color: const Color(0xFF8A3B12)),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
        ],
        AuthTextField(
          label: 'Surel',
          hint: 'Masukkan surel',
          icon: Icons.mail_outline_rounded,
          controller: _surelC,
          focusNode: _surelF,
          enabled: !_locked,
          invalid: _invSurel,
          errorText: _errSurel,
          keyboardType: TextInputType.emailAddress,
          textInputAction: TextInputAction.next,
          autofillHints: const [AutofillHints.email],
          onChanged: (_) {
            setState(() {});
            if (_touchedSurel) _validateSurel();
          },
          onSubmitted: (_) => _passF.requestFocus(),
        ),
        const SizedBox(height: 16),
        AuthTextField(
          label: 'Kata sandi',
          hint: 'Masukkan kata sandi',
          icon: Icons.lock_outline_rounded,
          controller: _passC,
          focusNode: _passF,
          enabled: !_locked,
          invalid: _invPass,
          errorText: _errPass,
          obscure: _obscure,
          onToggleObscure: () => setState(() => _obscure = !_obscure),
          textInputAction: TextInputAction.done,
          autofillHints: const [AutofillHints.password],
          onChanged: (_) {
            setState(() {});
            if (_touchedPass) _validatePass();
          },
          onSubmitted: (_) => _submit(),
        ),
        const SizedBox(height: 10),
        Align(
          alignment: Alignment.centerRight,
          child: TextButton(
            onPressed: () => Navigator.pushNamed(context, '/lupa-sandi'),
            style: TextButton.styleFrom(
              foregroundColor: const Color(0xFF1E1B2E),
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
              minimumSize: Size.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            child: Text('Lupa Kata Sandi?',
                style: GoogleFonts.poppins(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: const Color(0xFF1E1B2E))),
          ),
        ),
        const SizedBox(height: 20),
        PrimaryButton(
          text: _locked ? 'Coba lagi dalam ${mmss(_sisaMs)}' : 'Masuk',
          loading: _loading,
          backgroundColor: hasInput ? AppColors.navy : const Color(0xFFBDBBBE),
          onPressed: _locked ? null : _submit,
        ),
        const SizedBox(height: 20),
        const SeparatorOr(),
        const SizedBox(height: 16),
        const GoogleButton(text: 'Masuk dengan Google'),
        const SizedBox(height: 22),
        Center(
          child: Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                'Belum punya akun? ',
                style: GoogleFonts.poppins(
                  fontSize: 14,
                  fontWeight: FontWeight.w400,
                  color: const Color(0xFFB5B5BA),
                ),
              ),
              TextButton(
                onPressed: () => Navigator.pushNamed(context, '/registrasi'),
                style: TextButton.styleFrom(
                  foregroundColor: const Color(0xFF1E1B2E),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 4,
                    vertical: 4,
                  ),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: Text(
                  'Daftar sebagai siswa',
                  style: GoogleFonts.poppins(
                    fontSize: 14,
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
          final leftWidth = (c.maxWidth * 0.48).clamp(380.0, 560.0);

          return ClipRect(
            child: SizedBox(
              width: c.maxWidth,
              height: c.maxHeight,
              child: Row(
                children: [
                  // PANEL KIRI
                  SizedBox(
                    width: leftWidth,
                    height: c.maxHeight,
                    child: BrandPanel(
                      wide: true,
                      u: u,
                    ),
                  ),

                  // FORM KANAN
                  Expanded(
                    child: Align(
                      alignment: const Alignment(0, -0.75),
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.symmetric(
                          vertical: 24,
                          horizontal: 24,
                        ),
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(
                            maxWidth: 376,
                          ),
                          child: _buildForm(wide: true),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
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
                child: _buildForm(wide: false),
              ),
            ),
          ]),
        );
      }),
    );
  }
}
