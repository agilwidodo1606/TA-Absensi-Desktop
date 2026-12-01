import 'dart:async';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../services/subject_service.dart';
import '../widgets/app_sidebar.dart';
import '../widgets/master_data_top_bar.dart';
import 'access_denied_page.dart';

/// Halaman Tambah & Edit Mata Pelajaran (Epic 3 - F3.4)
/// -> `POST /subjects` & `PATCH /subjects/{id}`
///
/// Satu file mendukung dua mode (Tambah & Edit) sesuai desain Figma + PRD F3.4:
/// - Input `Kode Mata Pelajaran *` dengan validasi realtime keunikan kode (debounce)
/// - Input `Nama Mata Pelajaran *`
/// - Kotak Status Aktif (checkbox sesuai Figma)
/// - Tombol `Batal` (hijau, dengan konfirmasi dirty-form) & `Simpan` (biru)
/// - Penanganan `409 STALE_DATA` + tombol muat ulang
class SubjectFormPage extends StatefulWidget {
  final SubjectItem? subject;
  final SubjectApiService apiService;
  final SubjectUserRole currentRole;
  final String currentUserName;
  final ValueChanged<String>? onSidebarNavigate;

  const SubjectFormPage({
    super.key,
    this.subject,
    required this.apiService,
    this.currentRole = SubjectUserRole.admin,
    this.currentUserName = 'Budi Santoso, S.Kom',
    this.onSidebarNavigate,
  });

  bool get isEditMode => subject != null;

  @override
  State<SubjectFormPage> createState() => _SubjectFormPageState();
}

class _SubjectFormPageState extends State<SubjectFormPage> {
  static const Color _pageBg = Color(0xFFF5F6FA);
  static const Color _borderColor = Color(0xFFE5E7EB);
  static const Color _inputBorder = Color(0xFFD1D5DB);
  static const Color _textDark = Color(0xFF1E1B2E);
  static const Color _textMuted = Color(0xFF6B7280);
  static const Color _primaryBlueBtn = Color(0xFF1D5CE5);
  static const Color _cancelGreenBtn = Color(0xFF39C94A);
  static const Color _dangerRed = Color(0xFFDC2626);

  late final TextEditingController _codeController;
  late final TextEditingController _nameController;
  Timer? _codeCheckDebounce;

  SubjectItem? _currentSubject;
  bool _isActive = true;
  bool _isSaving = false;
  bool _isReloading = false;

  String? _codeError;
  String? _nameError;
  String? _bannerError;
  bool _isStaleDataError = false;

  bool get _isEditMode => widget.isEditMode;

  bool get _isDirty {
    if (_isEditMode) {
      final orig = _currentSubject!;
      return _codeController.text.trim().toUpperCase() !=
              orig.code.trim().toUpperCase() ||
          _nameController.text.trim() != orig.name.trim() ||
          _isActive != orig.isActive;
    }
    return _codeController.text.trim().isNotEmpty ||
        _nameController.text.trim().isNotEmpty ||
        !_isActive;
  }

  @override
  void initState() {
    super.initState();
    _currentSubject = widget.subject;
    _codeController = TextEditingController(text: _currentSubject?.code ?? '');
    _nameController = TextEditingController(text: _currentSubject?.name ?? '');
    _isActive = _currentSubject?.isActive ?? true;
  }

  @override
  void dispose() {
    _codeCheckDebounce?.cancel();
    _codeController.dispose();
    _nameController.dispose();
    super.dispose();
  }

  /// PRD F3.4 Technical Recommendation: validasi realtime kode unik dengan debounce.
  void _onCodeChanged(String value) {
    _codeCheckDebounce?.cancel();
    final trimmed = value.trim();
    if (trimmed.isEmpty) {
      setState(() => _codeError = 'Kode wajib diisi');
      return;
    }
    setState(() => _codeError = null);

    _codeCheckDebounce = Timer(const Duration(milliseconds: 250), () async {
      final available = await widget.apiService.isCodeAvailable(
        trimmed,
        excludeId: _currentSubject?.id,
      );
      if (!mounted) return;
      if (!available) {
        setState(() => _codeError = 'Kode sudah terdaftar');
      }
    });
  }

