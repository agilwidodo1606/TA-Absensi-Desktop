import 'dart:async';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../services/teacher_attendance_service.dart';
import '../widgets/app_sidebar.dart';
import '../widgets/master_data_navigator.dart';
import '../widgets/master_data_top_bar.dart';

/// Entrypoint standalone untuk pratinjau langsung Halaman Rekap & Export Kehadiran Guru:
/// `flutter run -d chrome -t lib/pages/teacher_attendance_recap_page.dart`
void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const _StandaloneTeacherAttendanceRecapApp());
}

class _StandaloneTeacherAttendanceRecapApp extends StatelessWidget {
  const _StandaloneTeacherAttendanceRecapApp();

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'E-Absensi - Rekap Kehadiran Guru',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        textTheme: GoogleFonts.poppinsTextTheme(),
        scaffoldBackgroundColor: const Color(0xFFF5F6FA),
      ),
      home: TeacherAttendanceRecapPage(
        apiService: DummyTeacherAttendanceApiService.shared,
      ),
    );
  }
}

enum _RecapPreset { mingguan, bulanan, custom }

enum _SelfConfirmFilter { semua, hanyaMandiri, bukanMandiri }

/// Halaman 5 Epic 6: Rekap & Export Kehadiran Guru (Admin / Waka Kurikulum, F6.5).
///
/// Mengikuti PRD Section 5 & mockup:
/// - Role guard: hanya Admin & Waka Kurikulum; role lain melihat 403 Tidak Punya Akses.
/// - Filter tanggal (validasi "Rentang tanggal tidak valid"), Guru, Kelas, Status,
///   Konfirmasi Mandiri, dan pencarian cepat.
/// - 4 KPI cards + Pratinjau tabel dengan kolom audit wajib: Konfirmasi Mandiri
///   ("Ya"/"Tidak" + badge kuning/oranye & ikon segitiga peringatan 16x16),
///   Metode Konfirmasi (`qr_scan`/`kode_cadangan`/`manual_correction`), Keterangan,
///   dan Alasan Koreksi.
/// - Tombol "Export Excel (.xlsx)" mengikuti filter aktif: 0 baris -> dialog
///   "Tidak ada data pada rentang ini untuk diekspor"; rentang besar (`export_jobs`)
///   -> toast non-blocking + notifikasi Epic 12 (`EXPORT_COMPLETED` / `EXPORT_FAILED`).
/// - Pratinjau "Cetak Laporan PDF" sesuai desain resmi sekolah.
class TeacherAttendanceRecapPage extends StatefulWidget {
  final TeacherAttendanceApiService apiService;
  final TeacherAttendanceUserRole currentRole;
  final String currentUserName;
  final DateTime? initialStartDate;
  final DateTime? initialEndDate;
  final String? initialTeacherId;
  final String? initialClass;
  final TeacherAttendanceStatus? initialStatus;
  final bool initialOnlySelfConfirmed;
  final ValueChanged<String>? onSidebarNavigate;

  const TeacherAttendanceRecapPage({
    super.key,
    required this.apiService,
    this.currentRole = TeacherAttendanceUserRole.admin,
    this.currentUserName = 'Dedi Admin',
    this.initialStartDate,
    this.initialEndDate,
    this.initialTeacherId,
    this.initialClass,
    this.initialStatus,
    this.initialOnlySelfConfirmed = false,
    this.onSidebarNavigate,
  });

  @override
  State<TeacherAttendanceRecapPage> createState() =>
      _TeacherAttendanceRecapPageState();
}

