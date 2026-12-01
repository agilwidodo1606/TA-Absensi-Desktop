import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../services/teacher_service.dart';
import '../widgets/app_sidebar.dart';
import '../widgets/master_data_top_bar.dart';

/// Halaman Tambah & Edit Data Guru (Epic 3 - F3.2) -> POST /teachers & PATCH /teachers/{id}
///
/// Satu halaman yang mendukung dua mode sesuai aturan PRD Epic 3 v1.1:
/// - **Mode Tambah** (`teacher == null`): memilih akun ber-role `guru_mapel`
///   yang belum punya profil (atau tampilkan kotak info khusus jika kosong),
///   mengisi NIP wajib, dan memilih minimal 1 mata pelajaran aktif.
/// - **Mode Edit** (`teacher != null`): Nama & Email tampil read-only (dari akun),
///   hanya NIP (wajib) dan daftar mata pelajaran aktif yang dapat diubah.
class TeacherFormPage extends StatefulWidget {
  final TeacherItem? teacher;
  final TeacherApiService apiService;
  final List<SubjectOptionItem> subjectOptions;
  final TeacherUserRole currentRole;
  final String currentUserName;
  final ValueChanged<String>? onSidebarNavigate;

  const TeacherFormPage({
    super.key,
    this.teacher,
    required this.apiService,
    required this.subjectOptions,
    this.currentRole = TeacherUserRole.admin,
    this.currentUserName = 'Budi Santoso, S.Kom',
    this.onSidebarNavigate,
  });

  bool get isEditMode => teacher != null;

  @override
  State<TeacherFormPage> createState() => _TeacherFormPageState();
}

class _TeacherFormPageState extends State<TeacherFormPage> {
  static const Color _pageBg = Color(0xFFF5F6FA);
  static const Color _borderColor = Color(0xFFE5E7EB);
  static const Color _inputBorder = Color(0xFFD1D5DB);
  static const Color _textDark = Color(0xFF1E1B2E);
  static const Color _textMuted = Color(0xFF6B7280);
  static const Color _primaryBlueBtn = Color(0xFF1D5CE5);
  static const Color _cancelGreenBtn = Color(0xFF39C94A);
  static const Color _dangerRed = Color(0xFFDC2626);

  late final TextEditingController _nipController;

  TeacherItem? _currentTeacher;
  List<TeacherAccountOption> _availableAccounts = [];
  bool _isLoadingAccounts = false;
  int? _selectedAccountUserId;
  final Set<int> _selectedSubjectIds = {};

  bool _isSaving = false;
  bool _isReloading = false;

  String? _accountError;
  String? _nipError;
  String? _subjectError;
  String? _bannerError;
  bool _isStaleDataError = false;

  bool get _isEditMode => widget.isEditMode;

  bool get _isDirty {
    if (_isEditMode) {
      final original = _currentTeacher!;
      final originalIds = original.subjectIds.toSet();
      final subjectsChanged =
          originalIds.length != _selectedSubjectIds.length ||
              !originalIds.containsAll(_selectedSubjectIds);
      return _nipController.text.trim() != original.nip.trim() ||
          subjectsChanged;
    }
    return _selectedAccountUserId != null ||
        _nipController.text.trim().isNotEmpty ||
        _selectedSubjectIds.isNotEmpty;
  }

  @override
  void initState() {
    super.initState();
    _currentTeacher = widget.teacher;
    _nipController = TextEditingController(text: _currentTeacher?.nip ?? '');
    if (_currentTeacher != null) {
      _selectedSubjectIds.addAll(_currentTeacher!.subjectIds);
    } else {
      _loadAvailableAccounts();
    }
  }

  @override
  void dispose() {
    _nipController.dispose();
    super.dispose();
  }

