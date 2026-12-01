import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

import '../services/auth_service.dart';
import '../theme/app_colors.dart';
import '../widgets/common_widgets.dart';
import '../widgets/layout_widgets.dart';

/// Halaman Lengkapi Data / NISN (Setelah Login Google).
///
/// Layar transisi jika siswa memilih "Daftar dengan Google".
/// Nama dan email otomatis diambil dari akun Google sehingga
/// statusnya terkunci (read-only).
class CompleteProfilePage extends StatefulWidget {
  /// Nama lengkap dari akun Google (prefill, bisa diedit).
  final String googleName;

  /// Email dari akun Google (read-only).
  final String googleEmail;

  const CompleteProfilePage({
    super.key,
    required this.googleName,
    required this.googleEmail,
  });

  @override
  State<CompleteProfilePage> createState() => _CompleteProfilePageState();
}

class _CompleteProfilePageState extends State<CompleteProfilePage> {
  late final TextEditingController _namaC;
  late final TextEditingController _emailC;
  final _nisnC = TextEditingController();

  final _namaF = FocusNode();
  final _nisnF = FocusNode();

  bool _touchedNama = false;
  bool _touchedNisn = false;

  String _errNama = '';
  String _errNisn = '';

  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _namaC = TextEditingController(text: widget.googleName);
    _emailC = TextEditingController(text: widget.googleEmail);

