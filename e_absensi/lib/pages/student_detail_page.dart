import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../services/student_service.dart';
import '../widgets/app_sidebar.dart';
import '../widgets/master_data_top_bar.dart';
import 'student_form_page.dart';

/// Halaman Detail Siswa (Epic 3 - F3.1) -> GET /students/{id}
///
/// Mengikuti desain Figma Detail Siswa:
/// - Sidebar reusable gaya Gema (menu `Data Siswa` aktif)
/// - Breadcrumb `Master Data > Data Siswa > Detail Siswa`
/// - Header nama siswa + badge status, tombol `Kembali` & `Edit Data Siswa` (sembunyi untuk read-only)
/// - Kartu kiri: Identitas Akademik Siswa
/// - Kartu kanan: Aturan Pengelolaan Status (info gembok) + Riwayat Penempatan
/// - Banner catatan info KS-44 otomatis apabila siswa berstatus "Tanpa Kelas"
class StudentDetailPage extends StatefulWidget {
  final StudentItem student;
  final List<ClassOptionItem> classOptions;
  final StudentApiService apiService;
  final StudentUserRole currentRole;
  final String currentUserName;
  final ValueChanged<String>? onSidebarNavigate;

  const StudentDetailPage({
    super.key,
    required this.student,
    required this.classOptions,
    required this.apiService,
    this.currentRole = StudentUserRole.admin,
    this.currentUserName = 'Budi Santoso, S.Kom',
    this.onSidebarNavigate,
  });

  @override
  State<StudentDetailPage> createState() => _StudentDetailPageState();
}

class _StudentDetailPageState extends State<StudentDetailPage> {
  static const Color _pageBg = Color(0xFFF5F6FA);
  static const Color _borderColor = Color(0xFFE5E7EB);
  static const Color _textDark = Color(0xFF1E1B2E);
  static const Color _textMuted = Color(0xFF6B7280);
  static const Color _primaryBlueBtn = Color(0xFF1D5CE5);
  static const Color _secondaryGreyBtn = Color(0xFFB4B8C0);

  late StudentItem _student;
  bool _hasUpdated = false;

  bool get _canEdit => widget.currentRole.canEditStudent;

  @override
  void initState() {
    super.initState();
    _student = widget.student;
  }

  void _popBack() {
    if (Navigator.canPop(context)) {
      Navigator.pop(context, _hasUpdated ? _student : null);
    }
  }