  Future<void> _loadAvailableAccounts() async {
    setState(() {
      _isLoadingAccounts = true;
      _bannerError = null;
    });

    try {
      final accounts = await widget.apiService.getAvailableTeacherAccounts(
        actorRole: widget.currentRole,
      );
      if (!mounted) return;
      setState(() {
        _availableAccounts = accounts;
        _selectedAccountUserId =
            accounts.isNotEmpty ? accounts.first.userId : null;
        _isLoadingAccounts = false;
      });
    } on TeacherApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoadingAccounts = false;
        _bannerError = e.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isLoadingAccounts = false;
        _bannerError = 'Gagal memuat daftar akun guru terdaftar.';
      });
    }
  }

  Future<void> _reloadLatestTeacher() async {
    if (_currentTeacher == null) return;
    setState(() => _isReloading = true);

    try {
      final latest = await widget.apiService.getTeacherById(
        _currentTeacher!.id,
        actorRole: widget.currentRole,
      );
      if (!mounted) return;
      setState(() {
        _currentTeacher = latest;
        _nipController.text = latest.nip;
        _selectedSubjectIds
          ..clear()
          ..addAll(latest.subjectIds);
        _nipError = null;
        _subjectError = null;
        _bannerError = null;
        _isStaleDataError = false;
        _isReloading = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Data guru terbaru berhasil dimuat ulang.',
            style: GoogleFonts.poppins(fontSize: 12.5),
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } on TeacherApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _isReloading = false;
        _bannerError = e.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isReloading = false;
        _bannerError = 'Gagal memuat ulang data guru terbaru.';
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
            'Perubahan pada data guru belum disimpan. Yakin ingin meninggalkan halaman ini?',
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

    final nip = _nipController.text.trim();
    String? accountErr;
    String? nipErr;
    String? subjectErr;

    if (!_isEditMode && _selectedAccountUserId == null) {
      accountErr = 'Pilih akun guru terlebih dahulu';
    }

    if (nip.isEmpty) {
      nipErr = 'NIP wajib diisi';
    }

    if (_selectedSubjectIds.isEmpty) {
      subjectErr = 'Pilih minimal 1 mata pelajaran';
    }

    setState(() {
      _accountError = accountErr;
      _nipError = nipErr;
      _subjectError = subjectErr;
      _bannerError = null;
      _isStaleDataError = false;
    });

    if (accountErr != null || nipErr != null || subjectErr != null) return;

    setState(() => _isSaving = true);

    try {
      final TeacherItem result;
      if (_isEditMode) {
        result = await widget.apiService.updateTeacher(
          id: _currentTeacher!.id,
          nip: nip,
          subjectIds: _selectedSubjectIds.toList(),
          updatedAt: _currentTeacher!.updatedAt,
          actorRole: widget.currentRole,
        );
      } else {
        result = await widget.apiService.createTeacher(
          userId: _selectedAccountUserId,
          nip: nip,
          subjectIds: _selectedSubjectIds.toList(),
          actorRole: widget.currentRole,
        );
      }

      if (!mounted) return;
      Navigator.pop(context, result);
    } on TeacherApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _isSaving = false;
        if (e.field == 'user_id') {
          _accountError = e.message;
        } else if (e.field == 'nip') {
          _nipError = e.message;
        } else if (e.field == 'subject_ids') {
          _subjectError = e.message;
        } else {
          _bannerError = e.message;
          _isStaleDataError = e.isStaleData;
        }
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isSaving = false;
        _bannerError = 'Gagal menyimpan data guru ke server.';
      });
    }
  }

  void _handleSidebarTap(String menu) {
    if (menu == AppSidebar.menuDataGuru) {
      _handleCancel();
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
    final pageTitle = _isEditMode ? 'Edit Data Guru' : 'Tambah Data Guru';
    final pageSubtitle = _isEditMode
        ? 'Perbarui NIP (wajib diisi) dan daftar mata pelajaran yang diampu oleh guru.'
        : 'Pilih akun ber-role Guru yang belum memiliki profil, lengkapi NIP (wajib), dan tentukan mata pelajaran yang diampu.';

    return LayoutBuilder(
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
                      breadcrumbs: ['Master Data', 'Data Guru', pageTitle],
                      clickableBreadcrumbs: {'Data Guru': _handleCancel},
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

                            // Judul & Subjudul halaman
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

                            // Kartu Form (maxWidth 700, left-aligned sesuai Figma)
                            ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 700),
                              child: Container(
                                width: double.infinity,
                                padding: const EdgeInsets.all(24),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(color: _borderColor),
                                ),
                                child: _buildFormContent(isWide),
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

  Widget _buildFormContent(bool isWide) {
    final activeSubjects =
        widget.subjectOptions.where((s) => s.isActive).toList();
    final noAvailableAccount =
        !_isEditMode && !_isLoadingAccounts && _availableAccounts.isEmpty;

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
                          onPressed: _isReloading ? null : _reloadLatestTeacher,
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

        // 1. Bagian Akun Guru: Dropdown (Mode Tambah) vs Read-Only (Mode Edit)
        if (_isEditMode) ...[
          _buildReadOnlyAccountSection(),
        ] else ...[
          _buildFieldLabel('Akun Guru Terdaftar', required: true),
          const SizedBox(height: 8),
          if (_isLoadingAccounts)
            Container(
              height: 44,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: _borderColor),
              ),
              child: Row(
                children: [
                  const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    'Memuat daftar akun Guru Mata Pelajaran...',
                    style: GoogleFonts.poppins(fontSize: 12.5, color: _textMuted),
                  ),
                ],
              ),
            )
          else if (noAvailableAccount)
            // Kotak info wajib PRD F3.2 jika belum ada akun guru_mapel tanpa profil
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFFEFF6FF),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFFBFDBFE)),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.info_outline_rounded,
                    size: 18,
                    color: Color(0xFF1D4ED8),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Belum ada akun Guru Mata Pelajaran yang tersedia. Minta Admin menambahkannya lewat Manajemen Akun.',
                      style: GoogleFonts.poppins(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w500,
                        color: const Color(0xFF1E3A8A),
                        height: 1.45,
                      ),
                    ),
                  ),
                ],
              ),
            )
          else ...[
            Container(
              height: 44,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: _accountError != null ? _dangerRed : _inputBorder,
                ),
              ),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<int>(
                  value: _selectedAccountUserId,
                  isExpanded: true,
                  hint: Text(
                    'Pilih akun Guru Mata Pelajaran...',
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
                  items: _availableAccounts
                      .map(
                        (acc) => DropdownMenuItem<int>(
                          value: acc.userId,
                          child: Text(
                            acc.dropdownLabel,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      )
                      .toList(),
                  onChanged: _isSaving
                      ? null
                      : (val) => setState(() {
                            _selectedAccountUserId = val;
                            _accountError = null;
                          }),
                ),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Hanya akun ber-role Guru yang belum memiliki profil Data Guru yang dapat disimpan (1 akun = 1 profil).',
              style: GoogleFonts.poppins(fontSize: 11.5, color: _textMuted),
            ),
            if (_accountError != null) _buildErrorText(_accountError!),
          ],
        ],
        const SizedBox(height: 20),

        // 2. Field NIP * (Wajib per PRD Epic 3 v1.1, tidak disyaratkan unik)
        _buildFieldLabel('NIP', required: true),
        const SizedBox(height: 8),
        SizedBox(
          height: 44,
          child: TextField(
            controller: _nipController,
            enabled: !_isSaving && !noAvailableAccount,
            onChanged: (val) {
              if (_nipError != null && val.trim().isNotEmpty) {
                setState(() => _nipError = null);
              }
            },
            style: GoogleFonts.poppins(
              fontSize: 13,
              color: _textDark,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
            decoration: InputDecoration(
              filled: true,
              fillColor: noAvailableAccount
                  ? const Color(0xFFF8FAFC)
                  : Colors.white,
              hintText: 'Contoh: 199005142019031004 atau GTT-20260001',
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
                  color: _nipError != null ? _dangerRed : _inputBorder,
                ),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: BorderSide(
                  color: _nipError != null ? _dangerRed : _primaryBlueBtn,
                  width: 1.4,
                ),
              ),
              disabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: const BorderSide(color: _borderColor),
              ),
            ),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          'Nomor induk tenaga pengajar internal sekolah (wajib diisi untuk guru PNS maupun non-PNS, tidak harus unik).',
          style: GoogleFonts.poppins(fontSize: 11.5, color: _textMuted),
        ),
        if (_nipError != null) _buildErrorText(_nipError!),
        const SizedBox(height: 20),

        // 3. Mata Pelajaran yang Diampu * (Multi-select aktif saja, minimal 1)
        _buildFieldLabel('Mata Pelajaran yang Diampu', required: true),
        const SizedBox(height: 8),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: const Color(0xFFF8FAFC),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: _subjectError != null
                  ? _dangerRed
                  : const Color(0xFFE2E8F0),
            ),
          ),
          child: activeSubjects.isEmpty
              ? Text(
                  'Belum ada mata pelajaran aktif tersedia.',
                  style: GoogleFonts.poppins(fontSize: 12.5, color: _textMuted),
                )
              : LayoutBuilder(
                  builder: (context, box) {
                    final twoCols = box.maxWidth >= 460;
                    final itemWidth =
                        twoCols ? (box.maxWidth - 12) / 2 : box.maxWidth;
                    return Wrap(
                      spacing: 12,
                      runSpacing: 10,
                      children: activeSubjects.map((subject) {
                        final selected =
                            _selectedSubjectIds.contains(subject.id);
                        return SizedBox(
                          width: itemWidth,
                          child: InkWell(
                            borderRadius: BorderRadius.circular(8),
                            onTap: (_isSaving || noAvailableAccount)
                                ? null
                                : () {
                                    setState(() {
                                      if (selected) {
                                        _selectedSubjectIds.remove(subject.id);
                                      } else {
                                        _selectedSubjectIds.add(subject.id);
                                      }
                                      if (_selectedSubjectIds.isNotEmpty) {
                                        _subjectError = null;
                                      }
                                    });
                                  },
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 4,
                                vertical: 5,
                              ),
                              child: Row(
                                children: [
                                  Icon(
                                    selected
                                        ? Icons.check_circle_rounded
                                        : Icons.radio_button_unchecked_rounded,
                                    size: 19,
                                    color: selected
                                        ? _primaryBlueBtn
                                        : const Color(0xFFCBD5E1),
                                  ),
                                  const SizedBox(width: 9),
                                  Expanded(
                                    child: Text(
                                      subject.codeAndName,
                                      style: GoogleFonts.poppins(
                                        fontSize: 12.5,
                                        fontWeight: selected
                                            ? FontWeight.w600
                                            : FontWeight.w400,
                                        color: _textDark,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    );
                  },
                ),
        ),
        const SizedBox(height: 6),
        Text(
          'Hanya mata pelajaran aktif yang muncul dalam daftar pilihan ini (pilih minimal 1).',
          style: GoogleFonts.poppins(fontSize: 11.5, color: _textMuted),
        ),
        if (_subjectError != null) _buildErrorText(_subjectError!),

        const Padding(
          padding: EdgeInsets.symmetric(vertical: 20),
          child: Divider(height: 1, color: _borderColor),
        ),

        // Footer: catatan kiri + tombol Batal (hijau) & Simpan (biru) sesuai Figma
        Wrap(
          spacing: 12,
          runSpacing: 12,
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              'Tidak ada opsi hapus profil secara terpisah.',
              style: GoogleFonts.poppins(fontSize: 12, color: _textMuted),
            ),
            Row(
              mainAxisSize: MainAxisSize.min,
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
                  onPressed:
                      (_isSaving || noAvailableAccount) ? null : _handleSave,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _primaryBlueBtn,
                    foregroundColor: Colors.white,
                    disabledBackgroundColor: const Color(0xFF93C5FD),
                    disabledForegroundColor: Colors.white,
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
      ],
    );
  }

  /// Mode Edit: Nama & Email guru berasal dari akun (read-only per PRD F3.2).
  Widget _buildReadOnlyAccountSection() {
    final teacher = _currentTeacher!;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.lock_outline_rounded,
                size: 15,
                color: _textMuted,
              ),
              const SizedBox(width: 6),
              Text(
                'Akun Guru Terdaftar (Read-Only)',
                style: GoogleFonts.poppins(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: _textMuted,
                ),
              ),
              const Spacer(),
              MasterDataStatusBadge(isActive: teacher.isActive),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            teacher.name,
            style: GoogleFonts.poppins(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: _textDark,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            teacher.email,
            style: GoogleFonts.poppins(fontSize: 12.5, color: _textMuted),
          ),
          const SizedBox(height: 6),
          Text(
            'Nama, email, role, dan status akun dikelola melalui Manajemen Akun (Epic 2).',
            style: GoogleFonts.poppins(
              fontSize: 11,
              color: const Color(0xFF9CA3AF),
            ),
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