  Future<void> _reloadLatestSubject() async {
    if (_currentSubject == null) return;
    setState(() => _isReloading = true);
    try {
      final latest = await widget.apiService.getSubjectById(
        _currentSubject!.id,
        actorRole: widget.currentRole,
      );
      if (!mounted) return;
      setState(() {
        _currentSubject = latest;
        _codeController.text = latest.code;
        _nameController.text = latest.name;
        _isActive = latest.isActive;
        _codeError = null;
        _nameError = null;
        _bannerError = null;
        _isStaleDataError = false;
        _isReloading = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Data mata pelajaran terbaru berhasil dimuat ulang.',
            style: GoogleFonts.poppins(fontSize: 12.5),
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } on SubjectApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _isReloading = false;
        _bannerError = e.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isReloading = false;
        _bannerError = 'Gagal memuat ulang data mata pelajaran terbaru.';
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
            'Perubahan pada data mata pelajaran belum disimpan. Yakin ingin meninggalkan halaman ini?',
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

    final code = _codeController.text.trim();
    final name = _nameController.text.trim();
    String? codeErr;
    String? nameErr;

    if (code.isEmpty) {
      codeErr = 'Kode wajib diisi';
    }
    if (name.isEmpty) {
      nameErr = 'Nama wajib diisi';
    }

    setState(() {
      _codeError = codeErr;
      _nameError = nameErr;
      _bannerError = null;
      _isStaleDataError = false;
    });

    if (codeErr != null || nameErr != null) return;

    setState(() => _isSaving = true);

    try {
      final SubjectItem result;
      if (_isEditMode) {
        result = await widget.apiService.updateSubject(
          id: _currentSubject!.id,
          code: code,
          name: name,
          isActive: _isActive,
          updatedAt: _currentSubject!.updatedAt,
          actorRole: widget.currentRole,
        );
      } else {
        result = await widget.apiService.createSubject(
          code: code,
          name: name,
          isActive: _isActive,
          actorRole: widget.currentRole,
        );
      }

      if (!mounted) return;
      Navigator.pop(context, result);
    } on SubjectApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _isSaving = false;
        if (e.field == 'code') {
          _codeError = e.message;
        } else if (e.field == 'name') {
          _nameError = e.message;
        } else {
          _bannerError = e.message;
          _isStaleDataError = e.isStaleData;
        }
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isSaving = false;
        _bannerError = 'Gagal menyimpan data mata pelajaran ke server.';
      });
    }
  }

  void _handleSidebarTap(String menu) {
    if (menu == AppSidebar.menuMataPelajaran) {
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
    } else if (menu == AppSidebar.menuManajemenAkun) {
      Navigator.pushReplacementNamed(context, '/manajemen-akun');
    } else if (menu == AppSidebar.menuHakAkses) {
      Navigator.pushNamed(context, '/403');
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.currentRole.canManageSubject) {
      return AccessDeniedPage(
        customMessage:
            'Role "${widget.currentRole.badgeLabel}" tidak memiliki izin untuk mengelola form Data Mata Pelajaran (403 Forbidden).',
        onBackToDashboard: () {
          if (Navigator.canPop(context)) {
            Navigator.of(context).pop();
          }
        },
      );
    }

    final editName = _currentSubject?.name.trim() ?? '';
    final pageTitle = _isEditMode
        ? (editName.isEmpty
              ? 'Ubah Mata Pelajaran'
              : 'Ubah Mata Pelajaran — $editName')
        : 'Tambah Mata Pelajaran';

    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth >= 960;

        return Scaffold(
          backgroundColor: _pageBg,
          drawer: isWide
              ? null
              : AppSidebarDrawer(
                  selectedMenu: AppSidebar.menuMataPelajaran,
                  onSelectMenu: _handleSidebarTap,
                ),
          body: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (isWide)
                SizedBox(
                  width: AppSidebar.sidebarWidth,
                  child: AppSidebar(
                    selectedMenu: AppSidebar.menuMataPelajaran,
                    onSelectMenu: _handleSidebarTap,
                  ),
                ),
              Expanded(
                child: Column(
                  children: [
                    MasterDataTopBar(
                      isWide: isWide,
                      breadcrumbs: ['Master Data', 'Mata Pelajaran', pageTitle],
                      clickableBreadcrumbs: {'Mata Pelajaran': _handleCancel},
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
                                      'Kembali ke Daftar Mata Pelajaran',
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
                              'Gunakan format kode pendek (contoh: MTK-107). Sistem memvalidasi agar kode mata pelajaran tidak duplikat.',
                              style: GoogleFonts.poppins(
                                fontSize: 13,
                                color: _textMuted,
                              ),
                            ),
                            const SizedBox(height: 22),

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
                                child: _buildFormContent(),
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

  Widget _buildFormContent() {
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
                          onPressed: _isReloading ? null : _reloadLatestSubject,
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

        // 1. Kode Mata Pelajaran *
        _buildFieldLabel('Kode Mata Pelajaran', required: true),
        const SizedBox(height: 8),
        _buildInputField(
          controller: _codeController,
          hintText: 'Contoh: MTK-10',
          hasError: _codeError != null,
          tabularNumbers: true,
          onChanged: _onCodeChanged,
        ),
        const SizedBox(height: 6),
        Text(
          'Format pendek bebas, wajib unik (contoh: MTK-10, FIS-102).',
          style: GoogleFonts.poppins(fontSize: 11.5, color: _textMuted),
        ),
        if (_codeError != null) _buildErrorText(_codeError!),
        const SizedBox(height: 20),

        // 2. Nama Mata Pelajaran *
        _buildFieldLabel('Nama Mata Pelajaran', required: true),
        const SizedBox(height: 8),
        _buildInputField(
          controller: _nameController,
          hintText: 'Contoh: Matematika',
          hasError: _nameError != null,
          onChanged: (val) {
            setState(() {
              _nameError = val.trim().isEmpty ? 'Nama wajib diisi' : null;
            });
          },
        ),
        if (_nameError != null) _buildErrorText(_nameError!),
        const SizedBox(height: 20),

        // 3. Toggle Status Aktif (default ON saat Tambah)
        InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: _isSaving ? null : () => setState(() => _isActive = !_isActive),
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
                          fontWeight: FontWeight.w600,
                          color: _textDark,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Mata pelajaran nonaktif tidak muncul pada pilihan mata pelajaran aktif.',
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

  Widget _buildInputField({
    required TextEditingController controller,
    required String hintText,
    required bool hasError,
    bool tabularNumbers = false,
    ValueChanged<String>? onChanged,
  }) {
    return SizedBox(
      height: 44,
      child: TextField(
        controller: controller,
        enabled: !_isSaving,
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
