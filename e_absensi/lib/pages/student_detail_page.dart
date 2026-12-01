import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../services/student_service.dart';
import '../widgets/app_sidebar.dart';
import '../widgets/master_data_top_bar.dart';
import 'access_denied_page.dart';

/// Halaman Detail & Ubah Data Siswa (Epic 3 - F3.1)
///
/// Satu halaman terpadu untuk melihat **dan** mengoreksi data siswa:
/// - Breadcrumb: `Daftar Siswa / [Nama Siswa]`
/// - Header: nama siswa font besar + Badge Status (Aktif/Nonaktif) read-only
///   dengan ikon gembok kecil + tooltip `"Diatur di Manajemen Akun (Epic 2)"`
/// - Mode Admin / Waka Kurikulum: input Nama Lengkap (dengan catatan sinkronisasi),
///   input NISN (placeholder `"10 digit angka"`), dropdown Kelas (`"Tanpa Kelas"` paling atas
///   + kelas aktif), kotak info biru muda saat Kelas = `"Tanpa Kelas"`, Email read-only
///   dengan ikon gembok + `"Tidak dapat diubah di sini"`, tombol `"Simpan"` & `"Batal"`.
/// - Mode Waka Kesiswaan / read-only: seluruh field tampil sebagai teks biasa,
///   tanpa tombol Simpan/Batal.
/// - Mode Wali Kelas lewat Mobile: kartu ringkas hanya Nama + NISN + Kelas,
///   tanpa field lain dan tanpa tombol apa pun.
/// - Validasi & pesan error lengkap (kolom, dropdown, banner kuning bentrok data,
///   pengganti halaman penuh 404 `"Data siswa tidak ditemukan"`, redirect penuh 403).
class StudentDetailPage extends StatefulWidget {
  final StudentItem student;
  final List<ClassOptionItem> classOptions;
  final StudentApiService apiService;
  final StudentUserRole currentRole;
  final String currentUserName;
  final int? assignedClassIdForWaliKelas;
  final bool isNotFound;
  final ValueChanged<String>? onSidebarNavigate;

  const StudentDetailPage({
    super.key,
    required this.student,
    required this.classOptions,
    required this.apiService,
    this.currentRole = StudentUserRole.admin,
    this.currentUserName = 'Budi Santoso, S.Kom',
    this.assignedClassIdForWaliKelas,
    this.isNotFound = false,
    this.onSidebarNavigate,
  });

  @override
  State<StudentDetailPage> createState() => _StudentDetailPageState();
}

class _StudentDetailPageState extends State<StudentDetailPage> {
  static const Color _pageBg = Color(0xFFF5F6FA);
  static const Color _borderColor = Color(0xFFE5E7EB);
  static const Color _inputBorder = Color(0xFFD1D5DB);
  static const Color _textDark = Color(0xFF1E1B2E);
  static const Color _textMuted = Color(0xFF6B7280);
  static const Color _textSubtle = Color(0xFF9CA3AF);
  static const Color _primaryBlueBtn = Color(0xFF1D5CE5);
  static const Color _dangerRed = Color(0xFFDC2626);

  late StudentItem _student;
  late final TextEditingController _nameController;
  late final TextEditingController _nisnController;

  int? _selectedClassId;
  bool _hasUpdated = false;
  bool _isSaving = false;
  bool _isReloading = false;
  late bool _isNotFound;

  String? _nameError;
  String? _nisnError;
  String? _classError;
  String? _bannerError;
  bool _isStaleDataError = false;

  bool get _canEdit => widget.currentRole.canEditStudent;

  bool get _isAuthorized {
    if (!widget.currentRole.canViewStudent) return false;
    if (widget.currentRole == StudentUserRole.waliKelas &&
        widget.assignedClassIdForWaliKelas != null &&
        _student.classId != widget.assignedClassIdForWaliKelas) {
      return false;
    }
    return true;
  }

  bool get _isDirty {
    if (!_canEdit) return false;
    return _nameController.text.trim() != _student.name.trim() ||
        _nisnController.text.trim() != _student.nisn.trim() ||
        _selectedClassId != _student.classId;
  }

  bool get _isSelectedClassUnassigned =>
      _canEdit ? _selectedClassId == null : _student.isUnassigned;

