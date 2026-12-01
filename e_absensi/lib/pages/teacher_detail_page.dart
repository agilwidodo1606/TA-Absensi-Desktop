import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../services/teacher_service.dart';
import '../widgets/app_sidebar.dart';
import '../widgets/master_data_top_bar.dart';
import 'access_denied_page.dart';
import 'teacher_form_page.dart';

/// Halaman Detail Guru (Epic 3 - F3.2) -> GET /teachers/{id}
///
/// Mengikuti desain Figma Detail Guru dengan sidebar Gema (`AppSidebar`)
/// dan header `Data Guru > Detail Guru` (`16px` bold).
class TeacherDetailPage extends StatefulWidget {
  final TeacherItem teacher;
  final List<SubjectOptionItem> subjectOptions;
  final TeacherApiService apiService;
  final TeacherUserRole currentRole;
  final String currentUserName;
  final ValueChanged<String>? onSidebarNavigate;

  const TeacherDetailPage({
    super.key,
    required this.teacher,
    required this.subjectOptions,
    required this.apiService,
    this.currentRole = TeacherUserRole.admin,
    this.currentUserName = 'Budi Santoso, S.Kom',
    this.onSidebarNavigate,
  });

  @override
  State<TeacherDetailPage> createState() => _TeacherDetailPageState();
}

class _TeacherDetailPageState extends State<TeacherDetailPage> {
  static const Color _pageBg = Color(0xFFF5F6FA);
  static const Color _borderColor = Color(0xFFE5E7EB);
  static const Color _textDark = Color(0xFF1E1B2E);
  static const Color _textMuted = Color(0xFF6B7280);
  static const Color _primaryBlueBtn = Color(0xFF1D5CE5);

  late TeacherItem _teacher;
  bool _hasUpdated = false;

  @override
  void initState() {
    super.initState();
    _teacher = widget.teacher;
  }

  void _popBack() {
    if (Navigator.canPop(context)) {
      Navigator.pop(context, _hasUpdated ? _teacher : null);
    }
  }

