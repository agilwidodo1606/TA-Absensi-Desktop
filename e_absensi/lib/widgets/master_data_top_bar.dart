import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'app_sidebar.dart';

/// Top bar reusable untuk modul Master Data E-Absensi (Data Guru, Kelas, Mapel, dll.)
///
/// Mengikuti konsistensi header terbaru:
/// - Font breadcrumb/judul header `16px` bold
/// - Pill badge role di kanan atas
/// - Avatar & profil pengguna di pojok kanan atas
class MasterDataTopBar extends StatelessWidget {
  final bool isWide;
  final List<String> breadcrumbs;
  final Map<String, VoidCallback>? clickableBreadcrumbs;
  final String roleBadgeLabel;
  final String userName;
  final String userSubtitle;

  const MasterDataTopBar({
    super.key,
    required this.isWide,
    required this.breadcrumbs,
    this.clickableBreadcrumbs,
    required this.roleBadgeLabel,
    required this.userName,
    required this.userSubtitle,
  });

  static const Color _borderColor = Color(0xFFE5E7EB);
  static const Color _textDark = Color(0xFF1E1B2E);
  static const Color _textMuted = Color(0xFF6B7280);
  static const Color _textSubtle = Color(0xFF9CA3AF);

  @override
  Widget build(BuildContext context) {
    final initials = userName
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .take(2)
        .map((p) => p[0].toUpperCase())
        .join();

    return Container(
      height: 64,
      padding: EdgeInsets.symmetric(horizontal: isWide ? 32 : 12),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(bottom: BorderSide(color: _borderColor)),
      ),
      child: Row(
        children: [
          if (EmbeddedSidebarScope.shouldShowMenuButton(context, isWide))
            Builder(
              builder: (ctx) => IconButton(
                icon: const Icon(Icons.menu_rounded, color: _textDark),
                onPressed: () => EmbeddedSidebarScope.openDrawer(ctx),
              ),
            ),
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (int i = 0; i < breadcrumbs.length; i++) ...[
                    if (i > 0)
                      const Padding(
                        padding: EdgeInsets.symmetric(horizontal: 8),
                        child: Icon(
                          Icons.chevron_right_rounded,
                          size: 18,
                          color: _textSubtle,
                        ),
                      ),
                    _buildBreadcrumbItem(
                      label: breadcrumbs[i],
                      isLast: i == breadcrumbs.length - 1,
                      onTap: i == breadcrumbs.length - 1
                          ? null
                          : clickableBreadcrumbs?[breadcrumbs[i]],
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(width: 12),

          // Badge Role Pill
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: const Color(0xFFEFF6FF),
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: const Color(0xFFDBEAFE)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.verified_user_outlined,
                  size: 14,
                  color: Color(0xFF2563EB),
                ),
                const SizedBox(width: 5),
                Text(
                  roleBadgeLabel,
                  style: GoogleFonts.poppins(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: const Color(0xFF1D4ED8),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 14),

          // Avatar & Profil User
          Container(
            width: 34,
            height: 34,
            decoration: const BoxDecoration(
              color: Color(0xFF1D5CE5),
              shape: BoxShape.circle,
            ),
            alignment: Alignment.center,
            child: Text(
              initials.isEmpty ? 'BS' : initials,
              style: GoogleFonts.poppins(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: Colors.white,
              ),
            ),
          ),
          if (isWide) ...[
            const SizedBox(width: 10),
            Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  userName,
                  style: GoogleFonts.poppins(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: _textDark,
                    height: 1.2,
                  ),
                ),
                Text(
                  userSubtitle,
                  style: GoogleFonts.poppins(
                    fontSize: 11,
                    color: _textMuted,
                    height: 1.2,
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildBreadcrumbItem({
    required String label,
    required bool isLast,
    VoidCallback? onTap,
  }) {
    final text = Text(
      label,
      style: GoogleFonts.poppins(
        fontSize: 16,
        fontWeight: isLast ? FontWeight.w700 : FontWeight.w500,
        color: isLast ? _textDark : _textMuted,
      ),
    );

    if (onTap == null) return text;
    return InkWell(
      borderRadius: BorderRadius.circular(4),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 2),
        child: text,
      ),
    );
  }
}

/// Badge status akun (Aktif / Nonaktif) reusable untuk modul Master Data.
class MasterDataStatusBadge extends StatelessWidget {
  final bool isActive;
  final String? activeLabel;
  final String? inactiveLabel;

  const MasterDataStatusBadge({
    super.key,
    required this.isActive,
    this.activeLabel,
    this.inactiveLabel,
  });

  @override
  Widget build(BuildContext context) {
    final bg = isActive ? const Color(0xFFDCFCE7) : const Color(0xFFF1F5F9);
    final fg = isActive ? const Color(0xFF15803D) : const Color(0xFF475569);
    final text = isActive
        ? (activeLabel ?? 'Aktif')
        : (inactiveLabel ?? 'Nonaktif');

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(
              color: fg,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              text,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.poppins(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: fg,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
