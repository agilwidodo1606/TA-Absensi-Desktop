import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../services/class_service.dart';
import '../widgets/app_sidebar.dart';
import '../widgets/master_data_top_bar.dart';
import 'class_form_page.dart';

/// Hasil navigasi kembali dari [ClassDetailPage] ke [ClassDataPage].
class ClassDetailResult {
  final bool changed;
  final bool deleted;
  final ClassItem? updatedClass;

  const ClassDetailResult({
    this.changed = false,
    this.deleted = false,
    this.updatedClass,
  });
}

/// Halaman Detail Kelas (Epic 3 - F3.3) -> GET /classes/{id}
///
/// Mengikuti desain Figma Detail Kelas + aturan PRD F3.3:
/// - 4 kartu ringkasan (Nama Kelas, Tingkat & Tahun Ajaran, Kartu Wali Kelas
///   read-only + ikon gembok + "Diatur di Manajemen Wali Kelas", Jumlah Anggota)
/// - Daftar Anggota Siswa (Read-Only) dengan proteksi Security S2 untuk role Siswa
/// - Tombol `Edit Kelas`, `Nonaktifkan`/`Aktifkan`, dan `Hapus` (hanya tampil
///   jika belum memiliki siswa maupun riwayat) — seluruh tombol kelola disembunyikan
///   untuk role lihat-saja.
class ClassDetailPage extends StatefulWidget {
  final ClassItem classItem;
  final List<AcademicYearOption> academicYearOptions;
  final ClassApiService apiService;
  final ClassUserRole currentRole;
  final String currentUserName;
  final ValueChanged<String>? onSidebarNavigate;

  const ClassDetailPage({
    super.key,
    required this.classItem,
    required this.academicYearOptions,
    required this.apiService,
    this.currentRole = ClassUserRole.admin,
    this.currentUserName = 'Budi Santoso, S.Kom',
    this.onSidebarNavigate,
  });

  @override
  State<ClassDetailPage> createState() => _ClassDetailPageState();
}

class _ClassDetailPageState extends State<ClassDetailPage> {
  static const Color _pageBg = Color(0xFFF5F6FA);
  static const Color _borderColor = Color(0xFFE5E7EB);
  static const Color _textDark = Color(0xFF1E1B2E);
  static const Color _textMuted = Color(0xFF6B7280);
  static const Color _primaryBlue = Color(0xFF1D5CE5);
  static const Color _dangerRed = Color(0xFFDC2626);
  static const Color _successGreen = Color(0xFF15803D);

  late ClassItem _item;
  bool _hasChanged = false;
  bool _isProcessing = false;

  bool get _canManage => widget.currentRole.canManageClass;

  @override
  void initState() {
    super.initState();
    _item = widget.classItem;
  }

  void _popBack() {
    if (Navigator.canPop(context)) {
      Navigator.pop(
        context,
        ClassDetailResult(
          changed: _hasChanged,
          updatedClass: _hasChanged ? _item : null,
        ),
      );
    }
  }

