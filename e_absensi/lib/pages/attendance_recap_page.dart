import 'dart:async';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../services/attendance_recap_service.dart';
import '../widgets/app_sidebar.dart';
import '../widgets/master_data_navigator.dart';
import '../widgets/master_data_top_bar.dart';
import 'access_denied_page.dart';

/// Standalone entrypoint untuk pratinjau langsung Halaman Rekap & Export Absensi:
/// `flutter run -d chrome -t lib/pages/attendance_recap_page.dart`
void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const _StandaloneAttendanceRecapApp());
}

class _StandaloneAttendanceRecapApp extends StatelessWidget {
  const _StandaloneAttendanceRecapApp();

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'E-Absensi - Rekap & Export Absensi',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        textTheme: GoogleFonts.poppinsTextTheme(),
        scaffoldBackgroundColor: const Color(0xFFF5F6FA),
      ),
      home: AttendanceRecapPage(
        apiService: DummyAttendanceRecapApiService.shared,
      ),
    );
  }
}

enum _RecapTableMode { perSiswa, perKelas }

/// Halaman 5 (Epic 5): Rekap & Export Absensi.
///
/// Mengikuti desain 5 kartu ringkasan + tabel rekap + modal export & modal
/// sukses beserta seluruh aturan PRD:
/// - Role guard: Siswa & Siswa Inti diarahkan ke Halaman Tidak Punya Akses (403)
/// - Filter kelas hanya muncul untuk role lintas kelas (Admin/Waka Kurikulum/Waka Kesiswaan)
/// - 2 preset cepat menonjol ("Minggu Ini" & "Bulan Ini") + "Custom Range" + filter tanggal
/// - Validasi "Rentang tanggal tidak valid" di bawah filter jika akhir < mulai
/// - State 0 baris: "Tidak ada data untuk diekspor pada rentang ini" + tombol non-aktif
/// - Export rentang besar (>= 180 hari): job asinkron non-blocking dengan badge progres pojok
class AttendanceRecapPage extends StatefulWidget {
  final AttendanceRecapApiService apiService;
  final AttendanceRecapUserRole currentRole;
  final String currentUserName;
  final ValueChanged<String>? onSidebarNavigate;

  const AttendanceRecapPage({
    super.key,
    required this.apiService,
    this.currentRole = AttendanceRecapUserRole.admin,
    this.currentUserName = 'Admin E-Absensi',
    this.onSidebarNavigate,
  });

  @override
  State<AttendanceRecapPage> createState() => _AttendanceRecapPageState();
}

class _AttendanceRecapPageState extends State<AttendanceRecapPage> {
  static const Color _bgColor = Color(0xFFF5F6FA);
  static const Color _borderColor = Color(0xFFE5E7EB);
  static const Color _textDark = Color(0xFF1E1B2E);
  static const Color _textMuted = Color(0xFF6B7280);
  static const Color _primaryIndigo = Color(0xFF4F46E5);
  static const Color _dangerColor = Color(0xFFDC2626);
  static const Color _successColor = Color(0xFF10B981);

  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();

  late DateTime _startDate;
  late DateTime _endDate;
  RecapRangePreset _activePreset = RecapRangePreset.bulanIni;
  String _selectedClass = 'Semua Kelas';
  _RecapTableMode _tableMode = _RecapTableMode.perSiswa;

  bool _isLoading = true;
  String? _errorMessage;
  String? _dateRangeError;
  AttendanceRecapData? _recapData;

  // Status job asinkron non-blocking untuk rentang data besar (PRD)
  bool _isAsyncJobRunning = false;
  bool _isAsyncJobReady = false;
  String? _asyncBannerText;
  String? _asyncFileName;
  Timer? _asyncJobTimer;

  DateTime get _monthStartRef {
    if (widget.apiService is DummyAttendanceRecapApiService) {
      return DummyAttendanceRecapApiService.defaultMonthStart;
    }
    final now = DateTime.now();
    return DateTime(now.year, now.month, 1);
  }

  DateTime get _monthEndRef {
    if (widget.apiService is DummyAttendanceRecapApiService) {
      return DummyAttendanceRecapApiService.defaultMonthEnd;
    }
    final now = DateTime.now();
    return DateTime(now.year, now.month + 1, 0);
  }

  DateTime get _weekStartRef {
    if (widget.apiService is DummyAttendanceRecapApiService) {
      return DummyAttendanceRecapApiService.defaultWeekStart;
    }
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    return today.subtract(Duration(days: today.weekday - 1));
  }

  DateTime get _weekEndRef {
    if (widget.apiService is DummyAttendanceRecapApiService) {
      return DummyAttendanceRecapApiService.defaultWeekEnd;
    }
    return _weekStartRef.add(const Duration(days: 6));
  }

  @override
  void initState() {
    super.initState();
    _startDate = _monthStartRef;
    _endDate = _monthEndRef;
    _selectedClass = (widget.apiService is DummyAttendanceRecapApiService &&
            !widget.currentRole.isCrossClassRole)
        ? 'X-1'
        : 'Semua Kelas';
    if (widget.currentRole.canAccess) {
      _loadRecap();
    }
  }

