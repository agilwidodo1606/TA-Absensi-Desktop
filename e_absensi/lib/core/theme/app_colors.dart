import 'package:flutter/material.dart';

/// Defines the color palette for the E-Absensi application.
class AppColors {
  AppColors._();

  // ── Primary Brand Colors ──────────────────────────────────────────────────
  static const Color primaryDark = Color(0xFF1A1A2E);
  static const Color primaryPurple = Color(0xFF3D2C5E);
  static const Color accentPurple = Color(0xFF6C4AB6);

  // ── Branding Panel ────────────────────────────────────────────────────────
  static const Color brandingBgStart = Color(0xFF0F0F1A);
  static const Color brandingBgEnd = Color(0xFF2D1B4E);
  static const Color circleColor = Color(0xFF2A2040);
  static const Color circleLightColor = Color(0xFF3D3060);

  // ── Form Area ─────────────────────────────────────────────────────────────
  static const Color formBackground = Colors.white;
  static const Color inputBorder = Color(0xFFE0E0E0);
  static const Color inputBorderFocused = Color(0xFF6C4AB6);
  static const Color inputHintText = Color(0xFFBDBDBD);
  static const Color inputIcon = Color(0xFF757575);
  static const Color labelText = Color(0xFF212121);

  // ── Buttons ───────────────────────────────────────────────────────────────
  static const Color buttonPrimary = Color(0xFF9E9E9E);
  static const Color buttonPrimaryEnabled = Color(0xFF6C4AB6);
  static const Color buttonText = Colors.white;
  static const Color googleButtonBorder = Color(0xFFE0E0E0);
  static const Color googleButtonText = Color(0xFF212121);

  // ── Text ──────────────────────────────────────────────────────────────────
  static const Color titleText = Color(0xFF212121);
  static const Color subtitleText = Color(0xFF757575);
  static const Color linkText = Color(0xFF212121);
  static const Color linkTextBold = Color(0xFF212121);
  static const Color errorText = Color(0xFFD32F2F);

  // ── Divider ───────────────────────────────────────────────────────────────
  static const Color divider = Color(0xFFE0E0E0);
  static const Color dividerText = Color(0xFF9E9E9E);

  // ── Gradients ─────────────────────────────────────────────────────────────
  static const LinearGradient brandingGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [brandingBgStart, brandingBgEnd],
  );
}
