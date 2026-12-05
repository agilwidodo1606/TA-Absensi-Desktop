import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../services/uploaded_letter_service.dart';
import '../widgets/app_sidebar.dart';
import '../widgets/master_data_navigator.dart';
import '../widgets/master_data_top_bar.dart';
import 'access_denied_page.dart';

/// Standalone entrypoint untuk pratinjau langsung Halaman Surat yang Diunggah:
/// `flutter run -d chrome -t lib/pages/uploaded_letters_page.dart`
void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const _StandaloneUploadedLettersApp());
}

class _StandaloneUploadedLettersApp extends StatelessWidget {
  const _StandaloneUploadedLettersApp();

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'E-Absensi - Surat yang Diunggah',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        textTheme: GoogleFonts.poppinsTextTheme(),
        scaffoldBackgroundColor: const Color(0xFFF5F6FA),
      ),
      home: UploadedLettersPage(
        apiService: DummyUploadedLetterApiService.shared,
      ),
    );
  }
}

/// Halaman 9 (Posisi Admin/Waka/Guru/Wali Kelas — Murni Lihat):
/// Surat yang Diunggah.
///
/// Mengikuti desain tabel & filter serta seluruh aturan PRD:
/// - Hanya dapat diakses oleh Admin, Waka Kesiswaan, Guru, Wali Kelas (Siswa/Siswa Inti -> 403)
/// - Filter pencarian siswa, tanggal, kelas, dan jenis surat (Dispensasi / Pulang Tatib)
/// - Menampilkan nama siswa, jenis dengan ikon pembeda, tanggal unggah, nama Siswa Inti pengunggah,
///   catatan, file surat, serta pratinjau file (tap untuk perbesar) & download
/// - Tanpa tombol approve/reject sama sekali (murni lihat sesuai Prinsip 0.3 No. 4 PRD Epic 5)
/// - State kosong: "Belum ada surat yang diunggah" menggantikan daftar
class UploadedLettersPage extends StatefulWidget {
  final UploadedLetterApiService apiService;
  final UploadedLetterViewerRole currentRole;
  final String currentUserName;
  final ValueChanged<String>? onSidebarNavigate;

  const UploadedLettersPage({
    super.key,
    required this.apiService,
    this.currentRole = UploadedLetterViewerRole.admin,
    this.currentUserName = 'Admin E-Absensi',
    this.onSidebarNavigate,
  });

  @override
  State<UploadedLettersPage> createState() => _UploadedLettersPageState();
}

class _UploadedLettersPageState extends State<UploadedLettersPage> {
  static const Color _bgColor = Color(0xFFF5F6FA);
  static const Color _borderColor = Color(0xFFE5E7EB);
  static const Color _textDark = Color(0xFF1E1B2E);
  static const Color _textMuted = Color(0xFF6B7280);
  static const Color _primaryGreen = Color(0xFF15803D);
  static const Color _softGreenBg = Color(0xFFDCFCE7);
  static const Color _softGreenText = Color(0xFF166534);
  static const Color _dispensasiBg = Color(0xFFF3E8FF);
  static const Color _dispensasiText = Color(0xFF7E22CE);
  static const Color _pulangTatibBg = Color(0xFFFEF9C3);
  static const Color _pulangTatibText = Color(0xFFA16207);

  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  final TextEditingController _searchCtrl = TextEditingController();

  DateTime? _selectedDate;
  String _selectedClass = 'Semua Kelas';
  UploadedLetterType? _selectedType;

  bool _isLoading = true;
  bool _forceEmptyPreview = false;
  String? _errorMessage;
  UploadedLetterListResult? _result;

