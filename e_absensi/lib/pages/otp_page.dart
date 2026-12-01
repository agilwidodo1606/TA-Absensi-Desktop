import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../services/auth_service.dart';
import '../services/session.dart';
import '../theme/app_colors.dart';
import '../widgets/common_widgets.dart';
import '../widgets/layout_widgets.dart';

class OtpPage extends StatefulWidget {
  const OtpPage({super.key});

  @override
  State<OtpPage> createState() => _OtpPageState();
}

class _OtpPageState extends State<OtpPage> with SingleTickerProviderStateMixin {
  // ===== Pengaturan =====
  static const maksPercobaan = 5;
  static const tampilSisaDi = 2; // badge "Sisa percobaan" muncul saat sisa <= 2
  static const durasiKunci = Duration(minutes: 5);
  static const cooldownKirim = Duration(minutes: 1);
  static const halamanLanjut = '/reset-sandi';

  static const kAttempts = 'otp_sisa_percobaan';
  static const kLock = 'otp_kunci_sampai';
  static const kResend = 'otp_kirim_ulang_sampai';

  final _codeC = TextEditingController();
  final _focus = FocusNode();
  late final AnimationController _shake = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 400));

  SharedPreferences? _prefs;
  Timer? _ticker;

  int _attemptsLeft = maksPercobaan;
  int _lockUntil = 0;
  bool _locked = false;
  bool _done = false;
  bool _touched = false;
  bool _invalid = false;
  bool _loading = false;
  String _error = '';
  String _timerText = '';
  bool _resendEnabled = false;

  int get _now => DateTime.now().millisecondsSinceEpoch;

  @override
  void initState() {
    super.initState();
    _focus.addListener(() {
      // Error "kurang digit" baru muncul setelah user mengisi lalu meninggalkan kotak OTP
      if (!_focus.hasFocus && _codeC.text.isNotEmpty && !_done) {
        _touched = true;
        _afterInput();
      }
      if (mounted) setState(() {});
    });
    _init();
  }

  Future<void> _init() async {
    _prefs = await SharedPreferences.getInstance();
    _attemptsLeft = _prefs!.getInt(kAttempts) ?? maksPercobaan;
    _lockUntil = _prefs!.getInt(kLock) ?? 0;
    if (_lockUntil > 0) _locked = true;
    _tick();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
    if (!_locked) _focus.requestFocus();
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _shake.dispose();
    _codeC.dispose();
    _focus.dispose();
    super.dispose();
  }

  // ===== Timer: kunci 5 menit + cooldown kirim ulang =====
  void _tick() {
    if (!mounted) return;
    final now = _now;

    if (_lockUntil > 0 && !_done) {
      if (now >= _lockUntil) {
        _lockUntil = 0;
        _prefs?.remove(kLock);
        _attemptsLeft = maksPercobaan;
        _prefs?.setInt(kAttempts, _attemptsLeft);
        _locked = false;
      } else if (!_locked) {
        _locked = true;
      }
    }

    final remainResend = (_prefs?.getInt(kResend) ?? 0) - now;
    final remainLock = _lockUntil > 0 ? _lockUntil - now : 0;
    final remain = math.max(remainResend, remainLock);

    setState(() {
      _timerText = remain > 0 ? '(${mmss(remain)})' : '';
      _resendEnabled = !(remain > 0 || _locked || _done);
    });
  }

  void _startLock() {
    _lockUntil = _now + durasiKunci.inMilliseconds;
    _attemptsLeft = 0;
    _prefs?.setInt(kLock, _lockUntil);
    _prefs?.setInt(kAttempts, 0);
    _locked = true;
    _tick();
  }

  // ===== Input =====
  void _showError(String msg) => setState(() => _error = msg);

  void _clearError() => setState(() {
        _error = '';
        _invalid = false;
      });

  void _afterInput() {
    if (_codeC.text.length == 6) {
      _clearError();
    } else if (_touched) {
      _showError('Masukkan 6 digit kode OTP secara lengkap');
    }
  }

  // ===== Submit =====
  Future<void> _submit() async {
    if (_done || _loading) return;
    _touched = true;

    final c = _codeC.text;
    if (c.length < 6) {
      _showError('Masukkan 6 digit kode OTP secara lengkap');
      _focus.requestFocus();
      return;
    }

    setState(() => _loading = true);
    final ok = await AuthService.verifyOtp(c);
    if (!mounted) return;
    setState(() => _loading = false);

    if (ok) {
      setState(() {
        _done = true;
        _loading = true;
        _error = '';
        _invalid = false;
      });
      _prefs?.remove(kAttempts);
      _prefs?.remove(kLock);
      Session.kodeOtp = c;
      Session.otpTerverifikasi = true;
      _tick();
      await Future<void>.delayed(const Duration(milliseconds: 1000));
      if (!mounted) return;
      Navigator.pushReplacementNamed(context, halamanLanjut);
      return;
    }

    _codeC.clear();
    setState(() {
      _error = AuthService.lastError ?? 'Kode OTP tidak valid';
      _invalid = true;
    });
    _shake.forward(from: 0);
    _focus.requestFocus();
  }

  // ===== Kirim ulang (cooldown 1 menit) =====
  Future<void> _resend() async {
    if (!_resendEnabled) return;
    final email = Session.surelPemulihan;
    if (email == null || email.isEmpty) {
      _showError('Surel tidak ditemukan. Silakan ulangi langkah pemulihan.');
      return;
    }

    final ok = await AuthService.resendOtp(email);
    if (!mounted) return;

    if (!ok) {
      _showError(AuthService.lastError ?? 'Gagal mengirim ulang OTP');
      return;
    }

    _attemptsLeft -= 1;
    _prefs?.setInt(kAttempts, _attemptsLeft);
    _prefs?.setInt(kResend, _now + cooldownKirim.inMilliseconds);
    _codeC.clear();
    _touched = false;
    _clearError();
    _focus.requestFocus();
    showToast(
      context,
      'Kode OTP baru telah dikirim ke $email',
    );
    if (_attemptsLeft <= 0) _startLock();
    _tick();
  }

  // ===== UI =====
  Widget _otpRow() {
    final code = _codeC.text;
    final current = math.min(code.length, 5);

    final boxes = Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: List.generate(6, (i) {
        final filled = i < code.length;
        final active = _focus.hasFocus && !_done && i == current;
        final color = _invalid
            ? const Color(0xFFF3B7B9)
            : (active ? AppColors.navyDark : const Color(0xFFBDBBBE));
        return Container(
          width: 44,
          height: 52,
          margin: const EdgeInsets.symmetric(horizontal: 4),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: _invalid ? const Color(0xFFFFF1F1) : Colors.white,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: color, width: active ? 2 : 1.5),
          ),
          child: Text(
            filled ? code[i] : '',
            style: GoogleFonts.plusJakartaSans(
                fontSize: 22,
                fontWeight: FontWeight.w700,
                color: AppColors.textDark),
          ),
        );
      }),
    );

    // Satu TextField tak terlihat menampung 6 digit: paste, backspace, dan
    // autofill SMS (one-time-code) otomatis bekerja.
    final field = Positioned.fill(
      child: Opacity(
        opacity: 0,
        child: TextField(
          controller: _codeC,
          focusNode: _focus,
          enabled: !_done,
          keyboardType: TextInputType.number,
          autofillHints: const [AutofillHints.oneTimeCode],
          showCursor: false,
          enableInteractiveSelection: false,
          inputFormatters: [
            FilteringTextInputFormatter.digitsOnly,
            LengthLimitingTextInputFormatter(6),
          ],
          onChanged: (_) {
            if (_invalid) setState(() => _invalid = false);
            _afterInput();
            setState(() {});
          },
          onSubmitted: (_) => _submit(),
        ),
      ),
    );

    return AnimatedBuilder(
      animation: _shake,
      builder: (context, child) {
        final t = _shake.value;
        final dx = math.sin(t * math.pi * 6) * 8 * (1 - t);
        return Transform.translate(offset: Offset(dx, 0), child: child);
      },
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => _focus.requestFocus(),
        child: SizedBox(height: 52, child: Stack(children: [boxes, field])),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final showAttempt = _locked || _attemptsLeft <= tampilSisaDi;

    return StepScaffold(
      stepLabel: 'Langkah 2 dari 3:',
      stepBold: 'Verifikasi Kode OTP',
      card: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: IconButton(
              onPressed: () => Navigator.maybePop(context),
              icon: const Icon(Icons.chevron_left),
              tooltip: 'Kembali',
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
              alignment: Alignment.centerLeft,
            ),
          ),
          const SizedBox(height: 8),
          const CardHeading(
            title: 'Verifikasi Kode OTP',
            desc: 'Masukkan 6 digit kode yang telah dikirim ke\nemail Anda',
          ),
          const SizedBox(height: 20),
          if (_done)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.check, size: 16, color: AppColors.success),
                  const SizedBox(width: 6),
                  Text('Kode OTP berhasil diverifikasi',
                      style: GoogleFonts.roboto(
                          fontSize: 13, color: AppColors.success)),
                ],
              ),
            ),
          _otpRow(),
          const SizedBox(height: 14),

          // Badge sisa percobaan (ruang tetap agar layout tidak bergeser)
          Visibility(
            visible: showAttempt,
            maintainSize: true,
            maintainAnimation: true,
            maintainState: true,
            child: Center(
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: _locked
                      ? const Color(0xFFFDECEC)
                      : const Color(0xFFFFF4D6),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                      color: _locked
                          ? const Color(0xFFF5C6C8)
                          : const Color(0xFFF4D78A)),
                ),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(Icons.warning_amber_rounded,
                      size: 14,
                      color: _locked
                          ? const Color(0xFFC4161C)
                          : const Color(0xFF8A5A00)),
                  const SizedBox(width: 6),
                  Text(
                    _locked
                        ? 'Terkunci sementara'
                        : 'Sisa percobaan: $_attemptsLeft kali',
                    style: GoogleFonts.roboto(
                        fontSize: 12,
                        color: _locked
                            ? const Color(0xFFC4161C)
                            : const Color(0xFF8A5A00)),
                  ),
                ]),
              ),
            ),
          ),
          const SizedBox(height: 12),

          // Kirim ulang
          Wrap(
            alignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text('Tidak menerima kode? ',
                  style: GoogleFonts.roboto(
                      fontSize: 12, color: const Color(0xFF9A99A4))),
              GestureDetector(
                onTap: _resendEnabled ? _resend : null,
                child: Text(
                  'Kirim ulang',
                  style: GoogleFonts.roboto(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: _resendEnabled
                        ? const Color(0xFF22397A)
                        : const Color(0xFFBDBBBE),
                  ),
                ),
              ),
              if (_timerText.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(left: 6),
                  child: Text(_timerText,
                      style: GoogleFonts.roboto(
                          fontSize: 12, color: const Color(0xFF9A99A4))),
                ),
            ],
          ),
          const SizedBox(height: 18),

          PrimaryButton(
            text: 'Lanjutkan',
            loading: _loading,
            onPressed: _submit,
          ),

          if (_error.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.error_outline,
                      size: 15, color: Color(0xFFC4161C)),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(_error,
                        style: GoogleFonts.roboto(
                            fontSize: 12, color: const Color(0xFFC4161C))),
                  ),
                ],
              ),
            ),

          const SizedBox(height: 20),
          Center(
            child: Wrap(
              alignment: WrapAlignment.center,
              children: [
                Text('Memerlukan bantuan lebih lanjut? ',
                    style: GoogleFonts.roboto(
                        fontSize: 12, color: const Color(0xFF9A99A4))),
                GestureDetector(
                  // TODO: arahkan ke kontak admin sekolah
                  onTap: () {},
                  child: Text('Hubungi Admin Sekolah',
                      style: GoogleFonts.roboto(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: const Color(0xFF22397A))),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
