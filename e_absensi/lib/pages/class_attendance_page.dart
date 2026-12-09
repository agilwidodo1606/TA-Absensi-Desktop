import 'dart:async';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../services/class_attendance_service.dart';
import '../widgets/app_sidebar.dart';
import '../widgets/master_data_navigator.dart';
import '../widgets/master_data_top_bar.dart';
import 'access_denied_page.dart';

/// Standalone entrypoint untuk pratinjau langsung Halaman Absensi Kelas:
/// `flutter run -d chrome -t lib/pages/class_attendance_page.dart`
void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const _StandaloneClassAttendanceApp());
}

class _StandaloneClassAttendanceApp extends StatelessWidget {
  const _StandaloneClassAttendanceApp();

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'E-Absensi - Daftar Absensi Kelas',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        textTheme: GoogleFonts.poppinsTextTheme(),
        scaffoldBackgroundColor: const Color(0xFFF5F6FA),
      ),
      home: ClassAttendancePage(
        apiService: DummyClassAttendanceApiService.shared,
      ),
    );
  }
}

/// Halaman 3 (Epic 5): Daftar Absensi Kelas & Modal Ubah Absensi.
///
/// Mengikuti desain tabel daftar absensi + modal ubah absensi + toast sukses
/// beserta seluruh aturan PRD:
/// - Judul dinamis sesuai role ("Absensi Siswa" untuk lintas kelas,
///   "Absensi Kelas — [Nama Kelas]" untuk Wali Kelas/Guru)
/// - Filter kelas hanya muncul untuk role lintas kelas
/// - Khusus Wali Kelas: badge "Absen Sekarang (Guru Tidak Hadir)" saat fallback
///   memenuhi syarat & badge peringatan Alpha ambang 3/5/9 di samping nama siswa
/// - Aturan ikon Ubah: disembunyikan jika ceklis milik guru lain; jika ceklis hari
///   sebelumnya oleh Guru, modal menampilkan "Hanya dapat diubah pada hari yang sama"
///   dan tombol Simpan non-aktif
/// - Race condition konflik -> banner kuning; baris terhapus -> "Data absensi tidak ditemukan"
/// - State loading baris skeleton & state kosong "Belum ada data absensi pada rentang tanggal ini"
class ClassAttendancePage extends StatefulWidget {
  final ClassAttendanceApiService apiService;
  final ClassAttendanceUserRole currentRole;
  final String assignedClass;
  final String currentTeacherId;
  final String currentUserName;
  final ValueChanged<String>? onSidebarNavigate;
  final VoidCallback? onTapExport;
  final ValueChanged<ClassAttendanceRow>? onTapFallbackAttendance;

  const ClassAttendancePage({
    super.key,
    required this.apiService,
    this.currentRole = ClassAttendanceUserRole.admin,
    this.assignedClass = 'X-1',
    this.currentTeacherId = 'teacher_1',
    this.currentUserName = 'Dedi Admin',
    this.onSidebarNavigate,
    this.onTapExport,
    this.onTapFallbackAttendance,
  });

  @override
  State<ClassAttendancePage> createState() => _ClassAttendancePageState();
}

class _ClassAttendancePageState extends State<ClassAttendancePage> {
  static const Color _bgColor = Color(0xFFF5F6FA);
  static const Color _borderColor = Color(0xFFE5E7EB);
  static const Color _textDark = Color(0xFF1E1B2E);
  static const Color _textMuted = Color(0xFF6B7280);
  static const Color _primaryIndigo = Color(0xFF4F46E5);
  static const Color _dangerColor = Color(0xFFDC2626);
  static const Color _successGreen = Color(0xFF10B981);

  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  final TextEditingController _searchCtrl = TextEditingController();

  late DateTime _startDate;
  late DateTime _endDate;
  String _selectedClass = 'X-1';
  AttendanceStatusOption? _selectedStatus;

  bool _isLoading = true;
  String? _errorMessage;
  String? _dateRangeError;
  ClassAttendanceQueryResult? _result;

  String? _successToastText;
  Timer? _toastTimer;

