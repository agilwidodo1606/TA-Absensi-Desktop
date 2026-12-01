import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../services/class_service.dart';
import '../widgets/app_sidebar.dart';
import '../widgets/master_data_top_bar.dart';
import 'access_denied_page.dart';

/// Halaman Tambah & Edit Kelas (Epic 3 - F3.3) -> POST /classes & PATCH /classes/{id}
///
/// Satu file yang mendukung dua mode sesuai Figma + PRD F3.3:
/// - **Mode Tambah** (`classItem == null`): Nama Kelas *, Tingkat *, Tahun Ajaran * (aktif),
///   Toggle Status Aktif.
/// - **Mode Edit** (`classItem != null`): Tambahan box read-only Wali Kelas & Jumlah Anggota
///   serta kartu kanan `Anggota Siswa (Read-Only)` sesuai Figma.
class ClassFormPage extends StatefulWidget {
  final ClassItem? classItem;
  final ClassApiService apiService;
  final List<AcademicYearOption> academicYearOptions;
  final ClassUserRole currentRole;
  final String currentUserName;
  final ValueChanged<String>? onSidebarNavigate;

  const ClassFormPage({
    super.key,
    this.classItem,
    required this.apiService,
    required this.academicYearOptions,
    this.currentRole = ClassUserRole.admin,
    this.currentUserName = 'Budi Santoso, S.Kom',
    this.onSidebarNavigate,
  });

  bool get isEditMode => classItem != null;

  @override
  State<ClassFormPage> createState() => _ClassFormPageState();
}

class _ClassFormPageState extends State<ClassFormPage> {
  static const Color _pageBg = Color(0xFFF5F6FA);
  static const Color _borderColor = Color(0xFFE5E7EB);
  static const Color _inputBorder = Color(0xFFD1D5DB);
  static const Color _textDark = Color(0xFF1E1B2E);
  static const Color _textMuted = Color(0xFF6B7280);
  static const Color _primaryBlueBtn = Color(0xFF1D5CE5);
  static const Color _cancelGreenBtn = Color(0xFF39C94A);
  static const Color _dangerRed = Color(0xFFDC2626);

  late final TextEditingController _nameController;
  ClassItem? _currentClass;

  int? _selectedGradeLevel;
  int? _selectedAcademicYearId;
  bool _isActive = true;

  bool _isSaving = false;
  bool _isReloading = false;

  String? _nameError;
  String? _gradeError;
  String? _yearError;
  String? _bannerError;
  bool _isStaleDataError = false;

  bool get _isEditMode => widget.isEditMode;

  bool get _isDirty {
    if (_isEditMode) {
      final orig = _currentClass!;
      return _nameController.text.trim() != orig.name.trim() ||
          _selectedGradeLevel != orig.gradeLevel ||
          _selectedAcademicYearId != orig.academicYearId ||
          _isActive != orig.isActive;
    }
    return _nameController.text.trim().isNotEmpty ||
        _selectedGradeLevel != null ||
        !_isActive;
  }

  @override
  void initState() {
    super.initState();
    _currentClass = widget.classItem;
    _nameController = TextEditingController(text: _currentClass?.name ?? '');
    if (_currentClass != null) {
      _selectedGradeLevel = _currentClass!.gradeLevel;
      _selectedAcademicYearId = _currentClass!.academicYearId;
      _isActive = _currentClass!.isActive;
    } else {
      final activeYears =
          widget.academicYearOptions.where((y) => y.isActive).toList();
      _selectedAcademicYearId =
          activeYears.isNotEmpty ? activeYears.first.id : null;
      _isActive = true;
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _reloadLatestClass() async {
    if (_currentClass == null) return;
    setState(() => _isReloading = true);
    try {
      final latest = await widget.apiService.getClassById(
        _currentClass!.id,
        actorRole: widget.currentRole,
      );
      if (!mounted) return;
      setState(() {
        _currentClass = latest;
        _nameController.text = latest.name;
        _selectedGradeLevel = latest.gradeLevel;
        _selectedAcademicYearId = latest.academicYearId;
        _isActive = latest.isActive;
        _nameError = null;
        _gradeError = null;
        _yearError = null;
        _bannerError = null;
        _isStaleDataError = false;
        _isReloading = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Data kelas terbaru berhasil dimuat ulang.',
            style: GoogleFonts.poppins(fontSize: 12.5),
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } on ClassApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _isReloading = false;
        _bannerError = e.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isReloading = false;
        _bannerError = 'Gagal memuat ulang data kelas terbaru.';
      });
    }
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
            'Perubahan pada data kelas belum disimpan. Yakin ingin meninggalkan halaman ini?',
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
      Navigator.pop(context);
    }
  }

