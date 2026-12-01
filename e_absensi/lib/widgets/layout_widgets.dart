import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../theme/app_colors.dart';

/// Skala dari desain asli 1024 x 746 / 1134 x 806.
double designScale(Size s) =>
    math.min(s.width / 1134, s.height / 806).clamp(0.65, 1.4).toDouble();

const double kWideBreakpoint = 850;

/// Panel kiri gelap dengan logo (login & registrasi).
class BrandPanel extends StatelessWidget {
  final bool wide;
  final double u;
  const BrandPanel({super.key, required this.wide, required this.u});

  Widget _logo(double size) => Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(size * 0.22),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.16),
              blurRadius: size * 0.16,
              offset: Offset(0, size * 0.08),
            ),
          ],
        ),
        child: Padding(
          padding: EdgeInsets.all(size * 0.16),
          child: Image.asset(
            'assets/images/logo_emblem_transparent.png',
            fit: BoxFit.contain,
          ),
        ),
      );

  Widget _circle(
    double left,
    double? top,
    double? bottom,
    double size,
    Gradient g, {
    bool shadow = false,
  }) {
    return Positioned(
      left: left,
      top: top,
      bottom: bottom,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: g,
          boxShadow: shadow
              ? [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.35),
                    offset: Offset(8 * u, 20 * u),
                    blurRadius: 36 * u,
                  ),
                ]
              : null,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final title = Text(
      'E- Absensi',
      style: GoogleFonts.poppins(
        fontSize: wide ? 26 * u : 24,
        fontWeight: FontWeight.w600,
        color: Colors.white,
        letterSpacing: 0.5,
      ),
    );

    if (!wide) {
      return SizedBox(
        height: 290,
        width: double.infinity,
        child: ClipRect(
          child: Stack(
            children: [
              const Positioned(
                left: -60,
                top: -390,
                right: -60,
                height: 660,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Color(0xFF272332),
                  ),
                ),
              ),
              Positioned(
                right: -30,
                bottom: -20,
                child: Container(
                  width: 140,
                  height: 140,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: const RadialGradient(
                      center: Alignment(-0.35, -0.45),
                      radius: 1.0,
                      colors: [
                        Color(0xFF382F5E),
                        Color(0xFF2C2449),
                        Color(0xFF1C172E),
                      ],
                      stops: [0, 0.55, 1],
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.3),
                        offset: const Offset(4, 10),
                        blurRadius: 18,
                      ),
                    ],
                  ),
                ),
              ),
              Positioned.fill(
                child: Align(
                  alignment: Alignment.topCenter,
                  child: Padding(
                    padding: const EdgeInsets.only(top: 36),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _logo(110),
                        const SizedBox(height: 12),
                        title,
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return SizedBox.expand(
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          // Lingkaran latar belakang besar gelap
          Positioned(
            left: -195 * u,
            top: -168 * u,
            child: Container(
              width: 720 * u,
              height: 720 * u,
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                color: Color(0xFF272332),
              ),
            ),
          ),
          // Bola 3D pojok kiri bawah (selalu menempel ke tepi bawah)
          _circle(
            -90 * u,
            null,
            -60 * u,
            320 * u,
            const RadialGradient(
              center: Alignment(-0.4, -0.4),
              radius: 1.0,
              colors: [
                Color(0xFF382F5E),
                Color(0xFF2C2449),
                Color(0xFF1C172E),
              ],
              stops: [0, 0.55, 1],
            ),
            shadow: true,
          ),
          // Bola 3D kanan tengah (menembus batas lingkaran gelap ke area putih)
          _circle(
            308 * u,
            388 * u,
            null,
            232 * u,
            const RadialGradient(
              center: Alignment(-0.35, -0.45),
              radius: 1.0,
              colors: [
                Color(0xFF382F5E),
                Color(0xFF2C2449),
                Color(0xFF1C172E),
              ],
              stops: [0, 0.55, 1],
            ),
            shadow: true,
          ),
          // Logo kartu putih + teks E- Absensi
          Positioned(
            top: 96 * u,
            left: 205 * u - 100 * u,
            width: 200 * u,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                _logo(136 * u),
                SizedBox(height: 18 * u),
                title,
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Kerangka halaman langkah 1-3 (lupa sandi, OTP, reset, berhasil):
/// topbar gradasi + teks langkah + kartu.
class StepScaffold extends StatelessWidget {
  final String stepLabel;
  final String stepBold;
  final Widget card;
  final Widget? footer;

  const StepScaffold({
    super.key,
    required this.stepLabel,
    required this.stepBold,
    required this.card,
    this.footer,
  });

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.of(context).padding.top;
    return Scaffold(
      backgroundColor: AppColors.pageBg,
      body: Column(children: [
        Container(
          width: double.infinity,
          padding: EdgeInsets.fromLTRB(20, top + 10, 20, 12),
          decoration: BoxDecoration(
            gradient: const LinearGradient(colors: [
              AppColors.navyDark,
              AppColors.navyMid,
              AppColors.navyDark,
            ]),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF231F38).withValues(alpha: 0.28),
                blurRadius: 20,
                offset: const Offset(0, 12),
              ),
            ],
          ),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('E- Absensi',
                style: GoogleFonts.poppins(
                    fontSize: 24,
                    fontWeight: FontWeight.w700,
                    color: Colors.white)),
            Text('Absensi Mudah, Belajar Nyaman',
                style: GoogleFonts.poppins(fontSize: 13, color: Colors.white)),
          ]),
        ),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 36, 20, 24),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(left: 12, bottom: 12),
                        child: Text.rich(TextSpan(
                          style: GoogleFonts.poppins(
                              fontSize: 12, color: const Color(0xFF7B7A85)),
                          children: [
                            TextSpan(text: '$stepLabel '),
                            TextSpan(
                              text: stepBold,
                              style: const TextStyle(
                                  fontWeight: FontWeight.w500,
                                  color: AppColors.textDark),
                            ),
                          ],
                        )),
                      ),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.fromLTRB(16, 14, 16, 30),
                        decoration: BoxDecoration(
                          color: AppColors.cardBg,
                          borderRadius: BorderRadius.circular(18),
                          border:
                              Border.all(color: AppColors.cardBorder, width: 3),
                        ),
                        child: card,
                      ),
                      if (footer != null) footer!,
                    ]),
              ),
            ),
          ),
        ),
      ]),
    );
  }
}

/// Teks judul + deskripsi di dalam kartu.
class CardHeading extends StatelessWidget {
  final String title;
  final String desc;
  const CardHeading({super.key, required this.title, required this.desc});

  @override
  Widget build(BuildContext context) {
    return Column(children: [
      Text(title,
          textAlign: TextAlign.center,
          style: GoogleFonts.poppins(
              fontSize: 20,
              fontWeight: FontWeight.w700,
              color: AppColors.textDark)),
      const SizedBox(height: 4),
      Text(desc,
          textAlign: TextAlign.center,
          style: GoogleFonts.poppins(
              fontSize: 12, height: 1.5, color: const Color(0xFF7A7A85))),
    ]);
  }
}
