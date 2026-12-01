import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';

/// A reusable text field styled to match the E-Absensi design system.
///
/// Provides a label above the field, a prefix icon, an optional suffix icon
/// (e.g. password visibility toggle), and built-in validation support.
class CustomTextField extends StatelessWidget {
  const CustomTextField({
    super.key,
    required this.label,
    required this.hint,
    required this.prefixIcon,
    this.controller,
    this.obscureText = false,
    this.suffixIcon,
    this.keyboardType,
    this.inputFormatters,
    this.validator,
    this.textInputAction = TextInputAction.next,
  });

  /// Label displayed above the input field.
  final String label;

  /// Placeholder text inside the input field.
  final String hint;

  /// Icon shown at the leading edge of the field.
  final IconData prefixIcon;

  /// Optional [TextEditingController].
  final TextEditingController? controller;

  /// Whether the text should be obscured (for passwords).
  final bool obscureText;

  /// Optional widget shown at the trailing edge (e.g. visibility toggle).
  final Widget? suffixIcon;

  /// The type of keyboard to display.
  final TextInputType? keyboardType;

  /// Optional input formatters to restrict input.
  final List<TextInputFormatter>? inputFormatters;

  /// Validation callback used by [Form].
  final String? Function(String?)? validator;

  /// The action button on the keyboard.
  final TextInputAction textInputAction;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: AppTextStyles.inputLabel),
        const SizedBox(height: 8),
        TextFormField(
          controller: controller,
          obscureText: obscureText,
          keyboardType: keyboardType,
          inputFormatters: inputFormatters,
          textInputAction: textInputAction,
          style: AppTextStyles.inputText,
          validator: validator,
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: AppTextStyles.inputHint,
            prefixIcon: Icon(prefixIcon, color: AppColors.inputIcon, size: 20),
            suffixIcon: suffixIcon,
            errorStyle: AppTextStyles.inputError,
          ),
        ),
      ],
    );
  }
}