  @override
  void initState() {
    super.initState();
    if (widget.currentRole.canAccess) {
      _loadLetters();
    }
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadLetters() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final res = await widget.apiService.getUploadedLetters(
        search: _searchCtrl.text,
        dateFilter: _selectedDate,
        classFilter: _selectedClass == 'Semua Kelas' ? null : _selectedClass,
        typeFilter: _selectedType,
      );
      if (!mounted) return;
      setState(() {
        _result = res;
        _isLoading = false;
      });
    } on UploadedLetterException catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = e.message;
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Gagal memuat data. Coba lagi.';
        _isLoading = false;
      });
    }
  }

  Future<void> _pickDateFilter() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate ?? DateTime(2026, 11, 27),
      firstDate: DateTime(2024, 1, 1),
      lastDate: DateTime(2030, 12, 31),
    );
    if (picked == null || !mounted) return;
    setState(() {
      _forceEmptyPreview = false;
      _selectedDate = DateTime(picked.year, picked.month, picked.day);
    });
    _loadLetters();
  }

  void _resetFilters() {
    _searchCtrl.clear();
    setState(() {
      _selectedDate = null;
      _selectedClass = 'Semua Kelas';
      _selectedType = null;
      _forceEmptyPreview = false;
    });
    _loadLetters();
  }

  Future<void> _handleDownload(UploadedLetterItem item) async {
    try {
      final msg = await widget.apiService.downloadLetter(item);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(msg, style: GoogleFonts.poppins(fontSize: 12.5)),
          backgroundColor: _primaryGreen,
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Gagal mengunduh file "${item.fileName}".',
            style: GoogleFonts.poppins(fontSize: 12.5),
          ),
          backgroundColor: const Color(0xFFDC2626),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _openPreviewModal(UploadedLetterItem item) async {
    await showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildFileFormatIcon(item.fileFormat, size: 36),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            item.fileName,
                            style: GoogleFonts.poppins(
                              fontSize: 15.5,
                              fontWeight: FontWeight.w700,
                              color: _textDark,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${item.fileFormat} · ${item.fileSizeLabel} · Diunggah oleh ${item.uploadedByName}',
                            style: GoogleFonts.poppins(
                              fontSize: 12,
                              color: _textMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.of(ctx).pop(),
                      icon: const Icon(Icons.close_rounded, size: 18),
                      color: _textMuted,
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(
                        minWidth: 28,
                        minHeight: 28,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Wrap(
                  spacing: 10,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    _buildTypeBadge(item.letterType),
                    _buildMetaChip(Icons.person_outline_rounded, item.studentName),
                    _buildMetaChip(Icons.meeting_room_outlined, item.className),
                    _buildMetaChip(
                      Icons.calendar_today_outlined,
                      formatUploadedLetterDate(item.uploadDate),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF9FAFB),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: _borderColor),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'PRATINJAU DOKUMEN SURAT',
                        style: GoogleFonts.poppins(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          color: _textMuted,
                          letterSpacing: 0.6,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        item.previewSummary,
                        style: GoogleFonts.poppins(
                          fontSize: 13,
                          height: 1.6,
                          color: _textDark,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: _borderColor),
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.notes_rounded,
                              size: 16,
                              color: _textMuted,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Catatan: ${item.notes}',
                                style: GoogleFonts.poppins(
                                  fontSize: 12,
                                  color: _textMuted,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    OutlinedButton(
                      onPressed: () => Navigator.of(ctx).pop(),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: _textDark,
                        side: const BorderSide(color: _borderColor),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      child: Text(
                        'Tutup',
                        style: GoogleFonts.poppins(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    ElevatedButton.icon(
                      onPressed: () {
                        Navigator.of(ctx).pop();
                        _handleDownload(item);
                      },
                      icon: const Icon(Icons.download_rounded, size: 16),
                      label: Text(
                        'Download',
                        style: GoogleFonts.poppins(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _primaryGreen,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildMetaChip(IconData icon, String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: const Color(0xFFF3F4F6),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: _textMuted),
          const SizedBox(width: 6),
          Text(
            text,
            style: GoogleFonts.poppins(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: _textDark,
            ),
          ),
        ],
      ),
    );
  }

  void _handleSidebarMenu(String menu) {
    if (menu == AppSidebar.menuSuratDiunggah) return;
    if (widget.onSidebarNavigate != null) {
      widget.onSidebarNavigate!(menu);
      return;
    }
    MasterDataNavigator.navigate(
      context,
      menu,
      currentMenu: AppSidebar.menuSuratDiunggah,
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.currentRole.canAccess) {
      return AccessDeniedPage(
        customMessage:
            'Role "${widget.currentRole.badgeLabel}" tidak memiliki akses ke halaman Surat yang Diunggah.',
        onBackToDashboard: Navigator.canPop(context)
            ? () => Navigator.of(context).pop()
            : null,
      );
    }

    final hideSidebar = EmbeddedSidebarScope.isEmbedded(context);

    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth >= 960;
        final isCompact = constraints.maxWidth < 900;

        return Scaffold(
          key: _scaffoldKey,
          backgroundColor: _bgColor,
          drawer: (isWide || hideSidebar)
              ? null
              : AppSidebarDrawer(
                  selectedMenu: AppSidebar.menuSuratDiunggah,
                  onSelectMenu: _handleSidebarMenu,
                ),
          body: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (isWide && !hideSidebar)
                SizedBox(
                  width: AppSidebar.sidebarWidth,
                  child: AppSidebar(
                    selectedMenu: AppSidebar.menuSuratDiunggah,
                    onSelectMenu: _handleSidebarMenu,
                  ),
                ),
              Expanded(
                child: Column(
                  children: [
                    MasterDataTopBar(
                      isWide: isWide,
                      breadcrumbs: const [
                        'Rekap absensi',
                        'Surat yang Diunggah',
                      ],
                      roleBadgeLabel: widget.currentRole.badgeLabel,
                      userName: widget.currentUserName,
                      userSubtitle: widget.currentRole.displaySubtitle,
                    ),
                    Expanded(
                      child: SingleChildScrollView(
                        padding: EdgeInsets.symmetric(
                          horizontal: isWide ? 32 : 16,
                          vertical: 20,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _buildPageHeader(isCompact),
                            const SizedBox(height: 18),
                            _buildFilterBar(isCompact),
                            const SizedBox(height: 18),
                            _buildListSection(isCompact),
                            const SizedBox(height: 32),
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

  Widget _buildPageHeader(bool isCompact) {
    final titleBlock = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Surat yang Diunggah',
          style: GoogleFonts.poppins(
            fontSize: 22,
            fontWeight: FontWeight.w700,
            color: _textDark,
            letterSpacing: -0.2,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'Lihat, pratinjau, dan unduh dokumen surat Pulang Tatib serta Dispensasi yang diunggah oleh Siswa Inti.',
          style: GoogleFonts.poppins(
            fontSize: 12.5,
            color: _textMuted,
          ),
        ),
      ],
    );

    final toggleEmptyBtn = OutlinedButton.icon(
      onPressed: () =>
          setState(() => _forceEmptyPreview = !_forceEmptyPreview),
      icon: Icon(
        _forceEmptyPreview
            ? Icons.visibility_outlined
            : Icons.desktop_windows_outlined,
        size: 16,
        color: _textDark,
      ),
      label: Text(
        _forceEmptyPreview ? 'Tampilkan Data' : 'Lihat Tampilan Kosong',
        style: GoogleFonts.poppins(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: _textDark,
        ),
      ),
      style: OutlinedButton.styleFrom(
        backgroundColor: Colors.white,
        side: const BorderSide(color: _borderColor),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
    );

    if (isCompact) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          titleBlock,
          const SizedBox(height: 12),
          toggleEmptyBtn,
        ],
      );
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(child: titleBlock),
        const SizedBox(width: 16),
        toggleEmptyBtn,
      ],
    );
  }

  Widget _buildFilterBar(bool isCompact) {
    final classes = _result?.availableClasses ?? const ['XI IPA 1', 'X IPA 1', 'X IPA 2'];
    final classOptions = ['Semua Kelas', ...classes];
    final currentClass =
        classOptions.contains(_selectedClass) ? _selectedClass : 'Semua Kelas';

    final searchField = _buildLabeledFilter(
      label: 'Cari Nama Siswa',
      child: SizedBox(
        height: 40,
        child: TextField(
          controller: _searchCtrl,
          onChanged: (_) {
            if (_forceEmptyPreview) {
              setState(() => _forceEmptyPreview = false);
            }
            _loadLetters();
          },
          style: GoogleFonts.poppins(fontSize: 12.5, color: _textDark),
          decoration: InputDecoration(
            hintText: 'Ketik nama siswa...',
            hintStyle: GoogleFonts.poppins(fontSize: 12.5, color: _textMuted),
            filled: true,
            fillColor: const Color(0xFFF9FAFB),
            isDense: true,
            prefixIcon: const Icon(
              Icons.search_rounded,
              size: 18,
              color: _textMuted,
            ),
            suffixIcon: _searchCtrl.text.isEmpty
                ? null
                : IconButton(
                    icon: const Icon(Icons.close_rounded, size: 16),
                    onPressed: () {
                      _searchCtrl.clear();
                      _loadLetters();
                    },
                  ),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 10,
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: const BorderSide(color: _borderColor),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: const BorderSide(color: _borderColor),
            ),
          ),
        ),
      ),
    );

    final dateField = _buildLabeledFilter(
      label: 'Tanggal',
      child: InkWell(
        onTap: _pickDateFilter,
        borderRadius: BorderRadius.circular(8),
        child: Container(
          height: 40,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: const Color(0xFFF9FAFB),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: _borderColor),
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  _selectedDate == null
                      ? 'mm/dd/yyyy'
                      : formatLetterInputDate(_selectedDate!),
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.poppins(
                    fontSize: 12.5,
                    color: _selectedDate == null ? _textMuted : _textDark,
                  ),
                ),
              ),
              if (_selectedDate != null)
                InkWell(
                  onTap: () {
                    setState(() => _selectedDate = null);
                    _loadLetters();
                  },
                  child: const Padding(
                    padding: EdgeInsets.only(right: 4),
                    child: Icon(Icons.close_rounded, size: 15, color: _textMuted),
                  ),
                ),
              const Icon(
                Icons.calendar_today_outlined,
                size: 15,
                color: _textMuted,
              ),
            ],
          ),
        ),
      ),
    );

    final classDropdown = _buildLabeledFilter(
      label: 'Kelas',
      child: Container(
        height: 40,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: const Color(0xFFF9FAFB),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: _borderColor),
        ),
        child: DropdownButtonHideUnderline(
          child: DropdownButton<String>(
            value: currentClass,
            isExpanded: true,
            icon: const Icon(
              Icons.keyboard_arrow_down_rounded,
              size: 18,
              color: _textMuted,
            ),
            style: GoogleFonts.poppins(fontSize: 12.5, color: _textDark),
            items: classOptions
                .map(
                  (c) => DropdownMenuItem<String>(
                    value: c,
                    child: Text(c, overflow: TextOverflow.ellipsis),
                  ),
                )
                .toList(),
            onChanged: (val) {
              if (val == null) return;
              setState(() {
                _forceEmptyPreview = false;
                _selectedClass = val;
              });
              _loadLetters();
            },
          ),
        ),
      ),
    );

    final typeDropdown = _buildLabeledFilter(
      label: 'Jenis Surat',
      child: Container(
        height: 40,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: const Color(0xFFF9FAFB),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: _borderColor),
        ),
        child: DropdownButtonHideUnderline(
          child: DropdownButton<String>(
            value: _selectedType?.label ?? 'Semua Jenis',
            isExpanded: true,
            icon: const Icon(
              Icons.keyboard_arrow_down_rounded,
              size: 18,
              color: _textMuted,
            ),
            style: GoogleFonts.poppins(fontSize: 12.5, color: _textDark),
            items: const ['Semua Jenis', 'Dispensasi', 'Pulang Tatib']
                .map(
                  (t) => DropdownMenuItem<String>(
                    value: t,
                    child: Text(t, overflow: TextOverflow.ellipsis),
                  ),
                )
                .toList(),
            onChanged: (val) {
              setState(() {
                _forceEmptyPreview = false;
                if (val == 'Dispensasi') {
                  _selectedType = UploadedLetterType.dispensasi;
                } else if (val == 'Pulang Tatib') {
                  _selectedType = UploadedLetterType.pulangTatib;
                } else {
                  _selectedType = null;
                }
              });
              _loadLetters();
            },
          ),
        ),
      ),
    );

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _borderColor),
      ),
      child: isCompact
          ? LayoutBuilder(
              builder: (context, constraints) {
                final double itemWidth = constraints.maxWidth >= 520
                    ? (constraints.maxWidth - 12) / 2
                    : constraints.maxWidth;
                return Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: [
                    SizedBox(width: itemWidth, child: searchField),
                    SizedBox(width: itemWidth, child: dateField),
                    SizedBox(width: itemWidth, child: classDropdown),
                    SizedBox(width: itemWidth, child: typeDropdown),
                  ],
                );
              },
            )
          : Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(flex: 3, child: searchField),
                const SizedBox(width: 12),
                Expanded(flex: 2, child: dateField),
                const SizedBox(width: 12),
                Expanded(flex: 2, child: classDropdown),
                const SizedBox(width: 12),
                Expanded(flex: 2, child: typeDropdown),
              ],
            ),
    );
  }

  Widget _buildLabeledFilter({required String label, required Widget child}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          style: GoogleFonts.poppins(
            fontSize: 11.5,
            fontWeight: FontWeight.w600,
            color: _textMuted,
          ),
        ),
        const SizedBox(height: 6),
        child,
      ],
    );
  }

  Widget _buildListSection(bool isCompact) {
    final items = _forceEmptyPreview
        ? const <UploadedLetterItem>[]
        : (_result?.items ?? const <UploadedLetterItem>[]);

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
            child: SizedBox(
              width: double.infinity,
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 12,
                runSpacing: 8,
                children: [
                  Wrap(
                    spacing: 10,
                    runSpacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        'Daftar Surat Terunggah',
                        style: GoogleFonts.poppins(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w700,
                          color: _textDark,
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: _softGreenBg,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          '${items.length} Dokumen',
                          style: GoogleFonts.poppins(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: _softGreenText,
                          ),
                        ),
                      ),
                    ],
                  ),
                  Text(
                    'Format didukung: PDF & DOCX',
                    style: GoogleFonts.poppins(
                      fontSize: 11.5,
                      color: _textMuted,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const Divider(height: 1, color: _borderColor),
          if (_isLoading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 56),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_errorMessage != null)
            _buildErrorState()
          else if (items.isEmpty)
            _buildEmptyState()
          else if (isCompact)
            _buildCompactLettersList(items)
          else
            _buildDesktopLettersTable(items),
        ],
      ),
    );
  }

  Widget _buildErrorState() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 56),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.wifi_off_rounded,
              size: 36,
              color: Color(0xFFDC2626),
            ),
            const SizedBox(height: 12),
            Text(
              _errorMessage!,
              textAlign: TextAlign.center,
              style: GoogleFonts.poppins(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: _textDark,
              ),
            ),
            const SizedBox(height: 14),
            ElevatedButton.icon(
              onPressed: _loadLetters,
              icon: const Icon(Icons.refresh_rounded, size: 16),
              label: Text(
                'Coba Lagi',
                style: GoogleFonts.poppins(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: _primaryGreen,
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 64),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                color: const Color(0xFFF3F4F6),
                borderRadius: BorderRadius.circular(14),
              ),
              child: const Icon(
                Icons.folder_open_outlined,
                size: 26,
                color: _textMuted,
              ),
            ),
            const SizedBox(height: 14),
            Text(
              'Belum ada surat yang diunggah',
              textAlign: TextAlign.center,
              style: GoogleFonts.poppins(
                fontSize: 14.5,
                fontWeight: FontWeight.w700,
                color: _textDark,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Belum ada surat Pulang Tatib maupun Dispensasi pada filter aktif.',
              textAlign: TextAlign.center,
              style: GoogleFonts.poppins(fontSize: 12, color: _textMuted),
            ),
            const SizedBox(height: 16),
            OutlinedButton(
              onPressed: _resetFilters,
              style: OutlinedButton.styleFrom(
                foregroundColor: _textDark,
                side: const BorderSide(color: _borderColor),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              child: Text(
                'Reset Filter',
                style: GoogleFonts.poppins(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDesktopLettersTable(List<UploadedLetterItem> items) {
    final headerStyle = GoogleFonts.poppins(
      fontSize: 11.5,
      fontWeight: FontWeight.w600,
      color: _textMuted,
    );

    return Column(
      children: [
        Container(
          color: const Color(0xFFF9FAFB),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          child: Row(
            children: [
              SizedBox(width: 34, child: Text('No', style: headerStyle)),
              Expanded(flex: 22, child: Text('Nama Siswa', style: headerStyle)),
              Expanded(flex: 11, child: Text('Kelas', style: headerStyle)),
              Expanded(flex: 14, child: Text('Tanggal', style: headerStyle)),
              SizedBox(width: 148, child: Text('Jenis', style: headerStyle)),
              Expanded(flex: 24, child: Text('Catatan', style: headerStyle)),
              Expanded(flex: 24, child: Text('File Surat', style: headerStyle)),
              SizedBox(
                width: 236,
                child: Align(
                  alignment: Alignment.centerRight,
                  child: Text('Aksi', style: headerStyle),
                ),
              ),
            ],
          ),
        ),
        const Divider(height: 1, color: _borderColor),
        for (int i = 0; i < items.length; i++) ...[
          _buildDesktopLetterRow(i + 1, items[i]),
          if (i < items.length - 1) const Divider(height: 1, color: _borderColor),
        ],
      ],
    );
  }

  Widget _buildDesktopLetterRow(int rowNo, UploadedLetterItem item) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          SizedBox(
            width: 34,
            child: Text(
              '$rowNo',
              style: GoogleFonts.poppins(fontSize: 12.5, color: _textMuted),
            ),
          ),
          Expanded(
            flex: 22,
            child: Padding(
              padding: const EdgeInsets.only(right: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.studentName,
                    style: GoogleFonts.poppins(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: _textDark,
                    ),
                  ),
                  Text(
                    'Oleh: ${item.uploadedByName}',
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.poppins(
                      fontSize: 10.5,
                      color: _textMuted,
                    ),
                  ),
                ],
              ),
            ),
          ),
          Expanded(
            flex: 11,
            child: Text(
              item.className,
              style: GoogleFonts.poppins(fontSize: 12.5, color: _textDark),
            ),
          ),
          Expanded(
            flex: 14,
            child: Text(
              formatUploadedLetterDate(item.uploadDate),
              style: GoogleFonts.poppins(fontSize: 12.5, color: _textDark),
            ),
          ),
          SizedBox(
            width: 148,
            child: Align(
              alignment: Alignment.centerLeft,
              child: _buildTypeBadge(item.letterType),
            ),
          ),
          Expanded(
            flex: 24,
            child: Padding(
              padding: const EdgeInsets.only(right: 10),
              child: Text(
                item.notes,
                style: GoogleFonts.poppins(fontSize: 12, color: _textMuted),
              ),
            ),
          ),
          Expanded(
            flex: 24,
            child: InkWell(
              onTap: () => _openPreviewModal(item),
              borderRadius: BorderRadius.circular(8),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  children: [
                    _buildFileFormatIcon(item.fileFormat, size: 28),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            item.fileName,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.poppins(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: _textDark,
                            ),
                          ),
                          Text(
                            '${item.fileFormat} • ${item.fileSizeLabel}',
                            style: GoogleFonts.poppins(
                              fontSize: 10.5,
                              color: _textMuted,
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
          SizedBox(
            width: 236,
            child: Wrap(
              alignment: WrapAlignment.end,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 6,
              children: [
                TextButton.icon(
                  onPressed: () => _openPreviewModal(item),
                  icon: const Icon(
                    Icons.visibility_outlined,
                    size: 14,
                    color: _softGreenText,
                  ),
                  label: Text(
                    'Pratinjau File',
                    style: GoogleFonts.poppins(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: _softGreenText,
                    ),
                  ),
                  style: TextButton.styleFrom(
                    backgroundColor: _softGreenBg,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
                    minimumSize: Size.zero,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                ),
                ElevatedButton.icon(
                  onPressed: () => _handleDownload(item),
                  icon: const Icon(Icons.download_rounded, size: 14),
                  label: Text(
                    'Download',
                    style: GoogleFonts.poppins(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _primaryGreen,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    minimumSize: Size.zero,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCompactLettersList(List<UploadedLetterItem> items) {
    return Padding(
      padding: const EdgeInsets.all(14),
      child: Column(
        children: [
          for (int i = 0; i < items.length; i++) ...[
            _buildCompactLetterCard(items[i]),
            if (i < items.length - 1) const SizedBox(height: 12),
          ],
        ],
      ),
    );
  }

  Widget _buildCompactLetterCard(UploadedLetterItem item) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFF9FAFB),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: _borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.studentName,
                      style: GoogleFonts.poppins(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: _textDark,
                      ),
                    ),
                    Text(
                      '${item.className} · ${formatUploadedLetterDate(item.uploadDate)}',
                      style: GoogleFonts.poppins(
                        fontSize: 11.5,
                        color: _textMuted,
                      ),
                    ),
                    Text(
                      'Diunggah: ${item.uploadedByName}',
                      style: GoogleFonts.poppins(
                        fontSize: 11,
                        color: _textMuted,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              _buildTypeBadge(item.letterType),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            item.notes,
            style: GoogleFonts.poppins(fontSize: 12, color: _textMuted),
          ),
          const SizedBox(height: 10),
          InkWell(
            onTap: () => _openPreviewModal(item),
            borderRadius: BorderRadius.circular(8),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: _borderColor),
              ),
              child: Row(
                children: [
                  _buildFileFormatIcon(item.fileFormat, size: 28),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.fileName,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.poppins(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: _textDark,
                          ),
                        ),
                        Text(
                          '${item.fileFormat} • ${item.fileSizeLabel}',
                          style: GoogleFonts.poppins(
                            fontSize: 10.5,
                            color: _textMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              TextButton.icon(
                onPressed: () => _openPreviewModal(item),
                icon: const Icon(
                  Icons.visibility_outlined,
                  size: 14,
                  color: _softGreenText,
                ),
                label: Text(
                  'Pratinjau File',
                  style: GoogleFonts.poppins(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: _softGreenText,
                  ),
                ),
                style: TextButton.styleFrom(
                  backgroundColor: _softGreenBg,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 8,
                  ),
                  minimumSize: Size.zero,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
              ),
              ElevatedButton.icon(
                onPressed: () => _handleDownload(item),
                icon: const Icon(Icons.download_rounded, size: 14),
                label: Text(
                  'Download',
                  style: GoogleFonts.poppins(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: _primaryGreen,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  minimumSize: Size.zero,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildTypeBadge(UploadedLetterType type) {
    final isDispensasi = type == UploadedLetterType.dispensasi;
    final bg = isDispensasi ? _dispensasiBg : _pulangTatibBg;
    final fg = isDispensasi ? _dispensasiText : _pulangTatibText;
    final icon = isDispensasi
        ? Icons.verified_outlined
        : Icons.exit_to_app_rounded;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: fg),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              type.label,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.poppins(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: fg,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFileFormatIcon(String format, {double size = 28}) {
    final isPdf = format.toUpperCase() == 'PDF';
    final bg = isPdf ? const Color(0xFFFEE2E2) : const Color(0xFFDBEAFE);
    final fg = isPdf ? const Color(0xFFDC2626) : const Color(0xFF2563EB);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Icon(
        isPdf ? Icons.picture_as_pdf_outlined : Icons.description_outlined,
        size: size * 0.56,
        color: fg,
      ),
    );
  }
}
