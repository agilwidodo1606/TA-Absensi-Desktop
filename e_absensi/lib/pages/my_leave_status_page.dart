import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../services/my_leave_status_service.dart';
import '../services/student_attendance_service.dart';
import '../widgets/app_sidebar.dart';
import '../widgets/master_data_navigator.dart';
import '../widgets/master_data_top_bar.dart';
import 'access_denied_page.dart';

/// Standalone entrypoint untuk pratinjau langsung Halaman Status Pengajuan Saya:
/// `flutter run -d chrome -t lib/pages/my_leave_status_page.dart`
void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const _StandaloneMyLeaveStatusApp());
}

class _StandaloneMyLeaveStatusApp extends StatelessWidget {
  const _StandaloneMyLeaveStatusApp();

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'E-Absensi - Status Pengajuan Saya',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        textTheme: GoogleFonts.poppinsTextTheme(),
        scaffoldBackgroundColor: const Color(0xFFF5F6FA),
      ),
      home: MyLeaveStatusPage(
        apiService: DummyMyLeaveStatusApiService.shared,
      ),
    );
  }
}

/// Halaman 7 (Epic 5): Status Pengajuan Saya (Siswa — Mobile & Web).
///
/// Mengikuti desain kartu status terkini + riwayat pengajuan sebelumnya + empty
/// state penuh beserta seluruh aturan PRD:
/// - Role guard: Siswa, Siswa Inti (+ Admin untuk pratinjau); role lain -> 403 AccessDeniedPage
/// - Kartu status terkini besar berwarna sesuai status:
///   * Draft (kuning): "Menunggu ditinjau Wali Kelas"
///   * Disetujui (hijau): "Absensi Anda sudah tercatat sesuai pengajuan"
///   * Ditolak (merah): "Pengajuan ditolak, Anda tercatat Alpha untuk hari ini"
/// - Tabel riwayat pengajuan sebelumnya dengan filter status & paginasi
/// - State kosong penuh jika belum pernah mengajukan apa pun:
///   "Belum Ada Riwayat Pengajuan" + tombol "+ Ajukan Izin/Sakit"
class MyLeaveStatusPage extends StatefulWidget {
  final MyLeaveStatusApiService apiService;
  final MyAttendanceUserRole currentRole;
  final String currentUserName;
  final ValueChanged<String>? onSidebarNavigate;
  final VoidCallback? onTapRequestLeave;

  const MyLeaveStatusPage({
    super.key,
    required this.apiService,
    this.currentRole = MyAttendanceUserRole.siswa,
    this.currentUserName = 'Ahmad Fauzi',
    this.onSidebarNavigate,
    this.onTapRequestLeave,
  });

  @override
  State<MyLeaveStatusPage> createState() => _MyLeaveStatusPageState();
}

class _MyLeaveStatusPageState extends State<MyLeaveStatusPage> {
  static const Color _bgColor = Color(0xFFF5F6FA);
  static const Color _borderColor = Color(0xFFE5E7EB);
  static const Color _textDark = Color(0xFF1E1B2E);
  static const Color _textMuted = Color(0xFF6B7280);
  static const Color _primaryBlue = Color(0xFF2563EB);
  static const Color _softBlueBg = Color(0xFFEFF6FF);
  static const Color _softBlueBorder = Color(0xFFDBEAFE);

  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();

  static const int _pageSize = 10;

  bool _isLoading = true;
  String? _errorMessage;
  List<MyLeaveSubmissionItem> _submissions = const [];

  MyLeaveSubmissionStatus _activeCardStatusTab =
      MyLeaveSubmissionStatus.draft;
  MyLeaveSubmissionItem? _manuallySelectedHighlight;
  MyLeaveSubmissionStatus? _historyStatusFilter; // null = Semua
  int _currentPage = 1;

  bool get _canAccess =>
      widget.currentRole == MyAttendanceUserRole.siswa ||
      widget.currentRole == MyAttendanceUserRole.siswaInti ||
      widget.currentRole == MyAttendanceUserRole.admin;

  @override
  void initState() {
    super.initState();
    if (_canAccess) {
      _loadSubmissions();
    }
  }

