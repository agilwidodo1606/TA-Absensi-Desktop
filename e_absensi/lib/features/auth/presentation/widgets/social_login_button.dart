import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';

/// A button for third-party social login (e.g. Google).
class SocialLoginButton extends StatelessWidget {
  const SocialLoginButton({
    super.key,
    required this.label,
    required this.icon,
    required this.onPressed,
  });

  /// The button label (e.g. "Daftar dengan google").
  final String label;

  /// The icon/widget shown before the label (e.g. Google "G" logo).
  final Widget icon;

  /// Callback invoked when the button is pressed.
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: 50,
      child: OutlinedButton.icon(
        onPressed: onPressed,
        icon: icon,
        label: Text(label, style: AppTextStyles.googleButton),
        style: OutlinedButton.styleFrom(
          side: const BorderSide(color: AppColors.googleButtonBorder),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
      ),
    );
  }
}
