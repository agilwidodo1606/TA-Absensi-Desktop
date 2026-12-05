import 'dart:async';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../services/leave_review_service.dart';
import '../widgets/app_sidebar.dart';
import '../widgets/master_data_navigator.dart';
import '../widgets/master_data_top_bar.dart';
import 'access_denied_page.dart';

/// Standalone entrypoint untuk pratinjau langsung Halaman Tinjau Pengajuan Izin/Sakit:
/// `flutter run -d chrome -t lib/pages/leave_review_page.dart`
void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const _StandaloneLeaveReviewApp());
}

class _StandaloneLeaveReviewApp extends StatelessWidget {
  const _StandaloneLeaveReviewApp();

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'E-Absensi - Tinjau Pengajuan Izin/Sakit',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        textTheme: GoogleFonts.poppinsTextTheme(),
        scaffoldBackgroundColor: const Color(0xFFF5F6FA),
      ),
      home: LeaveReviewPage(
        apiService: DummyLeaveReviewApiService.shared,
      ),
    );
  }
}

/// Halaman 8 (Epic 5): Tinjau Pengajuan Izin/Sakit (Wali Kelas — Mobile & Web).
///
/// Mengikuti desain 3 kartu Draft + widget F5.9 lengkap + aturan PRD:
/// - Hanya dapat diakses oleh Wali Kelas kelas bersangkutan (role lain / kelas lain -> 403)
/// - Badge angka pengajuan Draft menunggu di judul & sidebar menu
/// - Widget "Sedang Izin / Sakit Hari Ini" dengan tautan langsung ke kartu Draft
/// - Pratinjau bukti thumbnail (tap untuk perbesar) & tombol Setujui / Tolak
/// - Modal konfirmasi ringkasan akibat + banner kuning jika menimpa absensi manual (F5.7)
/// - Race condition: "Pengajuan ini sudah direspons" + refresh otomatis
/// - State kosong: "Tidak ada pengajuan yang menunggu ditinjau"
class LeaveReviewPage extends StatefulWidget {
  final LeaveReviewApiService apiService;
  final LeaveReviewUserRole currentRole;
  final String assignedClass;
  final String targetClass;
  final String currentUserName;
  final ValueChanged<String>? onSidebarNavigate;

  const LeaveReviewPage({
    super.key,
    required this.apiService,
    this.currentRole = LeaveReviewUserRole.waliKelas,
    this.assignedClass = DummyLeaveReviewApiService.defaultClassName,
    this.targetClass = DummyLeaveReviewApiService.defaultClassName,
    this.currentUserName = 'Wali Kelas XI RPL 2',
    this.onSidebarNavigate,
  });

  @override
  State<LeaveReviewPage> createState() => _LeaveReviewPageState();
}

class _LeaveReviewPageState extends State<LeaveReviewPage> {
  static const Color _bgColor = Color(0xFFF5F6FA);
  static const Color _borderColor = Color(0xFFE5E7EB);
  static const Color _textDark = Color(0xFF1E1B2E);
  static const Color _textMuted = Color(0xFF6B7280);
  static const Color _primaryBlue = Color(0xFF2563EB);
  static const Color _softBlueBg = Color(0xFFEFF6FF);
  static const Color _softBlueBorder = Color(0xFFDBEAFE);
  static const Color _approveGreen = Color(0xFF10B981);
  static const Color _rejectRed = Color(0xFFDC2626);
  static const Color _rejectBg = Color(0xFFFEF2F2);
  static const Color _rejectBorder = Color(0xFFFECACA);

  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  final Map<int, GlobalKey> _draftCardKeys = {};

  bool _isLoading = true;
  String? _errorMessage;
  LeaveReviewOverview? _overview;
  int? _highlightedRequestId;

  // Floating toast untuk notifikasi aksi / race condition ("Pengajuan ini sudah direspons")
  String? _floatingToastMessage;
  bool _floatingToastIsInfo = false;
  Timer? _toastTimer;