  @override
  void dispose() {
    _asyncJobTimer?.cancel();
    super.dispose();
  }

  Future<void> _loadRecap() async {
    final rangeErr = DummyAttendanceRecapApiService.validateDateRange(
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
    });

    try {
      final result = await widget.apiService.getAttendanceRecap(
        startDate: _startDate,
        endDate: _endDate,
        classFilter: _selectedClass == 'Semua Kelas' ? null : _selectedClass,
        role: widget.currentRole,
      );
      if (!mounted) return;
      setState(() {
        _recapData = result;
        _isLoading = false;
      });
    } on AttendanceRecapException catch (e) {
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

  void _applyPreset(RecapRangePreset preset) {
    if (preset == RecapRangePreset.customRange) {
      _openCustomRangeDialog();
      return;
    }

    setState(() {
      _activePreset = preset;
      _dateRangeError = null;
      if (preset == RecapRangePreset.mingguIni) {
        _startDate = _weekStartRef;
        _endDate = _weekEndRef;
      } else {
        _startDate = _monthStartRef;
        _endDate = _monthEndRef;
      }
    });
    _loadRecap();
  }

  void _applyDateRange(DateTime start, DateTime end, {bool isCustom = true}) {
    final normalizedStart = DateTime(start.year, start.month, start.day);
    final normalizedEnd = DateTime(end.year, end.month, end.day);
    final err = DummyAttendanceRecapApiService.validateDateRange(
      normalizedStart,
      normalizedEnd,
    );

    setState(() {
      _startDate = normalizedStart;
      _endDate = normalizedEnd;
      if (isCustom) {
        _activePreset = RecapRangePreset.customRange;
      }
      _dateRangeError = err;
    });

    if (err == null) {
      _loadRecap();
    }
  }

  DateTime? _tryParseDmy(String raw) {
    final trimmed = raw.trim();
    final parts = trimmed.split('/');
    if (parts.length != 3) return null;
    final day = int.tryParse(parts[0]);
    final month = int.tryParse(parts[1]);
    final year = int.tryParse(parts[2]);
    if (day == null || month == null || year == null) return null;
    if (year < 2000 || year > 2100 || month < 1 || month > 12 || day < 1) {
      return null;
    }
    final parsed = DateTime(year, month, day);
    if (parsed.year != year || parsed.month != month || parsed.day != day) {
      return null;
    }
    return parsed;
  }

  Future<void> _openCustomRangeDialog() async {
    final confirmed = await showDialog<({DateTime start, DateTime end})>(
      context: context,
      builder: (_) => _CustomDateRangeDialog(
        initialStart: _startDate,
        initialEnd: _endDate,
        parseDmy: _tryParseDmy,
      ),
    );

    if (confirmed != null && mounted) {
      _applyDateRange(confirmed.start, confirmed.end);
    }
  }

  Future<void> _openExportModal() async {
    DateTime modalStart = _startDate;
    DateTime modalEnd = _endDate;
    ExportFileFormat selectedFormat = ExportFileFormat.excel;
    bool isSubmitting = false;
    String? modalError;

    final result = await showDialog<AttendanceExportResult>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          Future<void> changeModalPeriod() async {
            final picked = await showDateRangePicker(
              context: ctx,
              firstDate: DateTime(2020, 1, 1),
              lastDate: DateTime(2030, 12, 31),
              initialDateRange: DateTimeRange(
                start: modalStart,
                end: modalEnd.isBefore(modalStart) ? modalStart : modalEnd,
              ),
            );
            if (picked == null) return;
            setDialogState(() {
              modalStart = DateTime(
                picked.start.year,
                picked.start.month,
                picked.start.day,
              );
              modalEnd = DateTime(
                picked.end.year,
                picked.end.month,
                picked.end.day,
              );
              modalError = null;
            });
          }

          Future<void> handleExport() async {
            setDialogState(() {
              isSubmitting = true;
              modalError = null;
            });
            try {
              final res = await widget.apiService.exportAttendanceRecap(
                startDate: modalStart,
                endDate: modalEnd,
                classFilter:
                    _selectedClass == 'Semua Kelas' ? null : _selectedClass,
                format: selectedFormat,
                role: widget.currentRole,
              );
              if (!ctx.mounted) return;
              Navigator.of(ctx).pop(res);
            } on AttendanceRecapException catch (e) {
              if (!ctx.mounted) return;
              setDialogState(() {
                isSubmitting = false;
                modalError = e.message;
              });
            } catch (_) {
              if (!ctx.mounted) return;
              setDialogState(() {
                isSubmitting = false;
                modalError = 'Gagal mengekspor laporan absensi.';
              });
            }
          }

          return Dialog(
            backgroundColor: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 28,
                          height: 28,
                          decoration: BoxDecoration(
                            color: const Color(0xFFEEF2FF),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Icon(
                            Icons.download_rounded,
                            size: 17,
                            color: _primaryIndigo,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Export Laporan Absensi',
                                style: GoogleFonts.poppins(
                                  fontSize: 15.5,
                                  fontWeight: FontWeight.w700,
                                  color: _textDark,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'Pilih format file dan periode laporan',
                                style: GoogleFonts.poppins(
                                  fontSize: 12,
                                  color: _textMuted,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          onPressed:
                              isSubmitting ? null : () => Navigator.of(ctx).pop(),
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
                    const SizedBox(height: 18),
                    Text(
                      'Periode',
                      style: GoogleFonts.poppins(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: _textDark,
                      ),
                    ),
                    const SizedBox(height: 6),
                    InkWell(
                      onTap: isSubmitting ? null : changeModalPeriod,
                      borderRadius: BorderRadius.circular(8),
                      child: Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 11,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: _borderColor),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(
                                formatRecapDateRange(modalStart, modalEnd),
                                style: GoogleFonts.poppins(
                                  fontSize: 12.5,
                                  color: _textDark,
                                ),
                              ),
                            ),
                            const Icon(
                              Icons.calendar_today_outlined,
                              size: 16,
                              color: _textMuted,
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Format File',
                      style: GoogleFonts.poppins(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: _textDark,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 20,
                      runSpacing: 8,
                      children: [
                        _buildFormatOption(
                          label: 'PDF',
                          selected: selectedFormat == ExportFileFormat.pdf,
                          onTap: isSubmitting
                              ? null
                              : () => setDialogState(
                                    () => selectedFormat = ExportFileFormat.pdf,
                                  ),
                        ),
                        _buildFormatOption(
                          label: 'Excel',
                          selected: selectedFormat == ExportFileFormat.excel,
                          onTap: isSubmitting
                              ? null
                              : () => setDialogState(
                                    () => selectedFormat = ExportFileFormat.excel,
                                  ),
                        ),
                      ],
                    ),
                    if (modalError != null) ...[
                      const SizedBox(height: 12),
                      Text(
                        modalError!,
                        style: GoogleFonts.poppins(
                          fontSize: 12,
                          color: _dangerColor,
                        ),
                      ),
                    ],
                    const SizedBox(height: 22),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        OutlinedButton(
                          onPressed: isSubmitting
                              ? null
                              : () => Navigator.of(ctx).pop(),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: _textDark,
                            side: const BorderSide(color: _borderColor),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 10,
                            ),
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
                          onPressed: isSubmitting ? null : handleExport,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: _primaryIndigo,
                            foregroundColor: Colors.white,
                            elevation: 0,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 20,
                              vertical: 10,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                          child: isSubmitting
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : Text(
                                  'Export',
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
          );
        },
      ),
    );

    if (result == null || !mounted) return;

    if (result.isAsyncJob) {
      _startAsyncExportNotification(result);
    } else {
      await _showExportSuccessModal(result);
    }
  }

  Widget _buildFormatOption({
    required String label,
    required bool selected,
    required VoidCallback? onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 16,
              height: 16,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: selected ? _primaryIndigo : const Color(0xFFD1D5DB),
                  width: selected ? 5 : 1.5,
                ),
              ),
            ),
            const SizedBox(width: 7),
            Text(
              label,
              style: GoogleFonts.poppins(
                fontSize: 12.5,
                fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                color: _textDark,
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _startAsyncExportNotification(AttendanceExportResult result) {
    _asyncJobTimer?.cancel();
    setState(() {
      _isAsyncJobRunning = true;
      _isAsyncJobReady = false;
      _asyncBannerText = result.message;
      _asyncFileName = result.fileName;
    });

    final delay = widget.apiService is DummyAttendanceRecapApiService
        ? (widget.apiService as DummyAttendanceRecapApiService).asyncJobDelay
        : const Duration(milliseconds: 900);

    _asyncJobTimer = Timer(delay, () {
      if (!mounted) return;
      setState(() {
        _isAsyncJobRunning = false;
        _isAsyncJobReady = true;
        _asyncBannerText = 'File siap diunduh: ${result.fileName}';
      });
    });
  }

  Future<void> _showExportSuccessModal(AttendanceExportResult result) async {
    await showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 370),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Align(
                  alignment: Alignment.topRight,
                  child: IconButton(
                    onPressed: () => Navigator.of(ctx).pop(),
                    icon: const Icon(Icons.close_rounded, size: 18),
                    color: _textMuted,
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(
                      minWidth: 28,
                      minHeight: 28,
                    ),
                  ),
                ),
                Container(
                  width: 56,
                  height: 56,
                  decoration: const BoxDecoration(
                    color: _successColor,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.check_rounded,
                    size: 30,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'Export Berhasil!',
                  textAlign: TextAlign.center,
                  style: GoogleFonts.poppins(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: _textDark,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  result.message,
                  textAlign: TextAlign.center,
                  style: GoogleFonts.poppins(
                    fontSize: 12.5,
                    color: _textMuted,
                  ),
                ),
                const SizedBox(height: 20),
                SizedBox(
                  width: 96,
                  child: ElevatedButton(
                    onPressed: () => Navigator.of(ctx).pop(),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _primaryIndigo,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    child: Text(
                      'OK',
                      style: GoogleFonts.poppins(
                        fontSize: 13,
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

  void _handleSidebarMenu(String menu) {
    if (menu == AppSidebar.menuRekapAbsensi) return;
    if (widget.onSidebarNavigate != null) {
      widget.onSidebarNavigate!(menu);
      return;
    }
    MasterDataNavigator.navigate(
      context,
      menu,
      currentMenu: AppSidebar.menuRekapAbsensi,
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.currentRole.canAccess) {
      return AccessDeniedPage(
        customMessage:
            'Role "${widget.currentRole.badgeLabel}" tidak memiliki akses ke halaman Rekap Absensi Siswa.',
        onBackToDashboard: Navigator.canPop(context)
            ? () => Navigator.of(context).pop()
            : null,
      );
    }

    final hideSidebar = EmbeddedSidebarScope.isEmbedded(context);

    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth >= 960;
        final isCompact = constraints.maxWidth < 680;

        return Scaffold(
          key: _scaffoldKey,
          backgroundColor: _bgColor,
          drawer: (isWide || hideSidebar)
              ? null
              : AppSidebarDrawer(
                  selectedMenu: AppSidebar.menuRekapAbsensi,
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
                        selectedMenu: AppSidebar.menuRekapAbsensi,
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
                            'Rekap Absensi Siswa',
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
                                if (_isAsyncJobRunning || _isAsyncJobReady) ...[
                                  _buildAsyncTopToast(),
                                  const SizedBox(height: 14),
                                ],
                                _buildHeaderAndFilters(isCompact),
                                const SizedBox(height: 14),
                                _buildPresetChipsRow(),
                                if (_dateRangeError != null) ...[
                                  const SizedBox(height: 10),
                                  _buildDateRangeErrorBanner(_dateRangeError!),
                                ],
                                const SizedBox(height: 18),
                                _buildMainContent(isWide, isCompact),
                                const SizedBox(height: 36),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              if (_isAsyncJobRunning || _isAsyncJobReady)
                Positioned(
                  right: 24,
                  bottom: 24,
                  child: _buildCornerProgressBadge(),
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildAsyncTopToast() {
    final isReady = _isAsyncJobReady;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      decoration: BoxDecoration(
        color: isReady ? const Color(0xFFECFDF5) : const Color(0xFFEEF2FF),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: isReady ? const Color(0xFFA7F3D0) : const Color(0xFFC7D2FE),
        ),
      ),
      child: Row(
        children: [
          if (isReady)
            const Icon(
              Icons.check_circle_outline_rounded,
              size: 18,
              color: _successColor,
            )
          else
            const SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: _primaryIndigo,
              ),
            ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              _asyncBannerText ??
                  'Sedang memproses, kami akan memberi tahu saat file siap',
              style: GoogleFonts.poppins(
                fontSize: 12.5,
                fontWeight: FontWeight.w500,
                color: _textDark,
              ),
            ),
          ),
          IconButton(
            onPressed: () => setState(() {
              _isAsyncJobRunning = false;
              _isAsyncJobReady = false;
            }),
            icon: const Icon(Icons.close_rounded, size: 16),
            color: _textMuted,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 26, minHeight: 26),
          ),
        ],
      ),
    );
  }

  Widget _buildCornerProgressBadge() {
    final isReady = _isAsyncJobReady;
    return Material(
      elevation: 6,
      borderRadius: BorderRadius.circular(12),
      color: Colors.white,
      child: Container(
        constraints: const BoxConstraints(maxWidth: 320),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isReady ? const Color(0xFFA7F3D0) : const Color(0xFFC7D2FE),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 30,
              height: 30,
              decoration: BoxDecoration(
                color:
                    isReady ? const Color(0xFFECFDF5) : const Color(0xFFEEF2FF),
                shape: BoxShape.circle,
              ),
              child: isReady
                  ? const Icon(
                      Icons.download_done_rounded,
                      size: 16,
                      color: _successColor,
                    )
                  : const Padding(
                      padding: EdgeInsets.all(7),
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: _primaryIndigo,
                      ),
                    ),
            ),
            const SizedBox(width: 10),
            Flexible(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    isReady
                        ? 'File Siap Diunduh'
                        : 'Proses Export Berjalan',
                    style: GoogleFonts.poppins(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: _textDark,
                    ),
                  ),
                  Text(
                    isReady
                        ? (_asyncFileName ?? 'Laporan siap')
                        : 'Berjalan di latar belakang',
                    overflow: TextOverflow.ellipsis,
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
    );
  }

  Widget _buildHeaderAndFilters(bool isCompact) {
    final bool hasExportableData = !_isLoading &&
        _errorMessage == null &&
        _dateRangeError == null &&
        (_recapData?.hasData ?? false);

    final classes = _recapData?.availableClasses ?? const ['X-1', 'X-2', 'X-3'];
    final classItems = ['Semua Kelas', ...classes];
    final currentClassValue =
        classItems.contains(_selectedClass) ? _selectedClass : classItems.first;

    final controls = Wrap(
      spacing: 10,
      runSpacing: 10,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        InkWell(
          onTap: _openCustomRangeDialog,
          borderRadius: BorderRadius.circular(8),
          child: Container(
            height: 38,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: _dateRangeError != null ? _dangerColor : _borderColor,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.calendar_today_outlined,
                  size: 15,
                  color: _textMuted,
                ),
                const SizedBox(width: 8),
                Text(
                  formatRecapDateRange(_startDate, _endDate),
                  style: GoogleFonts.poppins(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w500,
                    color: _textDark,
                  ),
                ),
              ],
            ),
          ),
        ),
        if (widget.currentRole.isCrossClassRole)
          Container(
            height: 38,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: _borderColor),
            ),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<String>(
                value: currentClassValue,
                isDense: true,
                icon: const Icon(
                  Icons.keyboard_arrow_down_rounded,
                  size: 18,
                  color: _textMuted,
                ),
                style: GoogleFonts.poppins(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w500,
                  color: _textDark,
                ),
                items: classItems
                    .map(
                      (c) => DropdownMenuItem<String>(
                        value: c,
                        child: Text(c),
                      ),
                    )
                    .toList(),
                onChanged: (value) {
                  if (value == null) return;
                  setState(() => _selectedClass = value);
                  _loadRecap();
                },
              ),
            ),
          ),
        ElevatedButton(
          onPressed: hasExportableData ? _openExportModal : null,
          style: ElevatedButton.styleFrom(
            backgroundColor: _primaryIndigo,
            foregroundColor: Colors.white,
            disabledBackgroundColor: const Color(0xFFC7D2FE),
            disabledForegroundColor: Colors.white,
            elevation: 0,
            minimumSize: const Size(0, 38),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8),
            ),
          ),
          child: Text(
            'Export Excel',
            style: GoogleFonts.poppins(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );

    final titleWidget = Text(
      'Rekap Absensi Siswa',
      style: GoogleFonts.poppins(
        fontSize: 22,
        fontWeight: FontWeight.w700,
        color: _textDark,
        letterSpacing: -0.2,
      ),
    );

    if (isCompact) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          titleWidget,
          const SizedBox(height: 12),
          controls,
        ],
      );
    }

    return SizedBox(
      width: double.infinity,
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 16,
        runSpacing: 12,
        children: [
          titleWidget,
          controls,
        ],
      ),
    );
  }

  Widget _buildPresetChipsRow() {
    return Wrap(
      spacing: 10,
      runSpacing: 8,
      children: [
        _buildPresetChip(
          label: 'Minggu Ini',
          active: _activePreset == RecapRangePreset.mingguIni,
          onTap: () => _applyPreset(RecapRangePreset.mingguIni),
        ),
        _buildPresetChip(
          label: 'Bulan Ini',
          active: _activePreset == RecapRangePreset.bulanIni,
          onTap: () => _applyPreset(RecapRangePreset.bulanIni),
        ),
        _buildPresetChip(
          label: 'Custom Range',
          active: _activePreset == RecapRangePreset.customRange,
          onTap: () => _applyPreset(RecapRangePreset.customRange),
        ),
      ],
    );
  }

  Widget _buildPresetChip({
    required String label,
    required bool active,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(999),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          color: active ? _primaryIndigo : Colors.white,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: active ? _primaryIndigo : _borderColor,
          ),
        ),
        child: Text(
          label,
          style: GoogleFonts.poppins(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: active ? Colors.white : _textMuted,
          ),
        ),
      ),
    );
  }

  Widget _buildDateRangeErrorBanner(String message) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0xFFFEF2F2),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFFFECACA)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.error_outline_rounded,
            size: 16,
            color: _dangerColor,
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              message,
              style: GoogleFonts.poppins(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: _dangerColor,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMainContent(bool isWide, bool isCompact) {
    if (_isLoading) {
      return Container(
        width: double.infinity,
        height: 320,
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
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 64),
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
                  color: const Color(0xFFFEF2F2),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.wifi_off_rounded,
                  size: 24,
                  color: _dangerColor,
                ),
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
              const SizedBox(height: 16),
              ElevatedButton.icon(
                onPressed: _loadRecap,
                icon: const Icon(Icons.refresh_rounded, size: 16),
                label: Text(
                  'Coba Lagi',
                  style: GoogleFonts.poppins(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: _primaryIndigo,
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

    final data = _recapData;
    if (data == null || !data.hasData) {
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
                  color: const Color(0xFFF3F4F6),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.insert_chart_outlined_rounded,
                  size: 24,
                  color: _textMuted,
                ),
              ),
              const SizedBox(height: 14),
              Text(
                'Tidak ada data untuk diekspor pada rentang ini',
                textAlign: TextAlign.center,
                style: GoogleFonts.poppins(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w600,
                  color: _textDark,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Silakan ubah preset periode, rentang tanggal, atau filter kelas lainnya.',
                textAlign: TextAlign.center,
                style: GoogleFonts.poppins(fontSize: 12, color: _textMuted),
              ),
            ],
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildSummaryCardsRow(data.summary, isWide),
        const SizedBox(height: 18),
        _buildRecapTableCard(data, isCompact),
      ],
    );
  }

  Widget _buildSummaryCardsRow(RecapSummaryCounts summary, bool isWide) {
    final cards = [
      _buildStatCard(
        label: 'Hadir',
        count: summary.hadir,
        pctLabel: '↑ ${formatRecapPercentage(summary.hadirPct)}',
        icon: Icons.check_rounded,
        iconBg: const Color(0xFFDCFCE7),
        iconColor: const Color(0xFF16A34A),
        pctColor: const Color(0xFF16A34A),
      ),
      _buildStatCard(
        label: 'Izin',
        count: summary.izin,
        pctLabel: '- ${formatRecapPercentage(summary.izinPct)}',
        icon: Icons.schedule_rounded,
        iconBg: const Color(0xFFFEF3C7),
        iconColor: const Color(0xFFD97706),
        pctColor: const Color(0xFFD97706),
      ),
      _buildStatCard(
        label: 'Sakit',
        count: summary.sakit,
        pctLabel: '+ ${formatRecapPercentage(summary.sakitPct)}',
        icon: Icons.add_rounded,
        iconBg: const Color(0xFFFEE2E2),
        iconColor: const Color(0xFFDC2626),
        pctColor: const Color(0xFFDC2626),
      ),
      _buildStatCard(
        label: 'Alpha',
        count: summary.alpha,
        pctLabel: '- ${formatRecapPercentage(summary.alphaPct)}',
        icon: Icons.priority_high_rounded,
        iconBg: const Color(0xFFDBEAFE),
        iconColor: const Color(0xFF2563EB),
        pctColor: _textMuted,
      ),
      _buildStatCard(
        label: 'Dispensasi',
        count: summary.dispensasi,
        pctLabel: '- ${formatRecapPercentage(summary.dispensasiPct)}',
        icon: Icons.badge_outlined,
        iconBg: const Color(0xFFEDE9FE),
        iconColor: const Color(0xFF7C3AED),
        pctColor: const Color(0xFF7C3AED),
      ),
    ];

    if (isWide) {
      return Row(
        children: [
          for (int i = 0; i < cards.length; i++) ...[
            Expanded(child: cards[i]),
            if (i < cards.length - 1) const SizedBox(width: 14),
          ],
        ],
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final double itemWidth = constraints.maxWidth >= 520
            ? (constraints.maxWidth - 28) / 3
            : (constraints.maxWidth - 12) / 2;
        return Wrap(
          spacing: 12,
          runSpacing: 12,
          children: cards
              .map((card) => SizedBox(width: itemWidth, child: card))
              .toList(),
        );
      },
    );
  }

  Widget _buildStatCard({
    required String label,
    required int count,
    required String pctLabel,
    required IconData icon,
    required Color iconBg,
    required Color iconColor,
    required Color pctColor,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _borderColor),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: iconBg,
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 18, color: iconColor),
          ),
          const SizedBox(height: 10),
          Text(
            label,
            style: GoogleFonts.poppins(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: _textMuted,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            '$count',
            style: GoogleFonts.poppins(
              fontSize: 22,
              fontWeight: FontWeight.w700,
              color: _textDark,
              height: 1.15,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            pctLabel,
            style: GoogleFonts.poppins(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: pctColor,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRecapTableCard(AttendanceRecapData data, bool isCompact) {
    final bool showClassMode =
        widget.currentRole.isCrossClassRole &&
        _tableMode == _RecapTableMode.perKelas;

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
              runSpacing: 8,
              children: [
                Text(
                  showClassMode
                      ? 'Rekap per Kelas'
                      : 'Rekap Absensi per Siswa',
                  style: GoogleFonts.poppins(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: _textDark,
                  ),
                ),
                if (widget.currentRole.isCrossClassRole)
                  Container(
                    padding: const EdgeInsets.all(3),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF3F4F6),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _buildModeTab(
                          label: 'Per Siswa',
                          selected: _tableMode == _RecapTableMode.perSiswa,
                          onTap: () => setState(
                            () => _tableMode = _RecapTableMode.perSiswa,
                          ),
                        ),
                        _buildModeTab(
                          label: 'Per Kelas',
                          selected: _tableMode == _RecapTableMode.perKelas,
                          onTap: () => setState(
                            () => _tableMode = _RecapTableMode.perKelas,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          if (isCompact)
            _buildCompactRecapList(data, showClassMode)
          else
            _buildDesktopRecapTable(data, showClassMode),
        ],
      ),
    );
  }

  Widget _buildModeTab({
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
            fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
            color: selected ? _textDark : _textMuted,
          ),
        ),
      ),
    );
  }

  Widget _buildDesktopRecapTable(AttendanceRecapData data, bool showClassMode) {
    final headerStyle = GoogleFonts.poppins(
      fontSize: 12,
      fontWeight: FontWeight.w500,
      color: _textMuted,
    );

    Widget buildHeaderRow() {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Row(
          children: [
            Expanded(
              flex: 3,
              child: Text(
                showClassMode ? 'Kelas' : 'Nama Siswa',
                style: headerStyle,
              ),
            ),
            Expanded(child: Center(child: Text('Hadir', style: headerStyle))),
            Expanded(child: Center(child: Text('Izin', style: headerStyle))),
            Expanded(child: Center(child: Text('Sakit', style: headerStyle))),
            Expanded(child: Center(child: Text('Alpha', style: headerStyle))),
            Expanded(
              child: Center(child: Text('Dispensasi', style: headerStyle)),
            ),
            Expanded(
              child: Center(child: Text('Persentase', style: headerStyle)),
            ),
          ],
        ),
      );
    }

    Widget buildMetricsRow({
      required Widget leading,
      required int hadir,
      required int izin,
      required int sakit,
      required int alpha,
      required int dispensasi,
      required double percentage,
    }) {
      final cellStyle = GoogleFonts.poppins(
        fontSize: 13,
        fontWeight: FontWeight.w500,
        color: _textDark,
      );

      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
        child: Row(
          children: [
            Expanded(flex: 3, child: leading),
            Expanded(child: Center(child: Text('$hadir', style: cellStyle))),
            Expanded(child: Center(child: Text('$izin', style: cellStyle))),
            Expanded(child: Center(child: Text('$sakit', style: cellStyle))),
            Expanded(child: Center(child: Text('$alpha', style: cellStyle))),
            Expanded(
              child: Center(child: Text('$dispensasi', style: cellStyle)),
            ),
            Expanded(
              child: Center(
                child: Text(
                  formatRecapPercentage(percentage),
                  style: GoogleFonts.poppins(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: _textDark,
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    }

    return Column(
      children: [
        buildHeaderRow(),
        const Divider(height: 1, color: Color(0xFFF3F4F6)),
        if (showClassMode)
          for (int i = 0; i < data.classRows.length; i++) ...[
            buildMetricsRow(
              leading: Text(
                data.classRows[i].className,
                style: GoogleFonts.poppins(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: _textDark,
                ),
              ),
              hadir: data.classRows[i].hadir,
              izin: data.classRows[i].izin,
              sakit: data.classRows[i].sakit,
              alpha: data.classRows[i].alpha,
              dispensasi: data.classRows[i].dispensasi,
              percentage: data.classRows[i].attendancePercentage,
            ),
            if (i < data.classRows.length - 1)
              const Divider(height: 1, color: Color(0xFFF3F4F6)),
          ]
        else
          for (int i = 0; i < data.studentRows.length; i++) ...[
            buildMetricsRow(
              leading: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    data.studentRows[i].studentName,
                    style: GoogleFonts.poppins(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: _textDark,
                    ),
                  ),
                  Text(
                    '${data.studentRows[i].className} · NIS ${data.studentRows[i].nis}',
                    style: GoogleFonts.poppins(
                      fontSize: 11,
                      color: _textMuted,
                    ),
                  ),
                ],
              ),
              hadir: data.studentRows[i].hadir,
              izin: data.studentRows[i].izin,
              sakit: data.studentRows[i].sakit,
              alpha: data.studentRows[i].alpha,
              dispensasi: data.studentRows[i].dispensasi,
              percentage: data.studentRows[i].attendancePercentage,
            ),
            if (i < data.studentRows.length - 1)
              const Divider(height: 1, color: Color(0xFFF3F4F6)),
          ],
      ],
    );
  }

  Widget _buildCompactRecapList(AttendanceRecapData data, bool showClassMode) {
    Widget buildCompactCard({
      required String title,
      String? subtitle,
      required int hadir,
      required int izin,
      required int sakit,
      required int alpha,
      required int dispensasi,
      required double percentage,
    }) {
      return Container(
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
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.poppins(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: _textDark,
                        ),
                      ),
                      if (subtitle != null)
                        Text(
                          subtitle,
                          style: GoogleFonts.poppins(
                            fontSize: 11,
                            color: _textMuted,
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFEEF2FF),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    formatRecapPercentage(percentage),
                    style: GoogleFonts.poppins(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: _primaryIndigo,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                _buildCompactCountChip('Hadir $hadir', const Color(0xFF16A34A)),
                _buildCompactCountChip('Izin $izin', const Color(0xFFD97706)),
                _buildCompactCountChip('Sakit $sakit', const Color(0xFFDC2626)),
                _buildCompactCountChip('Alpha $alpha', const Color(0xFF2563EB)),
                _buildCompactCountChip('Dispen $dispensasi', const Color(0xFF7C3AED)),
              ],
            ),
          ],
        ),
      );
    }

    return Column(
      children: [
        if (showClassMode)
          for (int i = 0; i < data.classRows.length; i++) ...[
            buildCompactCard(
              title: data.classRows[i].className,
              hadir: data.classRows[i].hadir,
              izin: data.classRows[i].izin,
              sakit: data.classRows[i].sakit,
              alpha: data.classRows[i].alpha,
              dispensasi: data.classRows[i].dispensasi,
              percentage: data.classRows[i].attendancePercentage,
            ),
            if (i < data.classRows.length - 1) const SizedBox(height: 10),
          ]
        else
          for (int i = 0; i < data.studentRows.length; i++) ...[
            buildCompactCard(
              title: data.studentRows[i].studentName,
              subtitle:
                  '${data.studentRows[i].className} · NIS ${data.studentRows[i].nis}',
              hadir: data.studentRows[i].hadir,
              izin: data.studentRows[i].izin,
              sakit: data.studentRows[i].sakit,
              alpha: data.studentRows[i].alpha,
              dispensasi: data.studentRows[i].dispensasi,
              percentage: data.studentRows[i].attendancePercentage,
            ),
            if (i < data.studentRows.length - 1) const SizedBox(height: 10),
          ],
      ],
    );
  }

  Widget _buildCompactCountChip(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: _borderColor),
      ),
      child: Text(
        text,
        style: GoogleFonts.poppins(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: color,
        ),
      ),
    );
  }
}

