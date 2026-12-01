import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../services/schedule_service.dart';
import '../services/student_service.dart';
import '../widgets/app_sidebar.dart';
import '../widgets/master_data_navigator.dart';
import 'access_denied_page.dart';
import 'schedule_data_page.dart';

/// Halaman Wizard Import Jadwal Pelajaran (Admin Web) Sesuai PRD
///
/// Menyediakan 3 langkah proses wizard:
/// - Langkah 1: Download Template (.xlsx) + Panduan Asc Timetables + Spesifikasi 6 Kolom
/// - Langkah 2: Upload File & Validasi Baris (Baris Valid hijau, Baris Duplikat kuning, Baris Error merah)
/// - Langkah 3: Hasil Import Sukses ("118 jadwal berhasil diimport, 4 dilewati (duplikat), 3 gagal")
class ImportSchedulePage extends StatefulWidget {
  final StudentUserRole initialRole;

  const ImportSchedulePage({
    super.key,
    this.initialRole = StudentUserRole.admin,
  });

  @override
  State<ImportSchedulePage> createState() => _ImportSchedulePageState();
}

class _ImportSchedulePageState extends State<ImportSchedulePage> {
  // Palet Warna Sesuai Desain E-Absensi
  static const Color _pageBg = Color(0xFFF9FAFB);
  static const Color _textDark = Color(0xFF1E1B2E);
  static const Color _textMuted = Color(0xFF6B7280);
  static const Color _borderColor = Color(0xFFE5E7EB);
  static const Color _primaryGreen = Color(0xFF10B981);
  static const Color _darkGreen = Color(0xFF064E3B);
  static const Color _lightGreenBg = Color(0xFFECFDF5);
  static const Color _lightGreenBorder = Color(0xFFA7F3D0);

  // Status Wizard (Langkah 1, 2, 3)
  int _currentStep = 1;

  // File Upload State
  String? _selectedFileName;
  String? _selectedFileSize;
  bool _isWrongFormat = false; // Jika bukan .xlsx
  bool _isWrongColumnFormat = false; // Format kolom tidak sesuai
  bool _isEmptyFile = false; // File kosong (hanya header)
  bool _isValidating = false;
  bool _hasValidated = false;
  bool _isImporting = false;
  bool _isServerError = false; // Simulasi kegagalan server

  // Data hasil validasi (Sesuai contoh PRD & respons Backend)
  String? _backendImportToken;
  int _validCount = 118;
  int _duplicateCount = 4;
  int _errorCount = 3;