  Future<void> _handleSave() async {
    if (_isSaving) return;

    final name = _nameController.text.trim();
    String? nameErr;
    String? gradeErr;
    String? yearErr;

    if (name.isEmpty) {
      nameErr = 'Nama kelas wajib diisi';
    }
    if (_selectedGradeLevel == null) {
      gradeErr = 'Tingkat wajib dipilih';
    }
    if (_selectedAcademicYearId == null) {
      yearErr = 'Tahun ajaran wajib dipilih';
    }

    setState(() {
      _nameError = nameErr;
      _gradeError = gradeErr;
      _yearError = yearErr;
      _bannerError = null;
      _isStaleDataError = false;
    });

    if (nameErr != null || gradeErr != null || yearErr != null) return;

    setState(() => _isSaving = true);

    try {
      final ClassItem result;
      if (_isEditMode) {
        result = await widget.apiService.updateClass(
          id: _currentClass!.id,
          name: name,
          gradeLevel: _selectedGradeLevel,
          academicYearId: _selectedAcademicYearId,
          isActive: _isActive,
          updatedAt: _currentClass!.updatedAt,
          actorRole: widget.currentRole,
        );
      } else {
        result = await widget.apiService.createClass(
          name: name,
          gradeLevel: _selectedGradeLevel,
          academicYearId: _selectedAcademicYearId,
          isActive: _isActive,
          actorRole: widget.currentRole,
        );
      }

      if (!mounted) return;
      Navigator.pop(context, result);
    } on ClassApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _isSaving = false;
        if (e.field == 'name') {
          _nameError = e.message;
        } else if (e.field == 'grade_level') {
          _gradeError = e.message;
        } else if (e.field == 'academic_year_id') {
          _yearError = e.message;
        } else {
          _bannerError = e.message;
          _isStaleDataError = e.isStaleData;
        }
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isSaving = false;
        _bannerError = 'Gagal menyimpan data kelas ke server.';
      });
    }
  }

  void _handleSidebarTap(String menu) {
    if (menu == AppSidebar.menuDataKelas) {
      _handleCancel();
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
    if (!widget.currentRole.canManageClass) {
      return AccessDeniedPage(
        customMessage:
            'Role "${widget.currentRole.badgeLabel}" tidak memiliki izin untuk mengelola form Data Kelas (403 Forbidden).',
        onBackToDashboard: () {
          if (Navigator.canPop(context)) {
            Navigator.of(context).pop();
          } else {
            Navigator.pushReplacementNamed(context, '/beranda');
          }
        },
      );
    }

    final pageTitle = _isEditMode
        ? 'Ubah Kelas — ${_currentClass!.name}'
        : 'Tambah Kelas';
    final breadcrumbTitle = _isEditMode ? 'Ubah Kelas' : 'Tambah Kelas';
    final pageSubtitle = _isEditMode
        ? 'Perbarui data rombongan belajar. Wali kelas dan daftar anggota siswa ditampilkan secara read-only.'
        : 'Tambahkan rombongan belajar baru untuk tahun ajaran aktif.';

    return LayoutBuilder(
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
                      breadcrumbs: ['Master Data', 'Data Kelas', breadcrumbTitle],
                      clickableBreadcrumbs: {'Data Kelas': _handleCancel},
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

                            Text(
                              pageTitle,
                              style: GoogleFonts.poppins(
                                fontSize: 24,
                                fontWeight: FontWeight.w700,
                                color: _textDark,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              pageSubtitle,
                              style: GoogleFonts.poppins(
                                fontSize: 13,
                                color: _textMuted,
                              ),
                            ),
                            const SizedBox(height: 22),

                            // Mode Edit: 2 kolom (Form kiri + Anggota Siswa Read-Only kanan sesuai Figma)
                            // Mode Tambah: 1 kolom form card (maxWidth 700)
                            if (_isEditMode && isWide)
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(
                                    flex: 7,
                                    child: _buildFormCard(isWide),
                                  ),
                                  const SizedBox(width: 20),
                                  Expanded(
                                    flex: 4,
                                    child: _buildReadOnlyMembersCard(),
                                  ),
                                ],
                              )
                            else if (_isEditMode)
                              Column(
                                children: [
                                  _buildFormCard(isWide),
                                  const SizedBox(height: 16),
                                  _buildReadOnlyMembersCard(),
                                ],
                              )
                            else
                              ConstrainedBox(
                                constraints:
                                    const BoxConstraints(maxWidth: 700),
                                child: _buildFormCard(isWide),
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

  Widget _buildFormCard(bool isWide) {
    // Dropdown Tahun Ajaran hanya menampilkan tahun ajaran aktif
    final availableYears =
        widget.academicYearOptions.where((y) => y.isActive).toList();

    final gradeDropdown = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildFieldLabel('Tingkat', required: true),
        const SizedBox(height: 8),
        Container(
          height: 44,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: _gradeError != null ? _dangerRed : _inputBorder,
            ),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<int>(
              value: _selectedGradeLevel,
              isExpanded: true,
              hint: Text(
                'Pilih Tingkat',
                style: GoogleFonts.poppins(
                  fontSize: 12.5,
                  color: const Color(0xFF9CA3AF),
                ),
              ),
              icon: const Icon(
                Icons.keyboard_arrow_down_rounded,
                size: 20,
                color: _textMuted,
              ),
              style: GoogleFonts.poppins(fontSize: 13, color: _textDark),
              items: const [
                DropdownMenuItem(value: 10, child: Text('10')),
                DropdownMenuItem(value: 11, child: Text('11')),
                DropdownMenuItem(value: 12, child: Text('12')),
              ],
              onChanged: _isSaving
                  ? null
                  : (val) => setState(() {
                        _selectedGradeLevel = val;
                        _gradeError = null;
                      }),
            ),
          ),
        ),
        if (_gradeError != null) _buildErrorText(_gradeError!),
      ],
    );

    final yearDropdown = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildFieldLabel('Tahun Ajaran', required: true),
        const SizedBox(height: 8),
        Container(
          height: 44,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: _yearError != null ? _dangerRed : _inputBorder,
            ),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<int>(
              value: availableYears.any((y) => y.id == _selectedAcademicYearId)
                  ? _selectedAcademicYearId
                  : null,
              isExpanded: true,
              hint: Text(
                'Pilih Tahun Ajaran',
                style: GoogleFonts.poppins(
                  fontSize: 12.5,
                  color: const Color(0xFF9CA3AF),
                ),
              ),
              icon: const Icon(
                Icons.keyboard_arrow_down_rounded,
                size: 20,
                color: _textMuted,
              ),
              style: GoogleFonts.poppins(fontSize: 13, color: _textDark),
              items: availableYears
                  .map(
                    (y) => DropdownMenuItem<int>(
                      value: y.id,
                      child: Text(y.dropdownLabel),
                    ),
                  )
                  .toList(),
              onChanged: _isSaving
                  ? null
                  : (val) => setState(() {
                        _selectedAcademicYearId = val;
                        _yearError = null;
                      }),
            ),
          ),
        ),
        if (_yearError != null) _buildErrorText(_yearError!),
      ],
    );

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
                            onPressed: _isReloading ? null : _reloadLatestClass,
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

          // 1. Nama Kelas *
          _buildFieldLabel('Nama Kelas', required: true),
          const SizedBox(height: 8),
          SizedBox(
            height: 44,
            child: TextField(
              controller: _nameController,
              enabled: !_isSaving,
              onChanged: (val) {
                if (_nameError != null && val.trim().isNotEmpty) {
                  setState(() => _nameError = null);
                }
              },
              style: GoogleFonts.poppins(fontSize: 13, color: _textDark),
              decoration: InputDecoration(
                filled: true,
                fillColor: Colors.white,
                hintText: 'Contoh: X RPL 1',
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
                    color: _nameError != null ? _dangerRed : _inputBorder,
                  ),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: BorderSide(
                    color: _nameError != null ? _dangerRed : _primaryBlueBtn,
                    width: 1.4,
                  ),
                ),
              ),
            ),
          ),
          if (_nameError != null) _buildErrorText(_nameError!),
          const SizedBox(height: 20),

          // 2. Tingkat * & Tahun Ajaran *
          if (isWide)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: gradeDropdown),
                const SizedBox(width: 16),
                Expanded(child: yearDropdown),
              ],
            )
          else
            Column(
              children: [
                gradeDropdown,
                const SizedBox(height: 16),
                yearDropdown,
              ],
            ),
          const SizedBox(height: 20),

          // 3. Toggle Status Aktif (wajib per PRD F3.3)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Status Aktif',
                        style: GoogleFonts.poppins(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: _textDark,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        _isActive
                            ? 'Aktif — Kelas muncul pada pilihan penempatan siswa & jadwal.'
                            : 'Nonaktif — Disembunyikan dari dropdown aktif tanpa menghapus riwayat.',
                        style: GoogleFonts.poppins(
                          fontSize: 11.5,
                          color: _textMuted,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Switch(
                  value: _isActive,
                  activeTrackColor: _primaryBlueBtn,
                  onChanged: _isSaving
                      ? null
                      : (val) => setState(() => _isActive = val),
                ),
              ],
            ),
          ),

          // 4. Box Read-Only Wali Kelas & Jumlah Anggota (khusus Mode Edit sesuai Figma)
          if (_isEditMode && _currentClass != null) ...[
            const SizedBox(height: 18),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(
                              Icons.lock_outline_rounded,
                              size: 13,
                              color: _textMuted,
                            ),
                            const SizedBox(width: 5),
                            Text(
                              'Wali Kelas (Read-Only)',
                              style: GoogleFonts.poppins(
                                fontSize: 11.5,
                                color: _textMuted,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          _currentClass!.waliKelasName ?? 'Belum ditentukan',
                          style: GoogleFonts.poppins(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: _textDark,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Diatur di Manajemen Wali Kelas',
                          style: GoogleFonts.poppins(
                            fontSize: 10.5,
                            color: const Color(0xFF9CA3AF),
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
                          'Jumlah Anggota Kelas (Read-Only)',
                          style: GoogleFonts.poppins(
                            fontSize: 11.5,
                            color: _textMuted,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${_currentClass!.studentCount} Siswa',
                          style: GoogleFonts.poppins(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: _textDark,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],

          const Padding(
            padding: EdgeInsets.symmetric(vertical: 20),
            child: Divider(height: 1, color: _borderColor),
          ),

          // Footer Buttons: Batal (hijau) & Simpan (biru) sesuai Figma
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
                onPressed: _isSaving ? null : _handleSave,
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
      ),
    );
  }

  /// Kartu kanan di Mode Edit sesuai Figma: `Anggota Siswa (Read-Only)`.
  Widget _buildReadOnlyMembersCard() {
    final item = _currentClass!;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Anggota Siswa (Read-Only)',
            style: GoogleFonts.poppins(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: _textDark,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Daftar siswa terdaftar di kelas ini (${item.studentCount} siswa).',
            style: GoogleFonts.poppins(fontSize: 12, color: _textMuted),
          ),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 14),
            child: Divider(height: 1, color: Color(0xFFF1F5F9)),
          ),
          if (item.members.isEmpty)
            Text(
              'Belum ada anggota siswa di kelas ini.',
              style: GoogleFonts.poppins(
                fontSize: 12.5,
                color: _textMuted,
                fontStyle: FontStyle.italic,
              ),
            )
          else
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: item.members.length,
              separatorBuilder: (_, __) => const Divider(
                height: 18,
                color: Color(0xFFF1F5F9),
              ),
              itemBuilder: (context, idx) {
                final m = item.members[idx];
                return Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        m.name,
                        style: GoogleFonts.poppins(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: _textDark,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      m.nisn,
                      style: GoogleFonts.poppins(
                        fontSize: 12,
                        color: _textMuted,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                );
              },
            ),
        ],
      ),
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