  Future<void> _openEditPage() async {
    final updated = await Navigator.push<TeacherItem>(
      context,
      MaterialPageRoute(
        builder: (_) => TeacherFormPage(
          teacher: _teacher,
          apiService: widget.apiService,
          subjectOptions: widget.subjectOptions,
          currentRole: widget.currentRole,
          currentUserName: widget.currentUserName,
          onSidebarNavigate: widget.onSidebarNavigate,
        ),
      ),
    );

    if (updated != null && mounted) {
      setState(() {
        _teacher = updated;
        _hasUpdated = true;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Data guru "${updated.name}" berhasil diperbarui (TEACHER_UPDATED tercatat).',
            style: GoogleFonts.poppins(fontSize: 12.5),
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  void _handleSidebarTap(String menu) {
    if (menu == AppSidebar.menuDataGuru) {
      _popBack();
      return;
    }
    if (widget.onSidebarNavigate != null) {
      widget.onSidebarNavigate!(menu);
    } else if (menu == AppSidebar.menuDataSiswa) {
      Navigator.pushReplacementNamed(context, '/data-siswa');
    } else if (menu == AppSidebar.menuManajemenAkun) {
      Navigator.pushReplacementNamed(context, '/manajemen-akun');
    } else if (menu == AppSidebar.menuHakAkses) {
      Navigator.pushNamed(context, '/403');
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.currentRole.canAccessTeacherModule) {
      return AccessDeniedPage(
        customMessage:
            'Role "${widget.currentRole.badgeLabel}" tidak memiliki izin untuk mengakses Detail Data Guru (403 Forbidden).',
        onBackToDashboard: () {
          if (Navigator.canPop(context)) {
            Navigator.of(context).pop();
          } else {
            Navigator.pushReplacementNamed(context, '/beranda');
          }
        },
      );
    }

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          _popBack();
        }
      },
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isWide = constraints.maxWidth >= 960;

          return Scaffold(
            backgroundColor: _pageBg,
            drawer: isWide
                ? null
                : AppSidebarDrawer(
                    selectedMenu: AppSidebar.menuDataGuru,
                    onSelectMenu: _handleSidebarTap,
                  ),
            body: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (isWide)
                  SizedBox(
                    width: AppSidebar.sidebarWidth,
                    child: AppSidebar(
                      selectedMenu: AppSidebar.menuDataGuru,
                      onSelectMenu: _handleSidebarTap,
                    ),
                  ),
                Expanded(
                  child: Column(
                    children: [
                      MasterDataTopBar(
                        isWide: isWide,
                        breadcrumbs: const [
                          'Master Data',
                          'Data Guru',
                          'Detail Guru',
                        ],
                        clickableBreadcrumbs: {'Data Guru': _popBack},
                        roleBadgeLabel: widget.currentRole.badgeLabel,
                        userName: widget.currentUserName,
                        userSubtitle: widget.currentRole.displaySubtitle,
                      ),
                      Expanded(
                        child: SingleChildScrollView(
                          padding: EdgeInsets.symmetric(
                            horizontal: isWide ? 36 : 16,
                            vertical: 24,
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              // Link kembali ke Daftar Guru
                              InkWell(
                                borderRadius: BorderRadius.circular(6),
                                onTap: _popBack,
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 4,
                                    horizontal: 2,
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Icon(
                                        Icons.arrow_back_rounded,
                                        size: 16,
                                        color: _textMuted,
                                      ),
                                      const SizedBox(width: 6),
                                      Text(
                                        'Kembali ke Daftar Guru',
                                        style: GoogleFonts.poppins(
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w500,
                                          color: _textMuted,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              const SizedBox(height: 10),

                              // Header Nama Guru + Badge + Tombol Kembali & Edit
                              _buildPageHeader(isWide),
                              const SizedBox(height: 22),

                              // Konten 2 Kolom sesuai Figma Detail Guru
                              if (isWide)
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Expanded(
                                      flex: 7,
                                      child: _buildTeacherProfileCard(),
                                    ),
                                    const SizedBox(width: 20),
                                    Expanded(
                                      flex: 4,
                                      child: _buildTeacherPolicyCard(),
                                    ),
                                  ],
                                )
                              else
                                Column(
                                  children: [
                                    _buildTeacherProfileCard(),
                                    const SizedBox(height: 16),
                                    _buildTeacherPolicyCard(),
                                  ],
                                ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildPageHeader(bool isWide) {
    final titleBlock = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 12,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              _teacher.name,
              style: GoogleFonts.poppins(
                fontSize: 24,
                fontWeight: FontWeight.w700,
                color: _textDark,
              ),
            ),
            MasterDataStatusBadge(
              isActive: _teacher.isActive,
              activeLabel: 'Akun Aktif',
              inactiveLabel: 'Akun Nonaktif',
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          'Profil Data Guru yang terhubung dengan akun pengguna terdaftar.',
          style: GoogleFonts.poppins(fontSize: 13, color: _textMuted),
        ),
      ],
    );

    final actionButtons = Wrap(
      spacing: 10,
      runSpacing: 10,
      children: [
        OutlinedButton(
          onPressed: _popBack,
          style: OutlinedButton.styleFrom(
            foregroundColor: _textDark,
            backgroundColor: Colors.white,
            side: const BorderSide(color: Color(0xFFD1D5DB)),
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8),
            ),
          ),
          child: Text(
            'Kembali',
            style: GoogleFonts.poppins(
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        ElevatedButton.icon(
          onPressed: _openEditPage,
          icon: const Icon(Icons.edit_outlined, size: 16, color: Colors.white),
          label: Text(
            'Edit Data Guru',
            style: GoogleFonts.poppins(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: Colors.white,
            ),
          ),
          style: ElevatedButton.styleFrom(
            backgroundColor: _primaryBlueBtn,
            foregroundColor: Colors.white,
            elevation: 0,
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8),
            ),
          ),
        ),
      ],
    );

    if (isWide) {
      return Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: titleBlock),
          const SizedBox(width: 16),
          actionButtons,
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        titleBlock,
        const SizedBox(height: 14),
        actionButtons,
      ],
    );
  }

  Widget _buildTeacherProfileCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Informasi Profil Guru',
                style: GoogleFonts.poppins(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: _textDark,
                ),
              ),
              Text(
                '1 Akun = 1 Profil Guru',
                style: GoogleFonts.poppins(
                  fontSize: 11.5,
                  color: _textMuted,
                ),
              ),
            ],
          ),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 16),
            child: Divider(height: 1, color: Color(0xFFF1F5F9)),
          ),

          // Baris 1: Nama Lengkap (Dari Akun) & NIP
          _buildInfoRow(
            leftLabel: 'Nama Lengkap (Dari Akun)',
            leftValue: _teacher.name,
            leftBold: true,
            rightLabel: 'NIP',
            rightValue: _teacher.nip.trim().isEmpty ? '—' : _teacher.nip,
            rightBold: _teacher.nip.trim().isNotEmpty,
            rightTabular: true,
          ),
          const SizedBox(height: 22),

          // Baris 2: Email Akun Terdaftar & Role Akun
          _buildInfoRow(
            leftLabel: 'Email Akun Terdaftar',
            leftValue: _teacher.email,
            rightLabel: 'Role Akun',
            rightValue: _teacher.roleDisplay,
          ),
          const SizedBox(height: 22),

          // Baris 3: Mata Pelajaran yang Diampu
          Text(
            'Mata Pelajaran yang Diampu',
            style: GoogleFonts.poppins(fontSize: 12, color: _textMuted),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _teacher.subjects.map((subject) {
              return Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: const Color(0xFFEFF6FF),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  subject.codeAndName,
                  style: GoogleFonts.poppins(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: const Color(0xFF1D4ED8),
                  ),
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoRow({
    required String leftLabel,
    required String leftValue,
    bool leftBold = false,
    required String rightLabel,
    required String rightValue,
    bool rightBold = false,
    bool rightTabular = false,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                leftLabel,
                style: GoogleFonts.poppins(fontSize: 12, color: _textMuted),
              ),
              const SizedBox(height: 6),
              Text(
                leftValue,
                style: GoogleFonts.poppins(
                  fontSize: 13.5,
                  fontWeight: leftBold ? FontWeight.w600 : FontWeight.w500,
                  color: _textDark,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 24),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                rightLabel,
                style: GoogleFonts.poppins(fontSize: 12, color: _textMuted),
              ),
              const SizedBox(height: 6),
              Text(
                rightValue,
                style: GoogleFonts.poppins(
                  fontSize: 13.5,
                  fontWeight: rightBold ? FontWeight.w600 : FontWeight.w500,
                  color: _textDark,
                  fontFeatures: rightTabular
                      ? const [FontFeature.tabularFigures()]
                      : null,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildTeacherPolicyCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Kebijakan Profil Guru',
            style: GoogleFonts.poppins(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: _textDark,
            ),
          ),
          const SizedBox(height: 16),

          // Kotak Info Biru Muda sesuai Figma Detail Guru
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFFE6F4FE),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0xFFBAE6FD)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Padding(
                  padding: EdgeInsets.only(top: 2),
                  child: Icon(
                    Icons.info_outline_rounded,
                    size: 18,
                    color: Color(0xFF0369A1),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Profil Data Guru terikat 1-banding-1 dengan akun guru dan tidak memiliki aksi hapus terpisah. Penonaktifan dilakukan melalui status akun.',
                    style: GoogleFonts.poppins(
                      fontSize: 12.5,
                      color: const Color(0xFF0C4A6E),
                      height: 1.5,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