  Future<void> _loadSubmissions() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final list = await widget.apiService.getMySubmissions();
      if (!mounted) return;
      setState(() {
        _submissions = list;
        _isLoading = false;
        _manuallySelectedHighlight = null;
      });
    } on MyLeaveStatusException catch (e) {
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

  void _openCreateLeaveRequest() {
    if (widget.onTapRequestLeave != null) {
      widget.onTapRequestLeave!();
      return;
    }
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        title: Text(
          'Form Ajukan Izin / Sakit',
          style: GoogleFonts.poppins(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: _textDark,
          ),
        ),
        content: Text(
          'Form pengajuan Izin / Sakit (Halaman 6) dapat diakses di versi mobile siswa.',
          style: GoogleFonts.poppins(fontSize: 13, color: _textMuted),
        ),
        actions: [
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(),
            style: ElevatedButton.styleFrom(
              backgroundColor: _primaryBlue,
              foregroundColor: Colors.white,
            ),
            child: Text(
              'Tutup',
              style: GoogleFonts.poppins(fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }

  void _openHelpGuideDialog() {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        title: Text(
          'Panduan Permohonan Izin Absensi',
          style: GoogleFonts.poppins(
            fontSize: 15.5,
            fontWeight: FontWeight.w700,
            color: _textDark,
          ),
        ),
        content: Text(
          '1. Pilih "+ Ajukan Izin/Sakit" dan isi tanggal serta alasan.\n'
          '2. Lampirkan bukti surat dokter atau surat izin orang tua.\n'
          '3. Tunggu tinjauan Wali Kelas hingga status menjadi Disetujui atau Ditolak.',
          style: GoogleFonts.poppins(
            fontSize: 12.5,
            height: 1.6,
            color: _textMuted,
          ),
        ),
        actions: [
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(),
            style: ElevatedButton.styleFrom(
              backgroundColor: _primaryBlue,
              foregroundColor: Colors.white,
            ),
            child: Text(
              'Mengerti',
              style: GoogleFonts.poppins(fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _openAttachmentPreview(
    MyLeaveSubmissionItem item,
    MyLeaveAttachment attachment,
  ) async {
    await showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: Padding(
            padding: const EdgeInsets.all(22),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      attachment.format == 'PDF'
                          ? Icons.picture_as_pdf_outlined
                          : Icons.image_outlined,
                      size: 22,
                      color: attachment.format == 'PDF'
                          ? const Color(0xFFDC2626)
                          : _primaryBlue,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            attachment.fileName,
                            style: GoogleFonts.poppins(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w700,
                              color: _textDark,
                            ),
                          ),
                          Text(
                            '${attachment.format} · ${attachment.sizeLabel}',
                            style: GoogleFonts.poppins(
                              fontSize: 11.5,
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
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF9FAFB),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: _borderColor),
                  ),
                  child: Text(
                    'Lampiran dokumen pendukung untuk ${item.titleOverride} (${item.dateRangeFullLabel}).\n\nKeterangan: ${item.reason}',
                    style: GoogleFonts.poppins(
                      fontSize: 12.5,
                      height: 1.55,
                      color: _textDark,
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Align(
                  alignment: Alignment.centerRight,
                  child: ElevatedButton(
                    onPressed: () => Navigator.of(ctx).pop(),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _primaryBlue,
                      foregroundColor: Colors.white,
                    ),
                    child: Text(
                      'Tutup',
                      style: GoogleFonts.poppins(fontWeight: FontWeight.w600),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _handleDownloadReceipt(MyLeaveSubmissionItem item) async {
    final message = await widget.apiService.downloadReceipt(item);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message, style: GoogleFonts.poppins(fontSize: 12.5)),
        backgroundColor: const Color(0xFF059669),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  void _handleSidebarMenu(String menu) {
    if (menu == AppSidebar.menuStatusPengajuan) return;
    if (widget.onSidebarNavigate != null) {
      widget.onSidebarNavigate!(menu);
      return;
    }
    MasterDataNavigator.navigate(
      context,
      menu,
      currentMenu: AppSidebar.menuStatusPengajuan,
    );
  }

  MyLeaveSubmissionItem? get _highlightedSubmission {
    if (_submissions.isEmpty) return null;
    if (_manuallySelectedHighlight != null &&
        _manuallySelectedHighlight!.status == _activeCardStatusTab) {
      return _manuallySelectedHighlight;
    }
    for (final item in _submissions) {
      if (item.status == _activeCardStatusTab) {
        return item;
      }
    }
    return _submissions.first;
  }

  @override
  Widget build(BuildContext context) {
    if (!_canAccess) {
      return AccessDeniedPage(
        customMessage:
            'Role "${widget.currentRole.badgeLabel}" tidak memiliki akses ke halaman Status Pengajuan Saya.',
        onBackToDashboard: Navigator.canPop(context)
            ? () => Navigator.of(context).pop()
            : null,
      );
    }

    final hideSidebar = EmbeddedSidebarScope.isEmbedded(context);

    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth >= 960;
        final isCompact = constraints.maxWidth < 860;

        return Scaffold(
          key: _scaffoldKey,
          backgroundColor: _bgColor,
          drawer: (isWide || hideSidebar)
              ? null
              : AppSidebarDrawer(
                  selectedMenu: AppSidebar.menuStatusPengajuan,
                  onSelectMenu: _handleSidebarMenu,
                ),
          body: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (isWide && !hideSidebar)
                SizedBox(
                  width: AppSidebar.sidebarWidth,
                  child: AppSidebar(
                    selectedMenu: AppSidebar.menuStatusPengajuan,
                    onSelectMenu: _handleSidebarMenu,
                  ),
                ),
              Expanded(
                child: Column(
                  children: [
                    MasterDataTopBar(
                      isWide: isWide,
                      breadcrumbs: const ['Beranda', 'Status Pengajuan Saya'],
                      clickableBreadcrumbs: {
                        'Beranda': () =>
                            _handleSidebarMenu(AppSidebar.menuBeranda),
                      },
                      roleBadgeLabel: widget.currentRole.badgeLabel,
                      userName: widget.currentUserName,
                      userSubtitle: widget.currentRole ==
                              MyAttendanceUserRole.admin
                          ? 'Administrator Sistem'
                          : '${widget.currentRole.badgeLabel} • XII TKJ 1',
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
                            _buildBodyContent(isCompact),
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
          'Status Pengajuan Saya',
          style: GoogleFonts.poppins(
            fontSize: 22,
            fontWeight: FontWeight.w700,
            color: _textDark,
            letterSpacing: -0.2,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'Pantau status verifikasi dan persetujuan izin ketidakhadiran Anda secara realtime.',
          style: GoogleFonts.poppins(fontSize: 12.5, color: _textMuted),
        ),
      ],
    );

    final createBtn = ElevatedButton.icon(
      onPressed: _openCreateLeaveRequest,
      icon: const Icon(Icons.add_rounded, size: 17, color: Colors.white),
      label: Text(
        'Ajukan Izin / Sakit',
        style: GoogleFonts.poppins(
          fontSize: 12.5,
          fontWeight: FontWeight.w600,
          color: Colors.white,
        ),
      ),
      style: ElevatedButton.styleFrom(
        backgroundColor: _primaryBlue,
        foregroundColor: Colors.white,
        elevation: 0,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );

    if (isCompact) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          titleBlock,
          const SizedBox(height: 12),
          createBtn,
        ],
      );
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(child: titleBlock),
        const SizedBox(width: 16),
        createBtn,
      ],
    );
  }

  Widget _buildBodyContent(bool isCompact) {
    if (_isLoading) {
      return Container(
        width: double.infinity,
        height: 280,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: _borderColor),
        ),
        child: const Center(child: CircularProgressIndicator()),
      );
    }

    if (_errorMessage != null) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 56),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: _borderColor),
        ),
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
                style: GoogleFonts.poppins(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: _textDark,
                ),
              ),
              const SizedBox(height: 14),
              ElevatedButton.icon(
                onPressed: _loadSubmissions,
                icon: const Icon(Icons.refresh_rounded, size: 16),
                label: Text(
                  'Coba Lagi',
                  style: GoogleFonts.poppins(fontWeight: FontWeight.w600),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: _primaryBlue,
                  foregroundColor: Colors.white,
                ),
              ),
            ],
          ),
        ),
      );
    }

    // Empty state penuh (pengganti seluruh konten) sesuai Desain 2 & PRD
    if (_submissions.isEmpty) {
      return Padding(
        padding: EdgeInsets.symmetric(vertical: isCompact ? 20 : 48),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(28, 36, 28, 24),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: _borderColor),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 56,
                    height: 56,
                    decoration: BoxDecoration(
                      color: _softBlueBg,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: const Icon(
                      Icons.folder_open_rounded,
                      size: 28,
                      color: _primaryBlue,
                    ),
                  ),
                  const SizedBox(height: 18),
                  Text(
                    'Belum Ada Riwayat Pengajuan',
                    textAlign: TextAlign.center,
                    style: GoogleFonts.poppins(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      color: _textDark,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Anda belum pernah mengajukan izin atau sakit. Semua pengajuan yang Anda kirim akan ditampilkan di halaman ini.',
                    textAlign: TextAlign.center,
                    style: GoogleFonts.poppins(
                      fontSize: 12.5,
                      height: 1.55,
                      color: _textMuted,
                    ),
                  ),
                  const SizedBox(height: 20),
                  ElevatedButton.icon(
                    onPressed: _openCreateLeaveRequest,
                    icon: const Icon(Icons.add_rounded, size: 17),
                    label: Text(
                      'Ajukan Izin/Sakit',
                      style: GoogleFonts.poppins(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _primaryBlue,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 12,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                  const SizedBox(height: 22),
                  const Divider(height: 1, color: _borderColor),
                  const SizedBox(height: 14),
                  InkWell(
                    onTap: _openHelpGuideDialog,
                    borderRadius: BorderRadius.circular(8),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Padding(
                            padding: EdgeInsets.only(top: 2),
                            child: Icon(
                              Icons.info_outline_rounded,
                              size: 15,
                              color: _textMuted,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Flexible(
                            child: RichText(
                              textAlign: TextAlign.center,
                              text: TextSpan(
                                style: GoogleFonts.poppins(
                                  fontSize: 11.5,
                                  color: _textMuted,
                                ),
                                children: [
                                  const TextSpan(text: 'Perlu bantuan? '),
                                  TextSpan(
                                    text:
                                        'Baca panduan tata cara permohonan izin absensi sekolah.',
                                    style: GoogleFonts.poppins(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w600,
                                      color: _primaryBlue,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildCurrentStatusCard(isCompact),
        const SizedBox(height: 18),
        _buildHistoryTableCard(isCompact),
      ],
    );
  }

  Widget _buildCurrentStatusCard(bool isCompact) {
    final currentItem = _highlightedSubmission!;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: double.infinity,
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 12,
              runSpacing: 10,
              children: [
                Text(
                  'Pengajuan Terkini yang Sedang Berjalan',
                  style: GoogleFonts.poppins(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                    color: _textDark,
                  ),
                ),
                Container(
                  padding: const EdgeInsets.all(3),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF3F4F6),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Wrap(
                    spacing: 2,
                    children: [
                      for (final status in MyLeaveSubmissionStatus.values)
                        _buildStatusPreviewTab(
                          label: status.filterTabLabel,
                          selected: _activeCardStatusTab == status,
                          onTap: () {
                            setState(() {
                              _activeCardStatusTab = status;
                              _manuallySelectedHighlight = null;
                            });
                          },
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          const Divider(height: 1, color: _borderColor),
          const SizedBox(height: 16),
          if (isCompact)
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildCurrentSubmissionDetails(currentItem),
                const SizedBox(height: 16),
                _buildBigStatusBannerCard(currentItem),
              ],
            )
          else
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  flex: 6,
                  child: _buildCurrentSubmissionDetails(currentItem),
                ),
                const SizedBox(width: 20),
                Expanded(
                  flex: 5,
                  child: _buildBigStatusBannerCard(currentItem),
                ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _buildStatusPreviewTab({
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(6),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: selected ? Colors.white : Colors.transparent,
          borderRadius: BorderRadius.circular(6),
        ),
        child: Text(
          label,
          style: GoogleFonts.poppins(
            fontSize: 11.5,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected ? _primaryBlue : _textMuted,
          ),
        ),
      ),
    );
  }

  Widget _buildCurrentSubmissionDetails(MyLeaveSubmissionItem item) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: _softBlueBg,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(
                item.type == MyLeaveSubmissionType.sakit
                    ? Icons.medical_services_outlined
                    : Icons.event_note_outlined,
                size: 20,
                color: _primaryBlue,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        item.titleOverride,
                        style: GoogleFonts.poppins(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: _textDark,
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFDBEAFE),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          '${item.durationDays} Hari',
                          style: GoogleFonts.poppins(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: _primaryBlue,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.calendar_today_outlined,
                            size: 13,
                            color: _textMuted,
                          ),
                          const SizedBox(width: 5),
                          Flexible(
                            child: Text(
                              item.dateRangeFullLabel,
                              style: GoogleFonts.poppins(
                                fontSize: 12,
                                color: _textMuted,
                              ),
                            ),
                          ),
                        ],
                      ),
                      Text(
                        '•  Diajukan: ${item.submittedAtLabel}',
                        style: GoogleFonts.poppins(
                          fontSize: 11.5,
                          color: _textMuted,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Text(
          'ALASAN / DIAGNOSA',
          style: GoogleFonts.poppins(
            fontSize: 10.5,
            fontWeight: FontWeight.w700,
            color: _textMuted,
            letterSpacing: 0.4,
          ),
        ),
        const SizedBox(height: 6),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: const Color(0xFFF9FAFB),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: _borderColor),
          ),
          child: Text(
            item.reason,
            style: GoogleFonts.poppins(
              fontSize: 12.5,
              height: 1.5,
              color: _textDark,
            ),
          ),
        ),
        const SizedBox(height: 14),
        Text(
          'BUKTI DOKUMEN PENDUKUNG',
          style: GoogleFonts.poppins(
            fontSize: 10.5,
            fontWeight: FontWeight.w700,
            color: _textMuted,
            letterSpacing: 0.4,
          ),
        ),
        const SizedBox(height: 6),
        if (item.attachments.isEmpty)
          Text(
            'Tidak ada lampiran dokumen.',
            style: GoogleFonts.poppins(fontSize: 12, color: _textMuted),
          )
        else
          Wrap(
            spacing: 10,
            runSpacing: 8,
            children: [
              for (final att in item.attachments)
                InkWell(
                  onTap: () => _openAttachmentPreview(item, att),
                  borderRadius: BorderRadius.circular(10),
                  child: Container(
                    constraints: const BoxConstraints(maxWidth: 260),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: _borderColor),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 28,
                          height: 28,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: att.format == 'PDF'
                                ? const Color(0xFFFEE2E2)
                                : const Color(0xFFDBEAFE),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            att.format,
                            style: GoogleFonts.poppins(
                              fontSize: 9.5,
                              fontWeight: FontWeight.w700,
                              color: att.format == 'PDF'
                                  ? const Color(0xFFDC2626)
                                  : _primaryBlue,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                att.fileName,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.poppins(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                  color: _textDark,
                                ),
                              ),
                              Text(
                                '${att.sizeLabel} • Terlampir',
                                style: GoogleFonts.poppins(
                                  fontSize: 10.5,
                                  color: _textMuted,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 6),
                        const Icon(
                          Icons.visibility_outlined,
                          size: 16,
                          color: _textMuted,
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        const SizedBox(height: 14),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              'Pemeriksa / Wali Kelas:',
              style: GoogleFonts.poppins(fontSize: 12, color: _textMuted),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: _softBlueBg,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: _softBlueBorder),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.person_outline_rounded,
                    size: 14,
                    color: _primaryBlue,
                  ),
                  const SizedBox(width: 5),
                  Flexible(
                    child: Text(
                      item.reviewerName,
                      style: GoogleFonts.poppins(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: _textDark,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildBigStatusBannerCard(MyLeaveSubmissionItem item) {
    final Color cardBg;
    final Color cardBorder;
    final Color circleBg;
    final Color accentColor;
    final Color pillBg;
    final IconData statusIcon;
    final String descriptionText;

    switch (item.status) {
      case MyLeaveSubmissionStatus.draft:
        cardBg = const Color(0xFFFEFCE8);
        cardBorder = const Color(0xFFFDE68A);
        circleBg = const Color(0xFFFEF3C7);
        accentColor = const Color(0xFFB45309);
        pillBg = const Color(0xFFFEF3C7);
        statusIcon = Icons.schedule_rounded;
        descriptionText =
            'Dokumen pengajuan telah dikirim dan berada dalam antrean peninjauan oleh ${item.reviewerName}.';
        break;
      case MyLeaveSubmissionStatus.approved:
        cardBg = const Color(0xFFECFDF5);
        cardBorder = const Color(0xFFA7F3D0);
        circleBg = const Color(0xFFD1FAE5);
        accentColor = const Color(0xFF047857);
        pillBg = const Color(0xFFD1FAE5);
        statusIcon = Icons.check_circle_outline_rounded;
        descriptionText =
            'Pengajuan izin Anda telah diverifikasi dan disetujui oleh ${item.reviewerName}.';
        break;
      case MyLeaveSubmissionStatus.rejected:
        cardBg = const Color(0xFFFEF2F2);
        cardBorder = const Color(0xFFFECACA);
        circleBg = const Color(0xFFFEE2E2);
        accentColor = const Color(0xFFB91C1C);
        pillBg = const Color(0xFFFEE2E2);
        statusIcon = Icons.cancel_outlined;
        descriptionText =
            'Pengajuan telah ditinjau oleh ${item.reviewerName}. Silakan hubungi Wali Kelas jika ada kekeliruan.';
        break;
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 22),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: cardBorder),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(color: circleBg, shape: BoxShape.circle),
            child: Icon(statusIcon, size: 24, color: accentColor),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: pillBg,
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              '• ${item.status.badgeUppercase}',
              style: GoogleFonts.poppins(
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
                color: accentColor,
                letterSpacing: 0.4,
              ),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            item.status.friendlyHeadline,
            textAlign: TextAlign.center,
            style: GoogleFonts.poppins(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: _textDark,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            descriptionText,
            textAlign: TextAlign.center,
            style: GoogleFonts.poppins(
              fontSize: 12,
              height: 1.5,
              color: _textMuted,
            ),
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: () => _handleDownloadReceipt(item),
              icon: Icon(Icons.download_rounded, size: 16, color: accentColor),
              label: Text(
                'Unduh Tanda Bukti Pengajuan',
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.poppins(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: accentColor,
                ),
              ),
              style: OutlinedButton.styleFrom(
                backgroundColor: Colors.white,
                side: BorderSide(color: cardBorder),
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 11,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHistoryTableCard(bool isCompact) {
    final totalCount = _submissions.length;
    final approvedCount = _submissions
        .where((e) => e.status == MyLeaveSubmissionStatus.approved)
        .length;
    final rejectedCount = _submissions
        .where((e) => e.status == MyLeaveSubmissionStatus.rejected)
        .length;
    final draftCount = _submissions
        .where((e) => e.status == MyLeaveSubmissionStatus.draft)
        .length;

    final filtered = _historyStatusFilter == null
        ? _submissions
        : _submissions
            .where((e) => e.status == _historyStatusFilter)
            .toList();

    final totalPages =
        filtered.isEmpty ? 1 : (filtered.length / _pageSize).ceil();
    final safePage = _currentPage.clamp(1, totalPages);
    final startIdx = (safePage - 1) * _pageSize;
    final endIdx = (startIdx + _pageSize).clamp(0, filtered.length);
    final pageItems =
        filtered.isEmpty ? const <MyLeaveSubmissionItem>[] : filtered.sublist(startIdx, endIdx);

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.all(20),
            child: SizedBox(
              width: double.infinity,
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 12,
                runSpacing: 10,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Riwayat Pengajuan Sebelumnya',
                        style: GoogleFonts.poppins(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: _textDark,
                        ),
                      ),
                      Text(
                        'Daftar arsip permohonan izin dan sakit Anda pada tahun ajaran ini.',
                        style: GoogleFonts.poppins(
                          fontSize: 11.5,
                          color: _textMuted,
                        ),
                      ),
                    ],
                  ),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      _buildHistoryFilterChip(
                        label: 'Semua ($totalCount)',
                        selected: _historyStatusFilter == null,
                        onTap: () => setState(() {
                          _historyStatusFilter = null;
                          _currentPage = 1;
                        }),
                      ),
                      _buildHistoryFilterChip(
                        label: 'Disetujui ($approvedCount)',
                        selected: _historyStatusFilter ==
                            MyLeaveSubmissionStatus.approved,
                        onTap: () => setState(() {
                          _historyStatusFilter =
                              MyLeaveSubmissionStatus.approved;
                          _currentPage = 1;
                        }),
                      ),
                      _buildHistoryFilterChip(
                        label: 'Ditolak ($rejectedCount)',
                        selected: _historyStatusFilter ==
                            MyLeaveSubmissionStatus.rejected,
                        onTap: () => setState(() {
                          _historyStatusFilter =
                              MyLeaveSubmissionStatus.rejected;
                          _currentPage = 1;
                        }),
                      ),
                      _buildHistoryFilterChip(
                        label: 'Menunggu ($draftCount)',
                        selected:
                            _historyStatusFilter == MyLeaveSubmissionStatus.draft,
                        onTap: () => setState(() {
                          _historyStatusFilter = MyLeaveSubmissionStatus.draft;
                          _currentPage = 1;
                        }),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const Divider(height: 1, color: _borderColor),
          if (pageItems.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 20),
              child: Center(
                child: Text(
                  'Tidak ada pengajuan untuk filter status ini.',
                  style: GoogleFonts.poppins(fontSize: 12.5, color: _textMuted),
                ),
              ),
            )
          else if (isCompact)
            _buildCompactHistoryList(pageItems)
          else
            _buildDesktopHistoryTable(pageItems, startIdx),
          const Divider(height: 1, color: _borderColor),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            child: SizedBox(
              width: double.infinity,
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 12,
                runSpacing: 8,
                children: [
                  Text(
                    'Menampilkan ${pageItems.length} dari ${filtered.length} pengajuan di semester berjalan',
                    style: GoogleFonts.poppins(
                      fontSize: 11.5,
                      color: _textMuted,
                    ),
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      OutlinedButton(
                        onPressed: safePage > 1
                            ? () => setState(() => _currentPage = safePage - 1)
                            : null,
                        style: OutlinedButton.styleFrom(
                          foregroundColor: _textDark,
                          side: const BorderSide(color: _borderColor),
                          minimumSize: const Size(0, 34),
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                        child: Text(
                          'Sebelumnya',
                          style: GoogleFonts.poppins(fontSize: 11.5),
                        ),
                      ),
                      const SizedBox(width: 8),
                      OutlinedButton(
                        onPressed: safePage < totalPages
                            ? () => setState(() => _currentPage = safePage + 1)
                            : null,
                        style: OutlinedButton.styleFrom(
                          foregroundColor: _textDark,
                          side: const BorderSide(color: _borderColor),
                          minimumSize: const Size(0, 34),
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                        child: Text(
                          'Selanjutnya',
                          style: GoogleFonts.poppins(fontSize: 11.5),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHistoryFilterChip({
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? _textDark : Colors.white,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: selected ? _textDark : _borderColor),
        ),
        child: Text(
          label,
          style: GoogleFonts.poppins(
            fontSize: 11.5,
            fontWeight: FontWeight.w600,
            color: selected ? Colors.white : _textMuted,
          ),
        ),
      ),
    );
  }

  Widget _buildDesktopHistoryTable(
    List<MyLeaveSubmissionItem> items,
    int startIdx,
  ) {
    final headerStyle = GoogleFonts.poppins(
      fontSize: 10.5,
      fontWeight: FontWeight.w700,
      color: _textMuted,
      letterSpacing: 0.4,
    );

    return Column(
      children: [
        Container(
          color: const Color(0xFFF9FAFB),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          child: Row(
            children: [
              SizedBox(width: 44, child: Text('NO.', style: headerStyle)),
              Expanded(
                flex: 15,
                child: Text('JENIS PENGAJUAN', style: headerStyle),
              ),
              Expanded(
                flex: 20,
                child: Text('TANGGAL PENGAJUAN', style: headerStyle),
              ),
              Expanded(
                flex: 20,
                child: Text('RENTANG TANGGAL', style: headerStyle),
              ),
              Expanded(
                flex: 32,
                child: Text('KETERANGAN', style: headerStyle),
              ),
              SizedBox(
                width: 142,
                child: Align(
                  alignment: Alignment.centerRight,
                  child: Text('STATUS', style: headerStyle),
                ),
              ),
            ],
          ),
        ),
        const Divider(height: 1, color: _borderColor),
        for (int i = 0; i < items.length; i++) ...[
          InkWell(
            onTap: () => setState(() {
              _activeCardStatusTab = items[i].status;
              _manuallySelectedHighlight = items[i];
            }),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
              child: Row(
                children: [
                  SizedBox(
                    width: 44,
                    child: Text(
                      '${startIdx + i + 1}',
                      style: GoogleFonts.poppins(
                        fontSize: 12,
                        color: _textMuted,
                      ),
                    ),
                  ),
                  Expanded(
                    flex: 15,
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: _buildTypePill(items[i].type),
                    ),
                  ),
                  Expanded(
                    flex: 20,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          items[i].submittedDateLine,
                          style: GoogleFonts.poppins(
                            fontSize: 12,
                            color: _textDark,
                          ),
                        ),
                        Text(
                          items[i].submittedTimeLine,
                          style: GoogleFonts.poppins(
                            fontSize: 11,
                            color: _textMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    flex: 20,
                    child: Text(
                      '${items[i].dateRangeCompactLabel} (${items[i].durationDays} Hari)',
                      style: GoogleFonts.poppins(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: _textDark,
                      ),
                    ),
                  ),
                  Expanded(
                    flex: 32,
                    child: Padding(
                      padding: const EdgeInsets.only(right: 12),
                      child: Text(
                        items[i].shortReason,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.poppins(
                          fontSize: 12,
                          color: _textMuted,
                        ),
                      ),
                    ),
                  ),
                  SizedBox(
                    width: 142,
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: _buildHistoryStatusPill(items[i].status),
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (i < items.length - 1) const Divider(height: 1, color: _borderColor),
        ],
      ],
    );
  }

  Widget _buildCompactHistoryList(List<MyLeaveSubmissionItem> items) {
    return Padding(
      padding: const EdgeInsets.all(14),
      child: Column(
        children: [
          for (int i = 0; i < items.length; i++) ...[
            InkWell(
              onTap: () => setState(() {
                _activeCardStatusTab = items[i].status;
                _manuallySelectedHighlight = items[i];
              }),
              borderRadius: BorderRadius.circular(10),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFF9FAFB),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: _borderColor),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        _buildTypePill(items[i].type),
                        _buildHistoryStatusPill(items[i].status),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '${items[i].dateRangeCompactLabel} (${items[i].durationDays} Hari)',
                      style: GoogleFonts.poppins(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: _textDark,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      items[i].shortReason,
                      style: GoogleFonts.poppins(
                        fontSize: 12,
                        color: _textMuted,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (i < items.length - 1) const SizedBox(height: 10),
          ],
        ],
      ),
    );
  }

  Widget _buildTypePill(MyLeaveSubmissionType type) {
    final isSick = type == MyLeaveSubmissionType.sakit;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(
        color: isSick ? const Color(0xFFFEE2E2) : const Color(0xFFDBEAFE),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        type.shortLabel,
        style: GoogleFonts.poppins(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: isSick ? const Color(0xFFDC2626) : _primaryBlue,
        ),
      ),
    );
  }

  Widget _buildHistoryStatusPill(MyLeaveSubmissionStatus status) {
    final Color bg;
    final Color fg;
    final IconData icon;

    switch (status) {
      case MyLeaveSubmissionStatus.approved:
        bg = const Color(0xFFDCFCE7);
        fg = const Color(0xFF15803D);
        icon = Icons.check_rounded;
        break;
      case MyLeaveSubmissionStatus.rejected:
        bg = const Color(0xFFFEE2E2);
        fg = const Color(0xFFDC2626);
        icon = Icons.close_rounded;
        break;
      case MyLeaveSubmissionStatus.draft:
        bg = const Color(0xFFFEF3C7);
        fg = const Color(0xFFB45309);
        icon = Icons.schedule_rounded;
        break;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: fg),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              status.historyChipLabel,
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
}