  DateTime get _todayReference {
    if (widget.apiService is DummyClassAttendanceApiService) {
      return DummyClassAttendanceApiService.defaultToday;
    }
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day);
  }

  @override
  void initState() {
    super.initState();
    _startDate = _todayReference;
    _endDate = _todayReference;
    if (widget.apiService is! DummyClassAttendanceApiService) {
      _selectedClass = 'Semua Kelas';
    } else {
      _selectedClass =
          widget.currentRole.isCrossClassRole ? 'X-1' : widget.assignedClass;
    }
    if (widget.currentRole.canAccess) {
      _loadAttendance();
    }
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    _toastTimer?.cancel();
    super.dispose();
  }

  Future<void> _loadAttendance() async {
    final err = DummyClassAttendanceApiService.validateDateRange(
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

    setState(() {
      _dateRangeError = null;
      _errorMessage = null;
      _isLoading = true;
    });

    try {
      final res = await widget.apiService.getClassAttendance(
        startDate: _startDate,
        endDate: _endDate,
        search: _searchCtrl.text,
        classFilter: _selectedClass == 'Semua Kelas' ? null : _selectedClass,
        statusFilter: _selectedStatus,
        role: widget.currentRole,
      );
      if (!mounted) return;
      setState(() {
        _result = res;
        _isLoading = false;
      });
    } on ClassAttendanceException catch (e) {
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

  void _showSuccessToast(String message) {
    _toastTimer?.cancel();
    setState(() => _successToastText = message);
    _toastTimer = Timer(const Duration(seconds: 4), () {
      if (!mounted) return;
      setState(() => _successToastText = null);
    });
  }

  Future<void> _openDateFilterDialog() async {
    final picked = await showDialog<({DateTime start, DateTime end})>(
      context: context,
      builder: (_) => _ClassAttendanceDateDialog(
        initialStart: _startDate,
        initialEnd: _endDate,
      ),
    );
    if (picked == null || !mounted) return;

    final err = DummyClassAttendanceApiService.validateDateRange(
      picked.start,
      picked.end,
    );
    setState(() {
      _startDate = picked.start;
      _endDate = picked.end;
      _dateRangeError = err;
    });

    if (err == null) {
      _loadAttendance();
    }
  }

  Future<void> _openEditModal(ClassAttendanceRow row) async {
    final today = _todayReference;
    final bool isSameDay = row.date.year == today.year &&
        row.date.month == today.month &&
        row.date.day == today.day;
    final bool isPreviousDayTeacherLock =
        widget.currentRole == ClassAttendanceUserRole.guruMapel &&
        (widget.apiService is DummyClassAttendanceApiService
            ? !(widget.apiService as DummyClassAttendanceApiService)
                .isSameDayAsToday(row.date)
            : !isSameDay);

    final updated = await showDialog<ClassAttendanceRow>(
      context: context,
      builder: (_) => _EditAttendanceModal(
        row: row,
        apiService: widget.apiService,
        role: widget.currentRole,
        currentTeacherId: widget.currentTeacherId,
        isPreviousDayLocked: isPreviousDayTeacherLock,
        onNeedReload: _loadAttendance,
      ),
    );

    if (updated == null || !mounted) return;
    _showSuccessToast('Absensi berhasil diubah');
    await _loadAttendance();
  }

  Future<void> _openDetailModal(ClassAttendanceRow row) async {
    await showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Padding(
            padding: const EdgeInsets.all(22),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.visibility_outlined,
                      size: 20,
                      color: _primaryIndigo,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Detail Absensi Siswa',
                        style: GoogleFonts.poppins(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w700,
                          color: _textDark,
                        ),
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
                Text(
                  row.studentName,
                  style: GoogleFonts.poppins(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: _textDark,
                  ),
                ),
                Text(
                  '${row.className} · ${formatShortIndoDayDate(row.date)} · Jam ke-${row.periodNumber} (${row.subjectName})',
                  style: GoogleFonts.poppins(fontSize: 12, color: _textMuted),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Text(
                      'Status: ',
                      style: GoogleFonts.poppins(
                        fontSize: 12.5,
                        color: _textMuted,
                      ),
                    ),
                    _buildStatusPill(row.status),
                    if (row.hasBeenEdited) ...[
                      const SizedBox(width: 8),
                      const Icon(
                        Icons.history_rounded,
                        size: 16,
                        color: _textMuted,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        'Pernah diubah',
                        style: GoogleFonts.poppins(
                          fontSize: 11.5,
                          color: _textMuted,
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 12),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF9FAFB),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: _borderColor),
                  ),
                  child: Text(
                    row.notes?.isNotEmpty == true
                        ? row.notes!
                        : 'Tidak ada catatan tambahan.',
                    style: GoogleFonts.poppins(
                      fontSize: 12.5,
                      color: _textDark,
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                Align(
                  alignment: Alignment.centerRight,
                  child: ElevatedButton(
                    onPressed: () => Navigator.of(ctx).pop(),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _primaryIndigo,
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

  void _handleTapFallback(ClassAttendanceRow row) {
    if (widget.onTapFallbackAttendance != null) {
      widget.onTapFallbackAttendance!(row);
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Membuka form checklist fallback untuk ${row.className} Jam ke-${row.periodNumber} (${row.subjectName}).',
          style: GoogleFonts.poppins(fontSize: 12.5),
        ),
        backgroundColor: const Color(0xFFD97706),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  void _handleExportTap() {
    if (widget.onTapExport != null) {
      widget.onTapExport!();
      return;
    }
    MasterDataNavigator.navigate(
      context,
      AppSidebar.menuRekapAbsensi,
      currentMenu: AppSidebar.menuAbsensiKelas,
    );
  }

  void _handleSidebarMenu(String menu) {
    if (menu == AppSidebar.menuAbsensiKelas) return;
    if (widget.onSidebarNavigate != null) {
      widget.onSidebarNavigate!(menu);
      return;
    }
    MasterDataNavigator.navigate(
      context,
      menu,
      currentMenu: AppSidebar.menuAbsensiKelas,
    );
  }

  String get _pageTitle {
    if (widget.currentRole.isCrossClassRole) {
      return 'Absensi Siswa';
    }
    return 'Absensi Kelas — ${widget.assignedClass}';
  }

  String get _dateButtonLabel {
    final sameDay = _startDate.year == _endDate.year &&
        _startDate.month == _endDate.month &&
        _startDate.day == _endDate.day;
    if (sameDay) {
      return formatShortIndoDayDate(_startDate);
    }
    return '${formatDmyCompact(_startDate)} - ${formatDmyCompact(_endDate)}';
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.currentRole.canAccess) {
      return AccessDeniedPage(
        customMessage:
            'Role "${widget.currentRole.badgeLabel}" tidak memiliki akses ke halaman Daftar Absensi Kelas.',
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
                  selectedMenu: AppSidebar.menuAbsensiKelas,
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
                        selectedMenu: AppSidebar.menuAbsensiKelas,
                        onSelectMenu: _handleSidebarMenu,
                      ),
                    ),
                  Expanded(
                    child: Column(
                      children: [
                        MasterDataTopBar(
                          isWide: isWide,
                          breadcrumbs: const ['Absensi', 'Daftar Absensi'],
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
                                _buildFilterRow(isCompact),
                                if (_dateRangeError != null) ...[
                                  const SizedBox(height: 10),
                                  _buildDateErrorBanner(_dateRangeError!),
                                ],
                                const SizedBox(height: 16),
                                _buildTableSection(isCompact),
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
              if (_successToastText != null)
                Positioned(
                  top: 76,
                  right: 24,
                  child: Material(
                    elevation: 6,
                    borderRadius: BorderRadius.circular(12),
                    color: const Color(0xFFECFDF5),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 11,
                      ),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: const Color(0xFFA7F3D0)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 24,
                            height: 24,
                            decoration: const BoxDecoration(
                              color: _successGreen,
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.check_rounded,
                              size: 15,
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Text(
                            _successToastText!,
                            style: GoogleFonts.poppins(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: const Color(0xFF065F46),
                            ),
                          ),
                          const SizedBox(width: 10),
                          InkWell(
                            onTap: () =>
                                setState(() => _successToastText = null),
                            child: const Icon(
                              Icons.close_rounded,
                              size: 16,
                              color: Color(0xFF047857),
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
    final title = Text(
      _pageTitle,
      style: GoogleFonts.poppins(
        fontSize: 22,
        fontWeight: FontWeight.w700,
        color: _textDark,
        letterSpacing: -0.2,
      ),
    );

    final controls = Wrap(
      spacing: 10,
      runSpacing: 10,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        InkWell(
          onTap: _openDateFilterDialog,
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
                  color: _primaryIndigo,
                ),
                const SizedBox(width: 8),
                Text(
                  _dateButtonLabel,
                  style: GoogleFonts.poppins(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w500,
                    color: _textDark,
                  ),
                ),
                const SizedBox(width: 6),
                const Icon(
                  Icons.keyboard_arrow_down_rounded,
                  size: 17,
                  color: _textMuted,
                ),
              ],
            ),
          ),
        ),
        ElevatedButton.icon(
          onPressed: _handleExportTap,
          icon: const Icon(Icons.download_rounded, size: 16),
          label: Text(
            'Export',
            style: GoogleFonts.poppins(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
            ),
          ),
          style: ElevatedButton.styleFrom(
            backgroundColor: _primaryIndigo,
            foregroundColor: Colors.white,
            elevation: 0,
            minimumSize: const Size(0, 38),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8),
            ),
          ),
        ),
      ],
    );

    if (isCompact) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          title,
          const SizedBox(height: 10),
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
        runSpacing: 10,
        children: [
          title,
          controls,
        ],
      ),
    );
  }

  Widget _buildFilterRow(bool isCompact) {
    final classes = _result?.availableClasses ?? const ['X-1', 'X-2'];
    final classOptions = ['Semua Kelas', ...classes];
    final currentClass =
        classOptions.contains(_selectedClass) ? _selectedClass : 'Semua Kelas';

    final searchField = SizedBox(
      height: 40,
      child: TextField(
        controller: _searchCtrl,
        onChanged: (_) => _loadAttendance(),
        style: GoogleFonts.poppins(fontSize: 12.5, color: _textDark),
        decoration: InputDecoration(
          hintText: 'Cari nama siswa...',
          hintStyle: GoogleFonts.poppins(fontSize: 12.5, color: _textMuted),
          filled: true,
          fillColor: Colors.white,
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
                    _loadAttendance();
                  },
                ),
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 12,
            vertical: 10,
          ),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: const BorderSide(color: _borderColor),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: const BorderSide(color: _borderColor),
          ),
        ),
      ),
    );

    final classDropdown = Container(
      height: 40,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: _borderColor),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: currentClass,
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
          items: classOptions
              .map(
                (c) => DropdownMenuItem<String>(
                  value: c,
                  child: Text(c == 'Semua Kelas' ? c : 'Kelas: $c'),
                ),
              )
              .toList(),
          onChanged: (value) {
            if (value == null) return;
            setState(() => _selectedClass = value);
            _loadAttendance();
          },
        ),
      ),
    );

    final statusDropdown = Container(
      height: 40,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: _borderColor),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: _selectedStatus?.label ?? 'Semua Status',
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
          items: [
            'Semua Status',
            ...AttendanceStatusOption.values.map((s) => s.label),
          ]
              .map(
                (s) => DropdownMenuItem<String>(
                  value: s,
                  child: Text(s),
                ),
              )
              .toList(),
          onChanged: (value) {
            setState(() {
              if (value == null || value == 'Semua Status') {
                _selectedStatus = null;
              } else {
                _selectedStatus = AttendanceStatusOption.values
                    .firstWhere((e) => e.label == value);
              }
            });
            _loadAttendance();
          },
        ),
      ),
    );

    if (isCompact) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          searchField,
          const SizedBox(height: 10),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              if (widget.currentRole.isCrossClassRole) classDropdown,
              statusDropdown,
            ],
          ),
        ],
      );
    }

    return Row(
      children: [
        Expanded(child: searchField),
        if (widget.currentRole.isCrossClassRole) ...[
          const SizedBox(width: 10),
          classDropdown,
        ],
        const SizedBox(width: 10),
        statusDropdown,
      ],
    );
  }

  Widget _buildDateErrorBanner(String message) {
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
          Text(
            message,
            style: GoogleFonts.poppins(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: _dangerColor,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTableSection(bool isCompact) {
    if (_isLoading) {
      return _buildSkeletonTable();
    }

    if (_errorMessage != null) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 64),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: _borderColor),
        ),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.wifi_off_rounded, size: 36, color: _dangerColor),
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
                onPressed: _loadAttendance,
                icon: const Icon(Icons.refresh_rounded, size: 16),
                label: Text(
                  'Coba Lagi',
                  style: GoogleFonts.poppins(fontWeight: FontWeight.w600),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: _primaryIndigo,
                  foregroundColor: Colors.white,
                ),
              ),
            ],
          ),
        ),
      );
    }

    final rows = _result?.rows ?? const <ClassAttendanceRow>[];
    if (rows.isEmpty) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 72),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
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
                  Icons.event_busy_outlined,
                  size: 24,
                  color: _textMuted,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                'Belum ada data absensi pada rentang tanggal ini',
                textAlign: TextAlign.center,
                style: GoogleFonts.poppins(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: _textDark,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _borderColor),
      ),
      child: isCompact
          ? _buildCompactAttendanceList(rows)
          : _buildDesktopAttendanceTable(rows),
    );
  }

  /// State loading berupa baris skeleton abu-abu (PRD Halaman 3).
  Widget _buildSkeletonTable() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _borderColor),
      ),
      child: Column(
        children: [
          for (int i = 0; i < 5; i++) ...[
            Row(
              children: [
                Container(
                  width: 24,
                  height: 14,
                  decoration: BoxDecoration(
                    color: const Color(0xFFE5E7EB),
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
                const SizedBox(width: 24),
                Expanded(
                  flex: 4,
                  child: Container(
                    height: 16,
                    decoration: BoxDecoration(
                      color: const Color(0xFFE5E7EB),
                      borderRadius: BorderRadius.circular(6),
                    ),
                  ),
                ),
                const SizedBox(width: 24),
                Expanded(
                  flex: 1,
                  child: Container(
                    height: 16,
                    decoration: BoxDecoration(
                      color: const Color(0xFFF3F4F6),
                      borderRadius: BorderRadius.circular(6),
                    ),
                  ),
                ),
                const SizedBox(width: 24),
                Container(
                  width: 84,
                  height: 24,
                  decoration: BoxDecoration(
                    color: const Color(0xFFF3F4F6),
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ],
            ),
            if (i < 4) const Divider(height: 26, color: Color(0xFFF3F4F6)),
          ],
        ],
      ),
    );
  }

  Widget _buildDesktopAttendanceTable(List<ClassAttendanceRow> rows) {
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
              SizedBox(width: 48, child: Text('NO', style: headerStyle)),
              Expanded(flex: 44, child: Text('NAMA SISWA', style: headerStyle)),
              Expanded(flex: 14, child: Text('KELAS', style: headerStyle)),
              Expanded(
                flex: 26,
                child: Center(child: Text('STATUS', style: headerStyle)),
              ),
              SizedBox(
                width: 80,
                child: Center(child: Text('AKSI', style: headerStyle)),
              ),
            ],
          ),
        ),
        const Divider(height: 1, color: _borderColor),
        for (int i = 0; i < rows.length; i++) ...[
          _buildDesktopRow(i + 1, rows[i]),
          if (i < rows.length - 1)
            const Divider(height: 1, color: Color(0xFFF3F4F6)),
        ],
      ],
    );
  }

  bool _canEditRow(ClassAttendanceRow row) {
    // Aturan PRD: Guru mencoba mengubah ceklis milik guru lain -> ikon Ubah tidak digambar sama sekali
    if (widget.currentRole == ClassAttendanceUserRole.guruMapel &&
        row.ownerTeacherId != widget.currentTeacherId) {
      return false;
    }
    return true;
  }

  Widget _buildDesktopRow(int rowNo, ClassAttendanceRow row) {
    final showAlphaWarning =
        widget.currentRole.isWaliKelas && row.showAlphaThresholdBadge;
    final showFallback = widget.currentRole.isWaliKelas && row.showFallbackBadge;
    final canEdit = _canEditRow(row);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          SizedBox(
            width: 48,
            child: Text(
              '$rowNo',
              style: GoogleFonts.poppins(fontSize: 12.5, color: _textMuted),
            ),
          ),
          Expanded(
            flex: 44,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      row.studentName,
                      style: GoogleFonts.poppins(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: _textDark,
                      ),
                    ),
                    if (showAlphaWarning)
                      _buildAlphaThresholdBadge(row.alphaAccumulationCount),
                    if (row.hasBeenEdited)
                      Tooltip(
                        message: 'Absensi pernah diubah',
                        child: Icon(
                          Icons.history_rounded,
                          size: 15,
                          color: _primaryIndigo.withValues(alpha: 0.85),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  'Jam ke-${row.periodNumber} · ${row.subjectName} (${row.timeRange})',
                  style: GoogleFonts.poppins(fontSize: 11, color: _textMuted),
                ),
              ],
            ),
          ),
          Expanded(
            flex: 14,
            child: Text(
              row.className,
              style: GoogleFonts.poppins(fontSize: 12.5, color: _textDark),
            ),
          ),
          Expanded(
            flex: 26,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _buildStatusPill(row.status),
                if (showFallback) ...[
                  const SizedBox(height: 6),
                  _buildFallbackBadge(row),
                ],
              ],
            ),
          ),
          SizedBox(
            width: 80,
            child: Center(
              child: PopupMenuButton<String>(
                tooltip: 'Aksi',
                icon: const Icon(
                  Icons.more_vert_rounded,
                  size: 18,
                  color: _textMuted,
                ),
                color: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                  side: const BorderSide(color: _borderColor),
                ),
                onSelected: (value) {
                  if (value == 'edit') {
                    _openEditModal(row);
                  } else if (value == 'detail') {
                    _openDetailModal(row);
                  }
                },
                itemBuilder: (_) => [
                  if (canEdit)
                    PopupMenuItem<String>(
                      value: 'edit',
                      child: Row(
                        children: [
                          const Icon(
                            Icons.edit_outlined,
                            size: 16,
                            color: _primaryIndigo,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            'Ubah Absensi',
                            style: GoogleFonts.poppins(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: _primaryIndigo,
                            ),
                          ),
                        ],
                      ),
                    ),
                  PopupMenuItem<String>(
                    value: 'detail',
                    child: Row(
                      children: [
                        const Icon(
                          Icons.visibility_outlined,
                          size: 16,
                          color: _textMuted,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'Lihat Detail',
                          style: GoogleFonts.poppins(
                            fontSize: 12.5,
                            color: _textDark,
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
    );
  }

  Widget _buildCompactAttendanceList(List<ClassAttendanceRow> rows) {
    return Padding(
      padding: const EdgeInsets.all(14),
      child: Column(
        children: [
          for (int i = 0; i < rows.length; i++) ...[
            _buildCompactRowCard(rows[i]),
            if (i < rows.length - 1) const SizedBox(height: 10),
          ],
        ],
      ),
    );
  }

  Widget _buildCompactRowCard(ClassAttendanceRow row) {
    final showAlphaWarning =
        widget.currentRole.isWaliKelas && row.showAlphaThresholdBadge;
    final showFallback = widget.currentRole.isWaliKelas && row.showFallbackBadge;
    final canEdit = _canEditRow(row);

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
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          row.studentName,
                          style: GoogleFonts.poppins(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: _textDark,
                          ),
                        ),
                        if (showAlphaWarning)
                          _buildAlphaThresholdBadge(row.alphaAccumulationCount),
                        if (row.hasBeenEdited)
                          const Icon(
                            Icons.history_rounded,
                            size: 14,
                            color: _primaryIndigo,
                          ),
                      ],
                    ),
                    Text(
                      '${row.className} · Jam ke-${row.periodNumber} · ${row.subjectName}',
                      style: GoogleFonts.poppins(
                        fontSize: 11,
                        color: _textMuted,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              _buildStatusPill(row.status),
            ],
          ),
          if (showFallback) ...[
            const SizedBox(height: 8),
            _buildFallbackBadge(row),
          ],
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              if (canEdit)
                OutlinedButton.icon(
                  onPressed: () => _openEditModal(row),
                  icon: const Icon(
                    Icons.edit_outlined,
                    size: 14,
                    color: _primaryIndigo,
                  ),
                  label: Text(
                    'Ubah Absensi',
                    style: GoogleFonts.poppins(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: _primaryIndigo,
                    ),
                  ),
                  style: OutlinedButton.styleFrom(
                    backgroundColor: Colors.white,
                    side: const BorderSide(color: Color(0xFFC7D2FE)),
                    minimumSize: Size.zero,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 7,
                    ),
                  ),
                ),
              OutlinedButton.icon(
                onPressed: () => _openDetailModal(row),
                icon: const Icon(
                  Icons.visibility_outlined,
                  size: 14,
                  color: _textMuted,
                ),
                label: Text(
                  'Lihat Detail',
                  style: GoogleFonts.poppins(
                    fontSize: 11.5,
                    color: _textDark,
                  ),
                ),
                style: OutlinedButton.styleFrom(
                  backgroundColor: Colors.white,
                  side: const BorderSide(color: _borderColor),
                  minimumSize: Size.zero,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 7,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildAlphaThresholdBadge(int alphaCount) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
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
            size: 12,
            color: Color(0xFFB45309),
          ),
          const SizedBox(width: 4),
          Text(
            '$alphaCount Alpha',
            style: GoogleFonts.poppins(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              color: const Color(0xFFB45309),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFallbackBadge(ClassAttendanceRow row) {
    return InkWell(
      onTap: () => _handleTapFallback(row),
      borderRadius: BorderRadius.circular(999),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
        decoration: BoxDecoration(
          color: const Color(0xFFFFF7ED),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: const Color(0xFFFDBA74)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.bolt_rounded,
              size: 13,
              color: Color(0xFFC2410C),
            ),
            const SizedBox(width: 4),
            Flexible(
              child: Text(
                'Absen Sekarang (Guru Tidak Hadir)',
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.poppins(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFFC2410C),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatusPill(AttendanceStatusOption status) {
    final ({Color bg, Color fg, IconData icon}) style =
        _statusStyleFor(status);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: style.bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(style.icon, size: 13, color: style.fg),
          const SizedBox(width: 5),
          Text(
            status.label,
            style: GoogleFonts.poppins(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: style.fg,
            ),
          ),
        ],
      ),
    );
  }

  ({Color bg, Color fg, IconData icon}) _statusStyleFor(
    AttendanceStatusOption status,
  ) {
    switch (status) {
      case AttendanceStatusOption.hadir:
        return (
          bg: const Color(0xFFDCFCE7),
          fg: const Color(0xFF15803D),
          icon: Icons.check_circle_rounded,
        );
      case AttendanceStatusOption.izin:
        return (
          bg: const Color(0xFFFEF3C7),
          fg: const Color(0xFFD97706),
          icon: Icons.schedule_rounded,
        );
      case AttendanceStatusOption.sakit:
        return (
          bg: const Color(0xFFFEE2E2),
          fg: const Color(0xFFDC2626),
          icon: Icons.medical_services_rounded,
        );
      case AttendanceStatusOption.alpha:
        return (
          bg: const Color(0xFFE0F2FE),
          fg: const Color(0xFF0284C7),
          icon: Icons.error_rounded,
        );
      case AttendanceStatusOption.dispensasi:
        return (
          bg: const Color(0xFFF3E8FF),
          fg: const Color(0xFF7E22CE),
          icon: Icons.badge_rounded,
        );
    }
  }
}

class _ClassAttendanceDateDialog extends StatefulWidget {
  final DateTime initialStart;
  final DateTime initialEnd;

  const _ClassAttendanceDateDialog({
    required this.initialStart,
    required this.initialEnd,
  });

  @override
  State<_ClassAttendanceDateDialog> createState() =>
      _ClassAttendanceDateDialogState();
}

class _ClassAttendanceDateDialogState
    extends State<_ClassAttendanceDateDialog> {
  static const Color _borderColor = Color(0xFFE5E7EB);
  static const Color _textDark = Color(0xFF1E1B2E);
  static const Color _textMuted = Color(0xFF6B7280);
  static const Color _primaryIndigo = Color(0xFF4F46E5);

  late final TextEditingController _startCtrl;
  late final TextEditingController _endCtrl;
  String? _formatErr;

  @override
  void initState() {
    super.initState();
    _startCtrl = TextEditingController(
      text: formatDmyCompact(widget.initialStart),
    );
    _endCtrl = TextEditingController(
      text: formatDmyCompact(widget.initialEnd),
    );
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
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 380),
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
                      'Filter Tanggal Absensi',
                      style: GoogleFonts.poppins(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: _textDark,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded, size: 18),
                    color: _textMuted,
                  ),
                ],
              ),
              const SizedBox(height: 12),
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
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: const BorderSide(color: _borderColor),
                  ),
                ),
              ),
              const SizedBox(height: 12),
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
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: const BorderSide(color: _borderColor),
                  ),
                ),
              ),
              if (_formatErr != null) ...[
                const SizedBox(height: 8),
                Text(
                  _formatErr!,
                  style: GoogleFonts.poppins(
                    fontSize: 11.5,
                    color: const Color(0xFFDC2626),
                  ),
                ),
              ],
              const SizedBox(height: 18),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  OutlinedButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: Text(
                      'Batal',
                      style: GoogleFonts.poppins(fontWeight: FontWeight.w600),
                    ),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton(
                    onPressed: () {
                      final s = _parseDmy(_startCtrl.text);
                      final e = _parseDmy(_endCtrl.text);
                      if (s == null || e == null) {
                        setState(
                          () => _formatErr = 'Format tanggal DD/MM/YYYY tidak valid',
                        );
                        return;
                      }
                      Navigator.of(context).pop((start: s, end: e));
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _primaryIndigo,
                      foregroundColor: Colors.white,
                    ),
                    child: Text(
                      'Terapkan',
                      style: GoogleFonts.poppins(fontWeight: FontWeight.w600),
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

class _EditAttendanceModal extends StatefulWidget {
  final ClassAttendanceRow row;
  final ClassAttendanceApiService apiService;
  final ClassAttendanceUserRole role;
  final String currentTeacherId;
  final bool isPreviousDayLocked;
  final VoidCallback onNeedReload;

  const _EditAttendanceModal({
    required this.row,
    required this.apiService,
    required this.role,
    required this.currentTeacherId,
    required this.isPreviousDayLocked,
    required this.onNeedReload,
  });

  @override
  State<_EditAttendanceModal> createState() => _EditAttendanceModalState();
}

class _EditAttendanceModalState extends State<_EditAttendanceModal> {
  static const Color _borderColor = Color(0xFFE5E7EB);
  static const Color _textDark = Color(0xFF1E1B2E);
  static const Color _textMuted = Color(0xFF6B7280);
  static const Color _primaryIndigo = Color(0xFF4F46E5);

  late AttendanceStatusOption _selectedStatus;
  late final TextEditingController _notesCtrl;

  bool _isSaving = false;
  bool _isNotFoundError = false;
  String? _conflictBannerMessage;

  @override
  void initState() {
    super.initState();
    _selectedStatus = widget.row.status;
    _notesCtrl = TextEditingController(text: widget.row.notes ?? '');
  }

  @override
  void dispose() {
    _notesCtrl.dispose();
    super.dispose();
  }

  Future<void> _submitSave() async {
    if (widget.isPreviousDayLocked || _isSaving) return;

    setState(() {
      _isSaving = true;
      _conflictBannerMessage = null;
    });

    try {
      final updated = await widget.apiService.updateAttendanceRow(
        rowId: widget.row.id,
        newStatus: _selectedStatus,
        notes: _notesCtrl.text,
        expectedVersion: widget.row.version,
        role: widget.role,
        currentTeacherId: widget.currentTeacherId,
      );
      if (!mounted) return;
      Navigator.of(context).pop(updated);
    } on ClassAttendanceException catch (e) {
      if (!mounted) return;
      setState(() {
        _isSaving = false;
        if (e.kind == ClassAttendanceUpdateErrorKind.notFound) {
          _isNotFoundError = true;
        } else {
          _conflictBannerMessage = e.message;
        }
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isSaving = false;
        _conflictBannerMessage = 'Gagal menyimpan perubahan absensi.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final row = widget.row;

    return Dialog(
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 440),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(22),
          child: _isNotFoundError
              ? Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.error_outline_rounded,
                      size: 40,
                      color: Color(0xFFDC2626),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Data absensi tidak ditemukan',
                      textAlign: TextAlign.center,
                      style: GoogleFonts.poppins(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: _textDark,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Baris absensi ini telah dihapus atau diperbarui oleh pihak lain.',
                      textAlign: TextAlign.center,
                      style: GoogleFonts.poppins(
                        fontSize: 12,
                        color: _textMuted,
                      ),
                    ),
                    const SizedBox(height: 18),
                    ElevatedButton(
                      onPressed: () {
                        Navigator.of(context).pop();
                        widget.onNeedReload();
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _primaryIndigo,
                        foregroundColor: Colors.white,
                      ),
                      child: Text(
                        'Muat Ulang',
                        style: GoogleFonts.poppins(fontWeight: FontWeight.w600),
                      ),
                    ),
                  ],
                )
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Padding(
                          padding: EdgeInsets.only(top: 2),
                          child: Icon(
                            Icons.edit_outlined,
                            size: 18,
                            color: _textDark,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Ubah Absensi — ${row.studentName}, ${formatDmyCompact(row.date)}, Jam ke-${row.periodNumber}',
                            style: GoogleFonts.poppins(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w700,
                              color: _textDark,
                            ),
                          ),
                        ),
                        IconButton(
                          onPressed:
                              _isSaving ? null : () => Navigator.of(context).pop(),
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
                    const SizedBox(height: 14),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 38,
                            height: 38,
                            decoration: const BoxDecoration(
                              color: Color(0xFFE2E8F0),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.person_outline_rounded,
                              size: 20,
                              color: Color(0xFF475569),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  row.studentName,
                                  style: GoogleFonts.poppins(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w700,
                                    color: _textDark,
                                  ),
                                ),
                                Text(
                                  '${row.className} · ${row.subjectName}',
                                  style: GoogleFonts.poppins(
                                    fontSize: 11.5,
                                    color: _textMuted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    SizedBox(
                      width: double.infinity,
                      child: Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 8,
                        runSpacing: 6,
                        children: [
                          Text(
                            'Status Sebelumnya',
                            style: GoogleFonts.poppins(
                              fontSize: 12,
                              color: _textMuted,
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF3F4F6),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              'Sebelumnya: ${row.status.label}',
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
                    const SizedBox(height: 14),
                    Text(
                      'Ubah Status',
                      style: GoogleFonts.poppins(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: _textDark,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final option in AttendanceStatusOption.values)
                          _buildStatusChip(option),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Text(
                      'Catatan (Opsional)',
                      style: GoogleFonts.poppins(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: _textDark,
                      ),
                    ),
                    const SizedBox(height: 6),
                    TextField(
                      controller: _notesCtrl,
                      maxLines: 3,
                      enabled: !widget.isPreviousDayLocked && !_isSaving,
                      style: GoogleFonts.poppins(fontSize: 12.5, color: _textDark),
                      decoration: InputDecoration(
                        hintText: 'Contoh: Dikonfirmasi lewat telepon orang tua',
                        hintStyle: GoogleFonts.poppins(
                          fontSize: 12,
                          color: _textMuted,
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
                    if (widget.isPreviousDayLocked) ...[
                      const SizedBox(height: 12),
                      _buildModalBanner(
                        'Hanya dapat diubah pada hari yang sama',
                        isWarning: true,
                      ),
                    ] else if (_conflictBannerMessage != null) ...[
                      const SizedBox(height: 12),
                      _buildModalBanner(
                        _conflictBannerMessage!,
                        isWarning: true,
                      ),
                    ],
                    const SizedBox(height: 18),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        OutlinedButton(
                          onPressed:
                              _isSaving ? null : () => Navigator.of(context).pop(),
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
                          onPressed:
                              (widget.isPreviousDayLocked || _isSaving)
                                  ? null
                                  : _submitSave,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: _primaryIndigo,
                            foregroundColor: Colors.white,
                            disabledBackgroundColor: const Color(0xFFC7D2FE),
                            disabledForegroundColor: Colors.white,
                            elevation: 0,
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

  Widget _buildModalBanner(String text, {required bool isWarning}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: isWarning ? const Color(0xFFFEFCE8) : const Color(0xFFFEF2F2),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: isWarning ? const Color(0xFFFDE047) : const Color(0xFFFECACA),
        ),
      ),
      child: Row(
        children: [
          Icon(
            Icons.warning_amber_rounded,
            size: 16,
            color:
                isWarning ? const Color(0xFFB45309) : const Color(0xFFDC2626),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: GoogleFonts.poppins(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: isWarning
                    ? const Color(0xFF92400E)
                    : const Color(0xFF991B1B),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatusChip(AttendanceStatusOption option) {
    final bool selected = _selectedStatus == option;
    final ({Color bg, Color fg, IconData icon}) palette = switch (option) {
      AttendanceStatusOption.hadir => (
          bg: const Color(0xFFDCFCE7),
          fg: const Color(0xFF15803D),
          icon: Icons.check_rounded,
        ),
      AttendanceStatusOption.izin => (
          bg: const Color(0xFFFEF3C7),
          fg: const Color(0xFFD97706),
          icon: Icons.schedule_rounded,
        ),
      AttendanceStatusOption.sakit => (
          bg: const Color(0xFFFEE2E2),
          fg: const Color(0xFFDC2626),
          icon: Icons.add_rounded,
        ),
      AttendanceStatusOption.alpha => (
          bg: const Color(0xFFE0F2FE),
          fg: const Color(0xFF0284C7),
          icon: Icons.priority_high_rounded,
        ),
      AttendanceStatusOption.dispensasi => (
          bg: const Color(0xFFF3E8FF),
          fg: const Color(0xFF7E22CE),
          icon: Icons.badge_outlined,
        ),
    };

    return InkWell(
      onTap: widget.isPreviousDayLocked || _isSaving
          ? null
          : () => setState(() => _selectedStatus = option),
      borderRadius: BorderRadius.circular(999),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
        decoration: BoxDecoration(
          color: palette.bg,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: selected ? palette.fg : Colors.transparent,
            width: 1.5,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(palette.icon, size: 13, color: palette.fg),
            const SizedBox(width: 5),
            Text(
              option.label,
              style: GoogleFonts.poppins(
                fontSize: 12,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                color: palette.fg,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
