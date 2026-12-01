import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

import '../services/student_service.dart';
import '../widgets/app_sidebar.dart';
import '../widgets/master_data_top_bar.dart';

/// Top bar bersama untuk seluruh halaman modul Data Master Siswa (Daftar, Detail, Edit)
/// sesuai desain Figma E-Absensi.
class StudentModuleTopBar extends StatelessWidget {
  final bool isWide;
  final List<String> breadcrumbs;
  final VoidCallback? onTapStudentListBreadcrumb;
  final StudentUserRole currentRole;
  final String currentUserName;

  const StudentModuleTopBar({
    super.key,
    required this.isWide,
    required this.breadcrumbs,
    this.onTapStudentListBreadcrumb,
    required this.currentRole,
    required this.currentUserName,
  });

  static const Color _borderColor = Color(0xFFE5E7EB);
  static const Color _textDark = Color(0xFF1E1B2E);
  static const Color _textMuted = Color(0xFF6B7280);
  static const Color _textSubtle = Color(0xFF9CA3AF);

  @override
  Widget build(BuildContext context) {
    final initials = currentUserName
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
          if (!isWide)
            Builder(
              builder: (ctx) => IconButton(
                icon: const Icon(Icons.menu_rounded, color: _textDark),
                onPressed: () => Scaffold.of(ctx).openDrawer(),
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
                          size: 16,
                          color: _textSubtle,
                        ),
                      ),
                    _buildBreadcrumbItem(
                      label: breadcrumbs[i],
                      isLast: i == breadcrumbs.length - 1,
                      isClickable: breadcrumbs[i] == 'Data Siswa' &&
                          i != breadcrumbs.length - 1 &&
                          onTapStudentListBreadcrumb != null,
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(width: 12),

          // Role badge pill sesuai Figma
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
                  currentRole.badgeLabel,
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

          // Avatar & Nama User sesuai Figma
          Container(
            width: 34,
            height: 34,
            decoration: const BoxDecoration(
              color: Color(0xFF9CA3AF),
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
                  currentUserName,
                  style: GoogleFonts.poppins(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: _textDark,
                    height: 1.2,
                  ),
                ),
                Text(
                  currentRole.displaySubtitle,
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
    required bool isClickable,
  }) {
    final text = Text(
      label,
      style: GoogleFonts.poppins(
        fontSize: 13,
        fontWeight: isLast ? FontWeight.w700 : FontWeight.w400,
        color: isLast ? _textDark : _textMuted,
      ),
    );

    if (!isClickable) return text;
    return InkWell(
      borderRadius: BorderRadius.circular(4),
      onTap: onTapStudentListBreadcrumb,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 2),
        child: text,
      ),
    );
  }
}

/// Badge status keaktifan siswa (Read-Only) sesuai desain Figma.
class StudentStatusBadge extends StatelessWidget {
  final bool isActive;
  final bool showReadOnlySuffix;

  const StudentStatusBadge({
    super.key,
    required this.isActive,
    this.showReadOnlySuffix = false,
  });

  @override
  Widget build(BuildContext context) {
    final bg = isActive ? const Color(0xFFDCFCE7) : const Color(0xFFF1F5F9);
    final fg = isActive ? const Color(0xFF15803D) : const Color(0xFF475569);
    final label = isActive
        ? (showReadOnlySuffix ? 'Aktif (Read-Only)' : 'Aktif')
        : (showReadOnlySuffix ? 'Nonaktif (Read-Only)' : 'Nonaktif');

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
          Text(
            label,
            style: GoogleFonts.poppins(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: fg,
            ),
          ),
        ],
      ),
    );
  }
}

/// Pill penanda "Tanpa Kelas" sesuai desain Figma (kuning lembut).
class StudentUnassignedClassBadge extends StatelessWidget {
  const StudentUnassignedClassBadge({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: const Color(0xFFFEF3C7),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        'Tanpa Kelas',
        style: GoogleFonts.poppins(
          fontSize: 11.5,
          fontWeight: FontWeight.w600,
          color: const Color(0xFFB45309),
        ),
      ),
    );
  }
}

