import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

import '../theme/app_colors.dart';

/// Kolom isian dengan label, ikon, toggle sandi, dan pesan error
/// (padanan `.form-group` + `.input-wrap` + `.error-msg` di HTML).
class AuthTextField extends StatelessWidget {
  final String? label;
  final String hint;
  final IconData icon;
  final TextEditingController controller;
  final FocusNode? focusNode;
  final bool obscure;
  final VoidCallback? onToggleObscure; // null = tidak ada tombol mata
  final String errorText;
  final bool invalid;
  final bool enabled;
  final TextInputType? keyboardType;
  final List<TextInputFormatter>? inputFormatters;
  final ValueChanged<String>? onChanged;
  final TextInputAction? textInputAction;
  final ValueChanged<String>? onSubmitted;
  final Iterable<String>? autofillHints;

  const AuthTextField({
    super.key,
    this.label,
    required this.hint,
    required this.icon,
    required this.controller,
    this.focusNode,
    this.obscure = false,
    this.onToggleObscure,
    this.errorText = '',
    this.invalid = false,
    this.enabled = true,
    this.keyboardType,
    this.inputFormatters,
    this.onChanged,
    this.textInputAction,
    this.onSubmitted,
    this.autofillHints,
  });

  @override
  Widget build(BuildContext context) {
    final isInvalid = invalid || errorText.isNotEmpty;
    OutlineInputBorder border(Color c, {double width = 1.2}) =>
        OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: BorderSide(color: c, width: width),
        );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (label != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              label!,
              style: GoogleFonts.poppins(
                fontSize: 14,
                fontWeight: FontWeight.w500,
                color: const Color(0xFF1E1B2E),
              ),
            ),
          ),
        TextField(
          controller: controller,
          focusNode: focusNode,
          enabled: enabled,
          obscureText: obscure,
          keyboardType: keyboardType,
          inputFormatters: inputFormatters,
          onChanged: onChanged,
          textInputAction: textInputAction,
          onSubmitted: onSubmitted,
          autofillHints: autofillHints,
          style: GoogleFonts.poppins(
            fontSize: 14,
            color: const Color(0xFF1E1B2E),
          ),
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: GoogleFonts.poppins(
              fontSize: 14,
              fontWeight: FontWeight.w400,
              color: const Color(0xFFB5B5BA),
            ),
            prefixIcon: Icon(
              icon,
              size: 20,
              color: const Color(0xFF33303E),
            ),
            suffixIcon: onToggleObscure == null
                ? null
                : IconButton(
                    onPressed: enabled ? onToggleObscure : null,
                    icon: Icon(
                      obscure
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                      size: 20,
                      color: const Color(0xFF33303E),
                    ),
                  ),
            filled: true,
            fillColor: Colors.white,
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            enabledBorder:
                border(isInvalid ? AppColors.error : const Color(0xFFD2D1D6)),
            disabledBorder:
                border(isInvalid ? AppColors.error : const Color(0xFFE2E2E6)),
            focusedBorder:
                border(isInvalid ? AppColors.error : AppColors.navy, width: 1.5),
          ),
        ),
        if (errorText.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 6, left: 3),
            child: Text(
              errorText,
              style: GoogleFonts.poppins(
                fontSize: 12,
                height: 1.3,
                color: AppColors.errorText,
              ),
            ),
          ),
      ],
    );
  }
}

/// Tombol utama navy/custom. [loading] menampilkan spinner menggantikan teks.
class PrimaryButton extends StatelessWidget {
  final String text;
  final VoidCallback? onPressed;
  final bool loading;
  final Widget? trailing;
  final Color? backgroundColor;
  final Color? foregroundColor;

  const PrimaryButton({
    super.key,
    required this.text,
    required this.onPressed,
    this.loading = false,
    this.trailing,
    this.backgroundColor,
    this.foregroundColor,
  });

  @override
  Widget build(BuildContext context) {
    final bg = backgroundColor ?? AppColors.navy;
    return SizedBox(
      width: double.infinity,
      height: 48,
      child: ElevatedButton(
        onPressed: loading ? null : onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: bg,
          disabledBackgroundColor: const Color(0xFFBDBBBE),
          foregroundColor: foregroundColor ?? Colors.white,
          disabledForegroundColor: Colors.white,
          elevation: 0,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        ),
        child: loading
            ? const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2.5,
                  color: Colors.white,
                ),
              )
            : Row(
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    text,
                    style: GoogleFonts.poppins(
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  if (trailing != null) ...[
                    const SizedBox(width: 8),
                    trailing!,
                  ],
                ],
              ),
      ),
    );
  }
}

/// Logo Google 4 warna berbasis CustomPainter
class GoogleLogo extends StatelessWidget {
  final double size;
  const GoogleLogo({super.key, this.size = 20});

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size(size, size),
      painter: _GoogleLogoPainter(),
    );
  }
}

