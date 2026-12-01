import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../services/academic_year_service.dart';
import '../widgets/app_sidebar.dart';
import '../widgets/master_data_top_bar.dart';
import 'access_denied_page.dart';

/// Halaman Tambah & Edit Tahun Ajaran (Epic 3 - F3.5)
/// -> `POST /academic-years` (Admin only) & `PATCH /academic-years/{id}` (Admin/Waka Kurikulum)
///
/// Sesuai desain Figma + PRD F3.5:
/// - 2-column form: Nama Tahun Ajaran *, Semester Aktif *, Tanggal Mulai *, Tanggal Selesai (opsional)
/// - Peringatan Edge Case E2 saat Admin membuka form Tambah padahal sudah ada Tahun Ajaran aktif
/// - Kotak kuning "Jadikan Tahun Ajaran Aktif" yang menegaskan hanya 1 tahun ajaran aktif
/// - Tombol `Batal` (hijau, dirty-form confirmation) & `Simpan` (biru)
/// - Penanganan `409 STALE_DATA` + tombol muat ulang
class AcademicYearFormPage extends StatefulWidget {
  final AcademicYearItem? academicYear;
  final String? currentActiveYearName;
  final AcademicYearApiService apiService;
  final AcademicYearUserRole currentRole;
  final String currentUserName;
  final ValueChanged<String>? onSidebarNavigate;

  const AcademicYearFormPage({
    super.key,
    this.academicYear,
    this.currentActiveYearName,
    required this.apiService,
    this.currentRole = AcademicYearUserRole.admin,
    this.currentUserName = 'Budi Santoso, S.Kom',
    this.onSidebarNavigate,
  });

  bool get isEditMode => academicYear != null;

  @override
  State<AcademicYearFormPage> createState() => _AcademicYearFormPageState();
}

class _AcademicYearFormPageState extends State<AcademicYearFormPage> {
  static const Color _pageBg = Color(0xFFF5F6FA);
  static const Color _borderColor = Color(0xFFE5E7EB);
  static const Color _inputBorder = Color(0xFFD1D5DB);
  static const Color _textDark = Color(0xFF1E1B2E);
  static const Color _textMuted = Color(0xFF6B7280);
  static const Color _primaryBlueBtn = Color(0xFF1D5CE5);
  static const Color _cancelGreenBtn = Color(0xFF39C94A);
  static const Color _dangerRed = Color(0xFFDC2626);
  static const Color _warnBg = Color(0xFFFEF9E7);
  static const Color _warnBorder = Color(0xFFF59E0B);
  static const Color _warnText = Color(0xFF92400E);

  late final TextEditingController _nameController;
  AcademicYearItem? _currentYear;
  late AcademicSemester _selectedSemester;
  late DateTime _startDate;
  DateTime? _endDate;
  bool _isActive = true;

  bool _isSaving = false;
  bool _isReloading = false;
  String? _nameError;
  String? _endDateError;
  String? _bannerError;
  bool _isStaleDataError = false;

  bool get _isEditMode => widget.isEditMode;

  bool get _isDirty {
    if (_isEditMode) {
      final orig = _currentYear!;
      return _nameController.text.trim() != orig.name.trim() ||
          _selectedSemester != orig.activeSemester ||
          _startDate != orig.startDate ||
          _endDate != orig.endDate ||
          _isActive != orig.isActive;
    }
    return _nameController.text.trim().isNotEmpty || _endDate != null;
  }