    _namaF.addListener(() {
      if (!_namaF.hasFocus) {
        _touchedNama = true;
        _validateNama();
      }
    });
    _nisnF.addListener(() {
      if (!_nisnF.hasFocus) {
        _touchedNisn = true;
        _validateNisn();
      }
    });
  }

  @override
  void dispose() {
    _namaC.dispose();
    _emailC.dispose();
    _nisnC.dispose();
    _namaF.dispose();
    _nisnF.dispose();
    super.dispose();
  }

  // ====== Validasi Nama Lengkap ======

  String _namaMsg(String v) {
    final t = v.trim();
    if (t.isEmpty) return 'Nama lengkap wajib diisi';
    if (!RegExp(r'^[\p{L}\s]+$', unicode: true).hasMatch(t)) {
      return 'Nama hanya boleh berisi huruf dan spasi';
    }
    if (t.replaceAll(RegExp(r'\s'), '').length < 3) {
      return 'Nama lengkap minimal 3 karakter';
    }
    return '';
  }

  bool _validateNama() {
    final msg = _namaMsg(_namaC.text);
    setState(() => _errNama = msg);
    return msg.isEmpty;
  }

  // ====== Validasi NISN ======

  String _nisnMsg(String v) {
    if (v.isEmpty) return 'NISN wajib diisi untuk melengkapi data profil';
    if (!RegExp(r'^\d+$').hasMatch(v)) return 'NISN hanya boleh berisi angka';
    if (v.length != 10) return 'NISN harus tepat 10 digit angka';
    return '';
  }

  bool _validateNisn() {
    final msg = _nisnMsg(_nisnC.text);
    setState(() => _errNisn = msg);
    return msg.isEmpty;
  }

  // ====== Submit ======

  Future<void> _submit() async {
    if (_loading) return;

    _touchedNama = true;
    _touchedNisn = true;

    final okNama = _validateNama();
    final okNisn = _validateNisn();

    if (!okNama) {
      _namaF.requestFocus();
      return;
    }
    if (!okNisn) {
      _nisnF.requestFocus();
      return;
    }

    setState(() => _loading = true);

    final ok = await AuthService.completeGoogleProfile(
      name: _namaC.text.trim(),
      email: widget.googleEmail,
      nisn: _nisnC.text.trim(),
    );

    if (!mounted) return;
    setState(() => _loading = false);

    if (ok) {
      showToast(
        context,
        'Pendaftaran berhasil! Selamat datang di E-Absensi.',
        success: true,
      );
      await Future<void>.delayed(const Duration(milliseconds: 1000));
      if (!mounted) return;
      Navigator.pushReplacementNamed(context, '/login');
      return;
    }

    final err = AuthService.lastError ?? 'Pendaftaran gagal.';
    if (err.toLowerCase().contains('nisn')) {
      setState(() => _errNisn = err);
      _nisnF.requestFocus();
    } else {
      showToast(context, err, success: false);
    }
  }

  bool get _allFieldsFilled =>
      _namaC.text.trim().isNotEmpty && _nisnC.text.isNotEmpty;

  // ====== UI ======

  Widget _buildForm() {
    final heading = Column(
      children: [
        Text(
          'Lengkapi Data Anda',
          textAlign: TextAlign.center,
          style: GoogleFonts.poppins(
            fontSize: 24,
            fontWeight: FontWeight.w800,
            color: const Color(0xFF1E1B2E),
          ),
        ),
        const SizedBox(height: 4),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Text(
            'Lengkapi informasi berikut untuk menyelesaikan pendaftaran akun Anda',
            textAlign: TextAlign.center,
            maxLines: 2,
            style: GoogleFonts.poppins(
              fontSize: 14,
              fontWeight: FontWeight.w400,
              color: const Color(0xFFB5B5BA),
            ),
          ),
        ),
      ],
    );

    // Info box: data dari Google
    final googleInfoBox = Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFFF0EDFF),
        border: Border.all(color: const Color(0xFFD4CCFF)),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        children: [
          const Icon(Icons.info_outline, size: 18, color: Color(0xFF5B3FBF)),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Nama dan email diambil dari akun Google Anda.',
              style: GoogleFonts.poppins(
                fontSize: 12,
                color: const Color(0xFF5B3FBF),
              ),
            ),
          ),
        ],
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        heading,
        const SizedBox(height: 24),
        googleInfoBox,
        const SizedBox(height: 20),

        // ── Nama Lengkap ──
        AuthTextField(
          label: 'Nama lengkap',
          hint: 'Masukkan nama lengkap',
          icon: Icons.person_outline_rounded,
          controller: _namaC,
          focusNode: _namaF,
          invalid: _errNama.isNotEmpty,
          errorText: _errNama,
          textInputAction: TextInputAction.next,
          autofillHints: const [AutofillHints.name],
          onChanged: (_) {
            setState(() {});
            if (_touchedNama) _validateNama();
          },
          onSubmitted: (_) => _nisnF.requestFocus(),
        ),
        const SizedBox(height: 16),

        // ── Email (Read-only) ──
        _ReadOnlyEmailField(
          label: 'Email',
          email: widget.googleEmail,
        ),
        const SizedBox(height: 16),

        // ── NISN ──
        AuthTextField(
          label: 'NISN',
          hint: 'Masukkan nomor induk siswa nasional',
          icon: Icons.badge_outlined,
          controller: _nisnC,
          focusNode: _nisnF,
          invalid: _errNisn.isNotEmpty,
          errorText: _errNisn,
          keyboardType: TextInputType.number,
          textInputAction: TextInputAction.done,
          inputFormatters: [
            FilteringTextInputFormatter.digitsOnly,
            LengthLimitingTextInputFormatter(10),
          ],
          onChanged: (_) {
            setState(() {});
            if (_touchedNisn) _validateNisn();
          },
          onSubmitted: (_) => _submit(),
        ),
        const SizedBox(height: 28),

        // ── Tombol Selesaikan Pendaftaran ──
        PrimaryButton(
          text: 'Selesaikan Pendaftaran',
          loading: _loading,
          backgroundColor:
              _allFieldsFilled ? AppColors.navy : const Color(0xFFBDBBBE),
          onPressed: _submit,
        ),
        const SizedBox(height: 20),

        // ── Kembali ke login ──
        Center(
          child: TextButton.icon(
            onPressed: () {
              if (Navigator.canPop(context)) {
                Navigator.pop(context);
              } else {
                Navigator.pushReplacementNamed(context, '/login');
              }
            },
            icon: const Icon(Icons.arrow_back_rounded, size: 16),
            label: Text(
              'Kembali ke halaman masuk',
              style: GoogleFonts.poppins(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: const Color(0xFF1E1B2E),
              ),
            ),
            style: TextButton.styleFrom(
              foregroundColor: const Color(0xFF1E1B2E),
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            ),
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
                    alignment: const Alignment(0, -0.5),
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.symmetric(
                        vertical: 24,
                        horizontal: 24,
                      ),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 402),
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

/// Widget kolom email read-only dengan ikon gembok kecil.
class _ReadOnlyEmailField extends StatelessWidget {
  final String label;
  final String email;

  const _ReadOnlyEmailField({
    required this.label,
    required this.email,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Label + ikon gembok
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Row(
            children: [
              Text(
                label,
                style: GoogleFonts.poppins(
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  color: const Color(0xFF1E1B2E),
                ),
              ),
              const SizedBox(width: 6),
              const Icon(
                Icons.lock_rounded,
                size: 14,
                color: Color(0xFFB5B5BA),
              ),
            ],
          ),
        ),
        // Field read-only
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(
            color: const Color(0xFFF5F5F7),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: const Color(0xFFE2E2E6), width: 1.2),
          ),
          child: Row(
            children: [
              const Icon(
                Icons.mail_outline_rounded,
                size: 20,
                color: Color(0xFFB5B5BA),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  email,
                  style: GoogleFonts.poppins(
                    fontSize: 14,
                    color: const Color(0xFF8A8A90),
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const Icon(
                Icons.lock_outline_rounded,
                size: 16,
                color: Color(0xFFB5B5BA),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