class _TeacherAttendanceRecapPageState
    extends State<TeacherAttendanceRecapPage> {
  static const Color _bgColor = Color(0xFFF5F6FA);
  static const Color _borderColor = Color(0xFFE5E7EB);
  static const Color _textDark = Color(0xFF1E1B2E);
  static const Color _textMuted = Color(0xFF6B7280);
  static const Color _navyPrimary = Color(0xFF0F2942);
  static const Color _dangerColor = Color(0xFFDC2626);
  static const Color _successGreen = Color(0xFF059669);

  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  final TextEditingController _searchCtrl = TextEditingController();

  late DateTime _startDate;
  late DateTime _endDate;
  _RecapPreset _preset = _RecapPreset.mingguan;
  String? _selectedTeacherId;
  String? _selectedClass;
  TeacherAttendanceStatus? _selectedStatus;
  late _SelfConfirmFilter _selfConfirmFilter;

  int _currentPage = 1;
  bool _isLoading = true;
  bool _isExporting = false;
  bool _isPdfPreviewMode = false;
  String? _errorMessage;
  String? _dateRangeError;
  TeacherAttendanceQueryResult? _result;
  TeacherAttendanceExportSummary? _summary;

  // PDF settings
  String _paperSize = 'A4';
  String _orientation = 'Landscape';
  bool _includeLetterhead = true;
  bool _includeStats = true;
  bool _includeNotesColumn = true;
  bool _includeSignatureBlock = true;

  // Toast & Epic 12 async notification
  String? _toastMessage;
  bool _toastIsError = false;
  Timer? _toastTimer;
  TeacherAttendanceExportJobEvent? _epic12Notification;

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
    final today = _todayReference;
    _startDate =
        widget.initialStartDate ?? today.subtract(const Duration(days: 6));
    _endDate = widget.initialEndDate ?? today;
    _selectedTeacherId = widget.initialTeacherId;
    _selectedClass = widget.initialClass;
    _selectedStatus = widget.initialStatus;
    _selfConfirmFilter = widget.initialOnlySelfConfirmed
        ? _SelfConfirmFilter.hanyaMandiri
        : _SelfConfirmFilter.semua;

    if (widget.currentRole.canAccess) {
      _loadRecap(page: 1);
    } else {
      _isLoading = false;
    }
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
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

  void _showToast(String message, {bool isError = false}) {
    _toastTimer?.cancel();
    setState(() {
      _toastMessage = message;
      _toastIsError = isError;
    });
    _toastTimer = Timer(const Duration(seconds: 4), () {
      if (mounted) setState(() => _toastMessage = null);
    });
  }

  Future<void> _loadRecap({int? page}) async {
    final err = DummyTeacherAttendanceApiService.validateDateRange(
      _startDate,
      _endDate,
    );
    if (err != null) {
      setState(() {
        _dateRangeError = err;
        _isLoading = false;
      });
      return;
    }

    final targetPage = page ?? _currentPage;
    setState(() {
      _dateRangeError = null;
      _errorMessage = null;
      _isLoading = true;
      _currentPage = targetPage;
    });

    try {
      final onlySelf = _selfConfirmFilter == _SelfConfirmFilter.hanyaMandiri;
      final res = await widget.apiService.getTeacherAttendance(
        startDate: _startDate,
        endDate: _endDate,
        teacherIdFilter: _selectedTeacherId,
        classFilter: _selectedClass,
        statusFilter: _selectedStatus,
        onlySelfConfirmed: onlySelf,
        search: _searchCtrl.text,
        page: targetPage,
        perPage: 10,
        role: widget.currentRole,
      );

      // Filter client-side when "Bukan Konfirmasi Mandiri" is chosen
      final adjustedRows = _selfConfirmFilter == _SelfConfirmFilter.bukanMandiri
          ? res.rows.where((r) => !r.isSelfConfirmed).toList()
          : res.rows;

      final allFilteredRes = await widget.apiService.getTeacherAttendance(
        startDate: _startDate,
        endDate: _endDate,
        teacherIdFilter: _selectedTeacherId,
        classFilter: _selectedClass,
        statusFilter: _selectedStatus,
        onlySelfConfirmed: onlySelf,
        search: _searchCtrl.text,
        page: 1,
        perPage: 500,
        role: widget.currentRole,
      );
      final allAdjusted =
          _selfConfirmFilter == _SelfConfirmFilter.bukanMandiri
              ? allFilteredRes.rows.where((r) => !r.isSelfConfirmed).toList()
              : allFilteredRes.rows;

      if (!mounted) return;
      setState(() {
        _result = TeacherAttendanceQueryResult(
          rows: adjustedRows,
          totalFilteredCount: allAdjusted.length,
          totalScheduleCount: res.totalScheduleCount,
          page: res.page,
          perPage: res.perPage,
          availableTeachers: res.availableTeachers,
          availableClasses: res.availableClasses,
        );
        _summary = DummyTeacherAttendanceApiService.buildSummary(allAdjusted);
        _isLoading = false;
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
        _errorMessage = 'Gagal memuat rekap kehadiran guru.';
      });
    }
  }

  void _applyPreset(_RecapPreset preset) {
    final today = _todayReference;
    setState(() {
      _preset = preset;
      if (preset == _RecapPreset.mingguan) {
        _startDate = today.subtract(const Duration(days: 6));
        _endDate = today;
      } else if (preset == _RecapPreset.bulanan) {
        _startDate = DateTime(today.year, today.month, 1);
        _endDate = DateTime(today.year, today.month + 1, 0);
      }
    });
    if (preset != _RecapPreset.custom) {
      _loadRecap(page: 1);
    } else {
      _openCustomDateRangeDialog();
    }
  }

  Future<void> _openCustomDateRangeDialog() async {
    final picked = await showDialog<({DateTime start, DateTime end})>(
      context: context,
      builder: (_) => _RecapDateRangeDialog(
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
      _preset = _RecapPreset.custom;
      _startDate = picked.start;
      _endDate = picked.end;
      _dateRangeError = err;
    });
    if (err == null) {
      _loadRecap(page: 1);
    }
  }

  void _resetFilters() {
    final today = _todayReference;
    _searchCtrl.clear();
    setState(() {
      _preset = _RecapPreset.mingguan;
      _startDate = today.subtract(const Duration(days: 6));
      _endDate = today;
      _selectedTeacherId = null;
      _selectedClass = null;
      _selectedStatus = null;
      _selfConfirmFilter = _SelfConfirmFilter.semua;
      _dateRangeError = null;
    });
    _loadRecap(page: 1);
  }

  Future<void> _handleExportExcel() async {
    if (_isExporting) return;
    final rangeErr = DummyTeacherAttendanceApiService.validateDateRange(
      _startDate,
      _endDate,
    );
    if (rangeErr != null) {
      setState(() => _dateRangeError = rangeErr);
      return;
    }

    setState(() {
      _isExporting = true;
      _epic12Notification = null;
    });

    try {
      final exportRes = await widget.apiService.exportTeacherAttendanceExcel(
        startDate: _startDate,
        endDate: _endDate,
        teacherIdFilter: _selectedTeacherId,
        classFilter: _selectedClass,
        statusFilter: _selectedStatus,
        onlySelfConfirmed:
            _selfConfirmFilter == _SelfConfirmFilter.hanyaMandiri,
        search: _searchCtrl.text,
        role: widget.currentRole,
      );
      if (!mounted) return;
      setState(() => _isExporting = false);

      if (exportRes.isAsyncJob) {
        _showToast(
          exportRes.asyncToastMessage ??
              'Sedang memproses export, Anda akan menerima notifikasi begitu selesai',
        );
        exportRes.jobCompletionFuture?.then((event) {
          if (!mounted) return;
          setState(() => _epic12Notification = event);
        });
      } else {
        _showToast(
          'Export Excel berhasil: ${exportRes.fileName} (${exportRes.rows.length} baris)',
        );
      }
    } on TeacherAttendanceException catch (e) {
      if (!mounted) return;
      setState(() => _isExporting = false);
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
      } else if (e.code == TeacherAttendanceErrorCode.forbidden) {
        _showToast(e.message, isError: true);
      } else {
        _showToast(e.message, isError: true);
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
                                breadcrumbs: const [
                                  'Kehadiran Guru',
                                  'Rekap & Export',
                                ],
                                clickableBreadcrumbs: {
                                  'Kehadiran Guru': () =>
                                      Navigator.maybePop(context),
                                },
                                roleBadgeLabel: widget.currentRole.badgeLabel,
                                userName: widget.currentUserName,
                                userSubtitle:
                                    widget.currentRole.displaySubtitle,
                              ),
                              Expanded(
                                child: SingleChildScrollView(
                                  padding: EdgeInsets.symmetric(
                                    horizontal: isWide ? 28 : 16,
                                    vertical: 22,
                                  ),
                                  child: _isPdfPreviewMode
                                      ? _buildPdfPreviewView(isCompact)
                                      : _buildRecapBody(isCompact),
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
                  top: 74,
                  right: 24,
                  child: _buildToastCard(_toastMessage!, isError: _toastIsError),
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildRecapBody(bool isCompact) {
    final summary = _summary ??
        const TeacherAttendanceExportSummary(
          totalSessions: 0,
          hadirCount: 0,
          substituteCount: 0,
          absentCount: 0,
          unrecordedCount: 0,
          selfConfirmedCount: 0,
        );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 12,
          runSpacing: 12,
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Rekap Kehadiran Guru',
                      style: GoogleFonts.poppins(
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                        color: _textDark,
                      ),
                    ),
                    const SizedBox(width: 10),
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
                        'F6.5',
                        style: GoogleFonts.poppins(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: _textMuted,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  'Semester Ganjil TA 2026/2027 • Laporan & Ekspor Kehadiran Mengajar',
                  style: GoogleFonts.poppins(fontSize: 12, color: _textMuted),
                ),
              ],
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: _borderColor),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.verified_user_outlined,
                    size: 15,
                    color: _textDark,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    'Akses Penuh: Semua Guru',
                    style: GoogleFonts.poppins(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: _textDark,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        if (_epic12Notification != null) ...[
          const SizedBox(height: 14),
          _buildEpic12NotificationBanner(_epic12Notification!),
        ],
        const SizedBox(height: 16),
        _buildFilterCard(isCompact),
        const SizedBox(height: 16),
        _buildKpiCards(summary, isCompact),
        const SizedBox(height: 16),
        _buildPreviewTableCard(isCompact),
      ],
    );
  }

  Widget _buildEpic12NotificationBanner(TeacherAttendanceExportJobEvent event) {
    final isFailed = event.isFailed;
    return Container(
      key: Key('epic12_banner_${event.notificationCode}'),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: isFailed ? const Color(0xFFFEF2F2) : const Color(0xFFECFDF5),
        borderRadius: BorderRadius.circular(10),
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
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  event.notificationCode,
                  style: GoogleFonts.poppins(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: isFailed ? _dangerColor : const Color(0xFF065F46),
                  ),
                ),
                Text(
                  event.message,
                  style: GoogleFonts.poppins(
                    fontSize: 12,
                    color: isFailed
                        ? const Color(0xFF991B1B)
                        : const Color(0xFF065F46),
                  ),
                ),
              ],
            ),
          ),
          if (event.isCompleted && event.downloadFileName != null)
            TextButton.icon(
              onPressed: () =>
                  _showToast('Mengunduh ${event.downloadFileName}...'),
              icon: const Icon(Icons.download_rounded, size: 15),
              label: const Text('Unduh Berkas'),
            ),
        ],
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

    Widget presetChip(String label, _RecapPreset value) {
      final active = _preset == value;
      return InkWell(
        onTap: () => _applyPreset(value),
        borderRadius: BorderRadius.circular(6),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
          decoration: BoxDecoration(
            color: active ? _navyPrimary : const Color(0xFFF8FAFC),
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: active ? _navyPrimary : _borderColor),
          ),
          child: Text(
            label,
            style: GoogleFonts.poppins(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: active ? Colors.white : _textDark,
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 12,
            runSpacing: 10,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.filter_list_rounded,
                    size: 16,
                    color: _textDark,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'Filter Data Kehadiran',
                    style: GoogleFonts.poppins(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: _textDark,
                    ),
                  ),
                ],
              ),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  presetChip('Mingguan', _RecapPreset.mingguan),
                  presetChip('Bulanan', _RecapPreset.bulanan),
                  presetChip('Rentang Kustom', _RecapPreset.custom),
                ],
              ),
            ],
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              _buildDateChipField(
                label: 'Tanggal Mulai',
                value: formatDmySlash(_startDate),
                onTap: _openCustomDateRangeDialog,
              ),
              _buildDateChipField(
                label: 'Tanggal Akhir',
                value: formatDmySlash(_endDate),
                onTap: _openCustomDateRangeDialog,
              ),
              _buildDropdownBox<String?>(
                label: 'Guru',
                width: 175,
                value: _selectedTeacherId,
                items: [
                  const DropdownMenuItem<String?>(
                    value: null,
                    child: Text('Semua Guru'),
                  ),
                  ...teachers.map(
                    (t) => DropdownMenuItem<String?>(
                      value: t.id,
                      child: Text(t.name, overflow: TextOverflow.ellipsis),
                    ),
                  ),
                ],
                onChanged: (v) => setState(() => _selectedTeacherId = v),
              ),
              _buildDropdownBox<String?>(
                label: 'Kelas',
                width: 145,
                value: _selectedClass,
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
                onChanged: (v) => setState(() => _selectedClass = v),
              ),
              _buildDropdownBox<TeacherAttendanceStatus?>(
                label: 'Status Kehadiran',
                width: 160,
                value: _selectedStatus,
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
                onChanged: (v) => setState(() => _selectedStatus = v),
              ),
              _buildDropdownBox<_SelfConfirmFilter>(
                label: 'Konfirmasi Mandiri',
                width: 175,
                dropdownKey: const Key('recap_self_confirm_dropdown'),
                value: _selfConfirmFilter,
                items: const [
                  DropdownMenuItem(
                    value: _SelfConfirmFilter.semua,
                    child: Text('Semua'),
                  ),
                  DropdownMenuItem(
                    value: _SelfConfirmFilter.hanyaMandiri,
                    child: Text('Hanya Konfirmasi Mandiri'),
                  ),
                  DropdownMenuItem(
                    value: _SelfConfirmFilter.bukanMandiri,
                    child: Text('Bukan Konfirmasi Mandiri'),
                  ),
                ],
                onChanged: (v) {
                  if (v != null) setState(() => _selfConfirmFilter = v);
                },
              ),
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
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              OutlinedButton(
                onPressed: _resetFilters,
                style: OutlinedButton.styleFrom(
                  foregroundColor: _textDark,
                  side: const BorderSide(color: _borderColor),
                ),
                child: const Text('Reset Filter'),
              ),
              const SizedBox(width: 8),
              ElevatedButton(
                key: const Key('recap_apply_filter_btn'),
                onPressed: () => _loadRecap(page: 1),
                style: ElevatedButton.styleFrom(
                  backgroundColor: _navyPrimary,
                  foregroundColor: Colors.white,
                  elevation: 0,
                ),
                child: const Text('Terapkan Filter'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildDateChipField({
    required String label,
    required String value,
    required VoidCallback onTap,
  }) {
    return SizedBox(
      width: 145,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: GoogleFonts.poppins(
              fontSize: 11.5,
              fontWeight: FontWeight.w500,
              color: _textDark,
            ),
          ),
          const SizedBox(height: 5),
          InkWell(
            key: Key('recap_date_${label.replaceAll(' ', '_').toLowerCase()}'),
            onTap: onTap,
            borderRadius: BorderRadius.circular(8),
            child: Container(
              height: 38,
              padding: const EdgeInsets.symmetric(horizontal: 10),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: _dateRangeError != null ? _dangerColor : _borderColor,
                ),
              ),
              alignment: Alignment.centerLeft,
              child: Text(
                value,
                style: GoogleFonts.poppins(fontSize: 12.5, color: _textDark),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDropdownBox<T>({
    required String label,
    required double width,
    Key? dropdownKey,
    required T value,
    required List<DropdownMenuItem<T>> items,
    required ValueChanged<T?> onChanged,
  }) {
    return SizedBox(
      width: width,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: GoogleFonts.poppins(
              fontSize: 11.5,
              fontWeight: FontWeight.w500,
              color: _textDark,
            ),
          ),
          const SizedBox(height: 5),
          Container(
            height: 38,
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
                style: GoogleFonts.poppins(fontSize: 12, color: _textDark),
                items: items,
                onChanged: onChanged,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildKpiCards(TeacherAttendanceExportSummary summary, bool isCompact) {
    final cards = [
      _buildKpiTile(
        title: 'Total Jadwal Mengajar',
        value: '${summary.totalSessions}',
        subtitle: 'Sesi terjadwal',
        icon: Icons.calendar_month_outlined,
        accent: _navyPrimary,
        iconBg: const Color(0xFFF1F5F9),
      ),
      _buildKpiTile(
        title: 'Hadir Tepat Waktu',
        value: '${summary.hadirCount}',
        subtitle: '${summary.hadirPct.toStringAsFixed(1)}% dari total',
        icon: Icons.check_circle_outline_rounded,
        accent: _successGreen,
        iconBg: const Color(0xFFECFDF5),
      ),
      _buildKpiTile(
        title: 'Guru Pengganti',
        value: '${summary.substituteCount}',
        subtitle: '${summary.substitutePct.toStringAsFixed(1)}% dari total',
        icon: Icons.access_time_rounded,
        accent: const Color(0xFFD97706),
        iconBg: const Color(0xFFFFF7ED),
      ),
      _buildKpiTile(
        title: 'Tidak Hadir',
        value: '${summary.absentCount}',
        subtitle: '${summary.absentPct.toStringAsFixed(1)}% dari total',
        icon: Icons.cancel_outlined,
        accent: _dangerColor,
        iconBg: const Color(0xFFFEF2F2),
      ),
    ];

    if (isCompact) {
      return Wrap(
        spacing: 12,
        runSpacing: 12,
        children: cards.map((c) => SizedBox(width: 240, child: c)).toList(),
      );
    }
    return Row(
      children: [
        for (int i = 0; i < cards.length; i++) ...[
          if (i > 0) const SizedBox(width: 12),
          Expanded(child: cards[i]),
        ],
      ],
    );
  }

  Widget _buildKpiTile({
    required String title,
    required String value,
    required String subtitle,
    required IconData icon,
    required Color accent,
    required Color iconBg,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: GoogleFonts.poppins(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: accent == _navyPrimary ? _textMuted : accent,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: iconBg,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(icon, size: 16, color: accent),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                value,
                style: GoogleFonts.poppins(
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  color: accent == _navyPrimary ? _textDark : accent,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Text(
                    subtitle,
                    textAlign: TextAlign.right,
                    style: GoogleFonts.poppins(fontSize: 11, color: _textMuted),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildPreviewTableCard(bool isCompact) {
    final rows = _result?.rows ?? const <TeacherAttendanceRow>[];
    final total = _result?.totalFilteredCount ?? 0;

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
            padding: const EdgeInsets.all(16),
            child: Wrap(
              spacing: 12,
              runSpacing: 10,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                SizedBox(
                  width: isCompact ? double.infinity : 270,
                  height: 36,
                  child: TextField(
                    controller: _searchCtrl,
                    onChanged: (_) => _loadRecap(page: 1),
                    style: GoogleFonts.poppins(fontSize: 12),
                    decoration: InputDecoration(
                      hintText: 'Cari guru, mapel, kelas, atau keterangan...',
                      hintStyle: GoogleFonts.poppins(
                        fontSize: 11.5,
                        color: _textMuted,
                      ),
                      prefixIcon: const Icon(Icons.search_rounded, size: 16),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: const BorderSide(color: _borderColor),
                      ),
                    ),
                  ),
                ),
                Text(
                  'Menampilkan ${rows.length} dari $total catatan kehadiran',
                  style: GoogleFonts.poppins(fontSize: 12, color: _textMuted),
                ),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    OutlinedButton.icon(
                      key: const Key('recap_open_pdf_preview_button'),
                      onPressed: () => setState(() => _isPdfPreviewMode = true),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: _textDark,
                        side: const BorderSide(color: _borderColor),
                      ),
                      icon: const Icon(Icons.print_outlined, size: 16),
                      label: const Text('Cetak PDF'),
                    ),
                    ElevatedButton.icon(
                      key: const Key('recap_export_excel_button'),
                      onPressed: _isExporting ? null : _handleExportExcel,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _navyPrimary,
                        foregroundColor: Colors.white,
                        elevation: 0,
                      ),
                      icon: const Icon(Icons.download_rounded, size: 16),
                      label: const Text('Export Excel (.xlsx)'),
                    ),
                  ],
                ),
              ],
            ),
          ),
          if (_isLoading)
            const Padding(
              padding: EdgeInsets.all(32),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_errorMessage != null)
            Padding(
              padding: const EdgeInsets.all(32),
              child: Center(child: Text(_errorMessage!)),
            )
          else if (rows.isEmpty)
            const Padding(
              padding: EdgeInsets.all(40),
              child: Center(
                child: Text('Belum ada data kehadiran guru pada filter ini.'),
              ),
            )
          else
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: SizedBox(
                width: 1452,
                child: Column(
                  children: [
                    Container(
                      color: const Color(0xFFF8F9FC),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 11,
                      ),
                      child: Row(
                        children: [
                          _hdr('Tanggal', 95),
                          _hdr('Jam', 105),
                          _hdr('Kelas', 85),
                          _hdr('Mata Pelajaran', 135),
                          _hdr('Guru Terjadwal', 155),
                          _hdr('Guru Terkonfirmasi', 155),
                          _hdr('Status', 130),
                          _hdr('Konfirmasi Mandiri', 155),
                          _hdr('Metode Konfirmasi', 130),
                          _hdr('Keterangan', 135),
                          _hdr('Alasan Koreksi', 140),
                        ],
                      ),
                    ),
                    const Divider(height: 1, color: _borderColor),
                    ...rows.map(_buildAuditRow),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _hdr(String label, double width) {
    return SizedBox(
      width: width,
      child: Text(
        label,
        style: GoogleFonts.poppins(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: _textMuted,
        ),
      ),
    );
  }

  Widget _buildAuditRow(TeacherAttendanceRow row) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: Color(0xFFF1F5F9))),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 95,
            child: Text(
              formatIndoDateCompact(row.date),
              style: GoogleFonts.poppins(fontSize: 12),
            ),
          ),
          SizedBox(
            width: 105,
            child: Text(
              row.timeRange,
              style: GoogleFonts.poppins(fontSize: 12),
            ),
          ),
          SizedBox(
            width: 85,
            child: Text(
              row.className,
              style: GoogleFonts.poppins(
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          SizedBox(
            width: 135,
            child: Text(
              row.subjectName,
              style: GoogleFonts.poppins(fontSize: 12),
            ),
          ),
          SizedBox(
            width: 155,
            child: Text(
              row.scheduledTeacher.name,
              style: GoogleFonts.poppins(fontSize: 12),
            ),
          ),
          SizedBox(
            width: 155,
            child: Text(
              row.hideConfirmedTeacher ? '-' : row.confirmedTeacher!.name,
              style: GoogleFonts.poppins(fontSize: 12),
            ),
          ),
          SizedBox(
            width: 130,
            child: Text(
              row.status.label,
              style: GoogleFonts.poppins(
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          SizedBox(
            width: 155,
            child: row.isSelfConfirmed
                ? Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFEF3C7),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: const Color(0xFFFCD34D)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.warning_amber_rounded,
                          size: 16,
                          color: Color(0xFFD97706),
                        ),
                        const SizedBox(width: 4),
                        Flexible(
                          child: Text(
                            'Ya • Mandiri',
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.poppins(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: const Color(0xFFB45309),
                            ),
                          ),
                        ),
                      ],
                    ),
                  )
                : Text(
                    'Tidak',
                    style: GoogleFonts.poppins(fontSize: 12, color: _textMuted),
                  ),
          ),
          SizedBox(
            width: 130,
            child: Text(
              row.confirmationMethod ?? '-',
              style: GoogleFonts.poppins(fontSize: 12, color: _textDark),
            ),
          ),
          SizedBox(
            width: 135,
            child: Text(
              row.notes?.trim().isNotEmpty == true ? row.notes! : '-',
              style: GoogleFonts.poppins(fontSize: 12, color: _textMuted),
            ),
          ),
          SizedBox(
            width: 140,
            child: Text(
              row.correctionReason?.trim().isNotEmpty == true
                  ? row.correctionReason!
                  : '-',
              style: GoogleFonts.poppins(fontSize: 12, color: _textMuted),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPdfCheckboxOption(
    String label,
    bool value,
    ValueChanged<bool> onChanged,
  ) {
    return InkWell(
      onTap: () => onChanged(!value),
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          children: [
            SizedBox(
              width: 22,
              height: 22,
              child: Checkbox(
                value: value,
                onChanged: (v) => onChanged(v ?? false),
                activeColor: _navyPrimary,
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                label,
                style: GoogleFonts.poppins(fontSize: 12, color: _textDark),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Pratinjau Cetak Laporan PDF (F6.5).
  Widget _buildPdfPreviewView(bool isCompact) {
    final rows = _result?.rows ?? const <TeacherAttendanceRow>[];
    final summary = _summary ??
        const TeacherAttendanceExportSummary(
          totalSessions: 0,
          hadirCount: 0,
          substituteCount: 0,
          absentCount: 0,
          unrecordedCount: 0,
          selfConfirmedCount: 0,
        );

    final configPanel = Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Pengaturan Dokumen PDF',
            style: GoogleFonts.poppins(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: _textDark,
            ),
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            initialValue: _paperSize,
            isExpanded: true,
            decoration: const InputDecoration(
              labelText: 'Ukuran Kertas',
              border: OutlineInputBorder(),
              isDense: true,
              contentPadding: EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 10,
              ),
            ),
            items: const [
              DropdownMenuItem(value: 'A4', child: Text('A4')),
              DropdownMenuItem(value: 'Letter', child: Text('Letter')),
            ],
            onChanged: (v) {
              if (v != null) setState(() => _paperSize = v);
            },
          ),
          const SizedBox(height: 10),
          DropdownButtonFormField<String>(
            initialValue: _orientation,
            isExpanded: true,
            decoration: const InputDecoration(
              labelText: 'Orientasi',
              border: OutlineInputBorder(),
              isDense: true,
              contentPadding: EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 10,
              ),
            ),
            items: const [
              DropdownMenuItem(
                value: 'Landscape',
                child: Text('Landscape'),
              ),
              DropdownMenuItem(value: 'Portrait', child: Text('Portrait')),
            ],
            onChanged: (v) {
              if (v != null) setState(() => _orientation = v);
            },
          ),
          const SizedBox(height: 12),
          _buildPdfCheckboxOption(
            'Sertakan Kop Surat Resmi Sekolah',
            _includeLetterhead,
            (v) => setState(() => _includeLetterhead = v),
          ),
          _buildPdfCheckboxOption(
            'Sertakan Ringkasan Statistik Kehadiran',
            _includeStats,
            (v) => setState(() => _includeStats = v),
          ),
          _buildPdfCheckboxOption(
            'Sertakan Kolom Keterangan & Koreksi',
            _includeNotesColumn,
            (v) => setState(() => _includeNotesColumn = v),
          ),
          _buildPdfCheckboxOption(
            'Sertakan Blok Tanda Tangan Resmi',
            _includeSignatureBlock,
            (v) => setState(() => _includeSignatureBlock = v),
          ),
          const SizedBox(height: 12),
          ElevatedButton.icon(
            onPressed: () =>
                _showToast('Menyiapkan dokumen PDF ($_paperSize $_orientation)...'),
            style: ElevatedButton.styleFrom(
              backgroundColor: _navyPrimary,
              foregroundColor: Colors.white,
            ),
            icon: const Icon(Icons.print_rounded, size: 16),
            label: const Text('Unduh / Cetak Laporan PDF'),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            key: const Key('pdf_back_to_recap_btn'),
            onPressed: () => setState(() => _isPdfPreviewMode = false),
            icon: const Icon(Icons.arrow_back_rounded, size: 16),
            label: const Text('Kembali ke Rekap Kehadiran'),
          ),
        ],
      ),
    );

    final previewPaper = Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_includeLetterhead) ...[
            Text(
              'SMA NEGERI 1 NUSANTARA',
              textAlign: TextAlign.center,
              style: GoogleFonts.poppins(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: _textDark,
              ),
            ),
            const Divider(height: 20, thickness: 1.5, color: _navyPrimary),
          ],
          Text(
            'LAPORAN REKAPITULASI KEHADIRAN GURU',
            textAlign: TextAlign.center,
            style: GoogleFonts.poppins(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: _textDark,
            ),
          ),
          const SizedBox(height: 12),
          if (_includeStats)
            Wrap(
              spacing: 12,
              runSpacing: 8,
              children: [
                Text('Total Jadwal: ${summary.totalSessions}'),
                Text('Hadir: ${summary.hadirCount}'),
                Text('Guru Pengganti: ${summary.substituteCount}'),
                Text('Tidak Hadir: ${summary.absentCount}'),
              ],
            ),
          const SizedBox(height: 12),
          ...rows.take(6).map(
                (r) => Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Text(
                    '${formatIndoDateCompact(r.date)} | ${r.timeRange} | ${r.className} | ${r.scheduledTeacher.name} (${r.status.label})',
                    style: GoogleFonts.poppins(fontSize: 11.5),
                  ),
                ),
              ),
          if (_includeSignatureBlock) ...[
            const SizedBox(height: 24),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Mengetahui,\nKepala Sekolah',
                  style: GoogleFonts.poppins(fontSize: 11),
                ),
                Text(
                  'Wakil Kepala Kurikulum',
                  style: GoogleFonts.poppins(fontSize: 11),
                ),
              ],
            ),
          ],
        ],
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Cetak Laporan PDF (F6.5)',
          style: GoogleFonts.poppins(
            fontSize: 22,
            fontWeight: FontWeight.w700,
            color: _textDark,
          ),
        ),
        const SizedBox(height: 16),
        if (isCompact) ...[
          configPanel,
          const SizedBox(height: 16),
          previewPaper,
        ] else
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(width: 310, child: configPanel),
              const SizedBox(width: 18),
              Expanded(child: previewPaper),
            ],
          ),
      ],
    );
  }

  Widget _buildNoAccessOverlay() {
    return Positioned.fill(
      child: Container(
        color: const Color(0xFF0F172A).withValues(alpha: 0.45),
        alignment: Alignment.center,
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: Material(
            elevation: 16,
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            child: Padding(
              padding: const EdgeInsets.all(28),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.lock_open_rounded,
                    size: 36,
                    color: Color(0xFFEF4444),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Tidak Punya Akses',
                    style: GoogleFonts.poppins(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: _textDark,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Halaman Rekap Kehadiran Guru hanya dapat diakses oleh Admin dan Waka Kurikulum.',
                    textAlign: TextAlign.center,
                    style: GoogleFonts.poppins(fontSize: 12, color: _textMuted),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildToastCard(String message, {bool isError = false}) {
    return Material(
      elevation: 6,
      borderRadius: BorderRadius.circular(12),
      color: isError ? const Color(0xFFFEF2F2) : const Color(0xFFECFDF5),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color:
                isError ? const Color(0xFFFCA5A5) : const Color(0xFFA7F3D0),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              isError ? Icons.error_outline_rounded : Icons.check_circle_rounded,
              size: 18,
              color: isError ? _dangerColor : _successGreen,
            ),
            const SizedBox(width: 8),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 360),
              child: Text(
                message,
                style: GoogleFonts.poppins(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: isError
                      ? const Color(0xFF991B1B)
                      : const Color(0xFF065F46),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RecapDateRangeDialog extends StatefulWidget {
  final DateTime initialStart;
  final DateTime initialEnd;

  const _RecapDateRangeDialog({
    required this.initialStart,
    required this.initialEnd,
  });

  @override
  State<_RecapDateRangeDialog> createState() => _RecapDateRangeDialogState();
}

class _RecapDateRangeDialogState extends State<_RecapDateRangeDialog> {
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
                'Pilih Rentang Tanggal Rekap',
                style: GoogleFonts.poppins(
                  fontSize: 15.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                key: const Key('recap_dialog_start_date'),
                controller: _startCtrl,
                decoration: const InputDecoration(
                  labelText: 'Tanggal Mulai (dd/MM/yyyy)',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                key: const Key('recap_dialog_end_date'),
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
                    key: const Key('recap_dialog_apply_date'),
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
