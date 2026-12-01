import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';

/// The left-side branding panel displayed on the registration page.
///
/// Matches the design mockup with:
/// - Logo and app name positioned at the **upper-left**
/// - A large dark circle at **bottom-center** that overflows into the form area
/// - A smaller circle partially visible at the **lower-left**
/// - An organic curved edge on the right side of the panel
class BrandingPanel extends StatelessWidget {
  const BrandingPanel({super.key, this.isCompact = false});

  /// When true, renders a shorter version for mobile layouts.
  final bool isCompact;

  @override
  Widget build(BuildContext context) {
    return ClipPath(
      clipper: _BrandingCurveClipper(),
      child: Container(
        decoration: const BoxDecoration(gradient: AppColors.brandingGradient),
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            // ── Large circle (bottom-center, overflows right) ───────────
            Positioned(
              bottom: -40,
              right: -100,
              child: Container(
                width: 320,
                height: 320,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: const Color(0xFF252040),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.3),
                      blurRadius: 30,
                    ),
                  ],
                ),
              ),
            ),

            // ── Small circle (lower-left, partially cut off) ───────────
            Positioned(
              bottom: -60,
              left: -50,
              child: Container(
                width: 200,
                height: 200,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: const Color(0xFF2A1F45).withValues(alpha: 0.6),
                ),
              ),
            ),

            // ── Logo & App Name (upper-left) ────────────────────────────
            Positioned(
              top: isCompact ? 30 : 80,
              left: 40,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Logo container
                  Container(
                    width: 90,
                    height: 90,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.25),
                          blurRadius: 20,
                          offset: const Offset(0, 8),
                        ),
                      ],
                    ),
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        // Box / document icon base
                        Icon(
                          Icons.inventory_2_outlined,
                          size: 42,
                          color: AppColors.primaryDark.withValues(alpha: 0.8),
                        ),
                        // Graduation cap on top
                        Positioned(
                          top: 12,
                          child: Icon(
                            Icons.school_rounded,
                            size: 28,
                            color: AppColors.primaryDark,
                          ),
                        ),
                        // Small checkmark
                        Positioned(
                          bottom: 18,
                          right: 20,
                          child: Container(
                            width: 18,
                            height: 18,
                            decoration: BoxDecoration(
                              color: Colors.green.shade400,
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.check,
                              size: 12,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),
                  const Text('E- Absensi', style: AppTextStyles.brandName),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Custom clipper that creates a smooth curved edge on the right side
/// of the branding panel, giving it an organic shape instead of a
/// straight vertical border.
class _BrandingCurveClipper extends CustomClipper<Path> {
  @override
  Path getClip(Size size) {
    final path = Path();

    // Start at top-left
    path.lineTo(0, 0);

    // Straight line across the top – but stop ~85 % to start the curve
    path.lineTo(size.width * 0.75, 0);

    // Curve inward at top-right then back out toward bottom-right
    path.quadraticBezierTo(
      size.width * 1.05, // control x – pushes the curve outward
      size.height * 0.35, // control y
      size.width * 0.90, // end x
      size.height * 0.55, // end y
    );

    // Continue curving to the bottom-right
    path.quadraticBezierTo(
      size.width * 0.80, // control x
      size.height * 0.70, // control y
      size.width, // end x – reach full width
      size.height, // end y – bottom edge
    );

    // Bottom-left corner
    path.lineTo(0, size.height);
    path.close();

    return path;
  }

  @override
  bool shouldReclip(covariant CustomClipper<Path> oldClipper) => false;
}