/// Halaman Edit Data Siswa (Epic 3 - F3.1) -> PATCH /students/{id}
///
/// Mengikuti desain Figma Edit Data Siswa (halaman penuh dengan sidebar Gema,
/// breadcrumb, kartu form, status read-only, tombol Batal hijau & Simpan biru)
/// sekaligus mempertahankan kompatibilitas parameter `isSidePanel`, `onClose`,
/// dan `onSaved` dari implementasi existing.
class StudentFormPage extends StatefulWidget {
  final StudentItem student;
  final List<ClassOptionItem> classOptions;
  final StudentApiService apiService;
  final bool isSidePanel;
  final VoidCallback? onClose;
  final ValueChanged<StudentItem>? onSaved;
  final StudentUserRole currentRole;
  final String currentUserName;
  final ValueChanged<String>? onSidebarNavigate;

  const StudentFormPage({
    super.key,
    required this.student,
    required this.classOptions,
    required this.apiService,
    this.isSidePanel = false,
    this.onClose,
    this.onSaved,
    this.currentRole = StudentUserRole.admin,
    this.currentUserName = 'Budi Santoso, S.Kom',
    this.onSidebarNavigate,
  });

  @override
  State<StudentFormPage> createState() => _StudentFormPageState();
}

class _StudentFormPageState extends State<StudentFormPage> {
  static const Color _pageBg = Color(0xFFF5F6FA);
  static const Color _borderColor = Color(0xFFE5E7EB);
  static const Color _inputBorder = Color(0xFFD1D5DB);
  static const Color _textDark = Color(0xFF1E1B2E);
  static const Color _textMuted = Color(0xFF6B7280);
  static const Color _primaryBlueBtn = Color(0xFF1D5CE5);
  static const Color _cancelGreenBtn = Color(0xFF39C94A);
  static const Color _dangerRed = Color(0xFFDC2626);

  late final TextEditingController _nameController;
  late final TextEditingController _nisnController;

  late StudentItem _currentStudent;
  int? _selectedClassId;
  bool _isSaving = false;
  bool _isReloading = false;

  String? _nameError;
  String? _nisnError;
  String? _classError;
  String? _bannerError;
  bool _isStaleDataError = false;

  bool get _isDirty {
    return _nameController.text.trim() != _currentStudent.name.trim() ||
        _nisnController.text.trim() != _currentStudent.nisn.trim() ||
        _selectedClassId != _currentStudent.classId;
  }

  @override
  void initState() {
    super.initState();
    _currentStudent = widget.student;
    _nameController = TextEditingController(text: _currentStudent.name);
    _nisnController = TextEditingController(text: _currentStudent.nisn);
    _selectedClassId = _currentStudent.classId;
  }