  void _handleSidebarMenu(String menu) {
    if (menu == AppSidebar.menuJadwal || menu == 'Jadwal Pelajaran') {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => const ScheduleListPage()),
      );
      return;
    }

    MasterDataNavigator.navigate(
      context,
      menu,
      currentMenu: AppSidebar.menuJadwal,
    );
  }

  // --- AKSI LANGKAH 1: DOWNLOAD TEMPLATE ---
  void _downloadTemplate({bool simulateError = false}) async {
    if (simulateError) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Gagal mengunduh template. Coba lagi.',
            style: GoogleFonts.poppins(fontSize: 12),
          ),
          backgroundColor: const Color(0xFFDC2626),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    // Terhubung langsung ke Backend API (GET /api/v1/schedules/template)
    final backendBytes =
        await DummyScheduleService.shared.downloadTemplateOnBackend();

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(Icons.check_circle_rounded,
                color: Colors.white, size: 16),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                backendBytes != null
                    ? 'Template Excel resmi (${backendBytes.length} bytes) berhasil diunduh dari server backend.'
                    : 'Template Excel "template_import_jadwal.xlsx" berhasil diunduh.',
                style: GoogleFonts.poppins(fontSize: 12),
              ),
            ),
          ],
        ),
        backgroundColor: const Color(0xFF047857),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  // --- AKSI LANGKAH 2: PILIH FILE & VALIDASI ---
  void _pickFile({
    String fileName = 'jadwal_sekolah_asc_timetables_2026.xlsx',
    String fileSize = '245 KB',
    bool wrongFormat = false,
    bool wrongColumns = false,
    bool emptyFile = false,
  }) {
    setState(() {
      _selectedFileName = fileName;
      _selectedFileSize = fileSize;
      _isWrongFormat = wrongFormat;
      _isWrongColumnFormat = wrongColumns;
      _isEmptyFile = emptyFile;
      _hasValidated = false;
    });

    if (wrongFormat) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Format file harus .xlsx',
            style: GoogleFonts.poppins(fontSize: 12),
          ),
          backgroundColor: const Color(0xFFDC2626),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  void _runValidation() async {
    if (_selectedFileName == null || _isWrongFormat) return;

    setState(() {
      _isValidating = true;
    });

    // Panggil Endpoint Backend Preview Import (POST /api/v1/schedules/import/preview) jika terhubung
    final previewRes = await DummyScheduleService.shared.previewImportOnBackend(
      [0, 1, 2], // Dummy file bytes untuk preview
      _selectedFileName!,
    );

    await Future.delayed(const Duration(milliseconds: 500));

    if (!mounted) return;
    setState(() {
      _isValidating = false;
      _hasValidated = true;

      if (previewRes != null) {
        _backendImportToken = previewRes['import_token']?.toString();
        _validCount = (previewRes['valid_count'] as num?)?.toInt() ?? 118;
        _duplicateCount = (previewRes['skipped_count'] as num?)?.toInt() ?? 4;
        _errorCount = (previewRes['error_count'] as num?)?.toInt() ?? 3;
      } else if (_isEmptyFile) {
        _validCount = 0;
        _duplicateCount = 0;
        _errorCount = 0;
      } else {
        _validCount = 118;
        _duplicateCount = 4;
        _errorCount = 3;
      }
    });
  }

  void _downloadErrorList() {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Daftar baris error berhasil diunduh: "daftar_error_import.xlsx".',
          style: GoogleFonts.poppins(fontSize: 12),
        ),
        backgroundColor: const Color(0xFF1E1B2E),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  // --- AKSI LANGKAH 3: IMPORT BARIS VALID KE DATABASE ---
  void _executeImportBarisValid() async {
    if (!_hasValidated) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Lakukan validasi terlebih dahulu',
            style: GoogleFonts.poppins(fontSize: 12),
          ),
          backgroundColor: const Color(0xFFDC2626),
          behavior: SnackBarBehavior.floating,
        ),
      );
      setState(() => _currentStep = 2);
      return;
    }

    if (_validCount == 0) return;

    setState(() {
      _isImporting = true;
      _isServerError = false;
    });

    await Future.delayed(const Duration(milliseconds: 650));

    // Konfirmasi import ke server backend (POST /api/v1/schedules/import/confirm)
    if (_backendImportToken != null) {
      await DummyScheduleService.shared.confirmImportOnBackend(_backendImportToken!);
    }

    // Menambahkan contoh data jadwal baru hasil impor ke service
    final now = DateTime(2026, 10, 19);
    final imported = [
      ScheduleItem(
        id: 'SCH-IMP-01',
        date: now,
        dayAndDate: 'Sen, 19 Okt 2026',
        timeRange: '07.30 - 09.00',
        subjectName: 'Matematika Terapan',
        subjectCodeAndNote: 'MTK-11 • Aljabar Linear',
        teacherName: 'Drs. Bambang Sutrisno, M.Pd.',
        room: 'Lab Komputer 1',
        type: ScheduleType.reguler,
        className: 'XI TKJ 2',
        dayName: 'Senin',
      ),
      ScheduleItem(
        id: 'SCH-IMP-02',
        date: now,
        dayAndDate: 'Sen, 19 Okt 2026',
        timeRange: '09.15 - 10.45',
        subjectName: 'Jaringan Komputer Lanjut',
        subjectCodeAndNote: 'TKJ-202 • Routing & Switching',
        teacherName: 'Ahmad Fauzi, M.Pd.',
        room: 'Lab Jaringan Gedung C',
        type: ScheduleType.reguler,
        className: 'XI TKJ 2',
        dayName: 'Senin',
      ),
    ];
    DummyScheduleService.shared.addSchedules(imported);

    if (!mounted) return;
    setState(() {
      _isImporting = false;
      _currentStep = 3; // Berpindah ke Langkah 3
    });
  }

  @override
  Widget build(BuildContext context) {
    // Validasi Hak Akses Sesuai PRD Bagian 1.B:
    // Waka Kurikulum atau role lain selain Admin -> Diarahkan ke AccessDeniedPage
    if (widget.initialRole != StudentUserRole.admin) {
      return const AccessDeniedPage(
        customMessage:
            'Role Anda tidak memiliki izin untuk mengakses Wizard Import Jadwal. Halaman ini hanya untuk Admin.',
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
                  selectedMenu: AppSidebar.menuJadwal,
                  onSelectMenu: _handleSidebarMenu,
                ),
          body: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // 1. Sidebar Navigasi Kiri (Desktop)
              if (isWide)
                SizedBox(
                  width: AppSidebar.sidebarWidth,
                  child: AppSidebar(
                    selectedMenu: AppSidebar.menuJadwal,
                    onSelectMenu: _handleSidebarMenu,
                  ),
                ),

              // 2. Konten Wizard Utama
              Expanded(
                child: Column(
                  children: [
                    // Header Bar (Breadcrumb & Role Pill)
                    _buildTopHeader(isWide),

                    // Scrollable Konten Wizard
                    Expanded(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 28, vertical: 22),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Judul Halaman Sesuai Mockup Gambar PRD
                            Text(
                              'Import Jadwal',
                              style: GoogleFonts.poppins(
                                fontSize: 22,
                                fontWeight: FontWeight.w700,
                                color: _textDark,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Unggah file Excel untuk menambahkan atau memperbarui jadwal pelajaran sekolah secara massal sesuai format template resmi.',
                              style: GoogleFonts.poppins(
                                fontSize: 13,
                                color: _textMuted,
                              ),
                            ),
                            const SizedBox(height: 16),

                            // STEP INDICATOR (PRD: ① Download Template → ② Upload & Validasi → ③ Konfirmasi Import)
                            _buildStepIndicator(),
                            const SizedBox(height: 20),

                            // KONTEN SESUAI LANGKAH YANG SEDANG AKTIF
                            if (_currentStep == 1)
                              _buildStep1Content(isWide)
                            else if (_currentStep == 2)
                              _buildStep2Content(isWide)
                            else
                              _buildStep3Content(isWide),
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

  // --- STEP INDICATOR SESUAI PRD ---
  Widget _buildStepIndicator() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: _borderColor),
      ),
      child: Row(
        children: [
          // Langkah 1
          _buildStepItem(
            stepNumber: 1,
            label: 'Download Template',
            isActive: _currentStep == 1,
            isCompleted: _currentStep > 1,
          ),
          const SizedBox(width: 8),
          const Icon(Icons.arrow_forward_rounded,
              size: 15, color: Color(0xFF9CA3AF)),
          const SizedBox(width: 8),

          // Langkah 2
          _buildStepItem(
            stepNumber: 2,
            label: 'Upload & Validasi',
            isActive: _currentStep == 2,
            isCompleted: _currentStep > 2,
          ),
          const SizedBox(width: 8),
          const Icon(Icons.arrow_forward_rounded,
              size: 15, color: Color(0xFF9CA3AF)),
          const SizedBox(width: 8),

          // Langkah 3
          _buildStepItem(
            stepNumber: 3,
            label: 'Konfirmasi Import',
            isActive: _currentStep == 3,
            isCompleted: false,
          ),
        ],
      ),
    );
  }

  Widget _buildStepItem({
    required int stepNumber,
    required String label,
    required bool isActive,
    required bool isCompleted,
  }) {
    final Color itemColor = isCompleted
        ? _primaryGreen
        : (isActive ? const Color(0xFF2563EB) : _textMuted);

    return InkWell(
      borderRadius: BorderRadius.circular(6),
      onTap: () {
        // Izinkan kembali ke langkah sebelumnya
        if (isCompleted) {
          setState(() => _currentStep = stepNumber);
        }
      },
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 22,
            height: 22,
            decoration: BoxDecoration(
              color: isCompleted
                  ? const Color(0xFFECFDF5)
                  : (isActive ? const Color(0xFFEFF6FF) : const Color(0xFFF3F4F6)),
              shape: BoxShape.circle,
              border: Border.all(color: itemColor),
            ),
            alignment: Alignment.center,
            child: isCompleted
                ? const Icon(Icons.check_rounded,
                    size: 14, color: _primaryGreen)
                : Text(
                    '$stepNumber',
                    style: GoogleFonts.poppins(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: itemColor,
                    ),
                  ),
          ),
          const SizedBox(width: 7),
          Text(
            label,
            style: GoogleFonts.poppins(
              fontSize: 12.5,
              fontWeight: isActive ? FontWeight.w700 : FontWeight.w500,
              color: isActive ? _textDark : _textMuted,
            ),
          ),
        ],
      ),
    );
  }

  // ===========================================================================
  // LANGKAH 1: DOWNLOAD TEMPLATE & PANDUAN (SESUAI PRD 1 & DESAIN MOCKUP)
  // ===========================================================================
  Widget _buildStep1Content(bool isWide) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // 1. Kotak Panduan Ringkasan 3 Langkah Proses Import (PRD 1.A)
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: const Color(0xFFF8FAFC),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFFE2E8F0)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.lightbulb_outline_rounded,
                      color: Color(0xFF2563EB), size: 18),
                  const SizedBox(width: 8),
                  Text(
                    'Panduan Singkat Proses Import Jadwal Pelajaran',
                    style: GoogleFonts.poppins(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: _textDark,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildGuideStep(
                    icon: Icons.file_download_outlined,
                    step: '1. Unduh Template',
                    desc:
                        'Gunakan file Excel (.xlsx) resmi dengan struktur 6 kolom yang telah disediakan sistem.',
                  ),
                  const SizedBox(width: 16),
                  _buildGuideStep(
                    icon: Icons.upload_file_outlined,
                    step: '2. Upload & Validasi',
                    desc:
                        'Isi jadwal (mis. ekspor dari Asc Timetables), lalu sistem memvalidasi bentrok dan keaktifan data.',
                  ),
                  const SizedBox(width: 16),
                  _buildGuideStep(
                    icon: Icons.verified_outlined,
                    step: '3. Konfirmasi Import',
                    desc:
                        'Tinjau baris valid, duplikat, dan error sebelum memasukkan jadwal secara resmi ke sekolah.',
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),

        // 2. KONTEN 2 KOLOM PERSIS SEPERTI DESAIN MOCKUP GAMBAR PRD
        if (isWide)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Kolom Kiri: Unggah File Jadwal
              Expanded(
                flex: 11,
                child: _buildUploadCard(isStep1: true),
              ),
              const SizedBox(width: 20),
              // Kolom Kanan: Template Excel Resmi
              Expanded(
                flex: 10,
                child: _buildTemplateCard(),
              ),
            ],
          )
        else ...[
          _buildUploadCard(isStep1: true),
          const SizedBox(height: 20),
          _buildTemplateCard(),
        ],

        const SizedBox(height: 24),

        // Navigasi Bawah Langkah 1: Tombol "Lanjut ke Upload" (Sesuai PRD 1.A)
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            OutlinedButton(
              style: OutlinedButton.styleFrom(
                side: const BorderSide(color: Color(0xFFD1D5DB)),
                foregroundColor: const Color(0xFF4B5563),
                padding:
                    const EdgeInsets.symmetric(horizontal: 18, vertical: 11),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              onPressed: () {
                Navigator.pushReplacement(
                  context,
                  MaterialPageRoute(builder: (_) => const ScheduleListPage()),
                );
              },
              child: Text(
                'Kembali ke Daftar Jadwal',
                style: GoogleFonts.poppins(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF2563EB),
                foregroundColor: Colors.white,
                elevation: 0,
                padding:
                    const EdgeInsets.symmetric(horizontal: 22, vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              onPressed: () {
                setState(() => _currentStep = 2);
              },
              icon: const Icon(Icons.arrow_forward_rounded, size: 16),
              label: Text(
                'Lanjut ke Upload',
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

  Widget _buildTemplateCard() {
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Template Excel',
                style: GoogleFonts.poppins(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: _textDark,
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 9, vertical: 3.5),
                decoration: BoxDecoration(
                  color: const Color(0xFFF3F4F6),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  '6 Kolom',
                  style: GoogleFonts.poppins(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: const Color(0xFF6B7280),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'Gunakan template resmi agar struktur kolom terbaca dengan benar oleh sistem.',
            style: GoogleFonts.poppins(
              fontSize: 12,
              color: _textMuted,
            ),
          ),
          const SizedBox(height: 16),

          // Tombol Download Template Excel (.xlsx) (Sesuai Desain Mockup)
          SizedBox(
            width: double.infinity,
            height: 42,
            child: ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFECFDF5),
                foregroundColor: const Color(0xFF047857),
                elevation: 0,
                side: const BorderSide(color: Color(0xFFA7F3D0)),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              onPressed: () => _downloadTemplate(simulateError: false),
              icon: const Icon(Icons.file_download_outlined, size: 18),
              label: Text(
                'Download Template Excel (.xlsx)',
                style: GoogleFonts.poppins(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Template berformat .xlsx ini dapat diunduh kembali kapan saja.',
            style: GoogleFonts.poppins(
              fontSize: 11,
              color: _textMuted,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Isi template sesuai hasil jadwal dari Asc Timetables, lalu lanjut ke langkah berikutnya',
            style: GoogleFonts.poppins(
              fontSize: 10.5,
              fontStyle: FontStyle.italic,
              color: _textMuted,
            ),
          ),
          const SizedBox(height: 14),

          // Kotak Info: 1 Baris Contoh (Light Green Sesuai Mockup)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: const Color(0xFFF0FDF4),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: const Color(0xFFDCFCE7)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  Icons.info_outline_rounded,
                  size: 16,
                  color: Color(0xFF059669),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Template menyediakan 1 baris contoh sebagai panduan pengisian, dan baris lainnya kosong.',
                    style: GoogleFonts.poppins(
                      fontSize: 11,
                      color: const Color(0xFF065F46),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Kolom pada template (.xlsx):
          Text(
            'Kolom pada template (.xlsx):',
            style: GoogleFonts.poppins(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: _textDark,
            ),
          ),
          const SizedBox(height: 8),
          _buildColumnSpecTable(),
        ],
      ),
    );
  }

  Widget _buildUploadCard({required bool isStep1}) {
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Unggah File Jadwal',
                style: GoogleFonts.poppins(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: _textDark,
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 9, vertical: 3.5),
                decoration: BoxDecoration(
                  color: const Color(0xFFF3F4F6),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  '.xlsx / .xls',
                  style: GoogleFonts.poppins(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: const Color(0xFF6B7280),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'Pilih file Excel (.xlsx atau .xls) yang telah diisi sesuai template.',
            style: GoogleFonts.poppins(
              fontSize: 12,
              color: _textMuted,
            ),
          ),
          const SizedBox(height: 16),

          // Drop zone putus-putus
          CustomPaint(
            painter: _DashedBorderPainter(
              color: _isWrongFormat
                  ? const Color(0xFFDC2626)
                  : const Color(0xFFA7F3D0),
              strokeWidth: 1.5,
              radius: 12,
              dashWidth: 6,
              dashSpace: 4,
            ),
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () {
                _pickFile();
                if (isStep1) {
                  setState(() => _currentStep = 2);
                  _runValidation();
                }
              },
              child: Container(
                width: double.infinity,
                padding:
                    const EdgeInsets.symmetric(horizontal: 20, vertical: 26),
                decoration: BoxDecoration(
                  color: const Color(0xFFF9FBFA),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      width: 48,
                      height: 48,
                      decoration: const BoxDecoration(
                        color: _primaryGreen,
                        shape: BoxShape.circle,
                      ),
                      alignment: Alignment.center,
                      child: const Icon(
                        Icons.cloud_upload_outlined,
                        color: Colors.white,
                        size: 24,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Seret dan lepas file Excel di sini',
                      style: GoogleFonts.poppins(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        color: _textDark,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'atau klik area ini untuk memilih file dari komputer Anda',
                      style: GoogleFonts.poppins(
                        fontSize: 11.5,
                        color: _textMuted,
                      ),
                    ),
                    const SizedBox(height: 12),

                    // File terpilih atau tombol pilih
                    if (_selectedFileName == null)
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 6),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(6),
                              border:
                                  Border.all(color: const Color(0xFFD1D5DB)),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(Icons.folder_open_outlined,
                                    size: 15, color: Color(0xFF4B5563)),
                                const SizedBox(width: 6),
                                Text(
                                  'Pilih File Excel',
                                  style: GoogleFonts.poppins(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w600,
                                    color: const Color(0xFF374151),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 10),
                          Text(
                            'Maks. 5 MB',
                            style: GoogleFonts.poppins(
                              fontSize: 11.5,
                              color: _textMuted,
                            ),
                          ),
                        ],
                      )
                    else
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 8),
                        decoration: BoxDecoration(
                          color: _isWrongFormat
                              ? const Color(0xFFFEF2F2)
                              : const Color(0xFFECFDF5),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: _isWrongFormat
                                ? const Color(0xFFFCA5A5)
                                : _lightGreenBorder,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              _isWrongFormat
                                  ? Icons.error_outline_rounded
                                  : Icons.description_outlined,
                              color: _isWrongFormat
                                  ? const Color(0xFFDC2626)
                                  : const Color(0xFF059669),
                              size: 17,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              '$_selectedFileName ($_selectedFileSize)',
                              style: GoogleFonts.poppins(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: _isWrongFormat
                                    ? const Color(0xFFDC2626)
                                    : const Color(0xFF065F46),
                              ),
                            ),
                            const SizedBox(width: 10),
                            InkWell(
                              onTap: () {
                                setState(() {
                                  _selectedFileName = null;
                                  _selectedFileSize = null;
                                  _hasValidated = false;
                                  _isWrongFormat = false;
                                  _isWrongColumnFormat = false;
                                });
                              },
                              child: const Icon(
                                Icons.close_rounded,
                                size: 16,
                                color: Color(0xFF6B7280),
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),

          // Pesan Error jika file bukan .xlsx (PRD Bagian 2.B)
          if (_isWrongFormat)
            Padding(
              padding: const EdgeInsets.only(top: 6, left: 2),
              child: Text(
                'Format file harus .xlsx',
                style: GoogleFonts.poppins(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: const Color(0xFFDC2626),
                ),
              ),
            ),

          const SizedBox(height: 16),

          // Tombol Bawah Card Upload Sesuai Desain Mockup
          if (isStep1)
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    'Pastikan data sudah sesuai sebelum menekan tombol impor.',
                    style: GoogleFonts.poppins(
                      fontSize: 11.5,
                      color: _textMuted,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _darkGreen,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 20, vertical: 11),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  onPressed: () {
                    if (_selectedFileName == null) {
                      _pickFile();
                    }
                    setState(() => _currentStep = 2);
                    _runValidation();
                  },
                  icon: const Icon(Icons.file_download_outlined, size: 16),
                  label: Text(
                    'Import Jadwal',
                    style: GoogleFonts.poppins(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            )
          else
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF2563EB),
                    foregroundColor: Colors.white,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 22, vertical: 11),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  onPressed: (_selectedFileName == null ||
                          _isWrongFormat ||
                          _isValidating)
                      ? null
                      : _runValidation,
                  icon: _isValidating
                      ? const SizedBox(
                          width: 15,
                          height: 15,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.rule_rounded, size: 16),
                  label: Text(
                    _isValidating ? 'Memvalidasi...' : 'Validasi',
                    style: GoogleFonts.poppins(
                      fontSize: 12.5,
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

  Widget _buildGuideStep({
    required IconData icon,
    required String step,
    required String desc,
  }) {
    return Expanded(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(7),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: Icon(icon, size: 16, color: const Color(0xFF2563EB)),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  step,
                  style: GoogleFonts.poppins(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: _textDark,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  desc,
                  style: GoogleFonts.poppins(
                    fontSize: 11,
                    color: _textMuted,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildColumnSpecTable() {
    final columns = [
      {'nama': 'Tanggal', 'format': 'YYYY-MM-DD'},
      {'nama': 'Jam Mulai', 'format': 'HH:MM (07:30)'},
      {'nama': 'Jam Selesai', 'format': 'HH:MM (09:00)'},
      {'nama': 'Nama Kelas', 'format': 'XI TKJ 2'},
      {'nama': 'Kode Mata Pelajaran', 'format': 'MTK-11'},
      {'nama': 'Email Guru', 'format': 'guru@sekolah.sch.id'},
    ];

    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFFF9FAFB),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFFE5E7EB)),
      ),
      child: Column(
        children: columns.map((col) {
          final isLast = col == columns.last;
          return Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              border: Border(
                bottom: isLast
                    ? BorderSide.none
                    : const BorderSide(color: Color(0xFFE5E7EB)),
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  col['nama']!,
                  style: GoogleFonts.poppins(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: const Color(0xFF374151),
                  ),
                ),
                Text(
                  col['format']!,
                  style: GoogleFonts.poppins(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: _textDark,
                  ),
                ),
              ],
            ),
          );
        }).toList(),
      ),
    );
  }

  // ===========================================================================
  // LANGKAH 2: UPLOAD & HASIL VALIDASI (SESUAI PRD 2)
  // ===========================================================================
  Widget _buildStep2Content(bool isWide) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Banner Validasi Error Format Kolom (PRD Bagian 2.B)
        if (_isWrongColumnFormat) ...[
          Container(
            width: double.infinity,
            margin: const EdgeInsets.only(bottom: 16),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
            decoration: BoxDecoration(
              color: const Color(0xFFFEF2F2),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: const Color(0xFFFEE2E2)),
            ),
            child: Row(
              children: [
                const Icon(Icons.error_outline_rounded,
                    size: 18, color: Color(0xFFDC2626)),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Format kolom tidak sesuai template. Unduh ulang template dan sesuaikan.',
                    style: GoogleFonts.poppins(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: const Color(0xFFDC2626),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],

        // 1. Area Upload File Excel (.xlsx) Sesuai Desain Mockup
        _buildUploadCard(isStep1: false),

        const SizedBox(height: 20),

        // 2. HASIL VALIDASI (3 Blok Ringkasan Berwarna Berbeda Sesuai PRD 2.A & 2.B)
        if (_hasValidated) ...[
          if (_isEmptyFile) ...[
            // Kondisi file kosong (hanya header)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 40),
              alignment: Alignment.center,
              child: Column(
                children: [
                  const Icon(Icons.inbox_outlined,
                      size: 48, color: Color(0xFF9CA3AF)),
                  const SizedBox(height: 10),
                  Text(
                    'Tidak ada data untuk diimport',
                    style: GoogleFonts.poppins(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w600,
                      color: _textMuted,
                    ),
                  ),
                ],
              ),
            ),
          ] else ...[
            Text(
              'Hasil Validasi Berkas Excel',
              style: GoogleFonts.poppins(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: _textDark,
              ),
            ),
            const SizedBox(height: 12),

            // Blok 1: 🟢 Baris Valid (Kartu Hijau)
            _buildValidationCard(
              title: 'Baris Valid',
              count: _validCount,
              badgeColor: const Color(0xFF10B981),
              bgColor: const Color(0xFFECFDF5),
              borderColor: const Color(0xFFA7F3D0),
              textColor: const Color(0xFF065F46),
              icon: Icons.check_circle_outline_rounded,
              items: [
                'Baris 2 · 2026-10-19 · 07:30 - 09:00 · XI TKJ 2 · MTK-11 (Matematika) · Drs. Bambang Sutrisno, M.Pd.',
                'Baris 3 · 2026-10-19 · 09:15 - 10:45 · XI TKJ 2 · TKJ-202 (Jaringan Komputer) · Ahmad Fauzi, M.Pd.',
                'Baris 4 · 2026-10-20 · 07:30 - 09:00 · XI TKJ 2 · FIS-102 (Fisika Terapan) · Siti Rahmawati, S.Si.',
                'dan 115 baris valid lainnya siap dimasukkan ke database...',
              ],
            ),
            const SizedBox(height: 14),

            // Blok 2: 🟡 Baris Dilewati (Duplikat) (Kartu Kuning)
            _buildValidationCard(
              title: 'Baris Dilewati (Duplikat)',
              count: _duplicateCount,
              badgeColor: const Color(0xFFF59E0B),
              bgColor: const Color(0xFFFFFBEB),
              borderColor: const Color(0xFFFEF08A),
              textColor: const Color(0xFF92400E),
              icon: Icons.copy_rounded,
              items: [
                'Baris 14 · Sudah ada jadwal pada kelas, tanggal, dan jam ini (Kelas X-A, 12 Okt 2026, 07:00 - 08:30)',
                'Baris 28 · Sudah ada jadwal pada kelas, tanggal, dan jam ini (Kelas X-A, 13 Okt 2026, 08:30 - 10:00)',
                'Baris 45 · Sudah ada jadwal pada kelas, tanggal, dan jam ini (Kelas X-B, 14 Okt 2026, 07:15 - 08:45)',
                'Baris 60 · Sudah ada jadwal pada kelas, tanggal, dan jam ini (Kelas XI TKJ 2, 15 Okt 2026, 09:00 - 10:30)',
              ],
            ),
            const SizedBox(height: 14),

            // Blok 3: 🔴 Baris Error (Kartu Merah)
            _buildValidationCard(
              title: 'Baris Error',
              count: _errorCount,
              badgeColor: const Color(0xFFDC2626),
              bgColor: const Color(0xFFFEF2F2),
              borderColor: const Color(0xFFFEE2E2),
              textColor: const Color(0xFF991B1B),
              icon: Icons.cancel_outlined,
              items: [
                'Baris 35 · Jam mulai harus sebelum jam selesai (09:00 - 08:30)',
                'Baris 72 · Kelas tidak ditemukan atau tidak aktif (XII TKJ 3)',
                'Baris 91 · Mata pelajaran tidak ditemukan atau tidak aktif (PKN-INVALID)',
              ],
            ),
          ],
        ],

        const SizedBox(height: 24),

        // 3. Tombol Aksi Bawah Langkah 2 Sesuai PRD 2.A:
        // - "Unduh Daftar Error" (outline, hanya muncul jika ada error)
        // - "Upload Ulang" (outline)
        // - "Import Baris Valid" (primary, disabled jika 0 baris valid)
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              children: [
                OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    side: const BorderSide(color: Color(0xFFD1D5DB)),
                    foregroundColor: const Color(0xFF4B5563),
                    padding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 11),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  onPressed: () => setState(() => _currentStep = 1),
                  child: Text(
                    'Kembali ke Langkah 1',
                    style: GoogleFonts.poppins(fontSize: 12.5),
                  ),
                ),
                if (_hasValidated && _errorCount > 0) ...[
                  const SizedBox(width: 10),
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      side: const BorderSide(color: Color(0xFFFCA5A5)),
                      foregroundColor: const Color(0xFFDC2626),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 11),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    onPressed: _downloadErrorList,
                    icon: const Icon(Icons.file_download_outlined, size: 16),
                    label: Text(
                      'Unduh Daftar Error',
                      style: GoogleFonts.poppins(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ],
            ),
            Row(
              children: [
                if (_hasValidated)
                  OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      side: const BorderSide(color: Color(0xFFD1D5DB)),
                      foregroundColor: const Color(0xFF4B5563),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 11),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    onPressed: () {
                      setState(() {
                        _selectedFileName = null;
                        _hasValidated = false;
                      });
                    },
                    child: Text(
                      'Upload Ulang',
                      style: GoogleFonts.poppins(fontSize: 12.5),
                    ),
                  ),
                const SizedBox(width: 10),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _validCount > 0 && _hasValidated
                        ? _darkGreen
                        : const Color(0xFF9CA3AF),
                    foregroundColor: Colors.white,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 22, vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  onPressed: (_validCount > 0 && _hasValidated && !_isImporting)
                      ? _executeImportBarisValid
                      : null,
                  icon: _isImporting
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.check_rounded, size: 16),
                  label: Text(
                    _isImporting
                        ? 'Memproses...'
                        : 'Import Baris Valid ($_validCount)',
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

  Widget _buildValidationCard({
    required String title,
    required int count,
    required Color badgeColor,
    required Color bgColor,
    required Color borderColor,
    required Color textColor,
    required IconData icon,
    required List<String> items,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 18, color: badgeColor),
              const SizedBox(width: 8),
              Text(
                title,
                style: GoogleFonts.poppins(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: textColor,
                ),
              ),
              const Spacer(),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                decoration: BoxDecoration(
                  color: badgeColor,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  '$count Baris',
                  style: GoogleFonts.poppins(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: items.map((item) {
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('• ',
                        style: GoogleFonts.poppins(
                            color: textColor, fontWeight: FontWeight.bold)),
                    Expanded(
                      child: Text(
                        item,
                        style: GoogleFonts.poppins(
                          fontSize: 11.5,
                          color: textColor,
                          height: 1.35,
                        ),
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

  // ===========================================================================
  // LANGKAH 3: HASIL IMPORT (SESUAI PRD 3)
  // ===========================================================================
  Widget _buildStep3Content(bool isWide) {
    if (_isServerError) {
      // Kondisi Server Error (PRD 3.B: "Import gagal diproses. Coba lagi." + tombol "Coba Lagi")
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(32),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: _borderColor),
        ),
        alignment: Alignment.center,
        child: Column(
          children: [
            Container(
              width: 68,
              height: 68,
              decoration: const BoxDecoration(
                color: Color(0xFFFEF2F2),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.error_outline_rounded,
                color: Color(0xFFDC2626),
                size: 38,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Import gagal diproses. Coba lagi.',
              style: GoogleFonts.poppins(
                fontSize: 16.5,
                fontWeight: FontWeight.w700,
                color: const Color(0xFFDC2626),
              ),
            ),
            const SizedBox(height: 18),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFDC2626),
                foregroundColor: Colors.white,
              ),
              onPressed: () => setState(() => _isServerError = false),
              child: const Text('Coba Lagi'),
            ),
          ],
        ),
      );
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _borderColor),
      ),
      child: Column(
        children: [
          // Ikon Besar Sukses (Centang hijau dalam lingkaran sesuai PRD 3.A)
          Container(
            width: 72,
            height: 72,
            decoration: const BoxDecoration(
              color: Color(0xFFECFDF5),
              shape: BoxShape.circle,
            ),
            alignment: Alignment.center,
            child: const Icon(
              Icons.check_circle_rounded,
              color: _primaryGreen,
              size: 46,
            ),
          ),
          const SizedBox(height: 18),

          Text(
            'Import Jadwal Berhasil!',
            style: GoogleFonts.poppins(
              fontSize: 20,
              fontWeight: FontWeight.w700,
              color: _textDark,
            ),
          ),
          const SizedBox(height: 8),

          // Ringkasan Angka Akhir Sesuai PRD 3.A:
          // "118 jadwal berhasil diimport, 4 dilewati (duplikat), 3 gagal"
          Text(
            '$_validCount jadwal berhasil diimport, $_duplicateCount dilewati (duplikat), $_errorCount gagal',
            textAlign: TextAlign.center,
            style: GoogleFonts.poppins(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: _textMuted,
            ),
          ),
          const SizedBox(height: 24),

          // Kartu Rangkuman Sukses
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
            decoration: BoxDecoration(
              color: const Color(0xFFF9FAFB),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0xFFE5E7EB)),
            ),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('Total Alokasi Diproses',
                        style: GoogleFonts.poppins(
                            fontSize: 12.5, color: _textMuted)),
                    Text(
                      '${_validCount + _duplicateCount + _errorCount} slot',
                      style: GoogleFonts.poppins(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: _textDark,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('Alokasi Masuk Database Sekolah',
                        style: GoogleFonts.poppins(
                            fontSize: 12.5, color: _textMuted)),
                    Text(
                      '$_validCount jadwal',
                      style: GoogleFonts.poppins(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: _primaryGreen,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 32),

          // Tombol Aksi Langkah 3:
          // - "Lihat Jadwal" (primary, mengarah ke Halaman Daftar Jadwal)
          // - "Import File Lain" (outline, kembali ke langkah 1)
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  side: const BorderSide(color: Color(0xFFD1D5DB)),
                  foregroundColor: const Color(0xFF4B5563),
                  padding: const EdgeInsets.symmetric(
                      horizontal: 20, vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                onPressed: () {
                  setState(() {
                    _currentStep = 1;
                    _selectedFileName = null;
                    _hasValidated = false;
                  });
                },
                icon: const Icon(Icons.refresh_rounded, size: 16),
                label: Text(
                  'Import File Lain',
                  style: GoogleFonts.poppins(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              const SizedBox(width: 14),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: _darkGreen,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(
                      horizontal: 24, vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                onPressed: () {
                  Navigator.pushReplacement(
                    context,
                    MaterialPageRoute(
                        builder: (_) => const ScheduleListPage()),
                  );
                },
                icon: const Icon(Icons.calendar_today_outlined, size: 16),
                label: Text(
                  'Lihat Jadwal',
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

  // --- HEADER ATAS (Breadcrumbs & Role Badge) ---
  Widget _buildTopHeader(bool isWide) {
    return Container(
      height: 60,
      padding: const EdgeInsets.symmetric(horizontal: 28),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(
          bottom: BorderSide(color: Color(0xFFF1F3F5), width: 1.5),
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              if (!isWide)
                Builder(
                  builder: (ctx) => IconButton(
                    icon: const Icon(Icons.menu_rounded, size: 22),
                    color: _textDark,
                    onPressed: () => Scaffold.of(ctx).openDrawer(),
                  ),
                ),
              InkWell(
                onTap: () {
                  MasterDataNavigator.navigate(
                    context,
                    AppSidebar.menuBeranda,
                    currentMenu: AppSidebar.menuJadwal,
                  );
                },
                child: Text(
                  'Dashboard',
                  style: GoogleFonts.poppins(
                    fontSize: 12.5,
                    color: _textMuted,
                    fontWeight: FontWeight.w400,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              const Icon(Icons.chevron_right_rounded,
                  size: 16, color: Color(0xFF9CA3AF)),
              const SizedBox(width: 8),
              InkWell(
                onTap: () {
                  Navigator.pushReplacement(
                    context,
                    MaterialPageRoute(
                        builder: (_) => const ScheduleListPage()),
                  );
                },
                child: Text(
                  'Jadwal Pelajaran',
                  style: GoogleFonts.poppins(
                    fontSize: 12.5,
                    color: _textMuted,
                    fontWeight: FontWeight.w400,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              const Icon(Icons.chevron_right_rounded,
                  size: 16, color: Color(0xFF9CA3AF)),
              const SizedBox(width: 8),
              Text(
                'Import Jadwal',
                style: GoogleFonts.poppins(
                  fontSize: 12.5,
                  color: _textDark,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),

          // Role Badge: Role: Admin
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: _lightGreenBg,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: _lightGreenBorder),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.verified_user_outlined,
                  size: 14,
                  color: Color(0xFF059669),
                ),
                const SizedBox(width: 6),
                Text(
                  'Role: Admin',
                  style: GoogleFonts.poppins(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: const Color(0xFF059669),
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

/// CustomPainter untuk membuat border putus-putus (Dashed Border)
class _DashedBorderPainter extends CustomPainter {
  final Color color;
  final double strokeWidth;
  final double radius;
  final double dashWidth;
  final double dashSpace;

  _DashedBorderPainter({
    required this.color,
    this.strokeWidth = 1.5,
    this.radius = 12.0,
    this.dashWidth = 6.0,
    this.dashSpace = 4.0,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = strokeWidth
      ..style = PaintingStyle.stroke;

    final rrect = RRect.fromRectAndRadius(
      Rect.fromLTWH(
        strokeWidth / 2,
        strokeWidth / 2,
        size.width - strokeWidth,
        size.height - strokeWidth,
      ),
      Radius.circular(radius),
    );

    final path = Path()..addRRect(rrect);
    final metrics = path.computeMetrics();

    for (final metric in metrics) {
      double distance = 0.0;
      while (distance < metric.length) {
        final len = (distance + dashWidth < metric.length)
            ? dashWidth
            : metric.length - distance;
        final extract = metric.extractPath(distance, distance + len);
        canvas.drawPath(extract, paint);
        distance += dashWidth + dashSpace;
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DashedBorderPainter oldDelegate) =>
      oldDelegate.color != color ||
      oldDelegate.strokeWidth != strokeWidth ||
      oldDelegate.radius != radius;
}
