import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../services/student_attendance_service.dart';
import '../widgets/app_sidebar.dart';
import '../widgets/master_data_navigator.dart';
import '../widgets/master_data_top_bar.dart';
import 'access_denied_page.dart';

/// Standalone entrypoint untuk pratinjau langsung Halaman Riwayat Absensi Saya:
/// `flutter run -d chrome -t lib/pages/my_attendance_history_page.dart`
void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const _StandaloneMyAttendanceApp());
}

class _StandaloneMyAttendanceApp extends StatelessWidget {
  const _StandaloneMyAttendanceApp();

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'E-Absensi - Riwayat Absensi Saya',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        textTheme: GoogleFonts.poppinsTextTheme(),
        scaffoldBackgroundColor: const Color(0xFFF5F6FA),
      ),
      home: MyAttendanceHistoryPage(
        apiService: DummyStudentAttendanceApiService.shared,
      ),
    );
  }
}

/// Halaman 4 (Epic 5): Riwayat Absensi Saya (Siswa, Siswa Inti — Mobile & Web).
///
/// Mengikuti desain 2-kolom desktop / 1-kolom mobile beserta aturan PRD:
/// - Widget "Sedang Izin/Sakit Hari Ini" (F5.9) di bagian atas (tanpa keterangan/bukti)
/// - Filter rentang tanggal & navigasi bulan
/// - Kalender ringkas berwarna per status per hari (dapat di-tap)
/// - Panel "Detail Absensi Harian" dengan ringkasan per jam dan rincian jadwal
/// - Pintasan tombol "Ajukan Izin/Sakit" menuju Halaman 6
/// - State kosong widget izin/sakit, state kosong rentang tanggal, & state error + "Coba Lagi"
class MyAttendanceHistoryPage extends StatefulWidget {
  final StudentAttendanceApiService apiService;
  final MyAttendanceUserRole currentRole;
  final String currentUserName;
  final ValueChanged<String>? onSidebarNavigate;
  final VoidCallback? onTapRequestLeave;

  const MyAttendanceHistoryPage({
    super.key,
    required this.apiService,
    this.currentRole = MyAttendanceUserRole.siswa,
    this.currentUserName = 'Ahmad Fauzan Ramadhan',
    this.onSidebarNavigate,
    this.onTapRequestLeave,
  });

  @override
  State<MyAttendanceHistoryPage> createState() =>
      _MyAttendanceHistoryPageState();
}

enum _QuickRangePreset {
  october2024,
  september2024,
  november2024,
  last7Days,
  custom,
}

class _MyAttendanceHistoryPageState extends State<MyAttendanceHistoryPage> {
  static const Color _pageBg = Color(0xFFF5F6FA);
  static const Color _borderColor = Color(0xFFE5E7EB);
  static const Color _textDark = Color(0xFF1E1B2E);
  static const Color _textMuted = Color(0xFF6B7280);
  static const Color _textSubtle = Color(0xFF9CA3AF);
  static const Color _ctaDarkBg = Color(0xFF1E1B2E);
  static const Color _primaryBlue = Color(0xFF2563EB);
  static const Color _softBlueBg = Color(0xFFEFF6FF);
  static const Color _softBlueBorder = Color(0xFFDBEAFE);

  // Warna status sesuai Prinsip 3 & desain kalender
  static const Color _hadirColor = Color(0xFF0D9488);
  static const Color _hadirBg = Color(0xFFECFDF5);
  static const Color _izinSakitColor = Color(0xFF4F46E5);
  static const Color _izinSakitBg = Color(0xFFEEF2FF);
  static const Color _alphaColor = Color(0xFFDC2626);
  static const Color _alphaBg = Color(0xFFFEF2F2);
  static const Color _dispensasiColor = Color(0xFF334155);
  static const Color _dispensasiBg = Color(0xFFF1F5F9);

  late DateTime _startDate;
  late DateTime _endDate;
  late DateTime _displayedMonth;
  late DateTime _selectedDate;
  _QuickRangePreset _selectedPreset = _QuickRangePreset.october2024;

  bool _isLoading = true;
  String? _errorMessage;
  StudentAttendanceOverview? _overview;

  bool get _canAccessPage =>
      widget.currentRole.isStudentRole ||
      widget.currentRole == MyAttendanceUserRole.admin;

  @override
  void initState() {
    super.initState();
    _initDefaultPeriod();
    if (_canAccessPage) {
      _loadAttendance();
    } else {
      _isLoading = false;
    }
  }

  void _initDefaultPeriod() {
    if (widget.apiService is DummyStudentAttendanceApiService) {
      _startDate = DateTime(2024, 10, 1);
      _endDate = DateTime(2024, 10, 31);
      _displayedMonth = DateTime(2024, 10, 1);
      _selectedDate = DummyStudentAttendanceApiService.defaultTodayReference;
      _selectedPreset = _QuickRangePreset.october2024;
    } else {
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      _startDate = DateTime(now.year, now.month, 1);
      _endDate = DateTime(now.year, now.month + 1, 0);
      _displayedMonth = DateTime(now.year, now.month, 1);
      _selectedDate = today;
      _selectedPreset = _QuickRangePreset.custom;
    }
  }