  @override
  void didUpdateWidget(covariant StudentFormPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.student.id != widget.student.id ||
        oldWidget.student.updatedAt != widget.student.updatedAt) {
      _applyStudentToForm(widget.student);
    }
  }

  void _applyStudentToForm(StudentItem student) {
    _currentStudent = student;
    _nameController.text = student.name;
    _nisnController.text = student.nisn;
    _selectedClassId = student.classId;
    _nameError = null;
    _nisnError = null;
    _classError = null;
    _bannerError = null;
    _isStaleDataError = false;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _nisnController.dispose();
    super.dispose();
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

  Future<void> _handleCancel() async {
    if (_isSaving) return;

    if (_isDirty) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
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

    if (widget.isSidePanel && widget.onClose != null) {
      widget.onClose!();
    } else if (Navigator.canPop(context)) {
      Navigator.pop(context);
    }
  }

  Future<void> _reloadLatestStudent() async {
    setState(() {
      _isReloading = true;
    });

    try {
      final latest = await widget.apiService.getStudentById(
        _currentStudent.id,
        actorRole: widget.currentRole,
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
        _bannerError = e.message;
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
    if (_isSaving) return;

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
        id: _currentStudent.id,
        name: name,
        nisn: nisn,
        classId: _selectedClassId,
        unassignClass: _selectedClassId == null,
        updatedAt: _currentStudent.updatedAt,
      );

      if (!mounted) return;
      if (widget.isSidePanel && widget.onSaved != null) {
        widget.onSaved!(updated);
      } else {
        Navigator.pop(context, updated);
      }
    } on StudentApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _isSaving = false;
        if (e.field == 'name') {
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
        _bannerError = 'Gagal menyimpan perubahan ke server.';
      });
    }
  }

  void _handleSidebarTap(String menu) {
    if (menu == AppSidebar.menuDataSiswa) {
      _handleCancel();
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
    if (widget.isSidePanel) {
      return Container(
        color: Colors.white,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(22),
          child: _buildFormCardContent(),
        ),
      );
    }

    return LayoutBuilder(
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
                        'Edit Data Siswa',
                      ],
                      clickableBreadcrumbs: {'Data Siswa': _handleCancel},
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
                            // Link kembali ke daftar siswa
                            InkWell(
                              borderRadius: BorderRadius.circular(6),
                              onTap: _handleCancel,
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

                            // Judul & Subjudul halaman sesuai Figma
                            Text(
                              'Edit Data Siswa',
                              style: GoogleFonts.poppins(
                                fontSize: 24,
                                fontWeight: FontWeight.w700,
                                color: _textDark,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Perbarui nama lengkap, NISN (wajib 10 digit), dan penempatan kelas siswa.',
                              style: GoogleFonts.poppins(
                                fontSize: 13,
                                color: _textMuted,
                              ),
                            ),
                            const SizedBox(height: 22),

                            // Kartu Form Edit (left-aligned maxWidth 680 sesuai Figma)
                            ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 680),
                              child: Container(
                                width: double.infinity,
                                padding: const EdgeInsets.all(24),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(color: _borderColor),
                                ),
                                child: _buildFormCardContent(),
                              ),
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
    );
  }

  Widget _buildFormCardContent() {
    final activeClasses =
        widget.classOptions.where((c) => c.isActive).toList();
    final hasCurrentClassInActive = _selectedClassId == null ||
        activeClasses.any((c) => c.id == _selectedClassId);
    final effectiveDropdownValue =
        hasCurrentClassInActive ? _selectedClassId : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (_bannerError != null) ...[
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            margin: const EdgeInsets.only(bottom: 18),
            decoration: BoxDecoration(
              color: const Color(0xFFFEF2F2),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: const Color(0xFFFECACA)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  Icons.error_outline_rounded,
                  size: 18,
                  color: _dangerRed,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _bannerError!,
                        style: GoogleFonts.poppins(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w500,
                          color: _dangerRed,
                        ),
                      ),
                      if (_isStaleDataError) ...[
                        const SizedBox(height: 8),
                        OutlinedButton.icon(
                          onPressed: _isReloading ? null : _reloadLatestStudent,
                          icon: const Icon(Icons.refresh_rounded, size: 15),
                          label: Text(
                            _isReloading
                                ? 'Memuat ulang...'
                                : 'Muat Ulang Data Terbaru',
                            style: GoogleFonts.poppins(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: _dangerRed,
                            side: const BorderSide(color: Color(0xFFFCA5A5)),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 6,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(6),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],

        // 1. Nama Lengkap Siswa *
        _buildFieldLabel('Nama Lengkap Siswa', required: true),
        const SizedBox(height: 8),
        _buildTextField(
          controller: _nameController,
          hintText: 'Masukkan nama lengkap siswa',
          hasError: _nameError != null,
          onChanged: (val) {
            if (_nameError != null && val.trim().isNotEmpty) {
              setState(() => _nameError = null);
            }
          },
        ),
        const SizedBox(height: 6),
        Text(
          'Sesuai akta kelahiran atau ijazah terakhir.',
          style: GoogleFonts.poppins(fontSize: 11.5, color: _textMuted),
        ),
        if (_nameError != null) _buildErrorText(_nameError!),
        const SizedBox(height: 20),

        // 2. NISN *
        _buildFieldLabel('NISN', required: true),
        const SizedBox(height: 8),
        _buildTextField(
          controller: _nisnController,
          hintText: '10 digit angka NISN',
          keyboardType: TextInputType.number,
          hasError: _nisnError != null,
          tabularNumbers: true,
          inputFormatters: [
            FilteringTextInputFormatter.digitsOnly,
            LengthLimitingTextInputFormatter(10),
          ],
          onChanged: _validateNisnRealtime,
        ),
        const SizedBox(height: 6),
        Text(
          'NISN wajib terdiri dari tepat 10 digit angka.',
          style: GoogleFonts.poppins(fontSize: 11.5, color: _textMuted),
        ),
        if (_nisnError != null) _buildErrorText(_nisnError!),
        const SizedBox(height: 20),

        // 3. Kelas
        _buildFieldLabel('Kelas', required: false),
        const SizedBox(height: 8),
        Container(
          height: 44,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: _classError != null ? _dangerRed : _inputBorder,
            ),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<int?>(
              value: effectiveDropdownValue,
              isExpanded: true,
              icon: const Icon(
                Icons.keyboard_arrow_down_rounded,
                size: 20,
                color: _textMuted,
              ),
              style: GoogleFonts.poppins(fontSize: 13, color: _textDark),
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
              ],
              onChanged: _isSaving
                  ? null
                  : (val) => setState(() {
                        _selectedClassId = val;
                        _classError = null;
                      }),
            ),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          'Pilih "Tanpa Kelas" apabila siswa keluar dari kelas atau belum ditempatkan.',
          style: GoogleFonts.poppins(fontSize: 11.5, color: _textMuted),
        ),
        if (_classError != null) _buildErrorText(_classError!),

        // Catatan info KS-44 saat memilih Tanpa Kelas
        if (_selectedClassId == null) ...[
          const SizedBox(height: 10),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: const Color(0xFFFFFBEB),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: const Color(0xFFFDE68A)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  Icons.info_outline_rounded,
                  size: 16,
                  color: Color(0xFFD97706),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Info (KS-44): Akun siswa akan dinonaktifkan otomatis oleh sistem apabila tetap tanpa kelas selama 1 bulan.',
                    style: GoogleFonts.poppins(
                      fontSize: 11.5,
                      color: const Color(0xFF92400E),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 22),

        // 4. Box Status Keaktifan Siswa (Read-Only) sesuai Figma
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(
            color: const Color(0xFFF8FAFC),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: const Color(0xFFE2E8F0)),
          ),
          child: Wrap(
            spacing: 12,
            runSpacing: 10,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Status Keaktifan Siswa',
                    style: GoogleFonts.poppins(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: _textDark,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Status aktif/nonaktif tidak dapat diubah dari halaman ini.',
                    style: GoogleFonts.poppins(
                      fontSize: 11.5,
                      color: _textMuted,
                    ),
                  ),
                ],
              ),
              StudentStatusBadge(
                isActive: _currentStudent.isActive,
                showReadOnlySuffix: true,
              ),
            ],
          ),
        ),

        const Padding(
          padding: EdgeInsets.symmetric(vertical: 20),
          child: Divider(height: 1, color: _borderColor),
        ),

        // Tombol Aksi: Batal (hijau Figma) & Simpan (biru Figma)
        Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            ElevatedButton(
              onPressed: _isSaving ? null : _handleCancel,
              style: ElevatedButton.styleFrom(
                backgroundColor: _cancelGreenBtn,
                foregroundColor: Colors.white,
                elevation: 0,
                padding: const EdgeInsets.symmetric(
                  horizontal: 22,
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
                      width: 16,
                      height: 16,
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

  Widget _buildFieldLabel(String label, {required bool required}) {
    return Text.rich(
      TextSpan(
        text: label,
        style: GoogleFonts.poppins(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: _textDark,
        ),
        children: required
            ? const [
                TextSpan(
                  text: ' *',
                  style: TextStyle(color: _dangerRed),
                ),
              ]
            : null,
      ),
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String hintText,
    TextInputType keyboardType = TextInputType.text,
    bool hasError = false,
    bool tabularNumbers = false,
    List<TextInputFormatter>? inputFormatters,
    ValueChanged<String>? onChanged,
  }) {
    return SizedBox(
      height: 44,
      child: TextField(
        controller: controller,
        enabled: !_isSaving,
        keyboardType: keyboardType,
        inputFormatters: inputFormatters,
        onChanged: onChanged,
        style: GoogleFonts.poppins(
          fontSize: 13,
          color: _textDark,
          fontFeatures:
              tabularNumbers ? const [FontFeature.tabularFigures()] : null,
        ),
        decoration: InputDecoration(
          filled: true,
          fillColor: Colors.white,
          hintText: hintText,
          hintStyle: GoogleFonts.poppins(
            fontSize: 12.5,
            color: const Color(0xFF9CA3AF),
          ),
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 11,
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: BorderSide(
              color: hasError ? _dangerRed : _inputBorder,
            ),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: BorderSide(
              color: hasError ? _dangerRed : _primaryBlueBtn,
              width: 1.4,
            ),
          ),
          disabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: const BorderSide(color: _borderColor),
          ),
        ),
      ),
    );
  }

  Widget _buildErrorText(String message) {
    return Padding(
      padding: const EdgeInsets.only(top: 5),
      child: Text(
        message,
        style: GoogleFonts.poppins(
          fontSize: 11.5,
          fontWeight: FontWeight.w500,
          color: _dangerRed,
        ),
      ),
    );
  }
}
