import 'dart:async';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../services/my_teaching_attendance_service.dart';
import '../widgets/app_sidebar.dart';
import '../widgets/master_data_navigator.dart';
import '../widgets/master_data_top_bar.dart';

/// Entrypoint standalone untuk pratinjau langsung Halaman Riwayat Kehadiran Saya (Guru):
/// `flutter run -d chrome -t lib/pages/my_teaching_attendance_page.dart`
void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const _StandaloneMyTeachingAttendanceApp());
}

class _StandaloneMyTeachingAttendanceApp extends StatelessWidget {
  const _StandaloneMyTeachingAttendanceApp();

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'E-Absensi - Riwayat Kehadiran Saya',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        textTheme: GoogleFonts.poppinsTextTheme(),
        scaffoldBackgroundColor: const Color(0xFFF5F6FA),
      ),
      home: MyTeachingAttendancePage(
        apiService: DummyMyTeachingAttendanceApiService.shared,
      ),
    );
  }
}

/// Halaman 4 Epic 6: Riwayat Kehadiran Saya — Mobile & Web/Desktop (Guru, Lihat-Saja).
///
/// Mengikuti PRD Section 4 & desain:
/// - Role guard: khusus Guru Mata Pelajaran; role lain diarahkan ke 403 Tidak Punya Akses.
/// - Paritas penuh Mobile (375px kartu) & Web/Desktop (1280–1440px tabel sticky header).
/// - Murni lihat-saja: tanpa kolom Aksi, tanpa tombol edit/koreksi/pengajuan, dan tanpa
///   filter pilih guru/kelas lintas sekolah.
/// - Menampilkan badge status 3-warna + badge peringatan "Konfirmasi Mandiri" (kuning/oranye +
///   ikon segitiga peringatan 16x16) bila `is_self_confirmed = true`, serta peran mengajar
///   (Guru Terjadwal / Menggantikan [Nama] / Digantikan oleh [Nama]) dan Keterangan read-only.
/// - Mengetuk baris "Konfirmasi Mandiri" membuka halaman read-only Detail Konfirmasi Mandiri Kehadiran.
/// - Tombol "Unduh Rekap" (F6.5) membuka modal ekspor/simpan rekap kehadiran miliknya sendiri.
class MyTeachingAttendancePage extends StatefulWidget {
  final MyTeachingAttendanceApiService apiService;
  final MyTeachingAttendanceUserRole currentRole;
  final String currentUserName;
  final ValueChanged<String>? onSidebarNavigate;

  const MyTeachingAttendancePage({
    super.key,
    required this.apiService,
    this.currentRole = MyTeachingAttendanceUserRole.guruMapel,
    this.currentUserName = 'Rina Kartika, S.Pd.',
    this.onSidebarNavigate,
  });

  @override
  State<MyTeachingAttendancePage> createState() =>
      _MyTeachingAttendancePageState();
}

class _MyTeachingAttendancePageState extends State<MyTeachingAttendancePage> {
  static const Color _bgColor = Color(0xFFF5F6FA);
  static const Color _borderColor = Color(0xFFE5E7EB);
  static const Color _textDark = Color(0xFF1E1B2E);
  static const Color _textMuted = Color(0xFF6B7280);
  static const Color _primaryBlue = Color(0xFF1D4ED8);
  static const Color _dangerColor = Color(0xFFDC2626);
  static const Color _successGreen = Color(0xFF10B981);

  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();

  late DateTime _startDate;
  late DateTime _endDate;
  TeachingAttendanceStatus? _selectedStatus;

  bool _isLoading = true;
  String? _errorMessage;
  String? _dateRangeError;
  MyTeachingAttendanceQueryResult? _result;
  MyTeachingAttendanceRow? _selectedDetailRow;

  String? _toastMessage;
  bool _toastIsError = false;
  Timer? _toastTimer;

  @override
  void initState() {
    super.initState();
    if (widget.apiService is DummyMyTeachingAttendanceApiService) {
      _startDate = DummyMyTeachingAttendanceApiService.defaultStartDate;
      _endDate = DummyMyTeachingAttendanceApiService.defaultEndDate;
    } else {
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      _endDate = today;
      _startDate = today.subtract(const Duration(days: 6));
    }
    if (widget.currentRole.canAccess) {
      _loadData();
    } else {
      _isLoading = false;
    }
  }