  @override
  void initState() {
    super.initState();
    _student = widget.student;
    _isNotFound = widget.isNotFound;
    _nameController = TextEditingController(text: _student.name);
    _nisnController = TextEditingController(text: _student.nisn);
    _selectedClassId = _student.classId;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _nisnController.dispose();
    super.dispose();
  }

  void _applyStudentToForm(StudentItem student) {
    _student = student;
    _nameController.text = student.name;
    _nisnController.text = student.nisn;
    _selectedClassId = student.classId;
    _nameError = null;
    _nisnError = null;
    _classError = null;
    _bannerError = null;
    _isStaleDataError = false;
    _isNotFound = false;
  }

  void _validateNisnRealtime(String value) {
    final trimmed = value.trim();
    String? err;
    if (trimmed.isEmpty) {
      err = 'NISN wajib diisi';
    } else if (!RegExp(r'^\d{10}$').hasMatch(trimmed)) {
      err = 'NISN harus 10 digit angka';
    }
    setState(() {
      _nisnError = err;
    });
  }

  Future<void> _handleBackOrCancel() async {
    if (_isSaving) return;

    if (_isDirty && !_isNotFound) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          title: Text(
            'Batalkan Perubahan?',
            style: GoogleFonts.poppins(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: _textDark,
            ),
          ),
          content: Text(
            'Perubahan pada data siswa belum disimpan. Yakin ingin meninggalkan halaman ini?',
            style: GoogleFonts.poppins(fontSize: 13, color: _textMuted),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: Text(
                'Lanjut Mengedit',
                style: GoogleFonts.poppins(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  color: _textMuted,
                ),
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
                'Ya, Batalkan',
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
    }

    if (Navigator.canPop(context)) {
      Navigator.pop(context, _hasUpdated ? _student : null);
    }
  }

  Future<void> _reloadLatestStudent() async {
    setState(() => _isReloading = true);

    try {
      final latest = await widget.apiService.getStudentById(
        _student.id,
        actorRole: widget.currentRole,
        assignedClassId: widget.assignedClassIdForWaliKelas,
      );
      if (!mounted) return;
      setState(() {
        _applyStudentToForm(latest);
        _isReloading = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Data siswa terbaru berhasil dimuat ulang.',
            style: GoogleFonts.poppins(fontSize: 12.5),
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } on StudentApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _isReloading = false;
        if (e.isNotFound) {
          _isNotFound = true;
        } else {
          _bannerError = e.message;
        }
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isReloading = false;
        _bannerError = 'Gagal memuat ulang data siswa terbaru.';
      });
    }
  }