  Future<void> _openEditPage() async {
    if (!_canEdit) return;
    final updated = await Navigator.push<StudentItem>(
      context,
      MaterialPageRoute(
        builder: (_) => StudentFormPage(
          student: _student,
          classOptions: widget.classOptions,
          apiService: widget.apiService,
          currentRole: widget.currentRole,
          currentUserName: widget.currentUserName,
          onSidebarNavigate: widget.onSidebarNavigate,
        ),
      ),
    );

    if (updated != null && mounted) {
      setState(() {
        _student = updated;
        _hasUpdated = true;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Data siswa "${updated.name}" berhasil diperbarui (STUDENT_UPDATED tercatat).',
            style: GoogleFonts.poppins(fontSize: 12.5),
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  void _handleSidebarTap(String menu) {
    if (menu == AppSidebar.menuDataSiswa) {
      _popBack();
      return;
    }
    if (widget.onSidebarNavigate != null) {
      widget.onSidebarNavigate!(menu);
    } else if (menu == AppSidebar.menuManajemenAkun) {
      Navigator.pushReplacementNamed(context, '/manajemen-akun');
    } else if (menu == AppSidebar.menuHakAkses) {
      Navigator.pushNamed(context, '/403');
    }
  }

  @override
  Widget build(BuildContext context) {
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
                    selectedMenu: AppSidebar.menuDataSiswa,
                    onSelectMenu: _handleSidebarTap,
                  ),
            body: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (isWide)
                  SizedBox(
                    width: AppSidebar.sidebarWidth,
                    child: AppSidebar(
                      selectedMenu: AppSidebar.menuDataSiswa,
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
                          'Data Siswa',
                          'Detail Siswa',
                        ],
                        clickableBreadcrumbs: {'Data Siswa': _popBack},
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
                              // Link kembali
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
                                        'Kembali ke Daftar Siswa',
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

                              // Header Nama + Badge + Tombol Kembali & Edit
                              _buildPageHeader(isWide),
                              const SizedBox(height: 20),

                              // PRD Edge Case E1 (KS-44): catatan info jika siswa Tanpa Kelas
                              if (_student.isUnassigned) ...[
                                _buildUnassignedInfoBanner(),
                                const SizedBox(height: 20),
                              ],

                              // Konten 2 Kolom sesuai Figma
                              if (isWide)
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Expanded(
                                      flex: 7,
                                      child: _buildAcademicIdentityCard(),
                                    ),
                                    const SizedBox(width: 20),
                                    Expanded(
                                      flex: 4,
                                      child: _buildStatusRuleAndHistoryCard(),
                                    ),
                                  ],
                                )
                              else
                                Column(
                                  children: [
                                    _buildAcademicIdentityCard(),
                                    const SizedBox(height: 16),
                                    _buildStatusRuleAndHistoryCard(),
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
              _student.name,
              style: GoogleFonts.poppins(
                fontSize: 24,
                fontWeight: FontWeight.w700,
                color: _textDark,
              ),
            ),
            StudentStatusBadge(isActive: _student.isActive),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          'Informasi lengkap identitas siswa dan penempatan kelas pada sistem E-Absensi.',
          style: GoogleFonts.poppins(fontSize: 13, color: _textMuted),
        ),
      ],
    );

    final actionButtons = Wrap(
      spacing: 10,
      runSpacing: 10,
      children: [
        ElevatedButton(
          onPressed: _popBack,
          style: ElevatedButton.styleFrom(
            backgroundColor: _secondaryGreyBtn,
            foregroundColor: _textDark,
            elevation: 0,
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
        if (_canEdit)
          ElevatedButton.icon(
            onPressed: _openEditPage,
            icon: const Icon(Icons.edit_outlined, size: 16, color: Colors.white),
            label: Text(
              'Edit Data Siswa',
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

  Widget _buildUnassignedInfoBanner() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: const Color(0xFFFFFBEB),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFFDE68A)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.info_outline_rounded,
            size: 20,
            color: Color(0xFFD97706),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Catatan Siswa Tanpa Kelas (KS-44)',
                  style: GoogleFonts.poppins(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: const Color(0xFF92400E),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Siswa ini belum ditempatkan pada kelas mana pun. Akun akan dinonaktifkan otomatis oleh sistem apabila tetap tanpa kelas selama 1 bulan.',
                  style: GoogleFonts.poppins(
                    fontSize: 12.5,
                    color: const Color(0xFF92400E),
                    height: 1.45,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAcademicIdentityCard() {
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
          Wrap(
            spacing: 12,
            runSpacing: 6,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                'Identitas Akademik Siswa',
                style: GoogleFonts.poppins(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: _textDark,
                ),
              ),
              Text(
                'Terakhir diperbarui: ${_student.lastUpdatedDisplay ?? '-'}',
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

          // Baris 1: Nama Lengkap & NISN
          _buildInfoRow(
            leftLabel: 'Nama Lengkap Siswa',
            leftChild: Text(
              _student.name,
              style: GoogleFonts.poppins(
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
                color: _textDark,
              ),
            ),
            rightLabel: 'NISN (10 Digit)',
            rightChild: Text(
              _student.nisn,
              style: GoogleFonts.poppins(
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
                color: _textDark,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
          const SizedBox(height: 22),

          // Baris 2: Kelas Saat Ini & Wali Kelas
          _buildInfoRow(
            leftLabel: 'Kelas Saat Ini',
            leftChild: _student.isUnassigned
                ? const StudentUnassignedClassBadge()
                : Text(
                    _student.className!,
                    style: GoogleFonts.poppins(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w500,
                      color: _textDark,
                    ),
                  ),
            rightLabel: 'Wali Kelas',
            rightChild: Text(
              _student.waliKelasName ?? 'Belum Ditentukan',
              style: GoogleFonts.poppins(
                fontSize: 13.5,
                fontWeight: FontWeight.w500,
                color: _student.waliKelasName == null ? _textMuted : _textDark,
              ),
            ),
          ),
          const SizedBox(height: 22),

          // Baris 3: Status Siswa (Read-Only) & Tahun Ajaran Terdaftar
          _buildInfoRow(
            leftLabel: 'Status Siswa (Read-Only)',
            leftChild: StudentStatusBadge(isActive: _student.isActive),
            rightLabel: 'Tahun Ajaran Terdaftar',
            rightChild: Text(
              _student.academicYearLabel,
              style: GoogleFonts.poppins(
                fontSize: 13.5,
                fontWeight: FontWeight.w500,
                color: _textDark,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoRow({
    required String leftLabel,
    required Widget leftChild,
    required String rightLabel,
    required Widget rightChild,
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
              leftChild,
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
              rightChild,
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildStatusRuleAndHistoryCard() {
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
            'Aturan Pengelolaan Status',
            style: GoogleFonts.poppins(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: _textDark,
            ),
          ),
          const SizedBox(height: 16),

          // Kotak Info Biru Muda dengan Ikon Gembok sesuai Figma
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
                    Icons.lock_outline_rounded,
                    size: 18,
                    color: Color(0xFF1E293B),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Status aktif/nonaktif siswa dikelola melalui manajemen akun pengguna dan tidak dapat diubah langsung dari modul Master Data Siswa.',
                    style: GoogleFonts.poppins(
                      fontSize: 12.5,
                      color: const Color(0xFF1E293B),
                      height: 1.5,
                    ),
                  ),
                ),
              ],
            ),
          ),

          const Padding(
            padding: EdgeInsets.symmetric(vertical: 18),
            child: Divider(height: 1, color: Color(0xFFF1F5F9)),
          ),

          Text(
            'Riwayat Penempatan',
            style: GoogleFonts.poppins(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: _textDark,
            ),
          ),
          const SizedBox(height: 12),

          if (_student.placementHistory.isEmpty)
            Text(
              'Belum ada riwayat penempatan kelas.',
              style: GoogleFonts.poppins(
                fontSize: 12.5,
                color: _textMuted,
                fontStyle: FontStyle.italic,
              ),
            )
          else
            Column(
              children: _student.placementHistory.map((item) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        item.periodLabel,
                        style: GoogleFonts.poppins(
                          fontSize: 12.5,
                          color: _textMuted,
                        ),
                      ),
                      Text(
                        item.className,
                        style: GoogleFonts.poppins(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: _textDark,
                        ),
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
        ],
      ),
    );
  }
}