  @override
  void initState() {
    super.initState();
    _currentYear = widget.academicYear;
    _nameController = TextEditingController(text: _currentYear?.name ?? '');
    _selectedSemester =
        _currentYear?.activeSemester ?? AcademicSemester.semester1;
    _startDate = _currentYear?.startDate ?? DateTime(2026, 7, 13);
    _endDate = _currentYear?.endDate;
    _isActive = _currentYear?.isActive ?? (widget.currentActiveYearName == null);
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _pickStartDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _startDate,
      firstDate: DateTime(2020, 1, 1),
      lastDate: DateTime(2040, 12, 31),
    );
    if (picked != null && mounted) {
      setState(() {
        _startDate = picked;
        if (_endDate != null && _endDate!.isBefore(_startDate)) {
          _endDateError = 'Tanggal selesai tidak boleh sebelum tanggal mulai';
        } else {
          _endDateError = null;
        }
      });
    }
  }

  Future<void> _pickEndDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _endDate ?? _startDate.add(const Duration(days: 150)),
      firstDate: DateTime(2020, 1, 1),
      lastDate: DateTime(2040, 12, 31),
    );
    if (picked != null && mounted) {
      setState(() {
        _endDate = picked;
        _endDateError = picked.isBefore(_startDate)
            ? 'Tanggal selesai tidak boleh sebelum tanggal mulai'
            : null;
      });
    }
  }

  Future<void> _reloadLatestAcademicYear() async {
    if (_currentYear == null) return;
    setState(() => _isReloading = true);
    try {
      final latest = await widget.apiService.getAcademicYearById(
        _currentYear!.id,
        actorRole: widget.currentRole,
      );
      if (!mounted) return;
      setState(() {
        _currentYear = latest;
        _nameController.text = latest.name;
        _selectedSemester = latest.activeSemester;
        _startDate = latest.startDate;
        _endDate = latest.endDate;
        _isActive = latest.isActive;
        _nameError = null;
        _endDateError = null;
        _bannerError = null;
        _isStaleDataError = false;
        _isReloading = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Data tahun ajaran terbaru berhasil dimuat ulang.',
            style: GoogleFonts.poppins(fontSize: 12.5),
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } on AcademicYearApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _isReloading = false;
        _bannerError = e.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isReloading = false;
        _bannerError = 'Gagal memuat ulang data tahun ajaran terbaru.';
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
            'Perubahan pada data tahun ajaran belum disimpan. Yakin ingin meninggalkan halaman ini?',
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
    String? endErr;

    if (name.isEmpty) {
      nameErr = 'Nama tahun ajaran wajib diisi';
    }
    if (_endDate != null && _endDate!.isBefore(_startDate)) {
      endErr = 'Tanggal selesai tidak boleh sebelum tanggal mulai';
    }

    setState(() {
      _nameError = nameErr;
      _endDateError = endErr;
      _bannerError = null;
      _isStaleDataError = false;
    });

    if (nameErr != null || endErr != null) return;

    setState(() => _isSaving = true);

    try {
      final AcademicYearItem result;
      if (_isEditMode) {
        result = await widget.apiService.updateAcademicYear(
          id: _currentYear!.id,
          name: name,
          activeSemester: _selectedSemester,
          startDate: _startDate,
          endDate: _endDate,
          isActive: _isActive,
          updatedAt: _currentYear!.updatedAt,
          actorRole: widget.currentRole,
        );
      } else {
        result = await widget.apiService.createAcademicYear(
          name: name,
          activeSemester: _selectedSemester,
          startDate: _startDate,
          endDate: _endDate,
          isActive: _isActive,
          actorRole: widget.currentRole,
        );
      }

      if (!mounted) return;
      Navigator.pop(context, result);
    } on AcademicYearApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _isSaving = false;
        if (e.field == 'name') {
          _nameError = e.message;
        } else if (e.field == 'end_date') {
          _endDateError = e.message;
        } else {
          _bannerError = e.message;
          _isStaleDataError = e.isStaleData;
        }
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isSaving = false;
        _bannerError = 'Gagal menyimpan data tahun ajaran ke server.';
      });
    }
  }

  void _handleSidebarTap(String menu) {
    if (menu == AppSidebar.menuTahunAjaran) {
      _handleCancel();
      return;
    }
    if (widget.onSidebarNavigate != null) {
      widget.onSidebarNavigate!(menu);
    } else if (menu == AppSidebar.menuDataSiswa) {
      Navigator.pushReplacementNamed(context, '/data-siswa');
    } else if (menu == AppSidebar.menuDataGuru) {
      Navigator.pushReplacementNamed(context, '/data-guru');
    } else if (menu == AppSidebar.menuDataKelas) {
      Navigator.pushReplacementNamed(context, '/data-kelas');
    } else if (menu == AppSidebar.menuMataPelajaran) {
      Navigator.pushReplacementNamed(context, '/mata-pelajaran');
    } else if (menu == AppSidebar.menuManajemenAkun) {
      Navigator.pushReplacementNamed(context, '/manajemen-akun');
    } else if (menu == AppSidebar.menuHakAkses) {
      Navigator.pushNamed(context, '/403');
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool canOpenPage = widget.currentRole.canViewAcademicYear &&
        (_isEditMode || widget.currentRole.canCreateOrDeleteAcademicYear);
    if (!canOpenPage) {
      return AccessDeniedPage(
        customMessage: _isEditMode
            ? 'Role "${widget.currentRole.badgeLabel}" tidak memiliki izin untuk mengakses Data Master Tahun Ajaran (403 Forbidden).'
            : 'Role "${widget.currentRole.badgeLabel}" tidak memiliki izin untuk menambah Tahun Ajaran (403 Forbidden).',
        onBackToDashboard: () {
          if (Navigator.canPop(context)) {
            Navigator.of(context).pop();
          }
        },
      );
    }

    final editName = _currentYear?.name.trim() ?? '';
    final pageHeading = _isEditMode
        ? (editName.isEmpty
              ? 'Ubah Tahun Ajaran'
              : 'Ubah Tahun Ajaran — $editName')
        : 'Tambah Tahun Ajaran';
    final breadcrumbTitle = pageHeading;

    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth >= 960;
        final isCompact = constraints.maxWidth < 680;

        return Scaffold(
          backgroundColor: _pageBg,
          drawer: isWide
              ? null
              : AppSidebarDrawer(
                  selectedMenu: AppSidebar.menuTahunAjaran,
                  onSelectMenu: _handleSidebarTap,
                ),
          body: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (isWide)
                SizedBox(
                  width: AppSidebar.sidebarWidth,
                  child: AppSidebar(
                    selectedMenu: AppSidebar.menuTahunAjaran,
                    onSelectMenu: _handleSidebarTap,
                  ),
                ),
              Expanded(
                child: Column(
                  children: [
                    MasterDataTopBar(
                      isWide: isWide,
                      breadcrumbs: ['Master Data', 'Tahun Ajaran', breadcrumbTitle],
                      clickableBreadcrumbs: {'Tahun Ajaran': _handleCancel},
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
                                      'Kembali ke Daftar Tahun Ajaran',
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
                              pageHeading,
                              style: GoogleFonts.poppins(
                                fontSize: 24,
                                fontWeight: FontWeight.w700,
                                color: _textDark,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Hanya satu tahun ajaran yang boleh aktif pada satu waktu. Mengaktifkan tahun ajaran baru otomatis menonaktifkan tahun ajaran sebelumnya.',
                              style: GoogleFonts.poppins(
                                fontSize: 13,
                                color: _textMuted,
                              ),
                            ),
                            const SizedBox(height: 22),

                            ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 740),
                              child: Container(
                                width: double.infinity,
                                padding: const EdgeInsets.all(24),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(color: _borderColor),
                                ),
                                child: _buildFormContent(isCompact),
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

  Widget _buildFormContent(bool isCompact) {
    final showE2Warning = !_isEditMode && widget.currentActiveYearName != null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // PRD F3.5 Edge Case E2: peringatan tegas saat sudah ada tahun ajaran aktif
        if (showE2Warning) ...[
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(13),
            margin: const EdgeInsets.only(bottom: 18),
            decoration: BoxDecoration(
              color: const Color(0xFFFFF7ED),
              borderRadius: BorderRadius.circular(9),
              border: Border.all(color: const Color(0xFFFDBA74)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  Icons.warning_amber_rounded,
                  size: 19,
                  color: Color(0xFFC2410C),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Peringatan Setup/Pemulihan: Tahun ajaran "${widget.currentActiveYearName}" sudah aktif berjalan. Jalur normal pembuatan tahun ajaran baru adalah tombol Next Semester / Naik Kelas di Epic 10. Lanjutkan hanya untuk kasus pemulihan data.',
                    style: GoogleFonts.poppins(
                      fontSize: 12,
                      color: const Color(0xFF9A3412),
                      height: 1.45,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],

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
                          onPressed:
                              _isReloading ? null : _reloadLatestAcademicYear,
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

        // Baris 1: Nama Tahun Ajaran * | Semester Aktif *
        _buildResponsiveTwoColumns(
          isCompact: isCompact,
          left: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildFieldLabel('Nama Tahun Ajaran', required: true),
              const SizedBox(height: 8),
              SizedBox(
                height: 44,
                child: TextField(
                  controller: _nameController,
                  enabled: !_isSaving,
                  onChanged: (val) {
                    setState(() {
                      _nameError = val.trim().isEmpty
                          ? 'Nama tahun ajaran wajib diisi'
                          : null;
                    });
                  },
                  style: GoogleFonts.poppins(
                    fontSize: 13,
                    color: _textDark,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                  decoration: InputDecoration(
                    filled: true,
                    fillColor: Colors.white,
                    hintText: 'Contoh: 2026/2027',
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
                        color:
                            _nameError != null ? _dangerRed : _primaryBlueBtn,
                        width: 1.4,
                      ),
                    ),
                  ),
                ),
              ),
              if (_nameError != null) _buildErrorText(_nameError!),
            ],
          ),
          right: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildFieldLabel('Semester Aktif', required: true),
              const SizedBox(height: 8),
              Container(
                height: 44,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: _inputBorder),
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<AcademicSemester>(
                    value: _selectedSemester,
                    isExpanded: true,
                    icon: const Icon(
                      Icons.keyboard_arrow_down_rounded,
                      size: 18,
                      color: _textMuted,
                    ),
                    style: GoogleFonts.poppins(
                      fontSize: 13,
                      color: _textDark,
                    ),
                    items: AcademicSemester.values
                        .map(
                          (sem) => DropdownMenuItem(
                            value: sem,
                            child: Text(sem.displayLabel),
                          ),
                        )
                        .toList(),
                    onChanged: _isSaving
                        ? null
                        : (val) {
                            if (val != null) {
                              setState(() => _selectedSemester = val);
                            }
                          },
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),

        // Baris 2: Tanggal Mulai (opsional) | Tanggal Selesai (opsional)
        _buildResponsiveTwoColumns(
          isCompact: isCompact,
          left: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildFieldLabel(
                'Tanggal Mulai',
                required: false,
                optionalSuffix: true,
              ),
              const SizedBox(height: 8),
              _buildDatePickerBox(
                valueText: formatDateSlash(_startDate),
                helperText: formatIndonesianDate(_startDate),
                onTap: _isSaving ? null : _pickStartDate,
              ),
            ],
          ),
          right: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildFieldLabel(
                'Tanggal Selesai',
                required: false,
                optionalSuffix: true,
              ),
              const SizedBox(height: 8),
              _buildDatePickerBox(
                valueText: _endDate != null
                    ? formatDateSlash(_endDate!)
                    : 'Pilih tanggal selesai (opsional)',
                isPlaceholder: _endDate == null,
                helperText: _endDate != null
                    ? formatIndonesianDate(_endDate!)
                    : 'Opsional',
                hasError: _endDateError != null,
                onTap: _isSaving ? null : _pickEndDate,
                onClear: _endDate != null && !_isSaving
                    ? () => setState(() {
                          _endDate = null;
                          _endDateError = null;
                        })
                    : null,
              ),
              if (_endDateError != null) _buildErrorText(_endDateError!),
            ],
          ),
        ),
        const SizedBox(height: 20),

        // Toggle "Status Aktif" + kotak peringatan kuning saat diaktifkan
        InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap:
              _isSaving ? null : () => setState(() => _isActive = !_isActive),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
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
                          fontWeight: FontWeight.w700,
                          color: _textDark,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Aktifkan untuk menjadikan tahun ajaran ini berjalan.',
                        style: GoogleFonts.poppins(
                          fontSize: 11.5,
                          color: _textMuted,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Switch.adaptive(
                  value: _isActive,
                  activeTrackColor: _primaryBlueBtn,
                  activeThumbColor: Colors.white,
                  onChanged: _isSaving
                      ? null
                      : (val) => setState(() => _isActive = val),
                ),
              ],
            ),
          ),
        ),
        if (_isActive) ...[
          const SizedBox(height: 10),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: _warnBg,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: _warnBorder),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  Icons.warning_amber_rounded,
                  size: 18,
                  color: _warnText,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Mengaktifkan tahun ajaran ini akan otomatis menonaktifkan tahun ajaran yang sedang aktif.',
                    style: GoogleFonts.poppins(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: _warnText,
                      height: 1.4,
                    ),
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

        // Tombol Batal (hijau) & Simpan (biru) sesuai Figma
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
    );
  }

  Widget _buildResponsiveTwoColumns({
    required bool isCompact,
    required Widget left,
    required Widget right,
  }) {
    if (isCompact) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          left,
          const SizedBox(height: 16),
          right,
        ],
      );
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: left),
        const SizedBox(width: 18),
        Expanded(child: right),
      ],
    );
  }

  Widget _buildDatePickerBox({
    required String valueText,
    required String helperText,
    bool isPlaceholder = false,
    bool hasError = false,
    VoidCallback? onTap,
    VoidCallback? onClear,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: onTap,
          child: Container(
            height: 44,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: hasError ? _dangerRed : _inputBorder),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    valueText,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.poppins(
                      fontSize: 13,
                      color:
                          isPlaceholder ? const Color(0xFF9CA3AF) : _textDark,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
                if (onClear != null) ...[
                  InkWell(
                    borderRadius: BorderRadius.circular(999),
                    onTap: onClear,
                    child: const Padding(
                      padding: EdgeInsets.all(2),
                      child: Icon(
                        Icons.close_rounded,
                        size: 16,
                        color: _textMuted,
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                ],
                const Icon(
                  Icons.calendar_today_outlined,
                  size: 16,
                  color: _textMuted,
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          helperText,
          style: GoogleFonts.poppins(fontSize: 11, color: _textMuted),
        ),
      ],
    );
  }

  Widget _buildFieldLabel(
    String label, {
    required bool required,
    bool optionalSuffix = false,
  }) {
    return Text.rich(
      TextSpan(
        text: label,
        style: GoogleFonts.poppins(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: _textDark,
        ),
        children: [
          if (required)
            const TextSpan(
              text: ' *',
              style: TextStyle(color: _dangerRed),
            ),
          if (optionalSuffix)
            TextSpan(
              text: ' (opsional)',
              style: GoogleFonts.poppins(
                fontSize: 12,
                fontWeight: FontWeight.w400,
                color: _textMuted,
              ),
            ),
        ],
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
