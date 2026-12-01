import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../services/class_service.dart';
import '../services/dummy_student_service.dart';
import '../services/student_service.dart';
import '../widgets/app_sidebar.dart';
import '../widgets/entity_confirm_dialog.dart';
import '../widgets/master_data_top_bar.dart';
import 'access_denied_page.dart';
import 'class_form_page.dart';
import 'student_detail_page.dart';

/// Memetakan [ClassApiException] ke [EntityConfirmFailure] untuk modal bersama.
EntityConfirmFailure mapClassConfirmError(Object error) {
  if (error is ClassApiException) {
    if (error.isClassInUse) {
      return EntityConfirmFailure(EntityConfirmErrorKind.inUse, error.message);
    }
    if (error.isStaleData || error.statusCode == 404) {
      return const EntityConfirmFailure(
        EntityConfirmErrorKind.staleOrNotFound,
        'Data ini sudah berubah, muat ulang halaman',
      );
    }
    return EntityConfirmFailure(EntityConfirmErrorKind.generic, error.message);
  }
  return EntityConfirmFailure(EntityConfirmErrorKind.generic, error.toString());
}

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
/// Mengikuti spesifikasi "5. Halaman Detail Kelas":
/// - Breadcrumb: `Daftar Kelas / [Nama Kelas]`
/// - Header: nama kelas font besar + Badge Status (Aktif/Nonaktif)
/// - Kartu `Informasi Kelas`: Tingkat & Tahun Ajaran
/// - Kartu `Wali Kelas`: read-only, ikon gembok, nama wali kelas atau `"Belum ditentukan"`
///   abu-abu + sub-teks `"Diatur di Manajemen Wali Kelas"`
/// - Kartu `Anggota Kelas (N siswa)`: daftar siswa read-only (nama + NISN per baris,
///   bisa diklik ke Detail Siswa), tanpa tombol tambah/hapus anggota
/// - Baris tombol aksi urutan tetap: `"Ubah"` (outline) -> `"Nonaktifkan"`/`"Aktifkan"`
///   -> `"Hapus"` (outline merah, hanya digambar bila belum punya siswa/riwayat)
///   dan seluruh baris tombol disembunyikan jika bukan Admin/Waka Kurikulum.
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
  static const Color _textSubtle = Color(0xFF9CA3AF);
  static const Color _primaryBlue = Color(0xFF1D5CE5);
  static const Color _dangerRed = Color(0xFFDC2626);
  static const Color _successGreen = Color(0xFF15803D);
  static const Color _warningAmber = Color(0xFFD97706);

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

  StudentUserRole _mapStudentRole(ClassUserRole role) {
    switch (role) {
      case ClassUserRole.admin:
        return StudentUserRole.admin;
      case ClassUserRole.wakaKurikulum:
        return StudentUserRole.wakaKurikulum;
      case ClassUserRole.wakaKesiswaan:
        return StudentUserRole.wakaKesiswaan;
      case ClassUserRole.waliKelas:
        return StudentUserRole.waliKelas;
      case ClassUserRole.guruMapel:
        return StudentUserRole.guruMapel;
      case ClassUserRole.siswaInti:
        return StudentUserRole.siswaInti;
      case ClassUserRole.siswa:
      case ClassUserRole.unauthorized:
        return StudentUserRole.siswa;
    }
  }

  Future<void> _openStudentDetail(ClassStudentMember member) async {
    final studentService = DummyStudentApiService.shared;
    final mappedRole = _mapStudentRole(widget.currentRole);

    StudentItem target;
    try {
      target = await studentService.getStudentById(
        member.id,
        actorRole: mappedRole,
        assignedClassId: _item.id,
      );
    } catch (_) {
      target = StudentItem(
        id: member.id,
        userId: member.id,
        name: member.name,
        nisn: member.nisn,
        email: '${member.name.toLowerCase().replaceAll(' ', '.')}@siswa.sch.id',
        classId: _item.id,
        className: _item.name,
        isActive: member.isActive,
        updatedAt: _item.updatedAt,
        waliKelasName: _item.waliKelasName,
      );
    }

    if (!mounted) return;
    await Navigator.push<StudentItem>(
      context,
      MaterialPageRoute(
        builder: (_) => StudentDetailPage(
          student: target,
          classOptions: studentService.allClasses,
          apiService: studentService,
          currentRole: mappedRole,
          currentUserName: widget.currentUserName,
          assignedClassIdForWaliKelas: _item.id,
          onSidebarNavigate: widget.onSidebarNavigate,
        ),
      ),
    );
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

  Future<void> _reloadDetail() async {
    try {
      final fresh = await widget.apiService.getClassById(
        _item.id,
        actorRole: widget.currentRole,
      );
      if (!mounted) return;
      setState(() {
        _item = fresh;
        _hasChanged = true;
      });
    } on ClassApiException catch (e) {
      if (!mounted) return;
      if (e.statusCode == 404) {
        Navigator.pop(
          context,
          const ClassDetailResult(changed: true, deleted: true),
        );
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.message, style: GoogleFonts.poppins(fontSize: 12.5)),
          backgroundColor: _dangerRed,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _confirmToggleActive() async {
    if (!_canManage || _isProcessing) return;
    final nextActive = !_item.isActive;

    final outcome = await EntityConfirmDialog.show<ClassItem>(
      context: context,
      kind: EntityKind.kelas,
      actionType: nextActive
          ? EntityActionType.activate
          : EntityActionType.deactivate,
      itemName: _item.name,
      isCurrentlyActive: _item.isActive,
      mapError: mapClassConfirmError,
      onConfirm: () => widget.apiService.setClassActive(
        id: _item.id,
        isActive: nextActive,
        updatedAt: _item.updatedAt,
        actorRole: widget.currentRole,
      ),
    );

    if (outcome == null || !mounted) return;
    if (outcome.reloadRequired) {
      await _reloadDetail();
      return;
    }
    final updated = outcome.data;
    if (updated == null) return;
    setState(() {
      _item = updated;
      _hasChanged = true;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Kelas "${_item.name}" berhasil di${nextActive ? 'aktifkan' : 'nonaktifkan'} (CLASS_UPDATED tercatat).',
          style: GoogleFonts.poppins(fontSize: 12.5),
        ),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _confirmDelete() async {
    if (!_canManage || !_item.canBeDeletedPermanently || _isProcessing) return;

    final outcome = await EntityConfirmDialog.show<ClassItem?>(
      context: context,
      kind: EntityKind.kelas,
      actionType: EntityActionType.delete,
      itemName: _item.name,
      isCurrentlyActive: _item.isActive,
      mapError: mapClassConfirmError,
      onConfirm: () async {
        await widget.apiService.deleteClass(
          id: _item.id,
          updatedAt: _item.updatedAt,
          actorRole: widget.currentRole,
        );
        return null;
      },
      onDeactivateInstead: () => widget.apiService.setClassActive(
        id: _item.id,
        isActive: false,
        updatedAt: _item.updatedAt,
        actorRole: widget.currentRole,
      ),
    );

    if (outcome == null || !mounted) return;
    if (outcome.reloadRequired) {
      await _reloadDetail();
      return;
    }
    if (outcome.deactivatedInstead) {
      final updated = outcome.data;
      if (updated != null) {
        setState(() {
          _item = updated;
          _hasChanged = true;
        });
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Kelas "${_item.name}" dinonaktifkan (CLASS_UPDATED tercatat).',
            style: GoogleFonts.poppins(fontSize: 12.5),
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }
    if (outcome.deleted) {
      Navigator.pop(
        context,
        const ClassDetailResult(changed: true, deleted: true),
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
    if (!widget.currentRole.canViewClass) {
      return AccessDeniedPage(
        customMessage:
            'Anda tidak memiliki izin untuk mengakses Detail Kelas (403 Forbidden).',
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
                              // Breadcrumb: "Daftar Kelas / [Nama Kelas]"
                              _buildInlineBreadcrumb(),
                              const SizedBox(height: 14),

                              // Header + Baris Tombol Aksi
                              _buildPageHeader(isWide),
                              const SizedBox(height: 22),

                              // Kartu "Informasi Kelas" & Kartu "Wali Kelas"
                              _buildInfoCardsRow(isWide),
                              const SizedBox(height: 20),

                              // Kartu "Anggota Kelas (N siswa)"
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

  Widget _buildInlineBreadcrumb() {
    return Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        InkWell(
          borderRadius: BorderRadius.circular(4),
          onTap: _popBack,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 2, horizontal: 2),
            child: Text(
              'Daftar Kelas',
              style: GoogleFonts.poppins(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: _primaryBlue,
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Text(
            '/',
            style: GoogleFonts.poppins(
              fontSize: 13,
              color: _textSubtle,
            ),
          ),
        ),
        Text(
          _item.name,
          style: GoogleFonts.poppins(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: _textDark,
          ),
        ),
      ],
    );
  }

  Widget _buildPageHeader(bool isWide) {
    final titleBlock = Wrap(
      spacing: 12,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text(
          _item.name,
          style: GoogleFonts.poppins(
            fontSize: 24,
            fontWeight: FontWeight.w700,
            color: _textDark,
            letterSpacing: -0.2,
          ),
        ),
        MasterDataStatusBadge(isActive: _item.isActive),
      ],
    );

    // Urutan tetap: "Ubah" (outline) -> "Nonaktifkan"/"Aktifkan" (peringatan/normal)
    // -> "Hapus" (outline merah, hanya bila kelas belum punya siswa/riwayat)
    // Role bukan Admin/Waka Kurikulum -> seluruh baris tombol aksi tidak digambar.
    final actionButtons = _canManage
        ? Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              OutlinedButton.icon(
                onPressed: _isProcessing ? null : _openEditPage,
                icon: const Icon(
                  Icons.edit_outlined,
                  size: 16,
                  color: _textDark,
                ),
                label: Text(
                  'Ubah',
                  style: GoogleFonts.poppins(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: _textDark,
                  ),
                ),
                style: OutlinedButton.styleFrom(
                  foregroundColor: _textDark,
                  backgroundColor: Colors.white,
                  side: const BorderSide(color: Color(0xFFD1D5DB)),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
              ),
              OutlinedButton(
                onPressed: _isProcessing ? null : _confirmToggleActive,
                style: OutlinedButton.styleFrom(
                  foregroundColor: _item.isActive ? _warningAmber : _successGreen,
                  backgroundColor: Colors.white,
                  side: BorderSide(
                    color: _item.isActive
                        ? const Color(0xFFFCD34D)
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
                    backgroundColor: Colors.white,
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
            ],
          )
        : const SizedBox.shrink();

    if (isWide) {
      return Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        crossAxisAlignment: CrossAxisAlignment.center,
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

  Widget _buildInfoCardsRow(bool isWide) {
    final infoCard = _buildInformasiKelasCard();
    final waliCard = _buildWaliKelasCard();

    if (isWide) {
      return IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(child: infoCard),
            const SizedBox(width: 16),
            Expanded(child: waliCard),
          ],
        ),
      );
    }

    return Column(
      children: [
        SizedBox(width: double.infinity, child: infoCard),
        const SizedBox(height: 14),
        SizedBox(width: double.infinity, child: waliCard),
      ],
    );
  }

  /// Kartu "Informasi Kelas" — Tingkat, Tahun Ajaran
  Widget _buildInformasiKelasCard() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Informasi Kelas',
            style: GoogleFonts.poppins(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: _textDark,
            ),
          ),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 12),
            child: Divider(height: 1, color: Color(0xFFF1F5F9)),
          ),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Tingkat',
                      style: GoogleFonts.poppins(
                        fontSize: 12,
                        color: _textMuted,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _item.gradeLabel,
                      style: GoogleFonts.poppins(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: _textDark,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Tahun Ajaran',
                      style: GoogleFonts.poppins(
                        fontSize: 12,
                        color: _textMuted,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _item.academicYearName,
                      style: GoogleFonts.poppins(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: _textDark,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// Kartu "Wali Kelas" — read-only, ikon gembok, nama wali kelas
  /// atau teks abu-abu "Belum ditentukan", sub-teks kecil "Diatur di Manajemen Wali Kelas"
  Widget _buildWaliKelasCard() {
    final hasWali =
        _item.waliKelasName != null && _item.waliKelasName!.trim().isNotEmpty;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.lock_outline_rounded,
                size: 16,
                color: _textMuted,
              ),
              const SizedBox(width: 6),
              Text(
                'Wali Kelas',
                style: GoogleFonts.poppins(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: _textDark,
                ),
              ),
            ],
          ),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 12),
            child: Divider(height: 1, color: Color(0xFFF1F5F9)),
          ),
          Text(
            hasWali ? _item.waliKelasName! : 'Belum ditentukan',
            style: GoogleFonts.poppins(
              fontSize: 15,
              fontWeight: hasWali ? FontWeight.w700 : FontWeight.w500,
              color: hasWali ? _textDark : _textSubtle,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Diatur di Manajemen Wali Kelas',
            style: GoogleFonts.poppins(
              fontSize: 11.5,
              color: _textSubtle,
            ),
          ),
        ],
      ),
    );
  }

  /// Kartu "Anggota Kelas (N siswa)" — daftar siswa read-only
  /// (nama + NISN per baris, bisa diklik ke Detail Siswa), tanpa tombol tambah/hapus anggota.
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
            child: Text(
              'Anggota Kelas (${_item.studentCount} siswa)',
              style: GoogleFonts.poppins(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: _textDark,
              ),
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
                  Expanded(
                    flex: 4,
                    child: Text(
                      'Nama',
                      style: GoogleFonts.poppins(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: _textMuted,
                      ),
                    ),
                  ),
                  Expanded(
                    flex: 3,
                    child: Text(
                      'NISN',
                      style: GoogleFonts.poppins(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: _textMuted,
                      ),
                    ),
                  ),
                  const SizedBox(width: 24),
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
                return Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: () => _openStudentDetail(m),
                    hoverColor: const Color(0xFFF8FAFC),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 22,
                        vertical: 14,
                      ),
                      child: Row(
                        children: [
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
                            flex: 3,
                            child: Text(
                              m.nisn,
                              style: GoogleFonts.poppins(
                                fontSize: 13,
                                color: _textMuted,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(
                            width: 24,
                            child: Align(
                              alignment: Alignment.centerRight,
                              child: Icon(
                                Icons.chevron_right_rounded,
                                size: 18,
                                color: _textMuted,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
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