class _CustomDateRangeDialog extends StatefulWidget {
  final DateTime initialStart;
  final DateTime initialEnd;
  final DateTime? Function(String) parseDmy;

  const _CustomDateRangeDialog({
    required this.initialStart,
    required this.initialEnd,
    required this.parseDmy,
  });

  @override
  State<_CustomDateRangeDialog> createState() => _CustomDateRangeDialogState();
}

class _CustomDateRangeDialogState extends State<_CustomDateRangeDialog> {
  static const Color _borderColor = Color(0xFFE5E7EB);
  static const Color _textDark = Color(0xFF1E1B2E);
  static const Color _textMuted = Color(0xFF6B7280);
  static const Color _primaryIndigo = Color(0xFF4F46E5);
  static const Color _dangerColor = Color(0xFFDC2626);

  late DateTime _tempStart;
  late DateTime _tempEnd;
  late final TextEditingController _startCtrl;
  late final TextEditingController _endCtrl;
  String? _dialogError;

  @override
  void initState() {
    super.initState();
    _tempStart = widget.initialStart;
    _tempEnd = widget.initialEnd;
    _startCtrl = TextEditingController(text: formatRecapDate(_tempStart));
    _endCtrl = TextEditingController(text: formatRecapDate(_tempEnd));
  }