  Future<void> _loadAttendance() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final result = await widget.apiService.getMyAttendance(
        startDate: _startDate,
        endDate: _endDate,
      );
      if (!mounted) return;
      setState(() {
        _overview = result;
        _isLoading = false;
        if (!result.dailyRecords.containsKey(_selectedDate) &&
            result.dailyRecords.isNotEmpty) {
          _selectedDate = result.dailyRecords.keys.first;
        }
      });
    } on StudentAttendanceException catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _errorMessage = e.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _errorMessage = 'Gagal memuat data. Coba lagi.';
      });
    }
  }

  Future<void> _pickDateRange() async {
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2023, 1, 1),
      lastDate: DateTime(2028, 12, 31),
      initialDateRange: DateTimeRange(start: _startDate, end: _endDate),
      helpText: 'Pilih Rentang Tanggal Absensi',
      saveText: 'Pilih',
    );
    if (picked == null || !mounted) return;
    setState(() {
      _startDate = DateTime(
        picked.start.year,
        picked.start.month,
        picked.start.day,
      );
      _endDate = DateTime(picked.end.year, picked.end.month, picked.end.day);
      _displayedMonth = DateTime(_startDate.year, _startDate.month, 1);
      _selectedDate = _startDate;
      _selectedPreset = _QuickRangePreset.custom;
    });
  }

  void _selectPreset(_QuickRangePreset preset) {
    setState(() {
      _selectedPreset = preset;
      switch (preset) {
        case _QuickRangePreset.october2024:
          _startDate = DateTime(2024, 10, 1);
          _endDate = DateTime(2024, 10, 31);
          _displayedMonth = DateTime(2024, 10, 1);
          _selectedDate = DummyStudentAttendanceApiService.defaultTodayReference;
          break;
        case _QuickRangePreset.september2024:
          _startDate = DateTime(2024, 9, 1);
          _endDate = DateTime(2024, 9, 30);
          _displayedMonth = DateTime(2024, 9, 1);
          _selectedDate = DateTime(2024, 9, 1);
          break;
        case _QuickRangePreset.november2024:
          _startDate = DateTime(2024, 11, 1);
          _endDate = DateTime(2024, 11, 30);
          _displayedMonth = DateTime(2024, 11, 1);
          _selectedDate = DateTime(2024, 11, 1);
          break;
        case _QuickRangePreset.last7Days:
          final ref = DummyStudentAttendanceApiService.defaultTodayReference;
          _startDate = ref.subtract(const Duration(days: 6));
          _endDate = ref;
          _displayedMonth = DateTime(ref.year, ref.month, 1);
          _selectedDate = ref;
          break;
        case _QuickRangePreset.custom:
          break;
      }
    });
    if (preset != _QuickRangePreset.custom) {
      _loadAttendance();
    }
  }

  void _shiftMonth(int delta) {
    final targetMonth = DateTime(
      _displayedMonth.year,
      _displayedMonth.month + delta,
      1,
    );
    final lastDay = DateTime(targetMonth.year, targetMonth.month + 1, 0);
    setState(() {
      _displayedMonth = targetMonth;
      _startDate = targetMonth;
      _endDate = lastDay;
      _selectedDate = targetMonth.year == 2024 && targetMonth.month == 10
          ? DummyStudentAttendanceApiService.defaultTodayReference
          : targetMonth;
      if (targetMonth.year == 2024 && targetMonth.month == 10) {
        _selectedPreset = _QuickRangePreset.october2024;
      } else if (targetMonth.year == 2024 && targetMonth.month == 9) {
        _selectedPreset = _QuickRangePreset.september2024;
      } else if (targetMonth.year == 2024 && targetMonth.month == 11) {
        _selectedPreset = _QuickRangePreset.november2024;
      } else {
        _selectedPreset = _QuickRangePreset.custom;
      }
    });
    _loadAttendance();
  }

  void _resetFilters() {
    setState(() => _initDefaultPeriod());
    _loadAttendance();
  }

  void _openRequestLeave() {
    if (widget.onTapRequestLeave != null) {
      widget.onTapRequestLeave!();
      return;
    }
    Navigator.push(
      context,
      MaterialPageRoute(
        settings: const RouteSettings(name: '/ajukan-izin'),
        builder: (_) => const _LeaveRequestShortcutPage(),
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
    if (!_canAccessPage) {
      return AccessDeniedPage(
        customMessage:
            'Role "${widget.currentRole.badgeLabel}" tidak memiliki akses ke halaman Riwayat Absensi Saya.',
        onBackToDashboard: Navigator.canPop(context)
            ? () => Navigator.of(context).pop()
            : null,
      );
    }

    final hideSidebar = EmbeddedSidebarScope.isEmbedded(context);

    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth >= 960;
        final isCompact = constraints.maxWidth < 720;

        return Scaffold(
          backgroundColor: _pageBg,
          drawer: (isWide || hideSidebar)
              ? null
              : AppSidebarDrawer(
                  selectedMenu: AppSidebar.menuRekapAbsensi,
                  onSelectMenu: _handleSidebarMenu,
                ),
          body: Row(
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
                      breadcrumbs: const ['Rekap absensi', 'Riwayat Absensi Saya'],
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
                            _buildPageTitleAndAction(isCompact),
                            const SizedBox(height: 16),

                            _buildClassmatesLeaveTodayCard(isCompact),
                            const SizedBox(height: 14),

                            _buildFilterBar(isWide, isCompact),
                            const SizedBox(height: 18),

                            _buildBodySection(isWide, isCompact),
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

  Widget _buildPageTitleAndAction(bool isCompact) {
    final title = Text(
      'Riwayat Absensi Saya',
      style: GoogleFonts.poppins(
        fontSize: 22,
        fontWeight: FontWeight.w700,
        color: _textDark,
        letterSpacing: -0.2,
      ),
    );

    final actionButton = ElevatedButton.icon(
      onPressed: _openRequestLeave,
      icon: const Icon(
        Icons.add_circle_outline_rounded,
        size: 16,
        color: Colors.white,
      ),
      label: Text(
        'Ajukan Izin/Sakit',
        style: GoogleFonts.poppins(
          fontSize: 12.5,
          fontWeight: FontWeight.w600,
          color: Colors.white,
        ),
      ),
      style: ElevatedButton.styleFrom(
        backgroundColor: _ctaDarkBg,
        foregroundColor: Colors.white,
        elevation: 0,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
        ),
      ),
    );

    if (isCompact) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          title,
          const SizedBox(height: 10),
          actionButton,
        ],
      );
    }

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        title,
        actionButton,
      ],
    );
  }

  /// Widget "Sedang Izin/Sakit Hari Ini" (F5.9):
  /// Nama teman sekelas + jenis + badge status, TANPA keterangan atau bukti.
  Widget _buildClassmatesLeaveTodayCard(bool isCompact) {
    final leaves = _overview?.classmatesOnLeaveToday ?? const [];
    final refDate = _overview?.todayReference ??
        DummyStudentAttendanceApiService.defaultTodayReference;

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
          Wrap(
            spacing: 10,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            alignment: WrapAlignment.spaceBetween,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Container(
                    width: 24,
                    height: 24,
                    decoration: BoxDecoration(
                      color: _softBlueBg,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: const Icon(
                      Icons.people_outline_rounded,
                      size: 15,
                      color: _primaryBlue,
                    ),
                  ),
                  Text(
                    'Sedang Izin/Sakit Hari Ini',
                    style: GoogleFonts.poppins(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: _textDark,
                    ),
                  ),
                  if (!_isLoading)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: _softBlueBg,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        '${leaves.length} Teman Sekelas',
                        style: GoogleFonts.poppins(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: _primaryBlue,
                        ),
                      ),
                    ),
                ],
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.event_note_outlined,
                    size: 14,
                    color: _textMuted,
                  ),
                  const SizedBox(width: 5),
                  Text(
                    formatIndonesianFullDate(refDate),
                    style: GoogleFonts.poppins(
                      fontSize: 11.5,
                      color: _textMuted,
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 12),

          if (_isLoading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 8),
              child: LinearProgressIndicator(minHeight: 3),
            )
          else if (leaves.isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: _borderColor),
              ),
              child: Center(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.info_outline_rounded,
                      size: 16,
                      color: _textMuted,
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        'Tidak ada pengajuan izin/sakit hari ini',
                        textAlign: TextAlign.center,
                        style: GoogleFonts.poppins(
                          fontSize: 12.5,
                          color: _textMuted,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            )
          else if (isCompact)
            Column(
              children: [
                for (int i = 0; i < leaves.length; i++) ...[
                  _buildClassmateMiniTile(leaves[i]),
                  if (i < leaves.length - 1) const SizedBox(height: 8),
                ],
              ],
            )
          else
            Row(
              children: [
                for (int i = 0; i < leaves.length; i++) ...[
                  Expanded(child: _buildClassmateMiniTile(leaves[i])),
                  if (i < leaves.length - 1) const SizedBox(width: 12),
                ],
              ],
            ),
        ],
      ),
    );
  }

  Widget _buildClassmateMiniTile(ClassmateLeaveToday classmate) {
    final isSick = classmate.leaveType.toLowerCase() == 'sakit';
    final badgeBg = isSick ? _dispensasiBg : _izinSakitBg;
    final badgeFg = isSick ? _dispensasiColor : _izinSakitColor;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFFF9FAFB),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: _borderColor),
      ),
      child: Row(
        children: [
          Container(
            width: 32,
            height: 32,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: const Color(0xFFE5E7EB).withValues(alpha: 0.7),
              shape: BoxShape.circle,
            ),
            child: Text(
              classmate.initials,
              style: GoogleFonts.poppins(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: _textDark,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              classmate.name,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.poppins(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: _textDark,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
            decoration: BoxDecoration(
              color: badgeBg,
              borderRadius: BorderRadius.circular(999),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 6,
                  height: 6,
                  decoration: BoxDecoration(
                    color: badgeFg,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 5),
                Text(
                  classmate.leaveType,
                  style: GoogleFonts.poppins(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: badgeFg,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterBar(bool isWide, bool isCompact) {
    final rangeButton = InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: _pickDateRange,
      child: Container(
        height: 38,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: const Color(0xFFF9FAFB),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: _borderColor),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.calendar_today_outlined,
              size: 14,
              color: _textMuted,
            ),
            const SizedBox(width: 8),
            Text(
              '${formatDateDdMmYyyy(_startDate)} - ${formatDateDdMmYyyy(_endDate)}',
              style: GoogleFonts.poppins(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: _textDark,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
      ),
    );

    final presetDropdown = Container(
      height: 38,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: _borderColor),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<_QuickRangePreset>(
          value: _selectedPreset,
          icon: const Icon(
            Icons.keyboard_arrow_down_rounded,
            size: 16,
            color: _textMuted,
          ),
          style: GoogleFonts.poppins(
            fontSize: 12,
            fontWeight: FontWeight.w500,
            color: _textDark,
          ),
          items: const [
            DropdownMenuItem(
              value: _QuickRangePreset.october2024,
              child: Text('Bulan Ini (Oktober 2024)'),
            ),
            DropdownMenuItem(
              value: _QuickRangePreset.september2024,
              child: Text('September 2024'),
            ),
            DropdownMenuItem(
              value: _QuickRangePreset.november2024,
              child: Text('November 2024'),
            ),
            DropdownMenuItem(
              value: _QuickRangePreset.last7Days,
              child: Text('7 Hari Terakhir'),
            ),
            DropdownMenuItem(
              value: _QuickRangePreset.custom,
              child: Text('Rentang Kustom'),
            ),
          ],
          onChanged: (val) {
            if (val != null) _selectPreset(val);
          },
        ),
      ),
    );

    final applyBtn = OutlinedButton(
      onPressed: _loadAttendance,
      style: OutlinedButton.styleFrom(
        backgroundColor: _softBlueBg,
        foregroundColor: _primaryBlue,
        side: const BorderSide(color: _softBlueBorder),
        minimumSize: const Size(0, 38),
        padding: const EdgeInsets.symmetric(horizontal: 14),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
      child: Text(
        'Terapkan Filter',
        style: GoogleFonts.poppins(fontSize: 12, fontWeight: FontWeight.w600),
      ),
    );

    final resetBtn = TextButton(
      onPressed: _resetFilters,
      style: TextButton.styleFrom(
        foregroundColor: _textMuted,
        minimumSize: const Size(0, 38),
        padding: const EdgeInsets.symmetric(horizontal: 10),
      ),
      child: Text(
        'Reset',
        style: GoogleFonts.poppins(fontSize: 12, fontWeight: FontWeight.w500),
      ),
    );

    final monthNav = Wrap(
      spacing: 8,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Container(
          height: 36,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: _borderColor),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                tooltip: 'Bulan Sebelumnya',
                onPressed: () => _shiftMonth(-1),
                icon: const Icon(Icons.chevron_left_rounded, size: 18),
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 32, minHeight: 36),
                color: _textMuted,
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Text(
                  formatIndonesianMonthYear(_displayedMonth),
                  style: GoogleFonts.poppins(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: _textDark,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Bulan Berikutnya',
                onPressed: () => _shiftMonth(1),
                icon: const Icon(Icons.chevron_right_rounded, size: 18),
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 32, minHeight: 36),
                color: _textMuted,
              ),
            ],
          ),
        ),
        OutlinedButton(
          onPressed: _resetFilters,
          style: OutlinedButton.styleFrom(
            backgroundColor: Colors.white,
            foregroundColor: _textDark,
            side: const BorderSide(color: _borderColor),
            minimumSize: const Size(0, 36),
            padding: const EdgeInsets.symmetric(horizontal: 12),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8),
            ),
          ),
          child: Text(
            'Hari Ini',
            style: GoogleFonts.poppins(
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _borderColor),
      ),
      child: isWide
          ? Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Flexible(
                  child: Wrap(
                    spacing: 10,
                    runSpacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      rangeButton,
                      presetDropdown,
                      applyBtn,
                      resetBtn,
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                monthNav,
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    rangeButton,
                    presetDropdown,
                    applyBtn,
                    resetBtn,
                  ],
                ),
                const SizedBox(height: 10),
                monthNav,
              ],
            ),
    );
  }

  Widget _buildBodySection(bool isWide, bool isCompact) {
    if (_isLoading) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 80),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: _borderColor),
        ),
        child: const Center(child: CircularProgressIndicator()),
      );
    }

    if (_errorMessage != null) {
      return _buildTwoColumnBody(
        isWide: isWide,
        left: _buildCalendarErrorCard(isWide),
        right: _buildDailyDetailStatusCard(
          isWide: isWide,
          iconBg: const Color(0xFFFEFCE8),
          icon: Icons.schedule_rounded,
          iconColor: const Color(0xFFD97706),
          title: 'Ringkasan Absensi Gagal Ditampilkan',
          subtitle:
              'Informasi kehadiran hari ini belum berhasil dimuat. Silakan coba kembali.',
        ),
      );
    }

    final overview = _overview;
    if (overview == null || !overview.hasAnyAttendanceData) {
      return _buildTwoColumnBody(
        isWide: isWide,
        left: _buildCalendarEmptyCard(isWide),
        right: _buildDailyDetailStatusCard(
          isWide: isWide,
          iconBg: const Color(0xFFF3F4F6),
          icon: Icons.description_outlined,
          iconColor: _textMuted,
          title: 'Tidak ada ringkasan absensi',
          subtitle: 'Tidak ada data absensi yang tercatat untuk hari ini.',
        ),
      );
    }

    return _buildTwoColumnBody(
      isWide: isWide,
      left: _buildCalendarCard(overview),
      right: _buildDailyDetailCard(overview),
    );
  }

  Widget _buildTwoColumnBody({
    required bool isWide,
    required Widget left,
    required Widget right,
  }) {
    if (isWide) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(flex: 11, child: left),
          const SizedBox(width: 18),
          Expanded(flex: 9, child: right),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        left,
        const SizedBox(height: 16),
        right,
      ],
    );
  }

  Widget _buildCalendarErrorCard(bool isWide) {
    return Container(
      width: double.infinity,
      constraints: BoxConstraints(minHeight: isWide ? 380 : 240),
      padding: EdgeInsets.symmetric(
        horizontal: 24,
        vertical: isWide ? 64 : 40,
      ),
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
                color: _alphaColor,
              ),
            ),
            const SizedBox(height: 14),
            Text(
              _errorMessage ?? 'Gagal memuat data. Coba lagi.',
              textAlign: TextAlign.center,
              style: GoogleFonts.poppins(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: _textDark,
              ),
            ),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              onPressed: _loadAttendance,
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
                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 11,
                ),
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

  Widget _buildCalendarEmptyCard(bool isWide) {
    return Container(
      width: double.infinity,
      constraints: BoxConstraints(minHeight: isWide ? 380 : 240),
      padding: EdgeInsets.symmetric(
        horizontal: 24,
        vertical: isWide ? 64 : 40,
      ),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _borderColor),
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 380),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: const Color(0xFFF3F4F6),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.calendar_today_outlined,
                  size: 20,
                  color: _textMuted,
                ),
              ),
              const SizedBox(height: 14),
              Text(
                'Belum ada data absensi pada rentang tanggal ini',
                textAlign: TextAlign.center,
                style: GoogleFonts.poppins(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: _textDark,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Belum ada jadwal berjalan pada rentang tanggal tersebut. Silakan pilih rentang tanggal atau bulan lain untuk melihat riwayat kehadiran.',
                textAlign: TextAlign.center,
                style: GoogleFonts.poppins(
                  fontSize: 12,
                  color: _textMuted,
                  height: 1.5,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDailyDetailStatusCard({
    required bool isWide,
    required Color iconBg,
    required IconData icon,
    required Color iconColor,
    required String title,
    required String subtitle,
  }) {
    return Container(
      width: double.infinity,
      constraints: BoxConstraints(minHeight: isWide ? 380 : 240),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildDailyDetailHeader(_selectedDate),
          SizedBox(height: isWide ? 76 : 32),
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 280),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: iconBg,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(icon, size: 20, color: iconColor),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    title,
                    textAlign: TextAlign.center,
                    style: GoogleFonts.poppins(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: _textDark,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    subtitle,
                    textAlign: TextAlign.center,
                    style: GoogleFonts.poppins(
                      fontSize: 11.5,
                      color: _textMuted,
                      height: 1.45,
                    ),
                  ),
                ],
              ),
            ),
          ),
          SizedBox(height: isWide ? 48 : 24),
        ],
      ),
    );
  }

  Widget _buildCalendarCard(StudentAttendanceOverview overview) {
    final firstDay = DateTime(_displayedMonth.year, _displayedMonth.month, 1);
    final daysInMonth =
        DateTime(_displayedMonth.year, _displayedMonth.month + 1, 0).day;
    final leadingEmpty = firstDay.weekday - 1; // Senin = 0 .. Minggu = 6
    final totalCells = ((leadingEmpty + daysInMonth + 6) ~/ 7) * 7;

    const weekDayHeaders = ['SEN', 'SEL', 'RAB', 'KAM', 'JUM', 'SAB', 'MIN'];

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
          // Baris Legenda Status sesuai desain & Prinsip 3
          Wrap(
            spacing: 14,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                'LEGENDA STATUS:',
                style: GoogleFonts.poppins(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                  color: _textMuted,
                ),
              ),
              _buildLegendDot('Hadir Penuh', _hadirColor),
              _buildLegendDot('Izin/Sakit', _izinSakitColor),
              _buildLegendDot('Alpha', _alphaColor),
              _buildLegendDot('Dispensasi', _dispensasiColor),
            ],
          ),
          const SizedBox(height: 14),

          // Header hari SEN..MIN
          Row(
            children: [
              for (int i = 0; i < weekDayHeaders.length; i++)
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Text(
                      weekDayHeaders[i],
                      textAlign: TextAlign.center,
                      style: GoogleFonts.poppins(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: i >= 5 ? _alphaColor : _textMuted,
                      ),
                    ),
                  ),
                ),
            ],
          ),

          // Grid Mingguan
          for (int rowStart = 0; rowStart < totalCells; rowStart += 7) ...[
            Row(
              children: [
                for (int col = 0; col < 7; col++)
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.all(3),
                      child: _buildCalendarCell(
                        dayNumber: (rowStart + col) - leadingEmpty + 1,
                        daysInMonth: daysInMonth,
                        weekdayIndex: col,
                        overview: overview,
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildLegendDot(String label, Color color) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 7,
          height: 7,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 5),
        Text(
          label,
          style: GoogleFonts.poppins(
            fontSize: 11,
            fontWeight: FontWeight.w500,
            color: _textDark,
          ),
        ),
      ],
    );
  }

  Widget _buildCalendarCell({
    required int dayNumber,
    required int daysInMonth,
    required int weekdayIndex,
    required StudentAttendanceOverview overview,
  }) {
    if (dayNumber < 1 || dayNumber > daysInMonth) {
      return Container(
        height: 62,
        decoration: BoxDecoration(
          color: const Color(0xFFFAFAFC),
          borderRadius: BorderRadius.circular(8),
        ),
      );
    }

    final cellDate = DateTime(_displayedMonth.year, _displayedMonth.month, dayNumber);
    final record = overview.dailyRecords[cellDate];
    final status = record?.status ??
        (weekdayIndex >= 5
            ? DailyAttendanceStatus.libur
            : DailyAttendanceStatus.mendatang);

    final isSelected = _selectedDate.year == cellDate.year &&
        _selectedDate.month == cellDate.month &&
        _selectedDate.day == cellDate.day;

    Color dotColor = _textSubtle;
    String shortLabel = '';
    Color labelColor = _textMuted;

    switch (status) {
      case DailyAttendanceStatus.hadirPenuh:
        dotColor = _hadirColor;
        shortLabel = 'Hadir';
        labelColor = _hadirColor;
        break;
      case DailyAttendanceStatus.izinSakit:
        dotColor = _izinSakitColor;
        final isSick = record?.sessions
                .any((s) => s.status == SessionAttendanceStatus.sakit) ??
            false;
        shortLabel = isSick ? 'Sakit' : 'Izin';
        labelColor = _izinSakitColor;
        break;
      case DailyAttendanceStatus.alpha:
        dotColor = _alphaColor;
        shortLabel = (record != null && record.hadirCount > 0) ? 'Hadir' : 'Alpha';
        labelColor = (record != null && record.hadirCount > 0)
            ? _hadirColor
            : _alphaColor;
        break;
      case DailyAttendanceStatus.dispensasi:
        dotColor = _dispensasiColor;
        shortLabel = 'Dispen';
        labelColor = _dispensasiColor;
        break;
      case DailyAttendanceStatus.libur:
        shortLabel = weekdayIndex == 6 ? 'Minggu' : 'Libur';
        labelColor = const Color(0xFFEF9A9A);
        break;
      case DailyAttendanceStatus.mendatang:
        shortLabel = 'Mendatang';
        labelColor = _textSubtle;
        break;
    }

    final showDot = status == DailyAttendanceStatus.hadirPenuh ||
        status == DailyAttendanceStatus.izinSakit ||
        status == DailyAttendanceStatus.alpha ||
        status == DailyAttendanceStatus.dispensasi;

    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: () => setState(() => _selectedDate = cellDate),
      child: Container(
        height: 62,
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected
              ? _softBlueBg
              : (status == DailyAttendanceStatus.libur ||
                      status == DailyAttendanceStatus.mendatang
                  ? const Color(0xFFF9FAFB)
                  : Colors.white),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: isSelected ? const Color(0xFF3B82F6) : _borderColor,
            width: isSelected ? 1.5 : 1,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Container(
                      padding: EdgeInsets.symmetric(
                        horizontal: isSelected ? 5 : 0,
                        vertical: isSelected ? 1 : 0,
                      ),
                      decoration: isSelected
                          ? BoxDecoration(
                              color: _primaryBlue,
                              borderRadius: BorderRadius.circular(5),
                            )
                          : null,
                      child: Text(
                        '$dayNumber',
                        style: GoogleFonts.poppins(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: isSelected
                              ? Colors.white
                              : (weekdayIndex >= 5 ? _alphaColor : _textDark),
                        ),
                      ),
                    ),
                  ),
                ),
                if (isSelected)
                  const Icon(
                    Icons.check_circle_outline_rounded,
                    size: 12,
                    color: _primaryBlue,
                  )
                else if (showDot)
                  Container(
                    width: 6,
                    height: 6,
                    decoration: BoxDecoration(
                      color: dotColor,
                      shape: BoxShape.circle,
                    ),
                  ),
              ],
            ),
            Align(
              alignment: Alignment.bottomRight,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.bottomRight,
                child: Text(
                  shortLabel,
                  style: GoogleFonts.poppins(
                    fontSize: 9.5,
                    fontWeight: FontWeight.w600,
                    color: labelColor,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDailyDetailHeader(DateTime date) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(
          child: Row(
            children: [
              const Icon(
                Icons.date_range_outlined,
                size: 18,
                color: _textDark,
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  'Detail Absensi Harian',
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.poppins(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                    color: _textDark,
                  ),
                ),
              ),
            ],
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
          decoration: BoxDecoration(
            color: const Color(0xFFEEF2FF),
            borderRadius: BorderRadius.circular(999),
          ),
          child: Text(
            formatIndonesianShortDate(date),
            style: GoogleFonts.poppins(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: const Color(0xFF475569),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildDailyDetailCard(StudentAttendanceOverview overview) {
    final record = overview.dailyRecords[_selectedDate] ??
        DailyAttendanceRecord(
          date: _selectedDate,
          status: _selectedDate.weekday >= 6
              ? DailyAttendanceStatus.libur
              : DailyAttendanceStatus.mendatang,
        );

    final sessions = record.sessions;
    final total = record.totalSessions;
    final izinSakitTotal = record.izinCount + record.sakitCount;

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
          // Header: Detail Absensi Harian + tanggal terpilih
          _buildDailyDetailHeader(_selectedDate),
          const SizedBox(height: 14),

          // Kotak Ringkasan Status Keseluruhan Hari Ini
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: _softBlueBg,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: _softBlueBorder),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.info_outline_rounded,
                      size: 14,
                      color: _primaryBlue,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      'STATUS KESELURUHAN HARI INI',
                      style: GoogleFonts.poppins(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        color: _primaryBlue,
                        letterSpacing: 0.2,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  record.summaryHeadline,
                  style: GoogleFonts.poppins(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                    color: _textDark,
                    height: 1.35,
                  ),
                ),
                if (total > 0) ...[
                  const SizedBox(height: 10),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(999),
                    child: SizedBox(
                      height: 7,
                      child: Row(
                        children: [
                          if (record.hadirCount > 0)
                            Expanded(
                              flex: record.hadirCount,
                              child: Container(color: _hadirColor),
                            ),
                          if (izinSakitTotal > 0)
                            Expanded(
                              flex: izinSakitTotal,
                              child: Container(color: _izinSakitColor),
                            ),
                          if (record.dispensasiCount > 0)
                            Expanded(
                              flex: record.dispensasiCount,
                              child: Container(color: _dispensasiColor),
                            ),
                          if (record.alphaCount > 0)
                            Expanded(
                              flex: record.alphaCount,
                              child: Container(color: _alphaColor),
                            ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 12,
                    runSpacing: 4,
                    children: [
                      if (record.hadirCount > 0)
                        _buildSummaryStatText(
                          label: 'Hadir',
                          count: record.hadirCount,
                          total: total,
                          color: _hadirColor,
                        ),
                      if (record.izinCount > 0)
                        _buildSummaryStatText(
                          label: 'Izin',
                          count: record.izinCount,
                          total: total,
                          color: _izinSakitColor,
                        ),
                      if (record.sakitCount > 0)
                        _buildSummaryStatText(
                          label: 'Sakit',
                          count: record.sakitCount,
                          total: total,
                          color: _izinSakitColor,
                        ),
                      if (record.dispensasiCount > 0)
                        _buildSummaryStatText(
                          label: 'Dispensasi',
                          count: record.dispensasiCount,
                          total: total,
                          color: _dispensasiColor,
                        ),
                      if (record.alphaCount > 0)
                        _buildSummaryStatText(
                          label: 'Alpha',
                          count: record.alphaCount,
                          total: total,
                          color: _alphaColor,
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Sub-header Jadwal & Kehadiran Per Jam
          SizedBox(
            width: double.infinity,
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 4,
              children: [
                Text(
                  'JADWAL & KEHADIRAN PER JAM',
                  style: GoogleFonts.poppins(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    color: _textMuted,
                    letterSpacing: 0.2,
                  ),
                ),
                Text(
                  '$total Jam Terdaftar',
                  style: GoogleFonts.poppins(
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                    color: _textMuted,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),

          if (sessions.isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 16),
              decoration: BoxDecoration(
                color: const Color(0xFFF9FAFB),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: _borderColor),
              ),
              child: Text(
                record.summaryHeadline,
                textAlign: TextAlign.center,
                style: GoogleFonts.poppins(
                  fontSize: 12.5,
                  color: _textMuted,
                ),
              ),
            )
          else
            Column(
              children: [
                for (int i = 0; i < sessions.length; i++) ...[
                  _buildHourlySessionCard(sessions[i]),
                  if (i < sessions.length - 1) const SizedBox(height: 8),
                ],
              ],
            ),
        ],
      ),
    );
  }

  Widget _buildSummaryStatText({
    required String label,
    required int count,
    required int total,
    required Color color,
  }) {
    final pct = (count * 100 / total);
    final pctText =
        pct % 1 == 0 ? pct.toStringAsFixed(0) : pct.toStringAsFixed(1);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 6,
          height: 6,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 5),
        Text(
          '$count $label ($pctText%)',
          style: GoogleFonts.poppins(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: color,
          ),
        ),
      ],
    );
  }

  Widget _buildHourlySessionCard(HourlyAttendanceRecord session) {
    final isAlpha = session.status == SessionAttendanceStatus.alpha;
    late final Color badgeBg;
    late final Color badgeFg;

    switch (session.status) {
      case SessionAttendanceStatus.hadir:
        badgeBg = _hadirBg;
        badgeFg = _hadirColor;
        break;
      case SessionAttendanceStatus.izin:
      case SessionAttendanceStatus.sakit:
        badgeBg = _izinSakitBg;
        badgeFg = _izinSakitColor;
        break;
      case SessionAttendanceStatus.alpha:
        badgeBg = _alphaBg;
        badgeFg = _alphaColor;
        break;
      case SessionAttendanceStatus.dispensasi:
        badgeBg = _dispensasiBg;
        badgeFg = _dispensasiColor;
        break;
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: isAlpha ? const Color(0xFFFFF5F5) : Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: isAlpha ? const Color(0xFFFECACA) : _borderColor,
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: 44,
            padding: const EdgeInsets.symmetric(vertical: 6),
            decoration: BoxDecoration(
              color: isAlpha ? const Color(0xFFFEE2E2) : const Color(0xFFF3F4F6),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Column(
              children: [
                Text(
                  'Jam Ke',
                  style: GoogleFonts.poppins(
                    fontSize: 9,
                    fontWeight: FontWeight.w500,
                    color: isAlpha ? _alphaColor : _textMuted,
                  ),
                ),
                Text(
                  '${session.periodNumber}',
                  style: GoogleFonts.poppins(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: isAlpha ? _alphaColor : _textDark,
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
                  session.timeRange,
                  style: GoogleFonts.poppins(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                    color: isAlpha ? _alphaColor : _textMuted,
                  ),
                ),
                Text(
                  session.subjectName,
                  style: GoogleFonts.poppins(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: _textDark,
                  ),
                ),
                Text.rich(
                  TextSpan(
                    style: GoogleFonts.poppins(
                      fontSize: 11,
                      color: _textMuted,
                    ),
                    children: [
                      TextSpan(text: 'Guru: ${session.teacherName}'),
                      if (session.secondaryNote != null &&
                          session.secondaryNote!.trim().isNotEmpty)
                        TextSpan(
                          text: ' ${session.secondaryNote}',
                          style: const TextStyle(color: _textSubtle),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: badgeBg,
              borderRadius: BorderRadius.circular(999),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 6,
                  height: 6,
                  decoration: BoxDecoration(
                    color: badgeFg,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 5),
                Text(
                  session.status.label,
                  style: GoogleFonts.poppins(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: badgeFg,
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

/// Halaman tujuan sementara untuk pintasan tombol "Ajukan Izin/Sakit" (Halaman 6).
class _LeaveRequestShortcutPage extends StatelessWidget {
  const _LeaveRequestShortcutPage();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F6FA),
      appBar: AppBar(
        backgroundColor: Colors.white,
        foregroundColor: const Color(0xFF1E1B2E),
        elevation: 0,
        title: Text(
          'Ajukan Izin/Sakit',
          style: GoogleFonts.poppins(
            fontSize: 16,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      body: Center(
        child: Container(
          constraints: const BoxConstraints(maxWidth: 460),
          margin: const EdgeInsets.all(24),
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFFE5E7EB)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.assignment_add,
                size: 42,
                color: Color(0xFF2563EB),
              ),
              const SizedBox(height: 12),
              Text(
                'Formulir Pengajuan Izin/Sakit',
                style: GoogleFonts.poppins(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFF1E1B2E),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Pintasan dari halaman Riwayat Absensi Saya menuju Halaman 6 (Form Ajukan Izin/Sakit).',
                textAlign: TextAlign.center,
                style: GoogleFonts.poppins(
                  fontSize: 13,
                  color: const Color(0xFF6B7280),
                ),
              ),
              const SizedBox(height: 20),
              ElevatedButton(
                onPressed: () => Navigator.of(context).pop(),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF1E1B2E),
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                child: Text(
                  'Kembali ke Riwayat Absensi Saya',
                  style: GoogleFonts.poppins(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