  @override
  void dispose() {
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

  Future<void> _loadData() async {
    final rangeErr = DummyMyTeachingAttendanceApiService.validateDateRange(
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
      final result = await widget.apiService.getMyTeachingAttendance(
        startDate: _startDate,
        endDate: _endDate,
        statusFilter: _selectedStatus,
        role: widget.currentRole,
      );
      if (!mounted) return;
      setState(() {
        _result = result;
        _isLoading = false;
      });
    } on MyTeachingAttendanceException catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        if (e.code == MyTeachingAttendanceErrorCode.invalidDateRange) {
          _dateRangeError = e.message;
        } else {
          _errorMessage = e.message;
        }
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _errorMessage = 'Gagal memuat riwayat. Coba Lagi.';
      });
    }
  }

  Future<void> _openDateRangeDialog() async {
    final picked = await showDialog<({DateTime start, DateTime end})>(
      context: context,
      builder: (_) => _MyTeachingDateRangeDialog(
        initialStart: _startDate,
        initialEnd: _endDate,
      ),
    );
    if (picked == null || !mounted) return;

    final err = DummyMyTeachingAttendanceApiService.validateDateRange(
      picked.start,
      picked.end,
    );
    setState(() {
      _startDate = picked.start;
      _endDate = picked.end;
      _dateRangeError = err;
    });
    if (err == null) {
      _loadData();
    }
  }

  Future<void> _openExportRecapDialog() async {
    if (_dateRangeError != null) return;

    final rows = _result?.rows ?? const <MyTeachingAttendanceRow>[];
    final exported = await showDialog<MyRecapExportResult>(
      context: context,
      builder: (_) => _ExportMyRecapDialog(
        startDate: _startDate,
        endDate: _endDate,
        statusFilter: _selectedStatus,
        rows: rows,
        apiService: widget.apiService,
        role: widget.currentRole,
      ),
    );

    if (exported == null || !mounted) return;
    if (exported.isAsyncJob) {
      _showSuccessToast(
        exported.asyncToastMessage ??
            'Sedang memproses export, Anda akan menerima notifikasi begitu selesai',
      );
      exported.jobCompletionFuture?.then((event) {
        if (!mounted) return;
        _showSuccessToast(
          '${event.code}: ${event.message}',
          isError: !event.isCompleted,
        );
      });
    } else {
      _showSuccessToast(
        'Rekap tersimpan: ${exported.fileName} (${exported.rowCount} sesi)',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final hasAccess = widget.currentRole.canAccess;
    final hideSidebar = EmbeddedSidebarScope.isEmbedded(context);

    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth >= 960;
        final isMobile = constraints.maxWidth < 720;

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
                                    horizontal: isMobile ? 16 : 28,
                                    vertical: 22,
                                  ),
                                  child: _selectedDetailRow != null
                                      ? _buildSelfConfirmDetailView(
                                          _selectedDetailRow!,
                                          isMobile,
                                        )
                                      : _buildMainListContent(isMobile),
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
                  child: _buildSuccessToastBanner(_toastMessage!),
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildMainListContent(bool isMobile) {
    final titleBlock = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Riwayat Kehadiran Saya',
          style: GoogleFonts.poppins(
            fontSize: isMobile ? 20 : 24,
            fontWeight: FontWeight.w700,
            color: _textDark,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          'Catatan kehadiran mengajar pribadi Anda pada Semester Ganjil 2026/2027.',
          style: GoogleFonts.poppins(
            fontSize: 12.5,
            color: _textMuted,
          ),
        ),
      ],
    );

    final downloadButton = ElevatedButton.icon(
      key: const Key('download_my_recap_button'),
      onPressed: _isLoading ? null : _openExportRecapDialog,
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
      icon: const Icon(Icons.download_rounded, size: 17),
      label: Text(
        'Unduh Rekap',
        style: GoogleFonts.poppins(
          fontSize: 12.5,
          fontWeight: FontWeight.w600,
        ),
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Judul & Tombol Unduh Rekap (F6.5)
        if (isMobile) ...[
          titleBlock,
          const SizedBox(height: 12),
          downloadButton,
        ] else
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(child: titleBlock),
              const SizedBox(width: 16),
              downloadButton,
            ],
          ),
        const SizedBox(height: 16),
        _buildFilterCard(isMobile),
        const SizedBox(height: 16),
        _buildListBody(isMobile),
      ],
    );
  }

  Widget _buildFilterCard(bool isMobile) {
    final rowsCount = _result?.rows.length ?? 0;
    final totalCount = _result?.totalSessionsCount ?? 0;

    final dateRangeField = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          'Rentang Tanggal',
          style: GoogleFonts.poppins(
            fontSize: 11.5,
            fontWeight: FontWeight.w600,
            color: _textMuted,
          ),
        ),
        const SizedBox(height: 6),
        InkWell(
          key: const Key('my_date_range_button'),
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
                  color: _dateRangeError != null ? _dangerColor : _primaryBlue,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    '${formatDmyShort(_startDate)}  -  ${formatDmyShort(_endDate)}',
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.poppins(
                      fontSize: 12.5,
                      color: _textDark,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );

    final statusDropdown = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          'Status Kehadiran',
          style: GoogleFonts.poppins(
            fontSize: 11.5,
            fontWeight: FontWeight.w600,
            color: _textMuted,
          ),
        ),
        const SizedBox(height: 6),
        Container(
          height: 40,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: _borderColor),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<TeachingAttendanceStatus?>(
              key: const Key('my_status_filter_dropdown'),
              value: _selectedStatus,
              isExpanded: true,
              icon: const Icon(
                Icons.keyboard_arrow_down_rounded,
                size: 18,
                color: _textMuted,
              ),
              style: GoogleFonts.poppins(fontSize: 12.5, color: _textDark),
              items: [
                const DropdownMenuItem<TeachingAttendanceStatus?>(
                  value: null,
                  child: Text('Semua'),
                ),
                ...TeachingAttendanceStatus.values.map(
                  (s) => DropdownMenuItem<TeachingAttendanceStatus?>(
                    value: s,
                    child: Text(s.label),
                  ),
                ),
              ],
              onChanged: (val) {
                setState(() => _selectedStatus = val);
                _loadData();
              },
            ),
          ),
        ),
      ],
    );

    final countBadge = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(Icons.lock_outline_rounded, size: 15, color: _textMuted),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            _isLoading
                ? 'Memuat sesi...'
                : 'Menampilkan $rowsCount dari $totalCount sesi',
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.poppins(
              fontSize: 12,
              color: _textMuted,
              fontWeight: FontWeight.w500,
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
          if (isMobile)
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                dateRangeField,
                const SizedBox(height: 12),
                statusDropdown,
                const SizedBox(height: 10),
                countBadge,
              ],
            )
          else
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                SizedBox(width: 240, child: dateRangeField),
                const SizedBox(width: 14),
                SizedBox(width: 190, child: statusDropdown),
                const Spacer(),
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: countBadge,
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
        ],
      ),
    );
  }

  Widget _buildListBody(bool isMobile) {
    if (_isLoading) {
      return isMobile
          ? _buildMobileLoadingSkeleton()
          : _buildDesktopLoadingSkeleton();
    }
    if (_errorMessage != null) {
      return _buildErrorCard(_errorMessage!);
    }
    final rows = _result?.rows ?? const <MyTeachingAttendanceRow>[];
    if (rows.isEmpty) {
      return _buildEmptyCard();
    }

    return isMobile ? _buildMobileCardList(rows) : _buildDesktopTable(rows);
  }

  Widget _buildDesktopTable(List<MyTeachingAttendanceRow> rows) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _borderColor),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          const minTableWidth = 1096.0;
          final tableWidth = constraints.maxWidth > minTableWidth
              ? constraints.maxWidth
              : minTableWidth;

          return SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: SizedBox(
              width: tableWidth,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildDesktopHeaderRow(),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 500),
                    child: ListView.separated(
                      shrinkWrap: true,
                      itemCount: rows.length,
                      separatorBuilder: (_, __) =>
                          const Divider(height: 1, color: _borderColor),
                      itemBuilder: (_, idx) => _buildDesktopRow(rows[idx]),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildDesktopHeaderRow() {
    Widget headerCell(String label, double width) {
      return SizedBox(
        width: width,
        child: Text(
          label,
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
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
      child: Row(
        children: [
          headerCell('TANGGAL', 140),
          headerCell('JAM', 115),
          headerCell('KELAS', 110),
          headerCell('MATA PELAJARAN', 150),
          headerCell('PERAN MENGAJAR', 185),
          headerCell('STATUS', 165),
          headerCell('KETERANGAN', 195),
        ],
      ),
    );
  }

  Widget _buildDesktopRow(MyTeachingAttendanceRow row) {
    final canOpenSelfDetail = row.isSelfConfirmed;

    return InkWell(
      key: Key('my_history_row_${row.scheduleId}'),
      onTap: canOpenSelfDetail
          ? () => setState(() => _selectedDetailRow = row)
          : null,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 15),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            SizedBox(
              width: 140,
              child: Text(
                formatFullIndoDayDate(row.date),
                style: GoogleFonts.poppins(
                  fontSize: 12.5,
                  color: _textDark,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            SizedBox(
              width: 115,
              child: Text(
                row.timeRange,
                style: GoogleFonts.poppins(
                  fontSize: 12.5,
                  color: _textDark,
                ),
              ),
            ),
            SizedBox(
              width: 110,
              child: Text(
                row.className,
                style: GoogleFonts.poppins(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: _textDark,
                ),
              ),
            ),
            SizedBox(
              width: 150,
              child: Padding(
                padding: const EdgeInsets.only(right: 8),
                child: Text(
                  row.subjectName,
                  style: GoogleFonts.poppins(
                    fontSize: 12.5,
                    color: _textDark,
                  ),
                ),
              ),
            ),
            SizedBox(
              width: 185,
              child: Padding(
                padding: const EdgeInsets.only(right: 8),
                child: Text(
                  row.peranMengajarLabel,
                  style: GoogleFonts.poppins(
                    fontSize: 12,
                    color: _textDark,
                  ),
                ),
              ),
            ),
            SizedBox(
              width: 165,
              child: _buildStatusBadges(row),
            ),
            SizedBox(
              width: 195,
              child: Text(
                row.notes?.trim().isNotEmpty == true ? row.notes! : '-',
                style: GoogleFonts.poppins(
                  fontSize: 12,
                  color: _textMuted,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMobileCardList(List<MyTeachingAttendanceRow> rows) {
    return Column(
      children: rows
          .map(
            (row) => Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: InkWell(
                key: Key('my_mobile_card_${row.scheduleId}'),
                onTap: row.isSelfConfirmed
                    ? () => setState(() => _selectedDetailRow = row)
                    : null,
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  width: double.infinity,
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
                              formatFullIndoDayDate(row.date),
                              style: GoogleFonts.poppins(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: _textDark,
                              ),
                            ),
                          ),
                          Text(
                            row.timeRange,
                            style: GoogleFonts.poppins(
                              fontSize: 12,
                              color: _textMuted,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        '${row.className} • ${row.subjectName}',
                        style: GoogleFonts.poppins(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: _textDark,
                        ),
                      ),
                      if (row.teachingRole !=
                          TeachingRoleType.scheduledTeacher) ...[
                        const SizedBox(height: 4),
                        Text(
                          row.peranMengajarLabel,
                          style: GoogleFonts.poppins(
                            fontSize: 11.5,
                            color: const Color(0xFFB45309),
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                      const SizedBox(height: 8),
                      _buildStatusBadges(row, inlineWrap: true),
                      if (row.notes?.trim().isNotEmpty == true) ...[
                        const SizedBox(height: 8),
                        Text(
                          row.notes!,
                          style: GoogleFonts.poppins(
                            fontSize: 11.5,
                            color: _textMuted,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          )
          .toList(),
    );
  }

  Widget _buildStatusBadges(
    MyTeachingAttendanceRow row, {
    bool inlineWrap = false,
  }) {
    final statusBadge = _buildStatusPill(row.status);
    final selfBadge = row.isSelfConfirmed ? _buildSelfConfirmedBadge() : null;

    if (inlineWrap) {
      return Wrap(
        spacing: 6,
        runSpacing: 6,
        children: [
          statusBadge,
          if (selfBadge != null) selfBadge,
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        statusBadge,
        if (selfBadge != null) ...[
          const SizedBox(height: 6),
          selfBadge,
        ],
      ],
    );
  }

  Widget _buildStatusPill(TeachingAttendanceStatus status) {
    late final Color bg;
    late final Color fg;
    switch (status) {
      case TeachingAttendanceStatus.hadir:
        bg = const Color(0xFFECFDF5);
        fg = const Color(0xFF059669);
      case TeachingAttendanceStatus.guruPengganti:
        bg = const Color(0xFFFFF7ED);
        fg = const Color(0xFFD97706);
      case TeachingAttendanceStatus.tidakHadir:
        bg = const Color(0xFFFEF2F2);
        fg = _dangerColor;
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
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(color: fg, shape: BoxShape.circle),
          ),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              status.label,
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
    );
  }

  Widget _buildSelfConfirmedBadge() {
    return Container(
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
    );
  }

  /// View read-only `Detail Konfirmasi Mandiri Kehadiran` (Hanya-Baca).
  Widget _buildSelfConfirmDetailView(
    MyTeachingAttendanceRow row,
    bool isMobile,
  ) {
    final detail = row.selfConfirmDetail ??
        SelfConfirmationAuditInfo(
          sessionCode: '#20261207-0${row.scheduleId}',
          roomName: 'Ruang Kelas',
          confirmedAt: '07:30:00 WIB',
          punctualityLabel: 'Tepat Waktu',
          methodLabel: 'Konfirmasi Mandiri',
          locationLabel: 'Area Sekolah',
          timeline: const [],
        );

    final infoCard = Container(
      padding: const EdgeInsets.all(18),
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
              const Icon(Icons.menu_book_outlined, size: 17, color: _primaryBlue),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Informasi Sesi Mengajar',
                  style: GoogleFonts.poppins(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: _textDark,
                  ),
                ),
              ),
              Text(
                'ID Sesi ${detail.sessionCode}',
                style: GoogleFonts.poppins(fontSize: 11.5, color: _textMuted),
              ),
            ],
          ),
          const SizedBox(height: 12),
          const Divider(height: 1, color: _borderColor),
          const SizedBox(height: 14),
          _buildDetailPairRow(
            'Tanggal',
            formatFullIndoDayDate(row.date),
            'Jam Mengajar',
            '${row.timeRange} WIB',
          ),
          const SizedBox(height: 12),
          _buildDetailPairRow(
            'Kelas',
            row.className,
            'Mata Pelajaran',
            row.subjectName,
          ),
          const SizedBox(height: 12),
          _buildDetailPairRow(
            'Ruang Kelas',
            detail.roomName,
            'Peran Mengajar',
            row.peranMengajarLabel,
          ),
        ],
      ),
    );

    final confirmCard = Container(
      padding: const EdgeInsets.all(18),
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
              const Icon(Icons.verified_user_outlined, size: 17, color: _primaryBlue),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Detail Konfirmasi Mandiri',
                  style: GoogleFonts.poppins(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: _textDark,
                  ),
                ),
              ),
              const Icon(Icons.lock_outline_rounded, size: 13, color: _textMuted),
              const SizedBox(width: 4),
              Text(
                'Hanya-Baca',
                style: GoogleFonts.poppins(fontSize: 11.5, color: _textMuted),
              ),
            ],
          ),
          const SizedBox(height: 12),
          const Divider(height: 1, color: _borderColor),
          const SizedBox(height: 14),
          _buildDetailPairRow(
            'Waktu Konfirmasi',
            detail.confirmedAt,
            'Ketepatan Waktu',
            detail.punctualityLabel,
            rightColor: const Color(0xFF059669),
          ),
          const SizedBox(height: 12),
          _buildDetailPairRow(
            'Metode Konfirmasi',
            detail.methodLabel,
            'Lokasi Tercatat',
            detail.locationLabel,
          ),
          const SizedBox(height: 12),
          Text(
            'Keterangan',
            style: GoogleFonts.poppins(fontSize: 11, color: _textMuted),
          ),
          const SizedBox(height: 2),
          Text(
            row.notes?.trim().isNotEmpty == true ? row.notes! : '-',
            style: GoogleFonts.poppins(fontSize: 12.5, color: _textDark),
          ),
        ],
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        InkWell(
          key: const Key('back_to_my_history_btn'),
          onTap: () => setState(() => _selectedDetailRow = null),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.arrow_back_rounded, size: 16, color: _primaryBlue),
              const SizedBox(width: 6),
              Text(
                'Kembali ke Riwayat Kehadiran Saya',
                style: GoogleFonts.poppins(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: _primaryBlue,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Wrap(
          spacing: 12,
          runSpacing: 10,
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Detail Konfirmasi Mandiri Kehadiran',
                  style: GoogleFonts.poppins(
                    fontSize: isMobile ? 19 : 22,
                    fontWeight: FontWeight.w700,
                    color: _textDark,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Rincian catatan kehadiran mengajar yang dikonfirmasi secara mandiri pada ${formatFullIndoDayDate(row.date)}.',
                  style: GoogleFonts.poppins(fontSize: 12, color: _textMuted),
                ),
              ],
            ),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                _buildStatusPill(row.status),
                _buildSelfConfirmedBadge(),
              ],
            ),
          ],
        ),
        const SizedBox(height: 18),
        if (isMobile) ...[
          infoCard,
          const SizedBox(height: 14),
          confirmCard,
        ] else
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: infoCard),
              const SizedBox(width: 16),
              Expanded(child: confirmCard),
            ],
          ),
        const SizedBox(height: 16),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(18),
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
                  const Icon(Icons.timeline_rounded, size: 18, color: _primaryBlue),
                  const SizedBox(width: 8),
                  Text(
                    'Riwayat Pencatatan Sistem',
                    style: GoogleFonts.poppins(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: _textDark,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              const Divider(height: 1, color: _borderColor),
              const SizedBox(height: 14),
              ...detail.timeline.map(
                (event) => Padding(
                  padding: const EdgeInsets.only(bottom: 14),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      CircleAvatar(
                        radius: 14,
                        backgroundColor: event.isSuccess
                            ? const Color(0xFFECFDF5)
                            : const Color(0xFFEFF6FF),
                        child: Icon(
                          event.isSuccess
                              ? Icons.check_circle_outline_rounded
                              : Icons.verified_outlined,
                          size: 15,
                          color: event.isSuccess
                              ? const Color(0xFF059669)
                              : _primaryBlue,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Wrap(
                              spacing: 8,
                              children: [
                                Text(
                                  event.title,
                                  style: GoogleFonts.poppins(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w600,
                                    color: _textDark,
                                  ),
                                ),
                                Text(
                                  event.timestampLabel,
                                  style: GoogleFonts.poppins(
                                    fontSize: 11.5,
                                    color: _textMuted,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 2),
                            Text(
                              event.description,
                              style: GoogleFonts.poppins(
                                fontSize: 12,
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
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildDetailPairRow(
    String leftLabel,
    String leftValue,
    String rightLabel,
    String rightValue, {
    Color? rightColor,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                leftLabel,
                style: GoogleFonts.poppins(fontSize: 11, color: _textMuted),
              ),
              const SizedBox(height: 2),
              Text(
                leftValue,
                style: GoogleFonts.poppins(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: _textDark,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                rightLabel,
                style: GoogleFonts.poppins(fontSize: 11, color: _textMuted),
              ),
              const SizedBox(height: 2),
              Text(
                rightValue,
                style: GoogleFonts.poppins(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: rightColor ?? _textDark,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildDesktopLoadingSkeleton() {
    Widget bar(double width) => Container(
          width: width,
          height: 14,
          decoration: BoxDecoration(
            color: const Color(0xFFE2E8F0),
            borderRadius: BorderRadius.circular(6),
          ),
        );

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _borderColor),
      ),
      padding: const EdgeInsets.all(18),
      child: Column(
        children: List.generate(
          5,
          (_) => Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                bar(110),
                bar(90),
                bar(75),
                bar(120),
                bar(120),
                bar(90),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildMobileLoadingSkeleton() {
    return Column(
      children: List.generate(
        3,
        (_) => Container(
          height: 100,
          margin: const EdgeInsets.only(bottom: 12),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: _borderColor),
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 64, horizontal: 24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _borderColor),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.event_busy_outlined, size: 38, color: _textMuted),
          const SizedBox(height: 12),
          Text(
            'Belum ada data kehadiran pada periode ini',
            textAlign: TextAlign.center,
            style: GoogleFonts.poppins(
              fontSize: 13.5,
              fontWeight: FontWeight.w500,
              color: _textMuted,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildErrorCard(String message) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 56, horizontal: 24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _borderColor),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.wifi_off_rounded, size: 36, color: _dangerColor),
          const SizedBox(height: 12),
          Text(
            message,
            textAlign: TextAlign.center,
            style: GoogleFonts.poppins(
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
              color: _textDark,
            ),
          ),
          const SizedBox(height: 14),
          OutlinedButton.icon(
            key: const Key('retry_my_history_button'),
            onPressed: _loadData,
            icon: const Icon(Icons.refresh_rounded, size: 16),
            label: const Text('Coba Lagi'),
          ),
        ],
      ),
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
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFEF2F2),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      '403 • AKSES DITOLAK',
                      style: GoogleFonts.poppins(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        color: _dangerColor,
                      ),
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
                    'Halaman Riwayat Kehadiran Saya hanya diperuntukkan bagi Guru Mata Pelajaran.',
                    textAlign: TextAlign.center,
                    style: GoogleFonts.poppins(
                      fontSize: 12,
                      color: _textMuted,
                    ),
                  ),
                  const SizedBox(height: 20),
                  ElevatedButton.icon(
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
                        horizontal: 18,
                        vertical: 11,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    icon: const Icon(Icons.home_outlined, size: 16),
                    label: const Text('Kembali ke Beranda'),
                  ),
                ],
              ),
            ),
          ),
        ),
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
    final iconColor = _toastIsError ? _dangerColor : _successGreen;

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
            Icon(
              _toastIsError
                  ? Icons.error_outline_rounded
                  : Icons.check_circle_rounded,
              size: 18,
              color: iconColor,
            ),
            const SizedBox(width: 8),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 340),
              child: Text(
                message,
                style: GoogleFonts.poppins(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: fg,
                ),
              ),
            ),
            const SizedBox(width: 8),
            InkWell(
              onTap: () => setState(() => _toastMessage = null),
              child: Icon(
                Icons.close_rounded,
                size: 16,
                color: fg,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MyTeachingDateRangeDialog extends StatefulWidget {
  final DateTime initialStart;
  final DateTime initialEnd;

  const _MyTeachingDateRangeDialog({
    required this.initialStart,
    required this.initialEnd,
  });

  @override
  State<_MyTeachingDateRangeDialog> createState() =>
      _MyTeachingDateRangeDialogState();
}

class _MyTeachingDateRangeDialogState
    extends State<_MyTeachingDateRangeDialog> {
  late final TextEditingController _startCtrl;
  late final TextEditingController _endCtrl;
  String? _formatError;

  @override
  void initState() {
    super.initState();
    _startCtrl = TextEditingController(text: formatDmyShort(widget.initialStart));
    _endCtrl = TextEditingController(text: formatDmyShort(widget.initialEnd));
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
                key: const Key('my_dialog_start_date_input'),
                controller: _startCtrl,
                decoration: const InputDecoration(
                  labelText: 'Tanggal Mulai (dd/MM/yyyy)',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                key: const Key('my_dialog_end_date_input'),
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
                    key: const Key('my_dialog_apply_date_button'),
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

class _ExportMyRecapDialog extends StatefulWidget {
  final DateTime startDate;
  final DateTime endDate;
  final TeachingAttendanceStatus? statusFilter;
  final List<MyTeachingAttendanceRow> rows;
  final MyTeachingAttendanceApiService apiService;
  final MyTeachingAttendanceUserRole role;

  const _ExportMyRecapDialog({
    required this.startDate,
    required this.endDate,
    required this.statusFilter,
    required this.rows,
    required this.apiService,
    required this.role,
  });

  @override
  State<_ExportMyRecapDialog> createState() => _ExportMyRecapDialogState();
}

class _ExportMyRecapDialogState extends State<_ExportMyRecapDialog> {
  static const Color _borderColor = Color(0xFFE5E7EB);
  static const Color _textDark = Color(0xFF1E1B2E);
  static const Color _textMuted = Color(0xFF6B7280);
  static const Color _primaryBlue = Color(0xFF1D4ED8);
  static const Color _dangerColor = Color(0xFFDC2626);

  late final TextEditingController _fileCtrl;
  late final TextEditingController _startCtrl;
  late final TextEditingController _endCtrl;
  String _selectedRangePreset = 'Bulan ini';
  late DateTime _modalStart;
  late DateTime _modalEnd;
  bool _isExporting = false;
  String? _exportError;

  @override
  void initState() {
    super.initState();
    _modalStart = widget.startDate;
    _modalEnd = widget.endDate;
    _fileCtrl = TextEditingController(
      text:
          'rekap_kehadiran_${widget.startDate.year}_${widget.startDate.month.toString().padLeft(2, '0')}.xlsx',
    );
    _startCtrl = TextEditingController(text: formatDmyShort(_modalStart));
    _endCtrl = TextEditingController(text: formatDmyShort(_modalEnd));
  }

  @override
  void dispose() {
    _fileCtrl.dispose();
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

  void _selectPreset(String preset) {
    final ref = widget.apiService is DummyMyTeachingAttendanceApiService
        ? DummyMyTeachingAttendanceApiService.defaultEndDate
        : DateTime.now();
    setState(() {
      _selectedRangePreset = preset;
      _exportError = null;
      if (preset == 'Bulan ini') {
        _modalStart = DateTime(ref.year, ref.month, 1);
        _modalEnd = DateTime(ref.year, ref.month + 1, 0);
      } else if (preset == 'Semester ini') {
        _modalStart = DateTime(ref.year, 7, 1);
        _modalEnd = DateTime(ref.year, 12, 31);
      }
      _startCtrl.text = formatDmyShort(_modalStart);
      _endCtrl.text = formatDmyShort(_modalEnd);
    });
  }

  @override
  Widget build(BuildContext context) {
    final hadirCount = widget.rows
        .where((r) => r.status == TeachingAttendanceStatus.hadir)
        .length;
    final subCount = widget.rows
        .where((r) => r.status == TeachingAttendanceStatus.guruPengganti)
        .length;
    final absentCount = widget.rows
        .where((r) => r.status == TeachingAttendanceStatus.tidakHadir)
        .length;

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      backgroundColor: Colors.white,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Unduh Rekap Kehadiran Saya',
                      style: GoogleFonts.poppins(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w700,
                        color: _textDark,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed:
                        _isExporting ? null : () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded, size: 20),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                'Pilih Rentang Tanggal',
                style: GoogleFonts.poppins(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: _textDark,
                ),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: ['Bulan ini', 'Semester ini', 'Pilih rentang']
                    .map((label) {
                  final active = _selectedRangePreset == label;
                  return ChoiceChip(
                    key: Key(
                      'export_preset_${label.toLowerCase().replaceAll(' ', '_')}',
                    ),
                    label: Text(label),
                    selected: active,
                    onSelected: _isExporting ? null : (_) => _selectPreset(label),
                  );
                }).toList(),
              ),
              if (_selectedRangePreset == 'Pilih rentang') ...[
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        key: const Key('export_custom_start_input'),
                        controller: _startCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Mulai (dd/MM/yyyy)',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        key: const Key('export_custom_end_input'),
                        controller: _endCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Akhir (dd/MM/yyyy)',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                      ),
                    ),
                  ],
                ),
              ] else ...[
                const SizedBox(height: 8),
                Text(
                  'Periode: ${formatDmyShort(_modalStart)} - ${formatDmyShort(_modalEnd)}',
                  style: GoogleFonts.poppins(fontSize: 12, color: _textMuted),
                ),
              ],
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: _borderColor),
                ),
                child: Wrap(
                  spacing: 16,
                  runSpacing: 6,
                  children: [
                    Text(
                      'Hadir: $hadirCount',
                      style: GoogleFonts.poppins(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: const Color(0xFF059669),
                      ),
                    ),
                    Text(
                      'Guru Pengganti: $subCount',
                      style: GoogleFonts.poppins(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: const Color(0xFFD97706),
                      ),
                    ),
                    Text(
                      'Tidak Hadir: $absentCount',
                      style: GoogleFonts.poppins(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: _dangerColor,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              Text(
                'Nama Berkas (Save Dialog)',
                style: GoogleFonts.poppins(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: _textDark,
                ),
              ),
              const SizedBox(height: 6),
              TextField(
                key: const Key('export_recap_filename_input'),
                controller: _fileCtrl,
                enabled: !_isExporting,
                style: GoogleFonts.poppins(fontSize: 12.5),
                decoration: const InputDecoration(
                  border: OutlineInputBorder(),
                  contentPadding: EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                ),
              ),
              if (_exportError != null) ...[
                const SizedBox(height: 8),
                Text(
                  _exportError!,
                  style: GoogleFonts.poppins(fontSize: 12, color: _dangerColor),
                ),
              ],
              const SizedBox(height: 18),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  OutlinedButton(
                    onPressed:
                        _isExporting ? null : () => Navigator.of(context).pop(),
                    child: const Text('Batal'),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton.icon(
                    key: const Key('confirm_export_recap_button'),
                    onPressed: _isExporting
                        ? null
                        : () async {
                            var start = _modalStart;
                            var end = _modalEnd;
                            if (_selectedRangePreset == 'Pilih rentang') {
                              final parsedStart = _parseDmy(_startCtrl.text);
                              final parsedEnd = _parseDmy(_endCtrl.text);
                              if (parsedStart == null || parsedEnd == null) {
                                setState(
                                  () =>
                                      _exportError = 'Rentang tanggal tidak valid',
                                );
                                return;
                              }
                              start = parsedStart;
                              end = parsedEnd;
                            }

                            setState(() {
                              _isExporting = true;
                              _exportError = null;
                            });
                            try {
                              final res = await widget.apiService.exportMyRecap(
                                startDate: start,
                                endDate: end,
                                statusFilter: widget.statusFilter,
                                saveFileName: _fileCtrl.text,
                                role: widget.role,
                              );
                              if (context.mounted) {
                                Navigator.of(context).pop(res);
                              }
                            } on MyTeachingAttendanceException catch (e) {
                              if (mounted) {
                                setState(() {
                                  _isExporting = false;
                                  _exportError = e.message;
                                });
                              }
                            } catch (e) {
                              if (mounted) {
                                setState(() {
                                  _isExporting = false;
                                  _exportError = e.toString();
                                });
                              }
                            }
                          },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _primaryBlue,
                      foregroundColor: Colors.white,
                    ),
                    icon: const Icon(Icons.download_rounded, size: 16),
                    label: const Text('Simpan Rekap'),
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