  bool get _hasAccess =>
      widget.currentRole == LeaveReviewUserRole.waliKelas &&
      widget.assignedClass == widget.targetClass;

  @override
  void initState() {
    super.initState();
    if (_hasAccess) {
      _loadRequests();
    }
  }

  @override
  void dispose() {
    _toastTimer?.cancel();
    super.dispose();
  }

  Future<void> _loadRequests() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final res = await widget.apiService.getDraftLeaveRequests(
        className: widget.targetClass,
      );
      if (!mounted) return;
      setState(() {
        _overview = res;
        _isLoading = false;
      });
    } on LeaveReviewException catch (e) {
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

  void _showFloatingToast(String message, {bool isInfo = false}) {
    _toastTimer?.cancel();
    setState(() {
      _floatingToastMessage = message;
      _floatingToastIsInfo = isInfo;
    });
    _toastTimer = Timer(const Duration(seconds: 4), () {
      if (!mounted) return;
      setState(() => _floatingToastMessage = null);
    });
  }

  void _scrollToDraftCard(int? requestId) {
    if (requestId == null) return;
    final key = _draftCardKeys[requestId];
    final ctx = key?.currentContext;
    if (ctx != null) {
      Scrollable.ensureVisible(
        ctx,
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOut,
        alignment: 0.2,
      );
    }
    setState(() => _highlightedRequestId = requestId);
    Future.delayed(const Duration(milliseconds: 1400), () {
      if (!mounted) return;
      if (_highlightedRequestId == requestId) {
        setState(() => _highlightedRequestId = null);
      }
    });
  }

  Future<void> _openProofPreview(LeaveReviewDraftItem item) async {
    await showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      item.attachmentType == 'PDF'
                          ? Icons.picture_as_pdf_outlined
                          : Icons.image_outlined,
                      size: 22,
                      color: item.category == LeaveCategory.sakit
                          ? _rejectRed
                          : _primaryBlue,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            item.attachmentName,
                            style: GoogleFonts.poppins(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: _textDark,
                            ),
                          ),
                          Text(
                            '${item.studentName} · ${item.category.badgeLabel} · ${item.dateRangeLabel}',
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
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(
                        minWidth: 28,
                        minHeight: 28,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(22),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF9FAFB),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: _borderColor),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Center(
                        child: Container(
                          width: 56,
                          height: 56,
                          decoration: BoxDecoration(
                            color: _softBlueBg,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Icon(
                            item.attachmentType == 'PDF'
                                ? Icons.description_outlined
                                : Icons.photo_library_outlined,
                            size: 28,
                            color: _primaryBlue,
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      Text(
                        'PRATINJAU LAMPIRAN BUKTI',
                        style: GoogleFonts.poppins(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          color: _textMuted,
                          letterSpacing: 0.5,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        item.attachmentPreviewNote,
                        style: GoogleFonts.poppins(
                          fontSize: 13,
                          height: 1.55,
                          color: _textDark,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        'Keterangan siswa: "${item.reason}"',
                        style: GoogleFonts.poppins(
                          fontSize: 12,
                          color: _textMuted,
                          fontStyle: FontStyle.italic,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                Align(
                  alignment: Alignment.centerRight,
                  child: ElevatedButton(
                    onPressed: () => Navigator.of(ctx).pop(),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _primaryBlue,
                      foregroundColor: Colors.white,
                      elevation: 0,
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
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _confirmAndSubmitDecision(
    LeaveReviewDraftItem item,
    LeaveDecision decision,
  ) async {
    final bool isApprove = decision == LeaveDecision.approve;
    final String impactSummary = isApprove
        ? 'Menyetujui akan mengubah seluruh jadwal ${item.studentName} hari ini menjadi ${item.category.approvedDayStatusLabel}'
        : 'Menolak akan mencatat ${item.studentName} Alpha 1 hari penuh';

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color:
                            isApprove ? const Color(0xFFECFDF5) : _rejectBg,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        isApprove
                            ? Icons.check_circle_outline_rounded
                            : Icons.cancel_outlined,
                        size: 20,
                        color: isApprove ? _approveGreen : _rejectRed,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        isApprove
                            ? 'Setujui Pengajuan Izin/Sakit?'
                            : 'Tolak Pengajuan Izin/Sakit?',
                        style: GoogleFonts.poppins(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w700,
                          color: _textDark,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Container(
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
                      Text(
                        '${item.studentName} · ${item.className}',
                        style: GoogleFonts.poppins(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: _textDark,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        impactSummary,
                        style: GoogleFonts.poppins(
                          fontSize: 12.5,
                          height: 1.5,
                          color: _textMuted,
                        ),
                      ),
                    ],
                  ),
                ),
                if (item.hasExistingManualAttendance) ...[
                  const SizedBox(height: 12),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFEFCE8),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: const Color(0xFFFDE047)),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(
                          Icons.warning_amber_rounded,
                          size: 18,
                          color: Color(0xFFB45309),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Siswa ini sudah memiliki data absensi manual pada tanggal ini yang akan ditimpa',
                            style: GoogleFonts.poppins(
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                              color: const Color(0xFF92400E),
                              height: 1.45,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 20),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    OutlinedButton(
                      onPressed: () => Navigator.of(ctx).pop(false),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: _textDark,
                        side: const BorderSide(color: _borderColor),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      child: Text(
                        'Batal',
                        style: GoogleFonts.poppins(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    ElevatedButton(
                      onPressed: () => Navigator.of(ctx).pop(true),
                      style: ElevatedButton.styleFrom(
                        backgroundColor:
                            isApprove ? _approveGreen : _rejectRed,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      child: Text(
                        isApprove ? 'Ya, Setujui' : 'Ya, Tolak',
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
          ),
        ),
      ),
    );

    if (confirmed != true || !mounted) return;

    try {
      final msg = await widget.apiService.submitDecision(
        requestId: item.id,
        decision: decision,
      );
      if (!mounted) return;
      _showFloatingToast(msg, isInfo: false);
      await _loadRequests();
    } on LeaveReviewException catch (e) {
      if (!mounted) return;
      _showFloatingToast(e.message, isInfo: e.isAlreadyResponded);
      if (e.isAlreadyResponded) {
        await _loadRequests();
      }
    } catch (_) {
      if (!mounted) return;
      _showFloatingToast('Gagal memproses pengajuan. Silakan coba lagi.');
    }
  }

  void _handleSidebarMenu(String menu) {
    if (menu == AppSidebar.menuTinjauIzinSakit) return;
    if (widget.onSidebarNavigate != null) {
      widget.onSidebarNavigate!(menu);
      return;
    }
    MasterDataNavigator.navigate(
      context,
      menu,
      currentMenu: AppSidebar.menuTinjauIzinSakit,
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!_hasAccess) {
      return AccessDeniedPage(
        customMessage:
            'Anda tidak memiliki hak akses untuk meninjau pengajuan izin atau sakit di kelas ini. Fitur ini hanya dapat diakses oleh Wali Kelas yang bertugas pada kelas bersangkutan.',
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
                  selectedMenu: AppSidebar.menuTinjauIzinSakit,
                  pendingDraftCountListenable:
                      widget.apiService.pendingCountListenable,
                  onSelectMenu: _handleSidebarMenu,
                ),
          body: Stack(
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (isWide && !hideSidebar)
                    SizedBox(
                      width: AppSidebar.sidebarWidth,
                      child: AppSidebar(
                        selectedMenu: AppSidebar.menuTinjauIzinSakit,
                        pendingDraftCountListenable:
                            widget.apiService.pendingCountListenable,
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
                            'Tinjau Pengajuan Izin/Sakit',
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
                                _buildHeaderRow(isCompact),
                                const SizedBox(height: 14),
                                _buildTodayLeavesBanner(isCompact),
                                const SizedBox(height: 16),
                                _buildMainBody(isCompact),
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
              if (_floatingToastMessage != null)
                Positioned(
                  top: 76,
                  right: 24,
                  child: Material(
                    elevation: 6,
                    borderRadius: BorderRadius.circular(10),
                    color: Colors.white,
                    child: Container(
                      constraints: const BoxConstraints(maxWidth: 360),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: _floatingToastIsInfo
                              ? _softBlueBorder
                              : _borderColor,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            _floatingToastIsInfo
                                ? Icons.info_outline_rounded
                                : Icons.check_circle_outline_rounded,
                            size: 18,
                            color: _floatingToastIsInfo
                                ? _primaryBlue
                                : _approveGreen,
                          ),
                          const SizedBox(width: 10),
                          Flexible(
                            child: Text(
                              _floatingToastMessage!,
                              style: GoogleFonts.poppins(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: _textDark,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          InkWell(
                            onTap: () =>
                                setState(() => _floatingToastMessage = null),
                            child: const Icon(
                              Icons.close_rounded,
                              size: 15,
                              color: _textMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildHeaderRow(bool isCompact) {
    final pendingCount = _overview?.draftRequests.length ?? 0;
    final dateText = _overview?.referenceDateLabel ??
        DummyLeaveReviewApiService.defaultReferenceDate;

    final leftTitle = Wrap(
      spacing: 10,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text(
          'Tinjau Pengajuan Izin/Sakit',
          style: GoogleFonts.poppins(
            fontSize: 21,
            fontWeight: FontWeight.w700,
            color: _textDark,
            letterSpacing: -0.2,
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: _softBlueBg,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: _softBlueBorder),
          ),
          child: Text(
            '$pendingCount Menunggu Tindakan',
            style: GoogleFonts.poppins(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: _primaryBlue,
            ),
          ),
        ),
      ],
    );

    final dateLabel = Text(
      dateText,
      style: GoogleFonts.poppins(
        fontSize: 12,
        fontWeight: FontWeight.w500,
        color: _textMuted,
      ),
    );

    if (isCompact) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          leftTitle,
          const SizedBox(height: 6),
          dateLabel,
        ],
      );
    }

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Flexible(child: leftTitle),
        const SizedBox(width: 12),
        dateLabel,
      ],
    );
  }

  Widget _buildTodayLeavesBanner(bool isCompact) {
    final todayLeaves =
        _overview?.todayLeaves ?? const <TodayLeaveChipItem>[];
    final drafts =
        _overview?.draftRequests ?? const <LeaveReviewDraftItem>[];

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _borderColor),
      ),
      child: SizedBox(
        width: double.infinity,
        child: Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 12,
          runSpacing: 10,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    color: _softBlueBg,
                    borderRadius: BorderRadius.circular(7),
                  ),
                  child: const Icon(
                    Icons.people_outline_rounded,
                    size: 16,
                    color: _primaryBlue,
                  ),
                ),
                Text(
                  'Sedang Izin / Sakit Hari Ini:',
                  style: GoogleFonts.poppins(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: _textDark,
                  ),
                ),
                if (todayLeaves.isEmpty)
                  Text(
                    'Tidak ada siswa izin/sakit hari ini',
                    style: GoogleFonts.poppins(
                      fontSize: 12,
                      color: _textMuted,
                    ),
                  )
                else
                  for (final chip in todayLeaves)
                    InkWell(
                      onTap: chip.draftRequestId == null
                          ? null
                          : () => _scrollToDraftCard(chip.draftRequestId),
                      borderRadius: BorderRadius.circular(999),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: chip.isSick ? _rejectBg : _softBlueBg,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          '• ${chip.studentName} (${chip.shortStatus})',
                          style: GoogleFonts.poppins(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: chip.isSick ? _rejectRed : _primaryBlue,
                          ),
                        ),
                      ),
                    ),
              ],
            ),
            if (drafts.isNotEmpty)
              InkWell(
                onTap: () => _scrollToDraftCard(drafts.first.id),
                borderRadius: BorderRadius.circular(6),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 4,
                  ),
                  child: Text(
                    'Lihat Pengajuan Draft ↓',
                    style: GoogleFonts.poppins(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: _primaryBlue,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildMainBody(bool isCompact) {
    if (_isLoading) {
      return Container(
        width: double.infinity,
        height: 260,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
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
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: _borderColor),
        ),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.wifi_off_rounded, size: 36, color: _rejectRed),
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
                onPressed: _loadRequests,
                icon: const Icon(Icons.refresh_rounded, size: 16),
                label: Text(
                  'Coba Lagi',
                  style: GoogleFonts.poppins(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: _primaryBlue,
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

    final drafts = _overview?.draftRequests ?? const <LeaveReviewDraftItem>[];
    if (drafts.isEmpty) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 72),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: _borderColor),
        ),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: const Color(0xFFECFDF5),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.check_circle_outline_rounded,
                  size: 24,
                  color: _approveGreen,
                ),
              ),
              const SizedBox(height: 14),
              Text(
                'Tidak ada pengajuan yang menunggu ditinjau',
                textAlign: TextAlign.center,
                style: GoogleFonts.poppins(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w700,
                  color: _textDark,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Semua permohonan izin dan sakit telah selesai diproses untuk Kelas ${widget.targetClass}.',
                textAlign: TextAlign.center,
                style: GoogleFonts.poppins(fontSize: 12, color: _textMuted),
              ),
            ],
          ),
        ),
      );
    }

    return Column(
      children: [
        for (int i = 0; i < drafts.length; i++) ...[
          _buildDraftRequestCard(drafts[i], isCompact),
          if (i < drafts.length - 1) const SizedBox(height: 12),
        ],
      ],
    );
  }

  Widget _buildDraftRequestCard(LeaveReviewDraftItem item, bool isCompact) {
    final key = _draftCardKeys.putIfAbsent(item.id, () => GlobalKey());
    final isHighlighted = _highlightedRequestId == item.id;

    final Color avatarBg;
    final Color avatarFg;
    final Color badgeBg;
    final Color badgeFg;

    switch (item.category) {
      case LeaveCategory.sakit:
        avatarBg = const Color(0xFFFEE2E2);
        avatarFg = _rejectRed;
        badgeBg = _rejectBg;
        badgeFg = _rejectRed;
        break;
      case LeaveCategory.izinDispensasi:
        avatarBg = _softBlueBg;
        avatarFg = _primaryBlue;
        badgeBg = _softBlueBg;
        badgeFg = _primaryBlue;
        break;
      case LeaveCategory.izinKeluarga:
        avatarBg = const Color(0xFFF1F5F9);
        avatarFg = const Color(0xFF475569);
        badgeBg = const Color(0xFFEFF6FF);
        badgeFg = const Color(0xFF1D4ED8);
        break;
    }

    final studentInfo = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 42,
          height: 42,
          alignment: Alignment.center,
          decoration: BoxDecoration(color: avatarBg, shape: BoxShape.circle),
          child: Text(
            item.initials,
            style: GoogleFonts.poppins(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: avatarFg,
            ),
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
                    item.studentName,
                    style: GoogleFonts.poppins(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: _textDark,
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: badgeBg,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      item.category.badgeLabel,
                      style: GoogleFonts.poppins(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                        color: badgeFg,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 3),
              Text(
                'NIS: ${item.nis} • ${item.className}',
                style: GoogleFonts.poppins(fontSize: 11, color: _textMuted),
              ),
              const SizedBox(height: 3),
              Wrap(
                spacing: 4,
                runSpacing: 2,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  const Icon(
                    Icons.calendar_today_outlined,
                    size: 12,
                    color: _textMuted,
                  ),
                  Text(
                    item.dateRangeLabel,
                    style: GoogleFonts.poppins(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: _textDark,
                    ),
                  ),
                  Text(
                    '(${item.durationDays} Hari)',
                    style: GoogleFonts.poppins(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: item.category == LeaveCategory.sakit
                          ? _rejectRed
                          : _primaryBlue,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );

    final proofThumbnail = InkWell(
      onTap: () => _openProofPreview(item),
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: _borderColor),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 26,
              height: 26,
              decoration: BoxDecoration(
                color: item.category == LeaveCategory.sakit
                    ? _rejectBg
                    : _softBlueBg,
                borderRadius: BorderRadius.circular(6),
              ),
              child: Icon(
                item.attachmentType == 'PDF'
                    ? Icons.description_outlined
                    : Icons.image_outlined,
                size: 15,
                color: item.category == LeaveCategory.sakit
                    ? _rejectRed
                    : _primaryBlue,
              ),
            ),
            const SizedBox(width: 8),
            Flexible(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: Text(
                          item.attachmentName,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.poppins(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: _textDark,
                          ),
                        ),
                      ),
                      const SizedBox(width: 4),
                      const Icon(
                        Icons.zoom_in_rounded,
                        size: 13,
                        color: _textMuted,
                      ),
                    ],
                  ),
                  Text(
                    'Klik pratinjau',
                    style: GoogleFonts.poppins(
                      fontSize: 10,
                      color: _textMuted,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );

    final reasonBox = Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFF9FAFB),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: _borderColor),
      ),
      child: isCompact
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'KETERANGAN:',
                  style: GoogleFonts.poppins(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: _textMuted,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  '"${item.reason}"',
                  style: GoogleFonts.poppins(
                    fontSize: 11.5,
                    color: _textDark,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 10),
                proofThumbnail,
              ],
            )
          : Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'KETERANGAN:',
                        style: GoogleFonts.poppins(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          color: _textMuted,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        '"${item.reason}"',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.poppins(
                          fontSize: 11.5,
                          color: _textDark,
                          height: 1.4,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  width: 1,
                  height: 40,
                  margin: const EdgeInsets.symmetric(horizontal: 12),
                  color: _borderColor,
                ),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 165),
                  child: proofThumbnail,
                ),
              ],
            ),
    );

    final actionButtons = Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        ElevatedButton.icon(
          onPressed: () =>
              _confirmAndSubmitDecision(item, LeaveDecision.approve),
          icon: const Icon(Icons.check_circle_outline_rounded, size: 16),
          label: Text(
            'Setujui',
            style: GoogleFonts.poppins(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
            ),
          ),
          style: ElevatedButton.styleFrom(
            backgroundColor: _approveGreen,
            foregroundColor: Colors.white,
            elevation: 0,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8),
            ),
          ),
        ),
        OutlinedButton.icon(
          onPressed: () =>
              _confirmAndSubmitDecision(item, LeaveDecision.reject),
          icon: const Icon(Icons.cancel_outlined, size: 16, color: _rejectRed),
          label: Text(
            'Tolak',
            style: GoogleFonts.poppins(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: _rejectRed,
            ),
          ),
          style: OutlinedButton.styleFrom(
            backgroundColor: _rejectBg,
            side: const BorderSide(color: _rejectBorder),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8),
            ),
          ),
        ),
      ],
    );

    return Container(
      key: key,
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isHighlighted ? _softBlueBg : Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isHighlighted ? _primaryBlue : _borderColor,
          width: isHighlighted ? 1.5 : 1,
        ),
      ),
      child: isCompact
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                studentInfo,
                const SizedBox(height: 12),
                reasonBox,
                const SizedBox(height: 12),
                actionButtons,
              ],
            )
          : Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(flex: 4, child: studentInfo),
                const SizedBox(width: 14),
                Expanded(flex: 6, child: reasonBox),
                const SizedBox(width: 14),
                actionButtons,
              ],
            ),
    );
  }
}