  Future<void> _openEditPage() async {
    if (!_canManage) return;
    final updated = await Navigator.push<ClassItem>(
      context,
      MaterialPageRoute(
        builder: (_) => ClassFormPage(
          classItem: _item,
          apiService: widget.apiService,
          academicYearOptions: widget.academicYearOptions,
          currentRole: widget.currentRole,
          currentUserName: widget.currentUserName,
          onSidebarNavigate: widget.onSidebarNavigate,
        ),
      ),
    );

    if (updated != null && mounted) {
      setState(() {
        _item = updated;
        _hasChanged = true;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Data kelas "${updated.name}" berhasil diperbarui (CLASS_UPDATED tercatat).',
            style: GoogleFonts.poppins(fontSize: 12.5),
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _confirmToggleActive() async {
    if (!_canManage || _isProcessing) return;
    final nextActive = !_item.isActive;
    final actionLabel = nextActive ? 'Aktifkan' : 'Nonaktifkan';

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        title: Text(
          '$actionLabel Kelas "${_item.name}"?',
          style: GoogleFonts.poppins(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: _textDark,
          ),
        ),
        content: Text(
          nextActive
              ? 'Kelas ini akan kembali muncul pada pilihan kelas aktif untuk penempatan siswa dan penjadwalan.'
              : 'Kelas nonaktif akan disembunyikan dari dropdown pilihan aktif tanpa menghapus data maupun riwayat historisnya.',
          style: GoogleFonts.poppins(fontSize: 13, color: _textMuted),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(
              'Batal',
              style: GoogleFonts.poppins(fontSize: 13, color: _textMuted),
            ),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: ElevatedButton.styleFrom(
              backgroundColor: nextActive ? _successGreen : _dangerRed,
              foregroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            child: Text(
              'Ya, $actionLabel',
              style: GoogleFonts.poppins(
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;
    setState(() => _isProcessing = true);

    try {
      final updated = await widget.apiService.setClassActive(
        id: _item.id,
        isActive: nextActive,
        updatedAt: _item.updatedAt,
        actorRole: widget.currentRole,
      );
      if (!mounted) return;
      setState(() {
        _item = updated;
        _hasChanged = true;
        _isProcessing = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Kelas "${updated.name}" berhasil di${nextActive ? 'aktifkan' : 'nonaktifkan'} (CLASS_UPDATED tercatat).',
            style: GoogleFonts.poppins(fontSize: 12.5),
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } on ClassApiException catch (e) {
      if (!mounted) return;
      setState(() => _isProcessing = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.message, style: GoogleFonts.poppins(fontSize: 12.5)),
          backgroundColor: _dangerRed,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _confirmDelete() async {
    if (!_canManage || !_item.canBeDeletedPermanently || _isProcessing) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        title: Text(
          'Hapus Permanen Kelas "${_item.name}"?',
          style: GoogleFonts.poppins(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: _textDark,
          ),
        ),
        content: Text(
          'Kelas ini belum memiliki siswa maupun riwayat apa pun sehingga dapat dihapus permanen. Tindakan ini tidak dapat dibatalkan.',
          style: GoogleFonts.poppins(fontSize: 13, color: _textMuted),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(
              'Batal',
              style: GoogleFonts.poppins(fontSize: 13, color: _textMuted),
            ),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: ElevatedButton.styleFrom(
              backgroundColor: _dangerRed,
              foregroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            child: Text(
              'Hapus Permanen',
              style: GoogleFonts.poppins(
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;
    setState(() => _isProcessing = true);

    try {
      await widget.apiService.deleteClass(
        id: _item.id,
        actorRole: widget.currentRole,
      );
      if (!mounted) return;
      Navigator.pop(
        context,
        const ClassDetailResult(changed: true, deleted: true),
      );
    } on ClassApiException catch (e) {
      if (!mounted) return;
      setState(() => _isProcessing = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.message, style: GoogleFonts.poppins(fontSize: 12.5)),
          backgroundColor: _dangerRed,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  void _handleSidebarTap(String menu) {
    if (menu == AppSidebar.menuDataKelas) {
      _popBack();
      return;
    }
    if (widget.onSidebarNavigate != null) {
      widget.onSidebarNavigate!(menu);
    } else if (menu == AppSidebar.menuDataSiswa) {
      Navigator.pushReplacementNamed(context, '/data-siswa');
    } else if (menu == AppSidebar.menuDataGuru) {
      Navigator.pushReplacementNamed(context, '/data-guru');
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
        if (!didPop) _popBack();
      },
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isWide = constraints.maxWidth >= 960;

          return Scaffold(
            backgroundColor: _pageBg,
            drawer: isWide
                ? null
                : AppSidebarDrawer(
                    selectedMenu: AppSidebar.menuDataKelas,
                    onSelectMenu: _handleSidebarTap,
                  ),
            body: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (isWide)
                  SizedBox(
                    width: AppSidebar.sidebarWidth,
                    child: AppSidebar(
                      selectedMenu: AppSidebar.menuDataKelas,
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
                          'Data Kelas',
                          'Detail Kelas',
                        ],
                        clickableBreadcrumbs: {'Data Kelas': _popBack},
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
                                        'Kembali ke Daftar Kelas',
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

                              // Header + Tombol Aksi
                              _buildPageHeader(isWide),
                              const SizedBox(height: 22),

                              // 4 Kartu Ringkasan sesuai Figma Detail Kelas
                              _buildSummaryCards(isWide),
                              const SizedBox(height: 20),

                              // Daftar Anggota Siswa (Read-Only)
                              _buildStudentMembersCard(),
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
              'Kelas ${_item.name}',
              style: GoogleFonts.poppins(
                fontSize: 24,
                fontWeight: FontWeight.w700,
                color: _textDark,
              ),
            ),
            MasterDataStatusBadge(isActive: _item.isActive),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          'Tahun Ajaran ${_item.academicYearName} · Tingkat ${_item.gradeLabel} · ${_item.studentCount} Anggota Siswa',
          style: GoogleFonts.poppins(fontSize: 13, color: _textMuted),
        ),
      ],
    );

    final actionButtons = _canManage
        ? Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              OutlinedButton(
                onPressed: _isProcessing ? null : _confirmToggleActive,
                style: OutlinedButton.styleFrom(
                  foregroundColor: _item.isActive ? _dangerRed : _successGreen,
                  backgroundColor: Colors.white,
                  side: BorderSide(
                    color: _item.isActive
                        ? const Color(0xFFFCA5A5)
                        : const Color(0xFF86EFAC),
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                child: Text(
                  _item.isActive ? 'Nonaktifkan' : 'Aktifkan',
                  style: GoogleFonts.poppins(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              if (_item.canBeDeletedPermanently)
                OutlinedButton.icon(
                  onPressed: _isProcessing ? null : _confirmDelete,
                  icon: const Icon(Icons.delete_outline_rounded, size: 16),
                  label: Text(
                    'Hapus',
                    style: GoogleFonts.poppins(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: _dangerRed,
                    backgroundColor: const Color(0xFFFEF2F2),
                    side: const BorderSide(color: Color(0xFFFCA5A5)),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                ),
              ElevatedButton.icon(
                onPressed: _isProcessing ? null : _openEditPage,
                icon: const Icon(
                  Icons.edit_outlined,
                  size: 16,
                  color: Colors.white,
                ),
                label: Text(
                  'Edit Kelas',
                  style: GoogleFonts.poppins(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: Colors.white,
                  ),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: _primaryBlue,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 12,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
              ),
            ],
          )
        : const SizedBox.shrink();

    if (isWide) {
      return Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: titleBlock),
          if (_canManage) ...[
            const SizedBox(width: 16),
            actionButtons,
          ],
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        titleBlock,
        if (_canManage) ...[
          const SizedBox(height: 14),
          actionButtons,
        ],
      ],
    );
  }

  Widget _buildSummaryCards(bool isWide) {
    final cards = [
      _buildSummaryCard(
        label: 'Nama Kelas',
        value: _item.name,
      ),
      _buildSummaryCard(
        label: 'Tingkat & Tahun Ajaran',
        value: '${_item.gradeLabel} · ${_item.academicYearName}',
      ),
      // PRD F3.3: Kartu Wali Kelas read-only dengan ikon gembok + "Diatur di Manajemen Wali Kelas"
      _buildSummaryCard(
        label: 'Wali Kelas (Read-Only)',
        value: _item.waliKelasName ?? 'Belum Ditentukan',
        showLockIcon: true,
        footnote: 'Diatur di Manajemen Wali Kelas',
      ),
      _buildSummaryCard(
        label: 'Jumlah Anggota Kelas',
        value: '${_item.studentCount} Siswa',
        valueColor: _primaryBlue,
      ),
    ];

    if (isWide) {
      return IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (int i = 0; i < cards.length; i++) ...[
              if (i > 0) const SizedBox(width: 14),
              Expanded(child: cards[i]),
            ],
          ],
        ),
      );
    }

    return Column(
      children: [
        for (int i = 0; i < cards.length; i++) ...[
          if (i > 0) const SizedBox(height: 12),
          SizedBox(width: double.infinity, child: cards[i]),
        ],
      ],
    );
  }

  Widget _buildSummaryCard({
    required String label,
    required String value,
    Color? valueColor,
    bool showLockIcon = false,
    String? footnote,
  }) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Row(
            children: [
              if (showLockIcon) ...[
                const Icon(
                  Icons.lock_outline_rounded,
                  size: 14,
                  color: _textMuted,
                ),
                const SizedBox(width: 5),
              ],
              Expanded(
                child: Text(
                  label,
                  style: GoogleFonts.poppins(fontSize: 12, color: _textMuted),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            value,
            style: GoogleFonts.poppins(
              fontSize: 15.5,
              fontWeight: FontWeight.w700,
              color: valueColor ?? _textDark,
            ),
          ),
          if (footnote != null) ...[
            const SizedBox(height: 4),
            Text(
              footnote,
              style: GoogleFonts.poppins(
                fontSize: 11,
                color: const Color(0xFF9CA3AF),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildStudentMembersCard() {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _borderColor),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 16),
            child: Wrap(
              spacing: 12,
              runSpacing: 6,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  'Daftar Anggota Siswa (Read-Only)',
                  style: GoogleFonts.poppins(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: _textDark,
                  ),
                ),
                Text(
                  'Keanggotaan siswa dikelola melalui Fitur Kelas & Data Siswa',
                  style: GoogleFonts.poppins(fontSize: 12, color: _textMuted),
                ),
              ],
            ),
          ),

          if (_item.isMembersRestricted)
            // PRD F3.3 Security S2: Siswa membuka Detail kelas lain -> sembunyikan anggota
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 4, 22, 24),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.lock_outline_rounded,
                      size: 18,
                      color: _textMuted,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Daftar anggota siswa hanya terbuka untuk kelas tempat Anda terdaftar.',
                        style: GoogleFonts.poppins(
                          fontSize: 12.5,
                          color: _textMuted,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            )
          else if (_item.members.isEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 6, 22, 28),
              child: Text(
                'Belum ada anggota siswa terdaftar pada kelas ini.',
                style: GoogleFonts.poppins(
                  fontSize: 13,
                  color: _textMuted,
                  fontStyle: FontStyle.italic,
                ),
              ),
            )
          else ...[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 12),
              decoration: const BoxDecoration(
                color: Color(0xFFF3F4F6),
                border: Border.symmetric(
                  horizontal: BorderSide(color: _borderColor),
                ),
              ),
              child: Row(
                children: [
                  SizedBox(
                    width: 48,
                    child: Text(
                      'No',
                      style: GoogleFonts.poppins(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: _textMuted,
                      ),
                    ),
                  ),
                  Expanded(
                    flex: 2,
                    child: Text(
                      'NISN',
                      style: GoogleFonts.poppins(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: _textMuted,
                      ),
                    ),
                  ),
                  Expanded(
                    flex: 4,
                    child: Text(
                      'Nama Lengkap Siswa',
                      style: GoogleFonts.poppins(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: _textMuted,
                      ),
                    ),
                  ),
                  Expanded(
                    flex: 1,
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: Text(
                        'Status',
                        style: GoogleFonts.poppins(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: _textMuted,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: _item.members.length,
              separatorBuilder: (_, __) => const Divider(
                height: 1,
                color: Color(0xFFF1F5F9),
              ),
              itemBuilder: (context, idx) {
                final m = _item.members[idx];
                return Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 22,
                    vertical: 14,
                  ),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 48,
                        child: Text(
                          '${idx + 1}',
                          style: GoogleFonts.poppins(
                            fontSize: 13,
                            color: _textMuted,
                          ),
                        ),
                      ),
                      Expanded(
                        flex: 2,
                        child: Text(
                          m.nisn,
                          style: GoogleFonts.poppins(
                            fontSize: 13,
                            color: _textDark,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                      Expanded(
                        flex: 4,
                        child: Text(
                          m.name,
                          style: GoogleFonts.poppins(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: _textDark,
                          ),
                        ),
                      ),
                      Expanded(
                        flex: 1,
                        child: Align(
                          alignment: Alignment.centerRight,
                          child: MasterDataStatusBadge(isActive: m.isActive),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ],
        ],
      ),
    );
  }
}