  Future<void> _saveStudent() async {
    if (_isSaving || !_canEdit) return;

    final name = _nameController.text.trim();
    final nisn = _nisnController.text.trim();

    String? nameErr;
    String? nisnErr;
    String? classErr;

    if (name.isEmpty) {
      nameErr = 'Nama lengkap wajib diisi';
    }

    if (nisn.isEmpty) {
      nisnErr = 'NISN wajib diisi';
    } else if (!RegExp(r'^\d{10}$').hasMatch(nisn)) {
      nisnErr = 'NISN harus 10 digit angka';
    }

    if (_selectedClassId != null) {
      final match = widget.classOptions.where((c) => c.id == _selectedClassId);
      if (match.isNotEmpty && !match.first.isActive) {
        classErr = 'Kelas tidak aktif, tidak dapat dipilih';
      }
    }

    setState(() {
      _nameError = nameErr;
      _nisnError = nisnErr;
      _classError = classErr;
      _bannerError = null;
      _isStaleDataError = false;
    });

    if (nameErr != null || nisnErr != null || classErr != null) return;

    setState(() => _isSaving = true);

    try {
      final updated = await widget.apiService.updateStudent(
        id: _student.id,
        name: name,
        nisn: nisn,
        classId: _selectedClassId,
        unassignClass: _selectedClassId == null,
        updatedAt: _student.updatedAt,
      );

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Data siswa "${updated.name}" berhasil diperbarui.',
            style: GoogleFonts.poppins(fontSize: 12.5),
          ),
          backgroundColor: const Color(0xFF15803D),
          behavior: SnackBarBehavior.floating,
        ),
      );

      if (Navigator.canPop(context)) {
        Navigator.pop(context, updated);
      } else {
        setState(() {
          _applyStudentToForm(updated);
          _hasUpdated = true;
          _isSaving = false;
        });
      }
    } on StudentApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _isSaving = false;
        if (e.isNotFound) {
          _isNotFound = true;
        } else if (e.field == 'name') {
          _nameError = e.message;
        } else if (e.field == 'nisn') {
          _nisnError = e.message;
        } else if (e.field == 'class_id') {
          _classError = e.message;
        } else {
          _bannerError = e.message;
          _isStaleDataError = e.isStaleData;
        }
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isSaving = false;
        _bannerError = 'Gagal menyimpan perubahan data siswa.';
      });
    }
  }

  void _handleSidebarTap(String menu) {
    if (menu == AppSidebar.menuDataSiswa) {
      _handleBackOrCancel();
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
    // Tabel B - Akses halaman: Wali Kelas membuka siswa di luar kelasnya
    // atau role tidak berwenang -> Redirect penuh ke Halaman "Tidak Punya Akses".
    if (!_isAuthorized) {
      return AccessDeniedPage(
        customMessage:
            'Anda tidak memiliki izin untuk mengakses detail siswa ini (403 Forbidden).',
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
          _handleBackOrCancel();
        }
      },
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isWide = constraints.maxWidth >= 960;
          final isMobileCompact = constraints.maxWidth < 760;
          final isMobileWaliKelas =
              isMobileCompact && widget.currentRole == StudentUserRole.waliKelas;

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
                        breadcrumbs: const ['Master Data', 'Data Siswa'],
                        clickableBreadcrumbs: {
                          'Data Siswa': _handleBackOrCancel,
                        },
                        roleBadgeLabel: widget.currentRole.badgeLabel,
                        userName: widget.currentUserName,
                        userSubtitle: widget.currentRole.displaySubtitle,
                      ),
                      Expanded(
                        child: _isNotFound
                            ? _buildNotFoundFullPage()
                            : SingleChildScrollView(
                                padding: EdgeInsets.symmetric(
                                  horizontal: isWide ? 36 : 16,
                                  vertical: 24,
                                ),
                                child: isMobileWaliKelas
                                    ? _buildMobileWaliKelasCompactView()
                                    : _buildMainContent(isWide),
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

  /// Pengganti seluruh konten halaman saat siswa tidak ditemukan (404).
  Widget _buildNotFoundFullPage() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Container(
          constraints: const BoxConstraints(maxWidth: 460),
          padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 36),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: _borderColor),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 68,
                height: 68,
                decoration: BoxDecoration(
                  color: const Color(0xFFF3F4F6),
                  borderRadius: BorderRadius.circular(34),
                ),
                child: const Icon(
                  Icons.person_off_outlined,
                  size: 34,
                  color: _textMuted,
                ),
              ),
              const SizedBox(height: 18),
              Text(
                'Data siswa tidak ditemukan',
                textAlign: TextAlign.center,
                style: GoogleFonts.poppins(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: _textDark,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Data siswa yang Anda cari mungkin sudah dihapus atau akunnya tidak tersedia lagi.',
                textAlign: TextAlign.center,
                style: GoogleFonts.poppins(
                  fontSize: 13,
                  color: _textMuted,
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 22),
              OutlinedButton.icon(
                onPressed: _handleBackOrCancel,
                icon: const Icon(Icons.arrow_back_rounded, size: 16),
                label: Text(
                  'Kembali ke Daftar Siswa',
                  style: GoogleFonts.poppins(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                style: OutlinedButton.styleFrom(
                  foregroundColor: _textDark,
                  side: const BorderSide(color: _inputBorder),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 11,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Versi Wali Kelas lewat Mobile: kartu ringkas per siswa,
  /// hanya Nama + NISN + Kelas, tanpa field lain, tanpa tombol apa pun.
  Widget _buildMobileWaliKelasCompactView() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildBreadcrumb(),
        const SizedBox(height: 16),
        Container(
          width: double.infinity,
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
                _student.name,
                style: GoogleFonts.poppins(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: _textDark,
                ),
              ),
              const SizedBox(height: 14),
              const Divider(height: 1, color: Color(0xFFF1F5F9)),
              const SizedBox(height: 14),
              _buildReadOnlyField(
                label: 'NISN',
                value: _student.nisn,
                tabular: true,
              ),
              const SizedBox(height: 14),
              _buildReadOnlyField(
                label: 'Kelas',
                value: _student.isUnassigned
                    ? 'Tanpa Kelas'
                    : _student.className!,
                isMuted: _student.isUnassigned,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildMainContent(bool isWide) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Breadcrumb: "Daftar Siswa / [Nama Siswa]"
        _buildBreadcrumb(),
        const SizedBox(height: 16),

        // Header: Nama siswa (font besar) + Badge Status read-only dengan ikon gembok + tooltip
        _buildHeader(),
        const SizedBox(height: 22),

        // Kartu utama Detail & Ubah Data Siswa
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: _borderColor),
            ),
            child: _canEdit ? _buildEditableForm() : _buildReadOnlyContent(),
          ),
        ),
      ],
    );
  }

  Widget _buildBreadcrumb() {
    return Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        InkWell(
          borderRadius: BorderRadius.circular(4),
          onTap: _handleBackOrCancel,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 2, horizontal: 2),
            child: Text(
              'Daftar Siswa',
              style: GoogleFonts.poppins(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: _primaryBlueBtn,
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
          _student.name,
          style: GoogleFonts.poppins(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: _textDark,
          ),
        ),
      ],
    );
  }

  Widget _buildHeader() {
    return Wrap(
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
            letterSpacing: -0.2,
          ),
        ),
        _buildLockedStatusBadge(_student.isActive),
      ],
    );
  }

  /// Badge Status (Aktif/Nonaktif) read-only dengan ikon gembok kecil
  /// + tooltip "Diatur di Manajemen Akun (Epic 2)".
  Widget _buildLockedStatusBadge(bool isActive) {
    final bg = isActive ? const Color(0xFFDCFCE7) : const Color(0xFFF1F5F9);
    final fg = isActive ? const Color(0xFF15803D) : const Color(0xFF475569);
    final border =
        isActive ? const Color(0xFFBBF7D0) : const Color(0xFFE2E8F0);

    return Tooltip(
      message: 'Diatur di Manajemen Akun (Epic 2)',
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: border),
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
            Text(
              isActive ? 'Aktif' : 'Nonaktif',
              style: GoogleFonts.poppins(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: fg,
              ),
            ),
            const SizedBox(width: 6),
            Icon(
              Icons.lock_outline_rounded,
              size: 13,
              color: fg,
            ),
          ],
        ),
      ),
    );
  }

  /// Kotak info biru muda (hanya muncul saat Kelas == "Tanpa Kelas")
  Widget _buildUnassignedInfoBox() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: const Color(0xFFEFF6FF),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFFBFDBFE)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.only(top: 1),
            child: Icon(
              Icons.info_outline_rounded,
              size: 18,
              color: Color(0xFF2563EB),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Siswa tanpa kelas akan dinonaktifkan otomatis oleh sistem jika tetap tanpa kelas selama 1 bulan.',
              style: GoogleFonts.poppins(
                fontSize: 12.5,
                color: const Color(0xFF1E3A8A),
                height: 1.45,
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Banner kuning di atas form untuk bentrok data (STALE_DATA)
  /// atau banner merah untuk error umum.
  Widget _buildFormBannerError() {
    final isStale = _isStaleDataError;
    final bg = isStale ? const Color(0xFFFFFBEB) : const Color(0xFFFEF2F2);
    final border = isStale ? const Color(0xFFFDE68A) : const Color(0xFFFECACA);
    final fg = isStale ? const Color(0xFF92400E) : _dangerRed;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Icon(
            isStale
                ? Icons.warning_amber_rounded
                : Icons.error_outline_rounded,
            size: 18,
            color: fg,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              _bannerError!,
              style: GoogleFonts.poppins(
                fontSize: 12.5,
                fontWeight: FontWeight.w500,
                color: fg,
              ),
            ),
          ),
          if (isStale) ...[
            const SizedBox(width: 10),
            OutlinedButton(
              onPressed: _isReloading ? null : _reloadLatestStudent,
              style: OutlinedButton.styleFrom(
                foregroundColor: fg,
                side: BorderSide(color: fg.withValues(alpha: 0.5)),
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(6),
                ),
              ),
              child: Text(
                _isReloading ? 'Memuat...' : 'Muat Ulang',
                style: GoogleFonts.poppins(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// Versi Editable (Admin / Waka Kurikulum)
  Widget _buildEditableForm() {
    final activeClasses =
        widget.classOptions.where((c) => c.isActive).toList();
    // Jika kelas saat ini ternyata nonaktif (edge case), tetap sertakan agar dropdown valid
    final hasSelectedInactive = _selectedClassId != null &&
        !activeClasses.any((c) => c.id == _selectedClassId);
    final selectedInactiveClass = hasSelectedInactive
        ? widget.classOptions
            .where((c) => c.id == _selectedClassId)
            .firstOrNull
        : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (_bannerError != null) ...[
          _buildFormBannerError(),
          const SizedBox(height: 18),
        ],

        // 1. Input Nama Lengkap
        _buildFieldLabel('Nama Lengkap'),
        const SizedBox(height: 6),
        TextField(
          controller: _nameController,
          onChanged: (_) {
            if (_nameError != null) {
              setState(() => _nameError = null);
            }
          },
          style: GoogleFonts.poppins(fontSize: 13.5, color: _textDark),
          decoration: _inputDecoration(
            hintText: 'Masukkan nama lengkap siswa',
            hasError: _nameError != null,
          ),
        ),
        if (_nameError != null) ...[
          const SizedBox(height: 5),
          _buildFieldError(_nameError!),
        ],
        const SizedBox(height: 6),
        Text(
          'Perubahan nama akan tampil di seluruh sistem',
          style: GoogleFonts.poppins(
            fontSize: 12,
            color: _textMuted,
          ),
        ),
        const SizedBox(height: 20),

        // 2. Input NISN
        _buildFieldLabel('NISN'),
        const SizedBox(height: 6),
        TextField(
          controller: _nisnController,
          keyboardType: TextInputType.number,
          onChanged: _validateNisnRealtime,
          style: GoogleFonts.poppins(
            fontSize: 13.5,
            color: _textDark,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
          decoration: _inputDecoration(
            hintText: '10 digit angka',
            hasError: _nisnError != null,
          ),
        ),
        if (_nisnError != null) ...[
          const SizedBox(height: 5),
          _buildFieldError(_nisnError!),
        ],
        const SizedBox(height: 20),

        // 3. Dropdown Kelas (opsi paling atas "Tanpa Kelas" + seluruh kelas aktif)
        _buildFieldLabel('Kelas'),
        const SizedBox(height: 6),
        DropdownButtonFormField<int?>(
          initialValue: _selectedClassId,
          isExpanded: true,
          icon: const Icon(
            Icons.keyboard_arrow_down_rounded,
            size: 20,
            color: _textDark,
          ),
          style: GoogleFonts.poppins(fontSize: 13.5, color: _textDark),
          decoration: _inputDecoration(
            hintText: 'Pilih kelas',
            hasError: _classError != null,
          ),
          items: [
            const DropdownMenuItem<int?>(
              value: null,
              child: Text('Tanpa Kelas'),
            ),
            ...activeClasses.map(
              (c) => DropdownMenuItem<int?>(
                value: c.id,
                child: Text(c.name),
              ),
            ),
            if (selectedInactiveClass != null)
              DropdownMenuItem<int?>(
                value: selectedInactiveClass.id,
                child: Text(selectedInactiveClass.name),
              ),
          ],
          onChanged: (val) {
            setState(() {
              _selectedClassId = val;
              _classError = null;
            });
          },
        ),
        if (_classError != null) ...[
          const SizedBox(height: 5),
          _buildFieldError(_classError!),
        ],

        // Kotak info biru muda (hanya muncul kalau Kelas == "Tanpa Kelas")
        if (_isSelectedClassUnassigned) ...[
          const SizedBox(height: 12),
          _buildUnassignedInfoBox(),
        ],
        const SizedBox(height: 20),

        // 4. Email — teks read-only (bukan input), ikon gembok + "Tidak dapat diubah di sini"
        _buildReadOnlyEmailSection(),
        const SizedBox(height: 28),

        // 5. Tombol "Batal" (outline) & Tombol "Simpan" (solid/primary)
        const Divider(height: 1, color: Color(0xFFF1F5F9)),
        const SizedBox(height: 20),
        Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            OutlinedButton(
              onPressed: _isSaving ? null : _handleBackOrCancel,
              style: OutlinedButton.styleFrom(
                foregroundColor: _textDark,
                side: const BorderSide(color: _inputBorder),
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 12,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              child: Text(
                'Batal',
                style: GoogleFonts.poppins(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            const SizedBox(width: 12),
            ElevatedButton(
              onPressed: _isSaving ? null : _saveStudent,
              style: ElevatedButton.styleFrom(
                backgroundColor: _primaryBlueBtn,
                foregroundColor: Colors.white,
                elevation: 0,
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 12,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              child: _isSaving
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : Text(
                      'Simpan',
                      style: GoogleFonts.poppins(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
            ),
          ],
        ),
      ],
    );
  }

  /// Versi Waka Kesiswaan / dibuka read-only:
  /// seluruh field tampil sebagai teks biasa (bukan input),
  /// tombol Simpan/Batal tidak digambar sama sekali.
  Widget _buildReadOnlyContent() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildReadOnlyField(
          label: 'Nama Lengkap',
          value: _student.name,
        ),
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 16),
          child: Divider(height: 1, color: Color(0xFFF1F5F9)),
        ),
        _buildReadOnlyField(
          label: 'NISN',
          value: _student.nisn,
          tabular: true,
        ),
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 16),
          child: Divider(height: 1, color: Color(0xFFF1F5F9)),
        ),
        _buildReadOnlyField(
          label: 'Kelas',
          value: _student.isUnassigned ? 'Tanpa Kelas' : _student.className!,
          isMuted: _student.isUnassigned,
        ),
        if (_student.isUnassigned) ...[
          const SizedBox(height: 12),
          _buildUnassignedInfoBox(),
        ],
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 16),
          child: Divider(height: 1, color: Color(0xFFF1F5F9)),
        ),
        _buildReadOnlyEmailSection(),
      ],
    );
  }

  Widget _buildReadOnlyEmailSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildFieldLabel('Email'),
        const SizedBox(height: 6),
        Wrap(
          spacing: 10,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              _student.email,
              style: GoogleFonts.poppins(
                fontSize: 13.5,
                fontWeight: FontWeight.w500,
                color: _textDark,
              ),
            ),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.lock_outline_rounded,
                  size: 14,
                  color: _textMuted,
                ),
                const SizedBox(width: 4),
                Text(
                  'Tidak dapat diubah di sini',
                  style: GoogleFonts.poppins(
                    fontSize: 12,
                    color: _textMuted,
                  ),
                ),
              ],
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildReadOnlyField({
    required String label,
    required String value,
    bool tabular = false,
    bool isMuted = false,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildFieldLabel(label),
        const SizedBox(height: 6),
        Text(
          value,
          style: GoogleFonts.poppins(
            fontSize: 14,
            fontWeight: isMuted ? FontWeight.w400 : FontWeight.w600,
            color: isMuted ? _textSubtle : _textDark,
            fontFeatures:
                tabular ? const [FontFeature.tabularFigures()] : null,
          ),
        ),
      ],
    );
  }

  Widget _buildFieldLabel(String label) {
    return Text(
      label,
      style: GoogleFonts.poppins(
        fontSize: 12.5,
        fontWeight: FontWeight.w600,
        color: _textMuted,
      ),
    );
  }

  Widget _buildFieldError(String message) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        const Icon(
          Icons.error_outline_rounded,
          size: 14,
          color: _dangerRed,
        ),
        const SizedBox(width: 5),
        Expanded(
          child: Text(
            message,
            style: GoogleFonts.poppins(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: _dangerRed,
            ),
          ),
        ),
      ],
    );
  }

  InputDecoration _inputDecoration({
    required String hintText,
    required bool hasError,
  }) {
    final borderColor = hasError ? _dangerRed : _inputBorder;
    return InputDecoration(
      hintText: hintText,
      hintStyle: GoogleFonts.poppins(fontSize: 13, color: _textSubtle),
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: BorderSide(color: borderColor),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: BorderSide(
          color: hasError ? _dangerRed : _primaryBlueBtn,
          width: 1.5,
        ),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: const BorderSide(color: _dangerRed),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: const BorderSide(color: _dangerRed, width: 1.5),
      ),
    );
  }
}
