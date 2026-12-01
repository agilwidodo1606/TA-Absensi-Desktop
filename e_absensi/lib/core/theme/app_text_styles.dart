import 'package:flutter/material.dart';

import 'app_colors.dart';

/// Defines the text styles for the E-Absensi application.
class AppTextStyles {
  AppTextStyles._();

  // ── Branding ──────────────────────────────────────────────────────────────
  static const TextStyle brandName = TextStyle(
    fontSize: 22,
    fontWeight: FontWeight.w600,
    color: Colors.white,
    letterSpacing: 0.5,
  );

  // ── Form Title ────────────────────────────────────────────────────────────
  static const TextStyle formTitle = TextStyle(
    fontSize: 26,
    fontWeight: FontWeight.bold,
    color: AppColors.titleText,
  );

  static const TextStyle formSubtitle = TextStyle(
    fontSize: 14,
    fontWeight: FontWeight.w400,
    color: AppColors.subtitleText,
  );

  // ── Input Fields ──────────────────────────────────────────────────────────
  static const TextStyle inputLabel = TextStyle(
    fontSize: 14,
    fontWeight: FontWeight.w600,
    color: AppColors.labelText,
  );

  static const TextStyle inputText = TextStyle(
    fontSize: 14,
    fontWeight: FontWeight.w400,
    color: AppColors.titleText,
  );

  static const TextStyle inputHint = TextStyle(
    fontSize: 14,
    fontWeight: FontWeight.w400,
    color: AppColors.inputHintText,
  );

  static const TextStyle inputError = TextStyle(
    fontSize: 12,
    fontWeight: FontWeight.w400,
    color: AppColors.errorText,
  );

  // ── Buttons ───────────────────────────────────────────────────────────────
  static const TextStyle buttonPrimary = TextStyle(
    fontSize: 16,
    fontWeight: FontWeight.w600,
    color: AppColors.buttonText,
  );

  static const TextStyle googleButton = TextStyle(
    fontSize: 15,
    fontWeight: FontWeight.w500,
    color: AppColors.googleButtonText,
  );

  // ── Links & Dividers ──────────────────────────────────────────────────────
  static const TextStyle linkNormal = TextStyle(
    fontSize: 13,
    fontWeight: FontWeight.w400,
    color: AppColors.subtitleText,
  );

  static const TextStyle linkBold = TextStyle(
    fontSize: 13,
    fontWeight: FontWeight.bold,
    color: AppColors.linkTextBold,
  );

  static const TextStyle dividerText = TextStyle(
    fontSize: 13,
    fontWeight: FontWeight.w400,
    color: AppColors.dividerText,
  );
}
