import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

import '../services/teacher_attendance_service.dart';
import '../widgets/app_sidebar.dart';
import '../widgets/master_data_navigator.dart';
import '../widgets/master_data_top_bar.dart';
import 'teacher_attendance_recap_page.dart';

/// Entrypoint standalone untuk pratinjau langsung Halaman Kelola Kehadiran Guru:
/// `flutter run -d chrome -t lib/pages/teacher_attendance_page.dart`
void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const _StandaloneTeacherAttendanceApp());
}

class _StandaloneTeacherAttendanceApp extends StatelessWidget {
  const _StandaloneTeacherAttendanceApp();

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'E-Absensi - Kehadiran Guru',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        textTheme: GoogleFonts.poppinsTextTheme(),
        scaffoldBackgroundColor: const Color(0xFFF5F6FA),
      ),
      home: TeacherAttendancePage(
        apiService: DummyTeacherAttendanceApiService.shared,
      ),
    );
  }
}

/// Halaman 3 (Epic 6): Kelola Kehadiran Guru (Web/Desktop-Only, Admin & Waka Kurikulum).
///
/// Fitur sesuai PRD Epic 6 & mockup:
/// - Role guard: hanya Admin & Waka Kurikulum; role lain diarahkan ke 403 Tidak Punya Akses.
/// - Filter rentang tanggal (+ validasi "Rentang tanggal tidak valid"), Guru, Kelas,
///   Status (Semua / Hadir / Guru Pengganti / Tidak Hadir / Belum Tercatat), dan
///   checkbox filter "Hanya Konfirmasi Mandiri" (`is_self_confirmed = true`).
/// - Tabel sticky header dengan kolom Tanggal, Jam, Kelas, Guru Terjadwal,
///   Guru Terkonfirmasi (+ badge "Pengganti" / "-" saat Belum Tercatat/Tidak Hadir),
///   Status (+ badge peringatan "Konfirmasi Mandiri" + ikon segitiga 16x16 & tooltip),
///   Keterangan (inline edit cepat dengan Simpan/Batal + Enter/Esc + optimistic locking),
///   dan Aksi ("Koreksi Status" vs "Catat Manual").
/// - Modal Catat Manual / Koreksi Status dengan penguncian silang otomatis guru terkonfirmasi.
class TeacherAttendancePage extends StatefulWidget {
  final TeacherAttendanceApiService apiService;
  final TeacherAttendanceUserRole currentRole;
  final String currentUserName;
  final ValueChanged<String>? onSidebarNavigate;

  const TeacherAttendancePage({
    super.key,
    required this.apiService,
    this.currentRole = TeacherAttendanceUserRole.admin,
    this.currentUserName = 'Dedi Admin',
    this.onSidebarNavigate,
  });

  @override
  State<TeacherAttendancePage> createState() => _TeacherAttendancePageState();
}

class _TeacherAttendancePageState extends State<TeacherAttendancePage> {
  static const Color _bgColor = Color(0xFFF5F6FA);
  static const Color _borderColor = Color(0xFFE5E7EB);
  static const Color _textDark = Color(0xFF1E1B2E);
  static const Color _textMuted = Color(0xFF6B7280);
  static const Color _primaryBlue = Color(0xFF1D4ED8);
  static const Color _dangerColor = Color(0xFFDC2626);
  static const Color _successGreen = Color(0xFF10B981);

  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  final TextEditingController _searchCtrl = TextEditingController();
  final TextEditingController _inlineNoteCtrl = TextEditingController();
  final FocusNode _inlineFocusNode = FocusNode();

  late DateTime _startDate;
  late DateTime _endDate;
  String? _selectedTeacherId;
  String? _selectedClass;
  TeacherAttendanceStatus? _selectedStatus;
  bool _onlySelfConfirmed = false;
  int _currentPage = 1;
  int _perPage = 5;

  bool _isLoading = true;
  String? _errorMessage;
  String? _dateRangeError;
  TeacherAttendanceQueryResult? _result;

  // State inline edit Keterangan (`teacher_attendance.annotate`)
  int? _editingScheduleId;
  String _inlineInitialNote = '';
  bool _isSavingInlineNote = false;
  bool _staleBannerVisible = false;
  String? _staleBannerMessage;

  // Toast pojok layar & notifikasi proses export asinkron (Epic 11/12)
  String? _toastMessage;
  bool _toastIsError = false;
  bool _isExportingExcel = false;
  TeacherAttendanceExportJobEvent? _epic12Notification;
  Timer? _toastTimer;