  @override
  void dispose() {
    _startCtrl.dispose();
    _endCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickSingleDate({required bool isStart}) async {
    final initial = isStart ? _tempStart : _tempEnd;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2020, 1, 1),
      lastDate: DateTime(2030, 12, 31),
    );
    if (picked == null || !mounted) return;
    setState(() {
      _dialogError = null;
      if (isStart) {
        _tempStart = picked;
        _startCtrl.text = formatRecapDate(picked);
      } else {
        _tempEnd = picked;
        _endCtrl.text = formatRecapDate(picked);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 400),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(
                    Icons.date_range_rounded,
                    size: 20,
                    color: _primaryIndigo,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Pilih Rentang Tanggal',
                      style: GoogleFonts.poppins(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w700,
                        color: _textDark,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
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
              const SizedBox(height: 6),
              Text(
                'Masukkan tanggal dengan format DD/MM/YYYY atau pilih melalui kalender.',
                style: GoogleFonts.poppins(fontSize: 12, color: _textMuted),
              ),
              const SizedBox(height: 16),
              Text(
                'Tanggal Mulai',
                style: GoogleFonts.poppins(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: _textDark,
                ),
              ),
              const SizedBox(height: 6),
              TextField(
                controller: _startCtrl,
                decoration: InputDecoration(
                  hintText: 'DD/MM/YYYY',
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 11,
                  ),
                  suffixIcon: IconButton(
                    tooltip: 'Pilih Tanggal Mulai',
                    icon: const Icon(
                      Icons.calendar_today_outlined,
                      size: 16,
                      color: _textMuted,
                    ),
                    onPressed: () => _pickSingleDate(isStart: true),
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: const BorderSide(color: _borderColor),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                'Tanggal Akhir',
                style: GoogleFonts.poppins(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: _textDark,
                ),
              ),
              const SizedBox(height: 6),
              TextField(
                controller: _endCtrl,
                decoration: InputDecoration(
                  hintText: 'DD/MM/YYYY',
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 11,
                  ),
                  suffixIcon: IconButton(
                    tooltip: 'Pilih Tanggal Akhir',
                    icon: const Icon(
                      Icons.calendar_today_outlined,
                      size: 16,
                      color: _textMuted,
                    ),
                    onPressed: () => _pickSingleDate(isStart: false),
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: const BorderSide(color: _borderColor),
                  ),
                ),
              ),
              if (_dialogError != null) ...[
                const SizedBox(height: 10),
                Text(
                  _dialogError!,
                  style: GoogleFonts.poppins(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w500,
                    color: _dangerColor,
                  ),
                ),
              ],
              const SizedBox(height: 20),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  OutlinedButton(
                    onPressed: () => Navigator.of(context).pop(),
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
                    onPressed: () {
                      final parsedStart = widget.parseDmy(_startCtrl.text);
                      final parsedEnd = widget.parseDmy(_endCtrl.text);
                      if (parsedStart == null || parsedEnd == null) {
                        setState(() {
                          _dialogError =
                              'Gunakan format tanggal DD/MM/YYYY yang valid';
                        });
                        return;
                      }
                      Navigator.of(context).pop((
                        start: parsedStart,
                        end: parsedEnd,
                      ));
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _primaryIndigo,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    child: Text(
                      'Terapkan',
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
    );
  }
}