class _GoogleLogoPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final double w = size.width;
    final double h = size.height;
    final center = Offset(w / 2, h / 2);
    final radius = w / 2;
    final strokeWidth = radius * 0.42;

    final rect =
        Rect.fromCircle(center: center, radius: radius - strokeWidth / 2);

    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.butt;

    // Blue arc (top-right & right): -45 deg to 45 deg
    paint.color = const Color(0xFF4285F4);
    canvas.drawArc(rect, -0.75, 1.55, false, paint);

    // Blue horizontal bar
    final barPaint = Paint()
      ..color = const Color(0xFF4285F4)
      ..style = PaintingStyle.fill;
    canvas.drawRect(
      Rect.fromLTWH(
        center.dx - 1,
        center.dy - strokeWidth / 2,
        radius + 1,
        strokeWidth,
      ),
      barPaint,
    );

    // Green arc (bottom): 45 deg to 135 deg
    paint.color = const Color(0xFF34A853);
    canvas.drawArc(rect, 0.8, 1.55, false, paint);

    // Yellow arc (bottom-left): 135 deg to 225 deg
    paint.color = const Color(0xFFFBBC05);
    canvas.drawArc(rect, 2.35, 1.25, false, paint);

    // Red arc (top-left): 225 deg to 315 deg
    paint.color = const Color(0xFFEA4335);
    canvas.drawArc(rect, 3.6, 1.95, false, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Tombol "Daftar dengan google" + pembatas "ATAU".
class SeparatorOr extends StatelessWidget {
  const SeparatorOr({super.key});

  @override
  Widget build(BuildContext context) {
    const line =
        Expanded(child: Divider(thickness: 1.2, color: Color(0xFFE8E8EC)));
    return Row(children: [
      line,
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14),
        child: Text(
          'ATAU',
          style: GoogleFonts.poppins(
            fontSize: 11,
            fontWeight: FontWeight.w500,
            color: const Color(0xFFB5B5BA),
            letterSpacing: 0.5,
          ),
        ),
      ),
      line,
    ]);
  }
}

class GoogleButton extends StatelessWidget {
  final VoidCallback? onPressed;
  final String text;

  const GoogleButton({
    super.key,
    this.onPressed,
    this.text = 'Masuk dengan Google',
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: 48,
      child: OutlinedButton(
        onPressed: onPressed ??
            () {
              Navigator.pushNamed(
                context,
                '/lengkapi-profil',
                arguments: {
                  'name': 'Muhammad Rizky',
                  'email': 'muhammad.rizky@gmail.com',
                },
              );
            },
        style: OutlinedButton.styleFrom(
          backgroundColor: Colors.white,
          side: const BorderSide(color: Color(0xFFD2D1D6), width: 1.2),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          elevation: 0,
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const GoogleLogo(size: 20),
            const SizedBox(width: 10),
            Text(
              text,
              style: GoogleFonts.poppins(
                fontSize: 14,
                fontWeight: FontWeight.w500,
                color: const Color(0xFF1E1B2E),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Bar kekuatan sandi (3 segmen) + label.
class StrengthMeter extends StatelessWidget {
  final int level; // 0..3
  const StrengthMeter({super.key, required this.level});

  static const _labels = ['', 'Lemah', 'Sedang', 'Kuat'];
  static const _colors = [
    Colors.transparent,
    AppColors.weak,
    AppColors.medium,
    AppColors.strong,
  ];

  @override
  Widget build(BuildContext context) {
    if (level == 0) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: List.generate(3, (i) {
              final active = i < level;
              return Expanded(
                child: Container(
                  height: 5,
                  margin: EdgeInsets.only(right: i < 2 ? 6 : 0),
                  decoration: BoxDecoration(
                    color: active ? _colors[level] : const Color(0xFFE3E3E7),
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
              );
            }),
          ),
          const SizedBox(height: 4),
          Text(
            _labels[level],
            style: GoogleFonts.poppins(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: _colors[level],
            ),
          ),
        ],
      ),
    );
  }
}

/// Daftar syarat kata sandi. [showFail] = item yang belum terpenuhi jadi merah.
class PasswordRuleList extends StatelessWidget {
  final List<bool> results; // len, case, num, sym
  final bool showFail;
  const PasswordRuleList(
      {super.key, required this.results, this.showFail = false});

  static const _texts = [
    'Minimal 8 karakter',
    'Mengandung huruf kapital dan huruf kecil',
    'Mengandung minimal 1 angka',
    'Mengandung minimal 1 simbol (contoh: @ # ! \$)',
  ];

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Column(
        children: List.generate(4, (i) {
          final ok = results[i];
          final color = ok
              ? AppColors.success
              : (showFail ? const Color(0xFFC4161C) : AppColors.muted);
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 2),
            child: Row(children: [
              Icon(
                ok ? Icons.check_circle_outline : Icons.circle_outlined,
                size: 15,
                color: color,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  _texts[i],
                  style: GoogleFonts.poppins(fontSize: 12, color: color),
                ),
              ),
            ]),
          );
        }),
      ),
    );
  }
}

void showToast(BuildContext context, String text, {bool success = false}) {
  final m = ScaffoldMessenger.of(context);
  m.hideCurrentSnackBar();
  m.showSnackBar(SnackBar(
    content: Text(text, style: GoogleFonts.poppins(fontSize: 13)),
    behavior: SnackBarBehavior.floating,
    backgroundColor: success ? AppColors.success : AppColors.navyDark,
    duration: const Duration(milliseconds: 3500),
  ));
}

String mmss(int ms) {
  final s = (ms / 1000).ceil().clamp(0, 1 << 30);
  final m = (s ~/ 60).toString().padLeft(2, '0');
  final r = (s % 60).toString().padLeft(2, '0');
  return '$m:$r';
}