  DateTime get _todayReference {
    if (widget.apiService is DummyTeacherAttendanceApiService) {
      return DummyTeacherAttendanceApiService.defaultToday;
    }
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day);
  }

  @override
  void initState() {
    super.initState();
    _startDate = _todayReference;
    _endDate = _todayReference;
    if (widget.currentRole.canAccess) {
      _loadData();
    }
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    _inlineNoteCtrl.dispose();
    _inlineFocusNode.dispose();
    _toastTimer?.cancel();
    super.dispose();
  }

  void _handleSidebarMenu(String menu) {
    if (widget.onSidebarNavigate != null) {
      widget.onSidebarNavigate!(menu);
      return;
    }
    MasterDataNavigator.navigate(
      context,
      menu,
      currentMenu: AppSidebar.menuKehadiranGuru,
    );
  }

  void _showSuccessToast(String message, {bool isError = false}) {
    _toastTimer?.cancel();
    setState(() {
      _toastMessage = message;
      _toastIsError = isError;
    });
    _toastTimer = Timer(const Duration(seconds: 4), () {
      if (mounted) {
        setState(() => _toastMessage = null);
      }
    });
  }

  Future<void> _loadData({int? page}) async {
    final targetPage = page ?? _currentPage;
    final rangeErr = DummyTeacherAttendanceApiService.validateDateRange(
      _startDate,
      _endDate,
    );
    if (rangeErr != null) {
      setState(() {
        _dateRangeError = rangeErr;
        _isLoading = false;
      });
      return;
    }

    setState(() {
      _dateRangeError = null;
      _errorMessage = null;
      _isLoading = true;
      _currentPage = targetPage;
      _editingScheduleId = null;
    });

    try {
      final result = await widget.apiService.getTeacherAttendance(
        startDate: _startDate,
        endDate: _endDate,
        teacherIdFilter: _selectedTeacherId,
        classFilter: _selectedClass,
        statusFilter: _selectedStatus,
        onlySelfConfirmed: _onlySelfConfirmed,
        search: _searchCtrl.text,
        page: targetPage,
        perPage: _perPage,
        role: widget.currentRole,
      );
      if (!mounted) return;
      setState(() {
        _result = result;
        _currentPage = result.page;
        _isLoading = false;
        _staleBannerVisible = false;
        _staleBannerMessage = null;
      });
    } on TeacherAttendanceException catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        if (e.code == TeacherAttendanceErrorCode.invalidDateRange) {
          _dateRangeError = e.message;
        } else {
          _errorMessage = e.message;
        }
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _errorMessage =
            'Terjadi kesalahan saat mengambil data jadwal kehadiran guru. Silakan periksa koneksi Anda dan coba lagi.';
      });
    }
  }

  void _resetFilters() {
    _searchCtrl.clear();
    setState(() {
      _startDate = _todayReference;
      _endDate = _todayReference;
      _selectedTeacherId = null;
      _selectedClass = null;
      _selectedStatus = null;
      _onlySelfConfirmed = false;
      _dateRangeError = null;
    });
    _loadData(page: 1);
  }

  Future<void> _openDateRangeDialog() async {
    final picked = await showDialog<({DateTime start, DateTime end})>(
      context: context,
      builder: (_) => _TeacherAttendanceDateRangeDialog(
        initialStart: _startDate,
        initialEnd: _endDate,
      ),
    );
    if (picked == null || !mounted) return;

    final err = DummyTeacherAttendanceApiService.validateDateRange(
      picked.start,
      picked.end,
    );
    setState(() {
      _startDate = picked.start;
      _endDate = picked.end;
      _dateRangeError = err;
    });
    if (err == null) {
      _loadData(page: 1);
    }
  }

  String get _dateRangeDisplayLabel {
    final today = _todayReference;
    final isTodayRange = _isSameDay(_startDate, today) &&
        _isSameDay(_endDate, today);
    if (isTodayRange) {
      return 'Hari Ini, ${formatIndoDateCompact(_startDate)}';
    }
    if (_isSameDay(_startDate, _endDate)) {
      return formatIndoDateCompact(_startDate);
    }
    return '${formatDmySlash(_startDate)} - ${formatDmySlash(_endDate)}';
  }

  bool _isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  void _startInlineEdit(TeacherAttendanceRow row) {
    setState(() {
      _editingScheduleId = row.scheduleId;
      _inlineInitialNote = row.notes ?? '';
      _inlineNoteCtrl.text = _inlineInitialNote;
      _staleBannerVisible = false;
      _staleBannerMessage = null;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _inlineFocusNode.requestFocus();
    });
  }

  void _cancelInlineEdit() {
    setState(() {
      _editingScheduleId = null;
      _inlineNoteCtrl.clear();
    });
  }

  bool get _isInlineNoteDirty =>
      _inlineNoteCtrl.text.trim() != _inlineInitialNote.trim();

  Future<void> _saveInlineNote(TeacherAttendanceRow row) async {
    if (_isSavingInlineNote || !_isInlineNoteDirty) return;

    setState(() => _isSavingInlineNote = true);
    try {
      final updated = await widget.apiService.annotateNote(
        scheduleId: row.scheduleId,
        attendanceId: row.attendanceId,
        notes: _inlineNoteCtrl.text,
        expectedUpdatedAt: row.updatedAt,
        role: widget.currentRole,
      );
      if (!mounted) return;
      setState(() {
        _isSavingInlineNote = false;
        _editingScheduleId = null;
        if (_result != null) {
          final updatedRows = _result!.rows
              .map((r) => r.scheduleId == updated.scheduleId ? updated : r)
              .toList();
          _result = TeacherAttendanceQueryResult(
            rows: updatedRows,
            totalFilteredCount: _result!.totalFilteredCount,
            totalScheduleCount: _result!.totalScheduleCount,
            page: _result!.page,
            perPage: _result!.perPage,
            availableTeachers: _result!.availableTeachers,
            availableClasses: _result!.availableClasses,
          );
        }
      });
      _showSuccessToast('Keterangan tersimpan');
    } on TeacherAttendanceException catch (e) {
      if (!mounted) return;
      setState(() {
        _isSavingInlineNote = false;
        if (e.code == TeacherAttendanceErrorCode.staleData) {
          _staleBannerVisible = true;
          _staleBannerMessage = e.message;
        } else {
          _errorMessage = e.message;
        }
      });
    }
  }

  Future<void> _openCorrectionModal(TeacherAttendanceRow row) async {
    final teachers =
        _result?.availableTeachers ?? DummyTeacherAttendanceApiService.seedTeachers;

    final outcome = await showDialog<_CorrectionModalOutcome>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _TeacherAttendanceCorrectionDialog(
        row: row,
        teachers: teachers,
        apiService: widget.apiService,
        role: widget.currentRole,
      ),
    );

    if (!mounted || outcome == null) return;
    if (outcome.needsReload) {
      await _loadData(page: _currentPage);
    }
    if (outcome.toastMessage != null) {
      _showSuccessToast(outcome.toastMessage!);
    }
  }

  void _openRecapPage() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => TeacherAttendanceRecapPage(
          apiService: widget.apiService,
          currentRole: widget.currentRole,
          currentUserName: widget.currentUserName,
          initialStartDate: _startDate,
          initialEndDate: _endDate,
          initialTeacherId: _selectedTeacherId,
          initialClass: _selectedClass,
          initialStatus: _selectedStatus,
          initialOnlySelfConfirmed: _onlySelfConfirmed,
          onSidebarNavigate: widget.onSidebarNavigate,
        ),
      ),
    );
  }

  Future<void> _exportExcelWithActiveFilters() async {
    if (_isExportingExcel) return;
    final rangeErr = DummyTeacherAttendanceApiService.validateDateRange(
      _startDate,
      _endDate,
    );
    if (rangeErr != null) {
      setState(() => _dateRangeError = rangeErr);
      return;
    }

    setState(() {
      _isExportingExcel = true;
      _epic12Notification = null;
    });

    try {
      final exportRes = await widget.apiService.exportTeacherAttendanceExcel(
        startDate: _startDate,
        endDate: _endDate,
        teacherIdFilter: _selectedTeacherId,
        classFilter: _selectedClass,
        statusFilter: _selectedStatus,
        onlySelfConfirmed: _onlySelfConfirmed,
        search: _searchCtrl.text,
        role: widget.currentRole,
      );
      if (!mounted) return;
      setState(() => _isExportingExcel = false);

      if (exportRes.isAsyncJob) {
        _showSuccessToast(
          exportRes.asyncToastMessage ??
              'Sedang memproses export, Anda akan menerima notifikasi begitu selesai',
        );
        exportRes.jobCompletionFuture?.then((event) {
          if (!mounted) return;
          setState(() => _epic12Notification = event);
        });
      } else {
        _showSuccessToast(
          'Export Excel berhasil: ${exportRes.fileName} (${exportRes.rows.length} baris)',
        );
      }
    } on TeacherAttendanceException catch (e) {
      if (!mounted) return;
      setState(() => _isExportingExcel = false);
      if (e.code == TeacherAttendanceErrorCode.invalidDateRange) {
        setState(() => _dateRangeError = e.message);
      } else if (e.code == TeacherAttendanceErrorCode.emptyExport) {
        showDialog<void>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Export Tidak Dapat Dilakukan'),
            content: Text(e.message),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: const Text('Tutup'),
              ),
            ],
          ),
        );
      } else {
        _showSuccessToast(e.message, isError: true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final hasAccess = widget.currentRole.canAccess;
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
                  selectedMenu: AppSidebar.menuKehadiranGuru,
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
                        selectedMenu: AppSidebar.menuKehadiranGuru,
                        onSelectMenu: _handleSidebarMenu,
                      ),
                    ),
                  Expanded(
                    child: Stack(
                      children: [
                        IgnorePointer(
                          ignoring: !hasAccess,
                          child: Column(
                            children: [
                              MasterDataTopBar(
                                isWide: isWide,
                                breadcrumbs: const [],
                                roleBadgeLabel: widget.currentRole.badgeLabel,
                                userName: widget.currentUserName,
                                userSubtitle:
                                    widget.currentRole.displaySubtitle,
                              ),
                              Expanded(
                                child: SingleChildScrollView(
                                  padding: EdgeInsets.symmetric(
                                    horizontal: isWide ? 32 : 16,
                                    vertical: 22,
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Wrap(
                                        spacing: 12,
                                        runSpacing: 12,
                                        alignment:
                                            WrapAlignment.spaceBetween,
                                        crossAxisAlignment:
                                            WrapCrossAlignment.center,
                                        children: [
                                          Text(
                                            'Kehadiran Guru',
                                            style: GoogleFonts.poppins(
                                              fontSize: 24,
                                              fontWeight: FontWeight.w700,
                                              color: _textDark,
                                            ),
                                          ),
                                          if (hasAccess)
                                            Wrap(
                                              spacing: 10,
                                              runSpacing: 8,
                                              children: [
                                                OutlinedButton.icon(
                                                  key: const Key(
                                                    'open_teacher_recap_button',
                                                  ),
                                                  onPressed: _openRecapPage,
                                                  style: OutlinedButton
                                                      .styleFrom(
                                                    foregroundColor: _textDark,
                                                    backgroundColor:
                                                        Colors.white,
                                                    side: const BorderSide(
                                                      color: _borderColor,
                                                    ),
                                                    padding: const EdgeInsets
                                                        .symmetric(
                                                      horizontal: 14,
                                                      vertical: 11,
                                                    ),
                                                    shape:
                                                        RoundedRectangleBorder(
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                        8,
                                                      ),
                                                    ),
                                                  ),
                                                  icon: const Icon(
                                                    Icons.bar_chart_rounded,
                                                    size: 16,
                                                  ),
                                                  label: Text(
                                                    'Rekap & Laporan',
                                                    style: GoogleFonts.poppins(
                                                      fontSize: 12.5,
                                                      fontWeight:
                                                          FontWeight.w600,
                                                    ),
                                                  ),
                                                ),
                                                ElevatedButton.icon(
                                                  key: const Key(
                                                    'main_export_excel_button',
                                                  ),
                                                  onPressed: _isExportingExcel
                                                      ? null
                                                      : _exportExcelWithActiveFilters,
                                                  style: ElevatedButton
                                                      .styleFrom(
                                                    backgroundColor:
                                                        _primaryBlue,
                                                    foregroundColor:
                                                        Colors.white,
                                                    elevation: 0,
                                                    padding: const EdgeInsets
                                                        .symmetric(
                                                      horizontal: 16,
                                                      vertical: 11,
                                                    ),
                                                    shape:
                                                        RoundedRectangleBorder(
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                        8,
                                                      ),
                                                    ),
                                                  ),
                                                  icon: const Icon(
                                                    Icons.download_rounded,
                                                    size: 16,
                                                  ),
                                                  label: Text(
                                                    'Export Excel',
                                                    style: GoogleFonts.poppins(
                                                      fontSize: 12.5,
                                                      fontWeight:
                                                          FontWeight.w600,
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                        ],
                                      ),
                                      if (_epic12Notification != null) ...[
                                        const SizedBox(height: 12),
                                        _buildEpic12ExportBanner(
                                          _epic12Notification!,
                                        ),
                                      ],
                                      const SizedBox(height: 16),
                                      _buildFilterCard(isCompact),
                                      const SizedBox(height: 16),
                                      _buildTableCard(isCompact),
                                      const SizedBox(height: 16),
                                      _buildPaginationBar(isCompact),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (!hasAccess) _buildNoAccessOverlay(),
                      ],
                    ),
                  ),
                ],
              ),
              if (hasAccess && _toastMessage != null)
                Positioned(
                  bottom: 24,
                  right: 24,
                  child: _buildSuccessToastBanner(_toastMessage!),
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildNoAccessOverlay() {
    return Positioned.fill(
      child: Container(
        color: const Color(0xFF0F172A).withValues(alpha: 0.45),
        alignment: Alignment.center,
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: Material(
            elevation: 16,
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 30),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 52,
                    height: 52,
                    decoration: BoxDecoration(
                      color: const Color(0xFFFEF2F2),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFFFECACA)),
                    ),
                    child: const Icon(
                      Icons.lock_open_rounded,
                      size: 24,
                      color: Color(0xFFEF4444),
                    ),
                  ),
                  const SizedBox(height: 18),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFEF2F2),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 6,
                          height: 6,
                          decoration: const BoxDecoration(
                            color: Color(0xFFEF4444),
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          '403 • AKSES DITOLAK',
                          style: GoogleFonts.poppins(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            color: _dangerColor,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Tidak Punya Akses',
                    textAlign: TextAlign.center,
                    style: GoogleFonts.poppins(
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      color: _textDark,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Anda tidak memiliki izin untuk mengakses halaman Kelola Kehadiran Guru. Halaman ini hanya diperuntukkan bagi Administrator atau staf yang berwenang. Jika Anda merasa ini adalah kesalahan, hubungi Administrator sistem.',
                    textAlign: TextAlign.center,
                    style: GoogleFonts.poppins(
                      fontSize: 12,
                      color: _textMuted,
                      height: 1.55,
                    ),
                  ),
                  const SizedBox(height: 18),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: _borderColor),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.person_outline_rounded,
                          size: 16,
                          color: _textMuted,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Masuk sebagai: ${widget.currentUserName} (${widget.currentRole.displaySubtitle})',
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.poppins(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w500,
                              color: _textDark,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: _borderColor),
                          ),
                          child: Text(
                            'Non-Admin Access',
                            style: GoogleFonts.poppins(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w600,
                              color: _textMuted,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    alignment: WrapAlignment.center,
                    children: [
                      OutlinedButton.icon(
                        key: const Key('no_access_contact_admin_btn'),
                        onPressed: () {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                'Silakan hubungi Administrator sistem untuk permintaan akses Kelola Kehadiran Guru.',
                                style: GoogleFonts.poppins(fontSize: 12.5),
                              ),
                              behavior: SnackBarBehavior.floating,
                            ),
                          );
                        },
                        style: OutlinedButton.styleFrom(
                          foregroundColor: _textDark,
                          side: const BorderSide(color: _borderColor),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 11,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                        icon: const Icon(Icons.support_agent_rounded, size: 16),
                        label: Text(
                          'Hubungi Administrator',
                          style: GoogleFonts.poppins(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                      ElevatedButton.icon(
                        key: const Key('no_access_back_home_btn'),
                        onPressed: () {
                          if (Navigator.canPop(context)) {
                            Navigator.of(context).pop();
                          } else {
                            _handleSidebarMenu(AppSidebar.menuBeranda);
                          }
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _primaryBlue,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 11,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                        icon: const Icon(Icons.home_outlined, size: 16),
                        label: Text(
                          'Kembali ke Beranda',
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
      ),
    );
  }

  Widget _buildEpic12ExportBanner(TeacherAttendanceExportJobEvent event) {
    final isFailed = event.isFailed;
    return Container(
      key: Key('main_epic12_${event.notificationCode}'),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: isFailed ? const Color(0xFFFEF2F2) : const Color(0xFFECFDF5),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: isFailed ? const Color(0xFFFCA5A5) : const Color(0xFFA7F3D0),
        ),
      ),
      child: Row(
        children: [
          Icon(
            isFailed
                ? Icons.error_outline_rounded
                : Icons.notifications_active_outlined,
            size: 18,
            color: isFailed ? _dangerColor : _successGreen,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              '${event.notificationCode}: ${event.message}',
              style: GoogleFonts.poppins(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: isFailed
                    ? const Color(0xFF991B1B)
                    : const Color(0xFF065F46),
              ),
            ),
          ),
          if (event.isCompleted && event.downloadFileName != null)
            TextButton(
              onPressed: () =>
                  _showSuccessToast('Mengunduh ${event.downloadFileName}...'),
              child: const Text('Unduh'),
            ),
        ],
      ),
    );
  }

  Widget _buildSuccessToastBanner(String message) {
    final bg =
        _toastIsError ? const Color(0xFFFEF2F2) : const Color(0xFFECFDF5);
    final border =
        _toastIsError ? const Color(0xFFFCA5A5) : const Color(0xFFA7F3D0);
    final fg =
        _toastIsError ? const Color(0xFF991B1B) : const Color(0xFF065F46);
    final circle = _toastIsError ? _dangerColor : _successGreen;

    return Material(
      elevation: 6,
      borderRadius: BorderRadius.circular(12),
      color: bg,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: border),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 22,
              height: 22,
              decoration: BoxDecoration(
                color: circle,
                shape: BoxShape.circle,
              ),
              child: Icon(
                _toastIsError ? Icons.close_rounded : Icons.check_rounded,
                size: 14,
                color: Colors.white,
              ),
            ),
            const SizedBox(width: 10),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 360),
              child: Text(
                message,
                style: GoogleFonts.poppins(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: fg,
                ),
              ),
            ),
            const SizedBox(width: 10),
            InkWell(
              onTap: () => setState(() => _toastMessage = null),
              child: const Icon(
                Icons.close_rounded,
                size: 16,
                color: Color(0xFF047857),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFilterCard(bool isCompact) {
    final teachers = _result?.availableTeachers ??
        (widget.apiService is DummyTeacherAttendanceApiService
            ? DummyTeacherAttendanceApiService.seedTeachers
            : const <TeacherOption>[]);
    final classes = _result?.availableClasses ??
        (widget.apiService is DummyTeacherAttendanceApiService
            ? DummyTeacherAttendanceApiService.seedClasses
            : const <String>[]);

    final dateField = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        _buildFilterLabel('RENTANG TANGGAL'),
        const SizedBox(height: 6),
        InkWell(
          key: const Key('date_range_picker_button'),
          onTap: _openDateRangeDialog,
          borderRadius: BorderRadius.circular(8),
          child: Container(
            height: 40,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: _dateRangeError != null ? _dangerColor : _borderColor,
                width: _dateRangeError != null ? 1.4 : 1,
              ),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.calendar_today_outlined,
                  size: 15,
                  color: _dateRangeError != null ? _dangerColor : _textMuted,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    _dateRangeDisplayLabel,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.poppins(
                      fontSize: 12.5,
                      color: _textDark,
                    ),
                  ),
                ),
                const Icon(
                  Icons.keyboard_arrow_down_rounded,
                  size: 18,
                  color: _textMuted,
                ),
              ],
            ),
          ),
        ),
      ],
    );

    final teacherDropdown = _buildDropdownFilter<String?>(
      label: 'GURU PENGAJAR',
      dropdownKey: const Key('filter_teacher_dropdown'),
      value: _selectedTeacherId,
      icon: Icons.groups_outlined,
      items: [
        DropdownMenuItem<String?>(
          value: null,
          child: Text('Semua Guru (${teachers.length} Staf)'),
        ),
        ...teachers.map(
          (t) => DropdownMenuItem<String?>(
            value: t.id,
            child: Text(t.name, overflow: TextOverflow.ellipsis),
          ),
        ),
      ],
      onChanged: (val) => setState(() => _selectedTeacherId = val),
    );

    final classDropdown = _buildDropdownFilter<String?>(
      label: 'KELAS',
      dropdownKey: const Key('filter_class_dropdown'),
      value: _selectedClass,
      icon: Icons.apartment_outlined,
      items: [
        const DropdownMenuItem<String?>(
          value: null,
          child: Text('Semua Kelas'),
        ),
        ...classes.map(
          (c) => DropdownMenuItem<String?>(
            value: c,
            child: Text(c),
          ),
        ),
      ],
      onChanged: (val) => setState(() => _selectedClass = val),
    );

    final statusDropdown = _buildDropdownFilter<TeacherAttendanceStatus?>(
      label: 'STATUS',
      dropdownKey: const Key('filter_status_dropdown'),
      value: _selectedStatus,
      icon: Icons.check_circle_outline_rounded,
      items: [
        const DropdownMenuItem<TeacherAttendanceStatus?>(
          value: null,
          child: Text('Semua Status'),
        ),
        ...TeacherAttendanceStatus.values.map(
          (s) => DropdownMenuItem<TeacherAttendanceStatus?>(
            value: s,
            child: Text(s.label),
          ),
        ),
      ],
      onChanged: (val) => setState(() => _selectedStatus = val),
    );

    final actionButtons = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        TextButton(
          onPressed: _resetFilters,
          style: TextButton.styleFrom(
            foregroundColor: _textMuted,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          ),
          child: Text(
            'Reset',
            style: GoogleFonts.poppins(
              fontSize: 12.5,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
        const SizedBox(width: 6),
        ElevatedButton.icon(
          onPressed: () => _loadData(page: 1),
          style: ElevatedButton.styleFrom(
            backgroundColor: _primaryBlue,
            foregroundColor: Colors.white,
            elevation: 0,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8),
            ),
          ),
          icon: const Icon(Icons.filter_alt_outlined, size: 16),
          label: Text(
            'Terapkan Filter',
            style: GoogleFonts.poppins(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (isCompact)
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                dateField,
                const SizedBox(height: 12),
                teacherDropdown,
                const SizedBox(height: 12),
                classDropdown,
                const SizedBox(height: 12),
                statusDropdown,
                const SizedBox(height: 12),
                Align(alignment: Alignment.centerRight, child: actionButtons),
              ],
            )
          else
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(flex: 3, child: dateField),
                const SizedBox(width: 12),
                Expanded(flex: 3, child: teacherDropdown),
                const SizedBox(width: 12),
                Expanded(flex: 2, child: classDropdown),
                const SizedBox(width: 12),
                Expanded(flex: 2, child: statusDropdown),
                const SizedBox(width: 14),
                actionButtons,
              ],
            ),
          if (_dateRangeError != null) ...[
            const SizedBox(height: 8),
            Text(
              _dateRangeError!,
              style: GoogleFonts.poppins(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: _dangerColor,
              ),
            ),
          ],
          const SizedBox(height: 12),
          const Divider(height: 1, color: Color(0xFFF1F5F9)),
          const SizedBox(height: 10),
          InkWell(
            key: const Key('self_confirmed_filter_toggle'),
            onTap: () {
              setState(() => _onlySelfConfirmed = !_onlySelfConfirmed);
              _loadData(page: 1);
            },
            borderRadius: BorderRadius.circular(8),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  width: 20,
                  height: 20,
                  child: Checkbox(
                    value: _onlySelfConfirmed,
                    activeColor: _primaryBlue,
                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    onChanged: (val) {
                      setState(() => _onlySelfConfirmed = val ?? false);
                      _loadData(page: 1);
                    },
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  'Hanya Konfirmasi Mandiri',
                  style: GoogleFonts.poppins(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w500,
                    color: _textDark,
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFEF3C7),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    'Audit Mandiri',
                    style: GoogleFonts.poppins(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w600,
                      color: const Color(0xFFB45309),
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

  Widget _buildFilterLabel(String text) {
    return Text(
      text,
      style: GoogleFonts.poppins(
        fontSize: 11,
        fontWeight: FontWeight.w600,
        color: _textMuted,
        letterSpacing: 0.4,
      ),
    );
  }

  Widget _buildDropdownFilter<T>({
    required String label,
    required Key dropdownKey,
    required T value,
    required IconData icon,
    required List<DropdownMenuItem<T>> items,
    required ValueChanged<T?> onChanged,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        _buildFilterLabel(label),
        const SizedBox(height: 6),
        Container(
          height: 40,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: _borderColor),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<T>(
              key: dropdownKey,
              value: value,
              isExpanded: true,
              icon: const Icon(
                Icons.keyboard_arrow_down_rounded,
                size: 18,
                color: _textMuted,
              ),
              style: GoogleFonts.poppins(fontSize: 12.5, color: _textDark),
              items: items,
              onChanged: onChanged,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildTableCard(bool isCompact) {
    final rows = _result?.rows ?? const <TeacherAttendanceRow>[];
    final totalFiltered = _result?.totalFilteredCount ?? 0;

    late final String badgeText;
    late final Color badgeBg;
    late final Color badgeFg;
    if (_isLoading) {
      badgeText = 'Memuat data';
      badgeBg = const Color(0xFFEEF2FF);
      badgeFg = _primaryBlue;
    } else if (_errorMessage != null) {
      badgeText = 'Gagal memuat data';
      badgeBg = const Color(0xFFFEF2F2);
      badgeFg = _dangerColor;
    } else if (rows.isEmpty) {
      badgeText = 'Menampilkan 0 data';
      badgeBg = const Color(0xFFEEF2FF);
      badgeFg = _primaryBlue;
    } else {
      badgeText = 'Menampilkan ${rows.length} dari $totalFiltered jadwal';
      badgeBg = const Color(0xFFEEF2FF);
      badgeFg = _primaryBlue;
    }

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
            child: Wrap(
              spacing: 12,
              runSpacing: 10,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Wrap(
                  spacing: 10,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Container(
                      width: 7,
                      height: 7,
                      decoration: const BoxDecoration(
                        color: _primaryBlue,
                        shape: BoxShape.circle,
                      ),
                    ),
                    Text(
                      'Daftar Presensi Jadwal Mengajar',
                      style: GoogleFonts.poppins(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        color: _textDark,
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: badgeBg,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        badgeText,
                        style: GoogleFonts.poppins(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: badgeFg,
                        ),
                      ),
                    ),
                  ],
                ),
                SizedBox(
                  width: isCompact ? double.infinity : 260,
                  height: 36,
                  child: TextField(
                    key: const Key('search_teacher_attendance_input'),
                    controller: _searchCtrl,
                    onChanged: (_) => _loadData(page: 1),
                    style: GoogleFonts.poppins(fontSize: 12.5, color: _textDark),
                    decoration: InputDecoration(
                      hintText: 'Cari guru, mapel, kelas...',
                      hintStyle: GoogleFonts.poppins(
                        fontSize: 12,
                        color: _textMuted,
                      ),
                      prefixIcon: const Icon(
                        Icons.search_rounded,
                        size: 16,
                        color: _textMuted,
                      ),
                      filled: true,
                      fillColor: const Color(0xFFF8FAFC),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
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
              ],
            ),
          ),
          if (_staleBannerVisible && _staleBannerMessage != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 0, 18, 12),
              child: _buildYellowBanner(
                message: _staleBannerMessage!,
                actionLabel: 'Muat Ulang',
                onAction: () => _loadData(page: _currentPage),
              ),
            ),
          LayoutBuilder(
            builder: (context, tableConstraints) {
              const minTableWidth = 1136.0;
              final tableWidth = tableConstraints.maxWidth > minTableWidth
                  ? tableConstraints.maxWidth
                  : minTableWidth;

              return SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: SizedBox(
                  width: tableWidth,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _buildTableHeaderRow(),
                      if (_isLoading)
                        _buildLoadingSkeletonRows()
                      else if (_errorMessage != null)
                        _buildErrorState(_errorMessage!)
                      else if (rows.isEmpty)
                        _buildEmptyState()
                      else
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxHeight: 460),
                          child: ListView.separated(
                            shrinkWrap: true,
                            itemCount: rows.length,
                            separatorBuilder: (_, __) =>
                                const Divider(height: 1, color: _borderColor),
                            itemBuilder: (_, idx) =>
                                _buildAttendanceRow(rows[idx]),
                          ),
                        ),
                    ],
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildYellowBanner({
    required String message,
    required String actionLabel,
    required VoidCallback onAction,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFFFEF3C7),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFFFCD34D)),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.warning_amber_rounded,
            size: 18,
            color: Color(0xFFB45309),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: GoogleFonts.poppins(
                fontSize: 12.5,
                fontWeight: FontWeight.w500,
                color: const Color(0xFF92400E),
              ),
            ),
          ),
          TextButton(
            onPressed: onAction,
            child: Text(
              actionLabel,
              style: GoogleFonts.poppins(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: const Color(0xFF92400E),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTableHeaderRow() {
    Widget headerCell(String label, double width, {TextAlign align = TextAlign.left}) {
      return SizedBox(
        width: width,
        child: Text(
          label,
          textAlign: align,
          style: GoogleFonts.poppins(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            color: _textMuted,
            letterSpacing: 0.4,
          ),
        ),
      );
    }

    return Container(
      color: const Color(0xFFF8F9FC),
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
      child: Row(
        children: [
          headerCell('TANGGAL', 90),
          headerCell('JAM', 115),
          headerCell('KELAS', 90),
          headerCell('GURU TERJADWAL', 165),
          headerCell('GURU TERKONFIRMASI', 180),
          headerCell('STATUS', 160),
          headerCell('KETERANGAN', 165),
          headerCell('AKSI', 135, align: TextAlign.center),
        ],
      ),
    );
  }

  Widget _buildLoadingSkeletonRows() {
    Widget bar(double width, {double height = 14, bool circle = false}) {
      return Container(
        width: width,
        height: circle ? width : height,
        decoration: BoxDecoration(
          color: const Color(0xFFE2E8F0),
          shape: circle ? BoxShape.circle : BoxShape.rectangle,
          borderRadius: circle ? null : BorderRadius.circular(6),
        ),
      );
    }

    return Column(
      children: List.generate(5, (i) {
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
          decoration: const BoxDecoration(
            border: Border(bottom: BorderSide(color: Color(0xFFF1F5F9))),
          ),
          child: Row(
            children: [
              SizedBox(width: 90, child: Align(alignment: Alignment.centerLeft, child: bar(68))),
              SizedBox(width: 115, child: Align(alignment: Alignment.centerLeft, child: bar(84))),
              SizedBox(width: 90, child: Align(alignment: Alignment.centerLeft, child: bar(60, height: 22))),
              SizedBox(
                width: 165,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [bar(120), const SizedBox(height: 6), bar(84, height: 10)],
                ),
              ),
              SizedBox(
                width: 180,
                child: Row(
                  children: [bar(26, circle: true), const SizedBox(width: 8), bar(110)],
                ),
              ),
              SizedBox(width: 160, child: Align(alignment: Alignment.centerLeft, child: bar(82, height: 22))),
              SizedBox(width: 165, child: Align(alignment: Alignment.centerLeft, child: bar(110))),
              SizedBox(width: 135, child: Center(child: bar(96, height: 28))),
            ],
          ),
        );
      }),
    );
  }

  Widget _buildEmptyState() {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 64, horizontal: 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: const Color(0xFFF1F5F9),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(
              Icons.event_busy_outlined,
              size: 26,
              color: _textMuted,
            ),
          ),
          const SizedBox(height: 14),
          Text(
            'Belum Ada Data Kehadiran Guru',
            style: GoogleFonts.poppins(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: _textDark,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Belum ada data kehadiran guru pada rentang tanggal ini',
            textAlign: TextAlign.center,
            style: GoogleFonts.poppins(
              fontSize: 12.5,
              color: _textMuted,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildErrorState(String message) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 56, horizontal: 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.warning_amber_rounded,
            size: 38,
            color: _textDark,
          ),
          const SizedBox(height: 12),
          Text(
            'Gagal memuat data',
            style: GoogleFonts.poppins(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: _textDark,
            ),
          ),
          const SizedBox(height: 6),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Text(
              message,
              textAlign: TextAlign.center,
              style: GoogleFonts.poppins(
                fontSize: 12.5,
                color: _textMuted,
              ),
            ),
          ),
          const SizedBox(height: 16),
          OutlinedButton.icon(
            onPressed: () => _loadData(page: _currentPage),
            style: OutlinedButton.styleFrom(
              foregroundColor: _textDark,
              side: const BorderSide(color: _borderColor),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            icon: const Icon(Icons.refresh_rounded, size: 16),
            label: Text(
              'Coba Lagi',
              style: GoogleFonts.poppins(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAttendanceRow(TeacherAttendanceRow row) {
    final isAbsentRow = row.status == TeacherAttendanceStatus.tidakHadir;

    return Container(
      color: isAbsentRow ? const Color(0xFFFFF7F7) : Colors.white,
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          // 1. Tanggal
          SizedBox(
            width: 90,
            child: Text(
              formatIndoDateCompact(row.date),
              style: GoogleFonts.poppins(
                fontSize: 12.5,
                color: _textDark,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),

          // 2. Jam
          SizedBox(
            width: 115,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Padding(
                  padding: EdgeInsets.only(top: 2),
                  child: Icon(
                    Icons.access_time_rounded,
                    size: 14,
                    color: _textMuted,
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        row.timeRange,
                        style: GoogleFonts.poppins(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: _textDark,
                        ),
                      ),
                      Text(
                        '(${row.periodLabel})',
                        style: GoogleFonts.poppins(
                          fontSize: 11,
                          color: _textMuted,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // 3. Kelas
          SizedBox(
            width: 90,
            child: Align(
              alignment: Alignment.centerLeft,
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: const Color(0xFFEFF6FF),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  row.className,
                  style: GoogleFonts.poppins(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: _primaryBlue,
                  ),
                ),
              ),
            ),
          ),

          // 4. Guru Terjadwal
          SizedBox(
            width: 165,
            child: Padding(
              padding: const EdgeInsets.only(right: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    row.scheduledTeacher.name,
                    style: GoogleFonts.poppins(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: _textDark,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Row(
                    children: [
                      const Icon(
                        Icons.menu_book_outlined,
                        size: 12,
                        color: _textMuted,
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          row.subjectName,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.poppins(
                            fontSize: 11.5,
                            color: _textMuted,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),

          // 5. Guru Terkonfirmasi
          SizedBox(
            width: 180,
            child: _buildConfirmedTeacherCell(row),
          ),

          // 6. Status (+ Badge Konfirmasi Mandiri jika is_self_confirmed)
          SizedBox(
            width: 160,
            child: _buildStatusCell(row),
          ),

          // 7. Keterangan (with inline edit)
          SizedBox(
            width: 165,
            child: _buildKeteranganCell(row),
          ),

          // 8. Aksi ("Koreksi Status" / "Catat Manual")
          SizedBox(
            width: 135,
            child: Center(child: _buildActionCell(row)),
          ),
        ],
      ),
    );
  }

  Widget _buildConfirmedTeacherCell(TeacherAttendanceRow row) {
    if (row.hideConfirmedTeacher) {
      return Row(
        children: [
          const CircleAvatar(
            radius: 13,
            backgroundColor: Color(0xFFE2E8F0),
            child: Text(
              '-',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: _textMuted,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              '-',
              style: GoogleFonts.poppins(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: _textMuted,
              ),
            ),
          ),
        ],
      );
    }

    final teacher = row.confirmedTeacher!;
    final isSub = row.isSubstituteDifferent;
    final avatarBg =
        isSub ? const Color(0xFFFFEDD5) : const Color(0xFFD1FAE5);
    final avatarFg =
        isSub ? const Color(0xFFC2410C) : const Color(0xFF047857);

    return Row(
      children: [
        CircleAvatar(
          radius: 13,
          backgroundColor: avatarBg,
          child: Text(
            teacher.initials,
            style: GoogleFonts.poppins(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              color: avatarFg,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Wrap(
            spacing: 6,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                teacher.name,
                style: GoogleFonts.poppins(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w500,
                  color: _textDark,
                ),
              ),
              if (isSub)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFEDD5),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    'Pengganti',
                    style: GoogleFonts.poppins(
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                      color: const Color(0xFFC2410C),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildStatusCell(TeacherAttendanceRow row) {
    late final Color bg;
    late final Color fg;
    switch (row.status) {
      case TeacherAttendanceStatus.hadir:
        bg = const Color(0xFFECFDF5);
        fg = const Color(0xFF059669);
      case TeacherAttendanceStatus.guruPengganti:
        bg = const Color(0xFFFFF7ED);
        fg = const Color(0xFFD97706);
      case TeacherAttendanceStatus.tidakHadir:
        bg = const Color(0xFFFEF2F2);
        fg = const Color(0xFFDC2626);
      case TeacherAttendanceStatus.belumTercatat:
        bg = const Color(0xFFF3F4F6);
        fg = const Color(0xFF4B5563);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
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
                decoration: BoxDecoration(color: fg, shape: BoxShape.circle),
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  row.status.label,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.poppins(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: fg,
                  ),
                ),
              ),
            ],
          ),
        ),
        if (row.isSelfConfirmed) ...[
          const SizedBox(height: 5),
          Tooltip(
            message:
                'Konfirmasi Mandiri oleh guru — perlu verifikasi audit Admin/Waka Kurikulum',
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: const Color(0xFFFEF3C7),
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: const Color(0xFFFCD34D)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const SizedBox(
                    width: 16,
                    height: 16,
                    child: Icon(
                      Icons.warning_amber_rounded,
                      size: 16,
                      color: Color(0xFFD97706),
                    ),
                  ),
                  const SizedBox(width: 4),
                  Flexible(
                    child: Text(
                      'Konfirmasi Mandiri',
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.poppins(
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                        color: const Color(0xFFB45309),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildKeteranganCell(TeacherAttendanceRow row) {
    if (_editingScheduleId == row.scheduleId) {
      return Focus(
        onKeyEvent: (_, event) {
          if (event is KeyDownEvent &&
              event.logicalKey == LogicalKeyboardKey.escape) {
            _cancelInlineEdit();
            return KeyEventResult.handled;
          }
          return KeyEventResult.ignored;
        },
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              height: 34,
              child: TextField(
                key: Key('inline_note_input_${row.scheduleId}'),
                controller: _inlineNoteCtrl,
                focusNode: _inlineFocusNode,
                onChanged: (_) => setState(() {}),
                onSubmitted: (_) => _saveInlineNote(row),
                style: GoogleFonts.poppins(fontSize: 12, color: _textDark),
                decoration: InputDecoration(
                  hintText: 'Tulis keterangan...',
                  hintStyle: GoogleFonts.poppins(fontSize: 11.5, color: _textMuted),
                  filled: true,
                  fillColor: Colors.white,
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(6),
                    borderSide: const BorderSide(color: _primaryBlue, width: 1.4),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(6),
                    borderSide: const BorderSide(color: _primaryBlue, width: 1.4),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                ElevatedButton(
                  key: Key('inline_note_save_${row.scheduleId}'),
                  onPressed: (!_isInlineNoteDirty || _isSavingInlineNote)
                      ? null
                      : () => _saveInlineNote(row),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _primaryBlue,
                    foregroundColor: Colors.white,
                    disabledBackgroundColor: const Color(0xFFE2E8F0),
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    minimumSize: const Size(0, 26),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(6),
                    ),
                  ),
                  child: Text(
                    'Simpan',
                    style: GoogleFonts.poppins(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                TextButton(
                  key: Key('inline_note_cancel_${row.scheduleId}'),
                  onPressed: _isSavingInlineNote ? null : _cancelInlineEdit,
                  style: TextButton.styleFrom(
                    foregroundColor: _textMuted,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    minimumSize: const Size(0, 26),
                  ),
                  child: Text(
                    'Batal',
                    style: GoogleFonts.poppins(
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      );
    }

    final noteText = row.notes?.trim() ?? '';
    final isAbsentNote =
        row.status == TeacherAttendanceStatus.tidakHadir && noteText.isNotEmpty;

    return Row(
      children: [
        Expanded(
          child: Text(
            noteText.isEmpty ? '-' : noteText,
            style: GoogleFonts.poppins(
              fontSize: 12,
              fontWeight: isAbsentNote ? FontWeight.w500 : FontWeight.w400,
              color: isAbsentNote
                  ? _dangerColor
                  : (noteText.isEmpty ? _textMuted : _textDark),
            ),
          ),
        ),
        IconButton(
          key: Key('inline_edit_btn_${row.scheduleId}'),
          tooltip: 'Tambah/Ubah Keterangan',
          padding: const EdgeInsets.all(4),
          constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
          icon: const Icon(
            Icons.edit_outlined,
            size: 15,
            color: _textMuted,
          ),
          onPressed: () => _startInlineEdit(row),
        ),
      ],
    );
  }

  Widget _buildActionCell(TeacherAttendanceRow row) {
    final isRecorded = row.hasRecord;
    return OutlinedButton.icon(
      key: Key('action_btn_${row.scheduleId}'),
      onPressed: () => _openCorrectionModal(row),
      style: OutlinedButton.styleFrom(
        foregroundColor: const Color(0xFFB45309),
        backgroundColor: const Color(0xFFFFFBEB),
        side: const BorderSide(color: Color(0xFFFDE68A)),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        minimumSize: const Size(0, 32),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
        ),
      ),
      icon: Icon(
        isRecorded ? Icons.lock_open_rounded : Icons.edit_note_rounded,
        size: 14,
      ),
      label: Text(
        isRecorded ? 'Koreksi Status' : 'Catat Manual',
        style: GoogleFonts.poppins(
          fontSize: 11.5,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  Widget _buildPaginationBar(bool isCompact) {
    final res = _result;
    final total = res?.totalFilteredCount ?? 0;
    final rowsCount = res?.rows.length ?? 0;
    final totalPages = res?.totalPages ?? 1;
    final startNum = total == 0 ? 0 : ((_currentPage - 1) * _perPage) + 1;
    final endNum = total == 0 ? 0 : startNum + rowsCount - 1;

    final leftInfo = Wrap(
      spacing: 10,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text(
          _isLoading
              ? 'Memuat data...'
              : 'Menampilkan $startNum–$endNum dari $total data',
          style: GoogleFonts.poppins(fontSize: 12, color: _textMuted),
        ),
        Text(
          'Tampilkan:',
          style: GoogleFonts.poppins(fontSize: 12, color: _textMuted),
        ),
        Container(
          height: 32,
          padding: const EdgeInsets.symmetric(horizontal: 8),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: _borderColor),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<int>(
              value: _perPage,
              style: GoogleFonts.poppins(fontSize: 12, color: _textDark),
              items: const [
                DropdownMenuItem(value: 5, child: Text('5 per halaman')),
                DropdownMenuItem(value: 10, child: Text('10 per halaman')),
                DropdownMenuItem(value: 20, child: Text('20 per halaman')),
              ],
              onChanged: (val) {
                if (val == null) return;
                setState(() => _perPage = val);
                _loadData(page: 1);
              },
            ),
          ),
        ),
      ],
    );

    final pageButtons = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          onPressed:
              (!_isLoading && _currentPage > 1)
                  ? () => _loadData(page: _currentPage - 1)
                  : null,
          icon: const Icon(Icons.chevron_left_rounded, size: 18),
        ),
        for (int p = 1; p <= totalPages; p++)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2),
            child: InkWell(
              onTap: (_isLoading || p == _currentPage)
                  ? null
                  : () => _loadData(page: p),
              borderRadius: BorderRadius.circular(6),
              child: Container(
                width: 30,
                height: 30,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: p == _currentPage ? _primaryBlue : Colors.white,
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(
                    color: p == _currentPage ? _primaryBlue : _borderColor,
                  ),
                ),
                child: Text(
                  '$p',
                  style: GoogleFonts.poppins(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: p == _currentPage ? Colors.white : _textDark,
                  ),
                ),
              ),
            ),
          ),
        IconButton(
          onPressed:
              (!_isLoading && _currentPage < totalPages)
                  ? () => _loadData(page: _currentPage + 1)
                  : null,
          icon: const Icon(Icons.chevron_right_rounded, size: 18),
        ),
      ],
    );

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _borderColor),
      ),
      child: isCompact
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                leftInfo,
                const SizedBox(height: 8),
                Align(alignment: Alignment.centerRight, child: pageButtons),
              ],
            )
          : Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [leftInfo, pageButtons],
            ),
    );
  }
}

class _CorrectionModalOutcome {
  final bool needsReload;
  final String? toastMessage;

  const _CorrectionModalOutcome({
    this.needsReload = false,
    this.toastMessage,
  });
}

class _TeacherAttendanceCorrectionDialog extends StatefulWidget {
  final TeacherAttendanceRow row;
  final List<TeacherOption> teachers;
  final TeacherAttendanceApiService apiService;
  final TeacherAttendanceUserRole role;

  const _TeacherAttendanceCorrectionDialog({
    required this.row,
    required this.teachers,
    required this.apiService,
    required this.role,
  });

  @override
  State<_TeacherAttendanceCorrectionDialog> createState() =>
      _TeacherAttendanceCorrectionDialogState();
}

class _TeacherAttendanceCorrectionDialogState
    extends State<_TeacherAttendanceCorrectionDialog> {
  static const Color _borderColor = Color(0xFFE5E7EB);
  static const Color _textDark = Color(0xFF1E1B2E);
  static const Color _textMuted = Color(0xFF6B7280);
  static const Color _primaryBlue = Color(0xFF1D4ED8);
  static const Color _dangerColor = Color(0xFFDC2626);
  static const Color _warningOrange = Color(0xFFD97706);

  late TeacherAttendanceStatus _selectedStatus;
  String? _selectedConfirmedTeacherId;
  late final TextEditingController _reasonCtrl;

  bool _isStatusMenuOpen = false;
  bool _isSubmitting = false;
  bool _isNotFound = false;
  String? _teacherDropdownError;
  String? _reasonError;
  String? _redBannerError;
  String? _yellowBannerWarning;
  String? _formWarningBanner;

  @override
  void initState() {
    super.initState();
    _selectedStatus = widget.row.status == TeacherAttendanceStatus.belumTercatat
        ? TeacherAttendanceStatus.hadir
        : widget.row.status;
    _syncConfirmedTeacherForStatus(_selectedStatus);
    _reasonCtrl = TextEditingController(
      text: widget.row.correctionReason ?? '',
    );
  }

  @override
  void dispose() {
    _reasonCtrl.dispose();
    super.dispose();
  }

  void _syncConfirmedTeacherForStatus(TeacherAttendanceStatus status) {
    _teacherDropdownError = null;
    if (status == TeacherAttendanceStatus.hadir) {
      _selectedConfirmedTeacherId = widget.row.scheduledTeacher.id;
    } else if (status == TeacherAttendanceStatus.tidakHadir) {
      _selectedConfirmedTeacherId = null;
    } else if (status == TeacherAttendanceStatus.guruPengganti) {
      final existingId = widget.row.confirmedTeacher?.id;
      if (existingId != null && existingId != widget.row.scheduledTeacher.id) {
        _selectedConfirmedTeacherId = existingId;
      } else {
        _selectedConfirmedTeacherId = null;
      }
    }
  }

  List<TeacherOption> get _substituteCandidates => widget.teachers
      .where((t) => t.isActive && t.id != widget.row.scheduledTeacher.id)
      .toList();

  Future<void> _submit() async {
    setState(() {
      _teacherDropdownError = null;
      _reasonError = null;
      _redBannerError = null;
      _yellowBannerWarning = null;
      _formWarningBanner = null;
    });

    final missingSubstitute =
        _selectedStatus == TeacherAttendanceStatus.guruPengganti &&
            (_selectedConfirmedTeacherId == null ||
                _selectedConfirmedTeacherId == widget.row.scheduledTeacher.id);
    final missingReason = _reasonCtrl.text.trim().isEmpty;

    if (missingSubstitute || missingReason) {
      setState(() {
        if (missingSubstitute) {
          _teacherDropdownError =
              'Pilih guru pengganti yang berbeda dari guru terjadwal';
        }
        if (missingReason) {
          _reasonError = 'Alasan koreksi wajib diisi';
        }
        if (missingSubstitute && missingReason) {
          _formWarningBanner =
              'Terdapat beberapa data wajib yang belum dilengkapi. Pastikan memilih guru pengganti dan mengisi alasan koreksi.';
        }
      });
      return;
    }

    setState(() => _isSubmitting = true);

    try {
      if (widget.row.hasRecord) {
        await widget.apiService.correctAttendanceStatus(
          attendanceId: widget.row.attendanceId!,
          status: _selectedStatus,
          confirmedTeacherId: _selectedConfirmedTeacherId,
          correctionReason: _reasonCtrl.text,
          expectedUpdatedAt: widget.row.updatedAt,
          role: widget.role,
        );
      } else {
        await widget.apiService.recordManualAttendance(
          scheduleId: widget.row.scheduleId,
          status: _selectedStatus,
          confirmedTeacherId: _selectedConfirmedTeacherId,
          correctionReason: _reasonCtrl.text,
          role: widget.role,
        );
      }
      if (!mounted) return;
      Navigator.of(context).pop(
        _CorrectionModalOutcome(
          needsReload: true,
          toastMessage: widget.row.hasRecord
              ? 'Koreksi kehadiran guru tersimpan'
              : 'Pencatatan manual kehadiran guru tersimpan',
        ),
      );
    } on TeacherAttendanceException catch (e) {
      if (!mounted) return;
      setState(() {
        _isSubmitting = false;
        switch (e.code) {
          case TeacherAttendanceErrorCode.reasonRequired:
            _reasonError = e.message;
          case TeacherAttendanceErrorCode.invalidConfirmedTeacher:
            if (e.message.contains('Kombinasi status')) {
              _redBannerError = e.message;
            } else {
              _teacherDropdownError = e.message;
            }
          case TeacherAttendanceErrorCode.alreadyRecorded:
          case TeacherAttendanceErrorCode.staleData:
            _yellowBannerWarning = e.message;
          case TeacherAttendanceErrorCode.notFound:
            _isNotFound = true;
          default:
            _redBannerError = e.message;
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.row.hasRecord;
    final modalTitle = isEdit
        ? 'Koreksi Status Kehadiran Guru'
        : 'Catat Manual Kehadiran Guru';
    final modalSubtitle = isEdit
        ? 'Perbarui status presensi dan konfirmasi guru pengajar'
        : 'Catat kehadiran guru secara manual pada jadwal mengajar';

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      backgroundColor: Colors.white,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 540),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Modal Header
              Padding(
                padding: const EdgeInsets.fromLTRB(22, 18, 16, 16),
                child: Row(
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: const Color(0xFFEFF6FF),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Icon(
                        Icons.edit_note_rounded,
                        size: 20,
                        color: _primaryBlue,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            modalTitle,
                            style: GoogleFonts.poppins(
                              fontSize: 15.5,
                              fontWeight: FontWeight.w700,
                              color: _textDark,
                            ),
                          ),
                          Text(
                            modalSubtitle,
                            style: GoogleFonts.poppins(
                              fontSize: 11.5,
                              color: _textMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: _isSubmitting
                          ? null
                          : () => Navigator.of(context).pop(
                                _isNotFound
                                    ? const _CorrectionModalOutcome(
                                        needsReload: true,
                                      )
                                    : null,
                              ),
                      icon: const Icon(
                        Icons.close_rounded,
                        size: 20,
                        color: _textMuted,
                      ),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1, color: Color(0xFFF1F5F9)),
              if (_isNotFound) ...[
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 24,
                    vertical: 40,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          color: const Color(0xFFFEF2F2),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(
                          Icons.warning_amber_rounded,
                          size: 26,
                          color: Color(0xFFEF4444),
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'Data tidak ditemukan',
                        style: GoogleFonts.poppins(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: _textDark,
                        ),
                      ),
                      const SizedBox(height: 6),
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 360),
                        child: Text(
                          'Baris kehadiran guru yang Anda pilih sudah tidak tersedia atau telah dihapus dari sistem.',
                          textAlign: TextAlign.center,
                          style: GoogleFonts.poppins(
                            fontSize: 12,
                            color: _textMuted,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1, color: Color(0xFFF1F5F9)),
                Padding(
                  padding: const EdgeInsets.fromLTRB(22, 14, 22, 16),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      OutlinedButton(
                        onPressed: () => Navigator.of(context).pop(
                          const _CorrectionModalOutcome(needsReload: true),
                        ),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: _textDark,
                          side: const BorderSide(color: _borderColor),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 18,
                            vertical: 10,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                        child: Text(
                          'Tutup',
                          style: GoogleFonts.poppins(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ] else ...[
                Padding(
                  padding: const EdgeInsets.fromLTRB(22, 16, 22, 18),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (_formWarningBanner != null) ...[
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFFFBEB),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: const Color(0xFFFDE68A)),
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Icon(
                                Icons.warning_amber_rounded,
                                size: 18,
                                color: _warningOrange,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Periksa Kembali Formulir Anda',
                                      style: GoogleFonts.poppins(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w700,
                                        color: const Color(0xFF92400E),
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      _formWarningBanner!,
                                      style: GoogleFonts.poppins(
                                        fontSize: 11.5,
                                        color: const Color(0xFFB45309),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                      ],
                      if (_yellowBannerWarning != null) ...[
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFFFBEB),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: const Color(0xFFFCD34D)),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.warning_amber_rounded,
                                size: 18,
                                color: Color(0xFFB45309),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Perhatian',
                                      style: GoogleFonts.poppins(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                        color: const Color(0xFF92400E),
                                      ),
                                    ),
                                    Text(
                                      _yellowBannerWarning!,
                                      style: GoogleFonts.poppins(
                                        fontSize: 11.5,
                                        color: const Color(0xFFB45309),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              ElevatedButton.icon(
                                onPressed: () => Navigator.of(context).pop(
                                  const _CorrectionModalOutcome(needsReload: true),
                                ),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: _warningOrange,
                                  foregroundColor: Colors.white,
                                  elevation: 0,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 8,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                ),
                                icon: const Icon(Icons.refresh_rounded, size: 14),
                                label: Text(
                                  'Muat Ulang Halaman',
                                  style: GoogleFonts.poppins(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                      ],
                      if (_redBannerError != null) ...[
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFEF2F2),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: const Color(0xFFFCA5A5)),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.error_outline_rounded,
                                size: 18,
                                color: _dangerColor,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  _redBannerError!,
                                  style: GoogleFonts.poppins(
                                    fontSize: 12,
                                    color: const Color(0xFF991B1B),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                      ],
                      _buildScheduleInfoCard(),
                      const SizedBox(height: 16),
                      _buildStatusSelector(),
                      const SizedBox(height: 14),
                      _buildConfirmedTeacherField(),
                      const SizedBox(height: 14),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          RichText(
                            text: TextSpan(
                              text: 'Alasan Koreksi ',
                              style: GoogleFonts.poppins(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: _textDark,
                              ),
                              children: const [
                                TextSpan(
                                  text: '*',
                                  style: TextStyle(color: _dangerColor),
                                ),
                              ],
                            ),
                          ),
                          Text(
                            _reasonCtrl.text.isEmpty
                                ? 'Maksimal 150 karakter'
                                : '${_reasonCtrl.text.length} / 150 karakter',
                            style: GoogleFonts.poppins(
                              fontSize: 11,
                              color: _textMuted,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      TextField(
                        key: const Key('modal_reason_input'),
                        controller: _reasonCtrl,
                        maxLines: 3,
                        maxLength: 150,
                        enabled: !_isSubmitting,
                        buildCounter: (
                          _, {
                          required currentLength,
                          maxLength,
                          required isFocused,
                        }) =>
                            null,
                        onChanged: (_) => setState(() {
                          if (_reasonCtrl.text.trim().isNotEmpty) {
                            _reasonError = null;
                          }
                        }),
                        style: GoogleFonts.poppins(
                          fontSize: 12.5,
                          color: _textDark,
                        ),
                        decoration: InputDecoration(
                          hintText: 'Tuliskan alasan koreksi kehadiran...',
                          hintStyle: GoogleFonts.poppins(
                            fontSize: 12,
                            color: _textMuted,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(8),
                            borderSide: BorderSide(
                              color: _reasonError != null
                                  ? _dangerColor
                                  : _borderColor,
                            ),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(8),
                            borderSide: BorderSide(
                              color: _reasonError != null
                                  ? _dangerColor
                                  : _borderColor,
                            ),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(8),
                            borderSide: BorderSide(
                              color: _reasonError != null
                                  ? _dangerColor
                                  : _primaryBlue,
                              width: 1.4,
                            ),
                          ),
                        ),
                      ),
                      if (_reasonError != null) ...[
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            const Icon(
                              Icons.error_rounded,
                              size: 14,
                              color: _dangerColor,
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                _reasonError!,
                                style: GoogleFonts.poppins(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w500,
                                  color: _dangerColor,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                      const SizedBox(height: 20),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          OutlinedButton(
                            onPressed: _isSubmitting
                                ? null
                                : () => Navigator.of(context).pop(),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: _textDark,
                              side: const BorderSide(color: _borderColor),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 11,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                            ),
                            child: Text(
                              'Batal',
                              style: GoogleFonts.poppins(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          ElevatedButton.icon(
                            key: const Key('modal_submit_button'),
                            onPressed: _isSubmitting ? null : _submit,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: _warningOrange,
                              foregroundColor: Colors.white,
                              elevation: 0,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 18,
                                vertical: 11,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                            ),
                            icon: const Icon(Icons.check_rounded, size: 16),
                            label: Text(
                              isEdit ? 'Simpan Koreksi' : 'Simpan Pencatatan',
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
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildScheduleInfoCard() {
    late final Color pillBg;
    late final Color pillFg;
    switch (widget.row.status) {
      case TeacherAttendanceStatus.hadir:
        pillBg = const Color(0xFFECFDF5);
        pillFg = const Color(0xFF059669);
      case TeacherAttendanceStatus.guruPengganti:
        pillBg = const Color(0xFFFFF7ED);
        pillFg = const Color(0xFFD97706);
      case TeacherAttendanceStatus.tidakHadir:
        pillBg = const Color(0xFFFEF2F2);
        pillFg = const Color(0xFFDC2626);
      case TeacherAttendanceStatus.belumTercatat:
        pillBg = const Color(0xFFF3F4F6);
        pillFg = const Color(0xFF4B5563);
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: _borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'INFORMASI JADWAL TERJADWAL',
                style: GoogleFonts.poppins(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                  color: _textMuted,
                  letterSpacing: 0.4,
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: _borderColor),
                ),
                child: Text(
                  'Read-only',
                  style: GoogleFonts.poppins(
                    fontSize: 10,
                    fontWeight: FontWeight.w500,
                    color: _textMuted,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              CircleAvatar(
                radius: 18,
                backgroundColor: const Color(0xFFD1FAE5),
                child: Text(
                  widget.row.scheduledTeacher.initials,
                  style: GoogleFonts.poppins(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: const Color(0xFF047857),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'GURU TERJADWAL',
                      style: GoogleFonts.poppins(
                        fontSize: 9.5,
                        fontWeight: FontWeight.w600,
                        color: _textMuted,
                        letterSpacing: 0.3,
                      ),
                    ),
                    Text(
                      widget.row.scheduledTeacher.name,
                      style: GoogleFonts.poppins(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: _textDark,
                      ),
                    ),
                    Text(
                      'Mata Pelajaran: ${widget.row.subjectName}',
                      style: GoogleFonts.poppins(
                        fontSize: 11.5,
                        color: _textMuted,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: pillBg,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 6,
                      height: 6,
                      decoration: BoxDecoration(
                        color: pillFg,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 5),
                    Text(
                      widget.row.status.label,
                      style: GoogleFonts.poppins(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: pillFg,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          const Divider(height: 1, color: _borderColor),
          const SizedBox(height: 10),
          Row(
            children: [
              const Icon(
                Icons.calendar_today_outlined,
                size: 13,
                color: _textMuted,
              ),
              const SizedBox(width: 5),
              Text(
                formatIndoDateCompact(widget.row.date),
                style: GoogleFonts.poppins(fontSize: 11.5, color: _textDark),
              ),
              const SizedBox(width: 12),
              const Icon(
                Icons.access_time_rounded,
                size: 13,
                color: _textMuted,
              ),
              const SizedBox(width: 5),
              Expanded(
                child: Text(
                  '${widget.row.timeRange} (${widget.row.periodLabel})',
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.poppins(fontSize: 11.5, color: _textDark),
                ),
              ),
              Text(
                'Kelas: ',
                style: GoogleFonts.poppins(fontSize: 11.5, color: _textMuted),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: const Color(0xFFEFF6FF),
                  borderRadius: BorderRadius.circular(5),
                ),
                child: Text(
                  widget.row.className,
                  style: GoogleFonts.poppins(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: _primaryBlue,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Color _statusDotColor(TeacherAttendanceStatus status) {
    switch (status) {
      case TeacherAttendanceStatus.hadir:
        return const Color(0xFF10B981);
      case TeacherAttendanceStatus.guruPengganti:
        return const Color(0xFFD97706);
      case TeacherAttendanceStatus.tidakHadir:
        return const Color(0xFFDC2626);
      case TeacherAttendanceStatus.belumTercatat:
        return _textMuted;
    }
  }

  Widget _buildStatusSelector() {
    final isSubstitute = _selectedStatus == TeacherAttendanceStatus.guruPengganti;
    final triggerBorderColor =
        isSubstitute || _isStatusMenuOpen ? _warningOrange : _borderColor;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        RichText(
          text: TextSpan(
            text: 'Status Baru ',
            style: GoogleFonts.poppins(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: _textDark,
            ),
            children: const [
              TextSpan(
                text: '*',
                style: TextStyle(color: _dangerColor),
              ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        InkWell(
          key: const Key('modal_status_dropdown'),
          onTap: _isSubmitting
              ? null
              : () => setState(() => _isStatusMenuOpen = !_isStatusMenuOpen),
          borderRadius: BorderRadius.circular(8),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: triggerBorderColor,
                width: isSubstitute || _isStatusMenuOpen ? 1.4 : 1,
              ),
            ),
            child: Row(
              children: [
                Container(
                  width: 7,
                  height: 7,
                  decoration: BoxDecoration(
                    color: _statusDotColor(_selectedStatus),
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  _selectedStatus.label,
                  style: GoogleFonts.poppins(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: _textDark,
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFEF3C7),
                    borderRadius: BorderRadius.circular(5),
                  ),
                  child: Text(
                    'Dipilih',
                    style: GoogleFonts.poppins(
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                      color: const Color(0xFFB45309),
                    ),
                  ),
                ),
                const Spacer(),
                Icon(
                  _isStatusMenuOpen
                      ? Icons.keyboard_arrow_up_rounded
                      : Icons.keyboard_arrow_down_rounded,
                  size: 18,
                  color: _textMuted,
                ),
              ],
            ),
          ),
        ),
        if (_isStatusMenuOpen) ...[
          const SizedBox(height: 6),
          Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: _borderColor),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.05),
                  blurRadius: 8,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: Column(
              children: [
                _buildStatusOptionTile(
                  status: TeacherAttendanceStatus.hadir,
                  trailingTag: 'Tersedia',
                  tagBg: const Color(0xFFECFDF5),
                  tagFg: const Color(0xFF059669),
                ),
                const Divider(height: 1, color: Color(0xFFF1F5F9)),
                _buildStatusOptionTile(
                  status: TeacherAttendanceStatus.guruPengganti,
                ),
                const Divider(height: 1, color: Color(0xFFF1F5F9)),
                _buildStatusOptionTile(
                  status: TeacherAttendanceStatus.tidakHadir,
                  trailingTag: 'Absen',
                  tagBg: const Color(0xFFFEF2F2),
                  tagFg: const Color(0xFFDC2626),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 5),
        Text(
          'Pilih status kehadiran terkoreksi',
          style: GoogleFonts.poppins(fontSize: 11, color: _textMuted),
        ),
      ],
    );
  }

  Widget _buildStatusOptionTile({
    required TeacherAttendanceStatus status,
    String? trailingTag,
    Color? tagBg,
    Color? tagFg,
  }) {
    final isSelected = _selectedStatus == status;
    return InkWell(
      onTap: () {
        setState(() {
          _selectedStatus = status;
          _isStatusMenuOpen = false;
          _syncConfirmedTeacherForStatus(status);
        });
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        color: isSelected ? const Color(0xFFFFFBEB) : Colors.transparent,
        child: Row(
          children: [
            Container(
              width: 7,
              height: 7,
              decoration: BoxDecoration(
                color: _statusDotColor(status),
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                status.label,
                style: GoogleFonts.poppins(
                  fontSize: 12.5,
                  fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                  color: isSelected &&
                          status == TeacherAttendanceStatus.guruPengganti
                      ? const Color(0xFF92400E)
                      : _textDark,
                ),
              ),
            ),
            if (isSelected)
              const Icon(
                Icons.check_rounded,
                size: 16,
                color: _warningOrange,
              )
            else if (trailingTag != null)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: tagBg,
                  borderRadius: BorderRadius.circular(5),
                ),
                child: Text(
                  trailingTag,
                  style: GoogleFonts.poppins(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                    color: tagFg,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildConfirmedTeacherField() {
    if (_selectedStatus == TeacherAttendanceStatus.tidakHadir) {
      return Container(
        key: const Key('modal_absent_info_note'),
        width: double.infinity,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: const Color(0xFFEFF6FF),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: const Color(0xFFBFDBFE)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(
              Icons.info_outline_rounded,
              size: 16,
              color: _primaryBlue,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Mengubah status menjadi Tidak Hadir tidak menghapus data absensi siswa Epic 5 yang sudah tercatat.',
                style: GoogleFonts.poppins(
                  fontSize: 11.5,
                  color: const Color(0xFF1E40AF),
                ),
              ),
            ),
          ],
        ),
      );
    }

    if (_selectedStatus == TeacherAttendanceStatus.hadir) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: const Color(0xFFF8FAFC),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: _borderColor),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            RichText(
              text: TextSpan(
                text: 'Guru Terkonfirmasi ',
                style: GoogleFonts.poppins(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: _textDark,
                ),
                children: const [
                  TextSpan(
                    text: '*',
                    style: TextStyle(color: _dangerColor),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 6),
            Container(
              key: const Key('modal_locked_teacher_field'),
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: const Color(0xFFF3F4F6),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: _borderColor),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.lock_outline_rounded,
                    size: 16,
                    color: _textMuted,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      widget.row.scheduledTeacher.name,
                      style: GoogleFonts.poppins(
                        fontSize: 12.5,
                        color: _textMuted,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 5),
            Text(
              'Terkunci otomatis sesuai guru terjadwal',
              style: GoogleFonts.poppins(
                fontSize: 11.5,
                color: _textMuted,
              ),
            ),
          ],
        ),
      );
    }

    // Status == Guru Pengganti
    final candidates = _substituteCandidates;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFFFFBEB),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFFDE68A)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          RichText(
            text: TextSpan(
              text: 'Guru Terkonfirmasi ',
              style: GoogleFonts.poppins(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: _textDark,
              ),
              children: const [
                TextSpan(
                  text: '*',
                  style: TextStyle(color: _dangerColor),
                ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color:
                    _teacherDropdownError != null ? _dangerColor : _borderColor,
                width: _teacherDropdownError != null ? 1.4 : 1,
              ),
            ),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<String?>(
                key: const Key('modal_substitute_teacher_dropdown'),
                value: _selectedConfirmedTeacherId,
                hint: Row(
                  children: [
                    const Icon(
                      Icons.person_outline_rounded,
                      size: 16,
                      color: _textMuted,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      '-- Pilih Guru Pengganti --',
                      style: GoogleFonts.poppins(
                        fontSize: 12.5,
                        color: _textMuted,
                      ),
                    ),
                  ],
                ),
                isExpanded: true,
                items: candidates
                    .map(
                      (t) => DropdownMenuItem<String?>(
                        value: t.id,
                        child: Row(
                          children: [
                            const Icon(
                              Icons.person_outline_rounded,
                              size: 16,
                              color: _textMuted,
                            ),
                            const SizedBox(width: 8),
                            Flexible(
                              child: Text(
                                t.name,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.poppins(
                                  fontSize: 12.5,
                                  color: _textDark,
                                ),
                              ),
                            ),
                            Text(
                              ' (Tersedia)',
                              style: GoogleFonts.poppins(
                                fontSize: 12,
                                color: _textMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                    )
                    .toList(),
                onChanged: _isSubmitting
                    ? null
                    : (val) => setState(() {
                          _selectedConfirmedTeacherId = val;
                          _teacherDropdownError = null;
                        }),
              ),
            ),
          ),
          if (_teacherDropdownError != null) ...[
            const SizedBox(height: 6),
            Row(
              children: [
                const Icon(
                  Icons.error_rounded,
                  size: 14,
                  color: _dangerColor,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    _teacherDropdownError!,
                    style: GoogleFonts.poppins(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w500,
                      color: _dangerColor,
                    ),
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 6),
          Row(
            children: [
              const Icon(
                Icons.info_rounded,
                size: 14,
                color: _warningOrange,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'Hanya muncul/aktif jika status dipilih Hadir atau Guru Pengganti.',
                  style: GoogleFonts.poppins(
                    fontSize: 11,
                    color: const Color(0xFF92400E),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _TeacherAttendanceDateRangeDialog extends StatefulWidget {
  final DateTime initialStart;
  final DateTime initialEnd;

  const _TeacherAttendanceDateRangeDialog({
    required this.initialStart,
    required this.initialEnd,
  });

  @override
  State<_TeacherAttendanceDateRangeDialog> createState() =>
      _TeacherAttendanceDateRangeDialogState();
}

class _TeacherAttendanceDateRangeDialogState
    extends State<_TeacherAttendanceDateRangeDialog> {
  late final TextEditingController _startCtrl;
  late final TextEditingController _endCtrl;
  String? _formatError;

  @override
  void initState() {
    super.initState();
    _startCtrl = TextEditingController(text: formatDmySlash(widget.initialStart));
    _endCtrl = TextEditingController(text: formatDmySlash(widget.initialEnd));
  }

  @override
  void dispose() {
    _startCtrl.dispose();
    _endCtrl.dispose();
    super.dispose();
  }

  DateTime? _parseDmy(String raw) {
    final parts = raw.trim().split('/');
    if (parts.length != 3) return null;
    final d = int.tryParse(parts[0]);
    final m = int.tryParse(parts[1]);
    final y = int.tryParse(parts[2]);
    if (d == null || m == null || y == null) return null;
    if (y < 2000 || y > 2100 || m < 1 || m > 12 || d < 1) return null;
    final parsed = DateTime(y, m, d);
    if (parsed.year != y || parsed.month != m || parsed.day != d) return null;
    return parsed;
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      backgroundColor: Colors.white,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 400),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Pilih Rentang Tanggal',
                style: GoogleFonts.poppins(
                  fontSize: 15.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                key: const Key('dialog_start_date_input'),
                controller: _startCtrl,
                decoration: const InputDecoration(
                  labelText: 'Tanggal Mulai (dd/MM/yyyy)',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                key: const Key('dialog_end_date_input'),
                controller: _endCtrl,
                decoration: const InputDecoration(
                  labelText: 'Tanggal Akhir (dd/MM/yyyy)',
                  border: OutlineInputBorder(),
                ),
              ),
              if (_formatError != null) ...[
                const SizedBox(height: 8),
                Text(
                  _formatError!,
                  style: GoogleFonts.poppins(
                    fontSize: 12,
                    color: const Color(0xFFDC2626),
                  ),
                ),
              ],
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  OutlinedButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('Batal'),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton(
                    key: const Key('dialog_apply_date_range_button'),
                    onPressed: () {
                      final s = _parseDmy(_startCtrl.text);
                      final e = _parseDmy(_endCtrl.text);
                      if (s == null || e == null) {
                        setState(
                          () => _formatError = 'Gunakan format dd/MM/yyyy',
                        );
                        return;
                      }
                      Navigator.of(context).pop((start: s, end: e));
                    },
                    child: const Text('Terapkan'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
