import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../services/schedule_service.dart';
import '../services/student_service.dart';
import '../widgets/app_sidebar.dart';
import '../widgets/master_data_navigator.dart';
import 'access_denied_page.dart';
import 'import_schedule_page.dart';

/// Halaman Daftar Jadwal Web E-Absensi
/// Sesuai PRD:
/// - Target Role: Admin / Waka Kurikulum / Waka Kesiswaan
/// - Filter: Rentang Tanggal (Date range picker), Dropdown Kelas, Dropdown Guru, Dropdown Tipe (Semua/Pelajaran/Kegiatan)
/// - Validasi rentang tanggal: pesan "Rentang tanggal tidak valid" di bawah filter tanggal
/// - Tombol "+ Import Jadwal": Hanya untuk Admin (mengarah ke Wizard Import Halaman 1), disembunyikan untuk Waka
/// - Kolom Tabel: Tanggal | Jam | Kelas | Mapel/Kegiatan (Badge Tipe) | Guru | Aksi
/// - Aksi: Ubah (Admin & Waka Kurikulum), Ubah jadi Kegiatan/Kembalikan ke Jadwal Pelajaran (Admin & Waka),
///   Hapus (Hanya Admin, HANYA BILA BELUM ADA DATA TERKAIT)
/// - Untuk Waka Kesiswaan: Kolom Aksi TIDAK DIGAMBAR SAMA SEKALI (Murni Lihat)
/// - State Kosong: "Belum ada jadwal pada rentang tanggal ini"
/// - State Loading: Baris Skeleton
/// - State Error: "Gagal memuat data jadwal" + Tombol "Coba Lagi"
/// - Akses Halaman: Role selain Admin/Waka dialihkan penuh ke AccessDeniedPage
class ScheduleListPage extends StatefulWidget {
  final StudentUserRole initialRole;
  final ValueChanged<String>? onSidebarNavigate;
  final VoidCallback? onLogout;

  const ScheduleListPage({
    super.key,
    this.initialRole = StudentUserRole.admin,
    this.onSidebarNavigate,
    this.onLogout,
  });

  @override
  State<ScheduleListPage> createState() => _ScheduleListPageState();
}

class _ScheduleListPageState extends State<ScheduleListPage> {
  // Palet Warna Sesuai Tema E-Absensi
  static const Color _pageBg = Color(0xFFF5F6FA);
  static const Color _textDark = Color(0xFF1E1B2E);
  static const Color _textMuted = Color(0xFF6B7280);
  static const Color _borderColor = Color(0xFFE5E7EB);
  static const Color _tableHeaderBg = Color(0xFFF1F4F9);
  static const Color _activeRowHighlight = Color(0xFFFFF1F0);
  static const Color _activeRedColor = Color(0xFFDC2626);

  final DummyScheduleService _service = DummyScheduleService.shared;

  // Active Role State
  StudentUserRole _activeRole = StudentUserRole.admin;

  // Filter State sesuai PRD
  DateTime _startDate = DateTime(2026, 10, 12);
  DateTime _endDate = DateTime(2026, 10, 18); // Default 1 minggu berjalan
  bool _isDateRangeValid = true;

  String _selectedClass = 'Semua Kelas';
  String _selectedTeacher = 'Semua Guru';
  String _selectedType = 'Semua'; // Semua / Pelajaran / Kegiatan

  // Pagination State
  int _currentPage = 1;
  static const int _limit = 6;
  ScheduleQueryResult _queryResult = const ScheduleQueryResult(
    items: [],
    total: 0,
    page: 1,
    limit: _limit,
    totalPages: 1,
  );

  // Mobile View State (PRD Flow 5: Jadwal tampil per hari)
  DateTime _mobileSelectedDate = DateTime(2026, 10, 19);

  // UI States (Loading, Error)
  bool _isLoading = false;
  bool _hasError = false;

  @override
  void initState() {
    super.initState();
    _activeRole = widget.initialRole;
    _loadData();
  }

  @override
  void didUpdateWidget(covariant ScheduleListPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialRole != widget.initialRole) {
      _activeRole = widget.initialRole;
      _loadData();
    }
  }

  void _loadData() {
    if (!_isDateRangeValid) {
      _queryResult = const ScheduleQueryResult(
        items: [],
        total: 0,
        page: 1,
        limit: _limit,
        totalPages: 1,
      );
      return;
    }

    _queryResult = _service.querySchedulesPRD(
      startDate: _startDate,
      endDate: _endDate,
      className: _selectedClass,
      teacherName: _selectedTeacher,
      typeFilter: _selectedType,
      page: _currentPage,
      limit: _limit,
    );

    // Sinkronisasi otomatis data terbaru dari Backend API jika server aktif
    _service.fetchFromBackend().then((success) {
      if (success && mounted) {
        setState(() {
          _queryResult = _service.querySchedulesPRD(
            startDate: _startDate,
            endDate: _endDate,
            className: _selectedClass,
            teacherName: _selectedTeacher,
            typeFilter: _selectedType,
            page: _currentPage,
            limit: _limit,
          );
        });
      }
    });
  }

  void _refreshData() {
    setState(() {
      _loadData();
    });
  }

  void _simulateReload() {
    setState(() {
      _isLoading = true;
      _hasError = false;
    });

    Future.delayed(const Duration(milliseconds: 350), () {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _loadData();
        });
      }
    });
  }

  void _switchRole(StudentUserRole newRole) {
    setState(() {
      _activeRole = newRole;

      // PRD Flow 5: Sistem otomatis membatasi cakupan
      if (newRole == StudentUserRole.guruMapel) {
        // Jadwal mengajarnya
        _selectedTeacher = 'Drs. Bambang Sutrisno, M.Pd.';
        _selectedClass = 'Semua Kelas';
      } else if (newRole == StudentUserRole.siswa ||
          newRole == StudentUserRole.siswaInti ||
          newRole == StudentUserRole.waliKelas) {
        // Jadwal kelasnya
        _selectedClass = 'XI TKJ 2';
        _selectedTeacher = 'Semua Guru';
      } else {
        _selectedTeacher = 'Semua Guru';
        _selectedClass = 'Semua Kelas';
      }
    });

    _loadData();
  }

  // --- Date Range Picker ---
  Future<void> _pickDateRange() async {
    final picked = await showDateRangePicker(
      context: context,
      initialDateRange: DateTimeRange(start: _startDate, end: _endDate),
      firstDate: DateTime(2026, 1, 1),
      lastDate: DateTime(2027, 12, 31),
      builder: (context, child) {
        return Theme(
          data: ThemeData.light().copyWith(
            colorScheme: const ColorScheme.light(
              primary: Color(0xFF1E1B2E),
              onPrimary: Colors.white,
              onSurface: Color(0xFF1E1B2E),
            ),
          ),
          child: child!,
        );
      },
    );

    if (picked != null) {
      setState(() {
        _startDate = picked.start;
        _endDate = picked.end;
        _isDateRangeValid = !_endDate.isBefore(_startDate);
        _currentPage = 1;
      });
      _refreshData();
    }
  }

  String _formatDateRange(DateTime start, DateTime end) {
    final startStr = '${start.day} ${_namaBulan(start.month)} ${start.year}';
    final endStr = '${end.day} ${_namaBulan(end.month)} ${end.year}';
    return '$startStr  –  $endStr';
  }

  String _namaBulan(int month) {
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'Mei',
      'Jun',
      'Jul',
      'Agu',
      'Sep',
      'Okt',
      'Nov',
      'Des'
    ];
    return months[(month - 1).clamp(0, 11)];
  }

  String _namaHariSingkat(int weekday) {
    const days = ['Sen', 'Sel', 'Rab', 'Kam', 'Jum', 'Sab', 'Min'];
    return days[(weekday - 1).clamp(0, 6)];
  }

  String _namaHariLengkap(int weekday) {
    const days = [
      'Senin',
      'Selasa',
      'Rabu',
      'Kamis',
      'Jumat',
      'Sabtu',
      'Minggu'
    ];
    return days[(weekday - 1).clamp(0, 6)];
  }

  String _formatHariTanggal(DateTime date) {
    final hari = _namaHariSingkat(date.weekday);
    final bulan = _namaBulan(date.month);
    return '$hari, ${date.day} $bulan ${date.year}';
  }

  String _formatHariTanggalLengkap(DateTime date) {
    final hari = _namaHariLengkap(date.weekday);
    final bulan = _namaBulan(date.month);
    return '$hari, ${date.day} $bulan ${date.year}';
  }

  void _handleSidebarMenu(String menu) {
    if (menu == AppSidebar.menuJadwal) return;

    if (widget.onSidebarNavigate != null) {
      widget.onSidebarNavigate!(menu);
      return;
    }

    MasterDataNavigator.navigate(
      context,
      menu,
      currentMenu: AppSidebar.menuJadwal,
    );
  }

  void _handleLogout() {
    if (widget.onLogout != null) {
      widget.onLogout!();
      return;
    }

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          'Konfirmasi Keluar',
          style: GoogleFonts.poppins(fontWeight: FontWeight.w600),
        ),
        content: Text(
          'Apakah Anda yakin ingin keluar dari sistem E-Absensi?',
          style: GoogleFonts.poppins(fontSize: 13),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text('Batal', style: GoogleFonts.poppins()),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: _activeRedColor,
              foregroundColor: Colors.white,
            ),
            onPressed: () {
              Navigator.pop(ctx);
              Navigator.pushReplacementNamed(context, '/login');
            },
            child: Text('Keluar', style: GoogleFonts.poppins()),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Validasi Akses: Hanya Admin, Waka Kurikulum, Waka Kesiswaan
    final canAccess = _activeRole == StudentUserRole.admin ||
        _activeRole == StudentUserRole.wakaKurikulum ||
        _activeRole == StudentUserRole.wakaKesiswaan;

    if (!canAccess) {
      return AccessDeniedPage(
        customMessage:
            'Role ${_activeRole.badgeLabel} tidak memiliki hak akses ke halaman Jadwal Web.',
        onBackToDashboard: () => _switchRole(StudentUserRole.admin),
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
                  onLogout: _handleLogout,
                ),
          body: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (isWide)
                SizedBox(
                  width: AppSidebar.sidebarWidth,
                  child: AppSidebar(
                    selectedMenu: AppSidebar.menuJadwal,
                    onSelectMenu: _handleSidebarMenu,
                    onLogout: _handleLogout,
                  ),
                ),
              Expanded(
                child: Column(
                  children: [
                    // Top Bar Header Pengguna (DA Dedi Admin - Role Pill)
                    _buildTopHeader(isWide),

                    // Konten Utama Scrollable
                    Expanded(
                      child: SingleChildScrollView(
                        padding: EdgeInsets.symmetric(
                          horizontal: isWide ? 36 : 16,
                          vertical: 22,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Breadcrumb: BERANDA > JADWAL
                            _buildBreadcrumb(),
                            const SizedBox(height: 6),

                            // Heading: Daftar Jadwal + Tombol Import (Khusus Admin)
                            _buildTitleAndActionRow(isWide),
                            const SizedBox(height: 16),

                            // Role Switcher Interaktif (Testing Admin / Waka Kurikulum / Waka Kesiswaan / Mobile Guru & Siswa)
                            _buildRoleAccessBar(isWide),
                            const SizedBox(height: 18),

                            // PRD Flow 5: Tampilan Mobile Khusus (Guru / Siswa / Wali Kelas)
                            if (_activeRole == StudentUserRole.guruMapel ||
                                _activeRole == StudentUserRole.siswa ||
                                _activeRole == StudentUserRole.siswaInti ||
                                _activeRole == StudentUserRole.waliKelas) ...[
                              _buildMobileScheduleSection(isWide),
                            ] else ...[
                              // Filter Bar Sesuai PRD (Rentang Tanggal, Kelas, Guru, Tipe)
                              _buildFilterBarPRD(isWide),
                              const SizedBox(height: 20),

                              // Tabel Daftar Jadwal & Footer Pagination
                              _buildTableCard(isWide),
                            ],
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

  // --- TOP BAR PROFILE (DA Dedi Admin) ---
  Widget _buildTopHeader(bool isWide) {
    return Container(
      height: 62,
      padding: EdgeInsets.symmetric(horizontal: isWide ? 36 : 16),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(bottom: BorderSide(color: _borderColor)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          if (!isWide)
            Builder(
              builder: (ctx) => IconButton(
                icon: const Icon(Icons.menu_rounded, color: _textDark),
                onPressed: () => Scaffold.of(ctx).openDrawer(),
              ),
            )
          else
            const SizedBox.shrink(),
          Row(
            children: [
              // Avatar DA Lingkaran Hitam
              Container(
                width: 36,
                height: 36,
                decoration: const BoxDecoration(
                  color: Color(0xFF1E1B2E),
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child: Text(
                  'DA',
                  style: GoogleFonts.poppins(
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              // Nama & Role Dedi Admin
              Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Dedi Admin',
                    style: GoogleFonts.poppins(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: _textDark,
                    ),
                  ),
                  Row(
                    children: [
                      Text(
                        _activeRole.badgeLabel,
                        style: GoogleFonts.poppins(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w500,
                          color: _textMuted,
                        ),
                      ),
                      const SizedBox(width: 2),
                      const Icon(
                        Icons.keyboard_arrow_down_rounded,
                        size: 14,
                        color: _textMuted,
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  // --- BREADCRUMB: BERANDA > JADWAL ---
  Widget _buildBreadcrumb() {
    return Row(
      children: [
        Text(
          'BERANDA',
          style: GoogleFonts.poppins(
            fontSize: 11.5,
            fontWeight: FontWeight.w500,
            color: _textMuted,
            letterSpacing: 0.8,
          ),
        ),
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 6),
          child: Text(
            '>',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: _textMuted,
            ),
          ),
        ),
        Text(
          'JADWAL',
          style: GoogleFonts.poppins(
            fontSize: 11.5,
            fontWeight: FontWeight.w600,
            color: _textMuted,
            letterSpacing: 0.8,
          ),
        ),
      ],
    );
  }

  // --- JUDUL & TOMBOL IMPORT (Hanya Admin) ---
  Widget _buildTitleAndActionRow(bool isWide) {
    final titleColumn = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Daftar Jadwal',
          style: GoogleFonts.poppins(
            fontSize: 24,
            fontWeight: FontWeight.w700,
            color: _textDark,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          'Halaman utama untuk melihat seluruh jadwal sekolah dan memicu aksi kelola.',
          style: GoogleFonts.poppins(
            fontSize: 13,
            color: _textMuted,
          ),
        ),
      ],
    );

    // PRD: Tombol "+ Import Jadwal" HANYA UNTUK ADMIN, mengarah ke Wizard Import
    final bool showImportButton = _activeRole == StudentUserRole.admin;

    final importButton = showImportButton
        ? ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF221C38),
              foregroundColor: Colors.white,
              elevation: 0,
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => const ImportSchedulePage(),
                ),
              ).then((_) => _refreshData());
            },
            icon: const Icon(Icons.add_rounded, size: 18),
            label: Text(
              'Import Jadwal',
              style: GoogleFonts.poppins(
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          )
        : const SizedBox.shrink();

    if (isWide) {
      return Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(child: titleColumn),
          if (showImportButton) ...[
            const SizedBox(width: 16),
            importButton,
          ],
        ],
      );
    } else {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          titleColumn,
          if (showImportButton) ...[
            const SizedBox(height: 14),
            importButton,
          ],
        ],
      );
    }
  }

  // --- BAR ROLE ACCESS SWITCHER ---
  Widget _buildRoleAccessBar(bool isWide) {
    String roleDesc;
    if (_activeRole == StudentUserRole.admin) {
      roleDesc =
          'Akses Penuh (Admin): Dapat Import jadwal, Ubah, Ubah jadi Kegiatan (tunggal/massal), dan Hapus (bila belum ada data terkait).';
    } else if (_activeRole == StudentUserRole.wakaKurikulum) {
      roleDesc =
          'Waka Kurikulum: Dapat Ubah dan Ubah jadi Kegiatan (tunggal/massal). Tanpa tombol Import & Hapus.';
    } else if (_activeRole == StudentUserRole.wakaKesiswaan) {
      roleDesc =
          'Waka Kesiswaan: Murni Lihat (Read-Only). Seluruh kolom Aksi dan Import disembunyikan.';
    } else if (_activeRole == StudentUserRole.guruMapel) {
      roleDesc =
          'Tampilan Mobile Guru (Flow 5): Sistem otomatis membatasi ke jadwal mengajar Drs. Bambang Sutrisno, M.Pd., tampil per hari, baris kegiatan badge khusus, tanpa tombol kelola.';
    } else {
      roleDesc =
          'Tampilan Mobile Siswa (Flow 5): Sistem otomatis membatasi ke jadwal kelas XI TKJ 2, tampil per hari, baris kegiatan badge khusus, tanpa tombol kelola.';
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: _borderColor),
      ),
      child: isWide
          ? Row(
              children: [
                Expanded(
                  child: Row(
                    children: [
                      const Icon(Icons.shield_outlined,
                          size: 18, color: Color(0xFF2563EB)),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          roleDesc,
                          style: GoogleFonts.poppins(
                            fontSize: 12,
                            color: _textDark,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 16),
                _buildRoleButtons(),
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  roleDesc,
                  style: GoogleFonts.poppins(
                    fontSize: 12,
                    color: _textDark,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 10),
                _buildRoleButtons(),
              ],
            ),
    );
  }

  Widget _buildRoleButtons() {
    return Wrap(
      spacing: 8,
      runSpacing: 6,
      children: [
        _buildRoleButton(
          label: 'Admin',
          isSelected: _activeRole == StudentUserRole.admin,
          onTap: () => _switchRole(StudentUserRole.admin),
        ),
        _buildRoleButton(
          label: 'Waka Kurikulum',
          isSelected: _activeRole == StudentUserRole.wakaKurikulum,
          onTap: () => _switchRole(StudentUserRole.wakaKurikulum),
        ),
        _buildRoleButton(
          label: 'Waka Kesiswaan (Lihat)',
          isSelected: _activeRole == StudentUserRole.wakaKesiswaan,
          onTap: () => _switchRole(StudentUserRole.wakaKesiswaan),
        ),
        _buildRoleButton(
          label: 'Mobile: Guru',
          isSelected: _activeRole == StudentUserRole.guruMapel,
          onTap: () => _switchRole(StudentUserRole.guruMapel),
        ),
        _buildRoleButton(
          label: 'Mobile: Siswa',
          isSelected: _activeRole == StudentUserRole.siswa,
          onTap: () => _switchRole(StudentUserRole.siswa),
        ),
      ],
    );
  }

  Widget _buildRoleButton({
    required String label,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return InkWell(
      borderRadius: BorderRadius.circular(6),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFF1E1B2E) : const Color(0xFFF3F4F6),
          borderRadius: BorderRadius.circular(6),
        ),
        child: Text(
          label,
          style: GoogleFonts.poppins(
            fontSize: 11,
            fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
            color: isSelected ? Colors.white : _textDark,
          ),
        ),
      ),
    );
  }

  // --- FILTER BAR SESUAI PRD ---
  // 1. Rentang Tanggal (Date Range Picker, default 1 minggu berjalan)
  // 2. Dropdown Kelas
  // 3. Dropdown Guru
  // 4. Dropdown Tipe (Semua/Pelajaran/Kegiatan)
  Widget _buildFilterBarPRD(bool isWide) {
    final dateFilterWidget = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'RENTANG TANGGAL',
          style: GoogleFonts.poppins(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: _textMuted,
            letterSpacing: 0.5,
          ),
        ),
        const SizedBox(height: 6),
        InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: _pickDateRange,
          child: Container(
            height: 40,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: _isDateRangeValid ? _borderColor : _activeRedColor,
              ),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.calendar_today_rounded,
                  size: 16,
                  color: Color(0xFF2563EB),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    _formatDateRange(_startDate, _endDate),
                    style: GoogleFonts.poppins(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: _textDark,
                    ),
                    overflow: TextOverflow.ellipsis,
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
        // Pesan Error Validasi di bawah filter rentang tanggal
        if (!_isDateRangeValid)
          Padding(
            padding: const EdgeInsets.only(top: 4, left: 2),
            child: Text(
              'Rentang tanggal tidak valid',
              style: GoogleFonts.poppins(
                fontSize: 11,
                fontWeight: FontWeight.w500,
                color: _activeRedColor,
              ),
            ),
          ),
      ],
    );

    final classFilterWidget = _buildDropdownItem(
      label: 'KELAS',
      value: _selectedClass,
      items: _service.classOptions,
      onChanged: (val) {
        if (val != null) {
          setState(() {
            _selectedClass = val;
            _currentPage = 1;
          });
          _refreshData();
        }
      },
    );

    final teacherFilterWidget = _buildDropdownItem(
      label: 'GURU / PENGAJAR',
      value: _selectedTeacher,
      items: _service.teacherOptions,
      onChanged: (val) {
        if (val != null) {
          setState(() {
            _selectedTeacher = val;
            _currentPage = 1;
          });
          _refreshData();
        }
      },
    );

    final typeFilterWidget = _buildDropdownItem(
      label: 'TIPE',
      value: _selectedType,
      items: _service.typeOptions,
      onChanged: (val) {
        if (val != null) {
          setState(() {
            _selectedType = val;
            _currentPage = 1;
          });
          _refreshData();
        }
      },
    );

    if (isWide) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(flex: 3, child: dateFilterWidget),
          const SizedBox(width: 14),
          Expanded(flex: 2, child: classFilterWidget),
          const SizedBox(width: 14),
          Expanded(flex: 3, child: teacherFilterWidget),
          const SizedBox(width: 14),
          Expanded(flex: 2, child: typeFilterWidget),
        ],
      );
    } else {
      return Wrap(
        spacing: 12,
        runSpacing: 12,
        children: [
          SizedBox(width: 270, child: dateFilterWidget),
          SizedBox(width: 210, child: classFilterWidget),
          SizedBox(width: 250, child: teacherFilterWidget),
          SizedBox(width: 180, child: typeFilterWidget),
        ],
      );
    }
  }

  Widget _buildDropdownItem({
    required String label,
    required String value,
    required List<String> items,
    required ValueChanged<String?> onChanged,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: GoogleFonts.poppins(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: _textMuted,
            letterSpacing: 0.5,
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
            child: DropdownButton<String>(
              value: items.contains(value) ? value : items.first,
              isExpanded: true,
              icon: const Icon(
                Icons.keyboard_arrow_down_rounded,
                color: _textMuted,
                size: 20,
              ),
              style: GoogleFonts.poppins(
                fontSize: 12.5,
                fontWeight: FontWeight.w500,
                color: _textDark,
              ),
              items: items.map((item) {
                return DropdownMenuItem<String>(
                  value: item,
                  child: Text(
                    item,
                    overflow: TextOverflow.ellipsis,
                  ),
                );
              }).toList(),
              onChanged: onChanged,
            ),
          ),
        ),
      ],
    );
  }

  // --- TAMPILAN JADWAL MOBILE (PRD FLOW 5: GURU, SISWA, WALI KELAS, SISWA INTI) ---
  Widget _buildMobileScheduleSection(bool isWide) {
    final isGuru = _activeRole == StudentUserRole.guruMapel;
    final roleTitle = isGuru ? 'Jadwal Mengajar Saya' : 'Jadwal Pelajaran Kelas Saya';
    final roleScope = isGuru
        ? 'Drs. Bambang Sutrisno, M.Pd. (Guru Mata Pelajaran)'
        : 'Kelas XI TKJ 2 (Peserta Didik)';

    // Sistem otomatis membatasi cakupan (jadwal mengajarnya / jadwal kelasnya)
    final allSchedules = _service.schedules;
    final daySchedules = allSchedules.where((item) {
      final isSameDay = item.date.year == _mobileSelectedDate.year &&
          item.date.month == _mobileSelectedDate.month &&
          item.date.day == _mobileSelectedDate.day;
      if (!isSameDay) return false;

      if (isGuru) {
        return item.teacherName.toLowerCase().contains('bambang') ||
            item.teacherName == _selectedTeacher;
      } else {
        return item.className == 'XI TKJ 2' || item.className == _selectedClass;
      }
    }).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // 1. Banner Pembatasan Cakupan Otomatis (PRD Flow 5)
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            color: const Color(0xFFEFF6FF),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: const Color(0xFFDBEAFE)),
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: const BoxDecoration(
                  color: Color(0xFF2563EB),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  isGuru ? Icons.person_rounded : Icons.school_rounded,
                  color: Colors.white,
                  size: 16,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      roleTitle,
                      style: GoogleFonts.poppins(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: const Color(0xFF1E40AF),
                      ),
                    ),
                    Text(
                      'Cakupan otomatis: $roleScope • Tanpa aksi kelola',
                      style: GoogleFonts.poppins(
                        fontSize: 11.5,
                        color: const Color(0xFF1E3A8A),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // 2. Bar Navigasi Tanggal Per Hari (Geser Kiri/Kanan)
        GestureDetector(
          onHorizontalDragEnd: (details) {
            if ((details.primaryVelocity ?? 0) < -100) {
              // Geser ke kiri -> hari berikutnya
              setState(() {
                _mobileSelectedDate =
                    _mobileSelectedDate.add(const Duration(days: 1));
              });
            } else if ((details.primaryVelocity ?? 0) > 100) {
              // Geser ke kanan -> hari sebelumnya
              setState(() {
                _mobileSelectedDate =
                    _mobileSelectedDate.subtract(const Duration(days: 1));
              });
            }
          },
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: _borderColor),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                IconButton(
                  icon: const Icon(Icons.chevron_left_rounded, size: 24),
                  onPressed: () {
                    setState(() {
                      _mobileSelectedDate =
                          _mobileSelectedDate.subtract(const Duration(days: 1));
                    });
                  },
                  tooltip: 'Hari Sebelumnya (Geser Kanan)',
                ),
                InkWell(
                  onTap: () async {
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: _mobileSelectedDate,
                      firstDate: DateTime(2025),
                      lastDate: DateTime(2028),
                    );
                    if (picked != null) {
                      setState(() => _mobileSelectedDate = picked);
                    }
                  },
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.calendar_today_rounded,
                          size: 15, color: Color(0xFF2563EB)),
                      const SizedBox(width: 8),
                      Text(
                        _formatHariTanggalLengkap(_mobileSelectedDate),
                        style: GoogleFonts.poppins(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          color: _textDark,
                        ),
                      ),
                      const SizedBox(width: 4),
                      const Icon(Icons.arrow_drop_down_rounded,
                          size: 18, color: Color(0xFF6B7280)),
                    ],
                  ),
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextButton(
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      ),
                      onPressed: () {
                        setState(() {
                          _mobileSelectedDate = DateTime(2026, 10, 19);
                        });
                      },
                      child: Text(
                        'Hari Ini',
                        style: GoogleFonts.poppins(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: const Color(0xFF2563EB),
                        ),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.chevron_right_rounded, size: 24),
                      onPressed: () {
                        setState(() {
                          _mobileSelectedDate =
                              _mobileSelectedDate.add(const Duration(days: 1));
                        });
                      },
                      tooltip: 'Hari Berikutnya (Geser Kiri)',
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),

        Center(
          child: Text(
            '← Geser layar ke kiri / kanan untuk berpindah tanggal →',
            style: GoogleFonts.poppins(
              fontSize: 11,
              color: const Color(0xFF9CA3AF),
              fontStyle: FontStyle.italic,
            ),
          ),
        ),
        const SizedBox(height: 14),

        // 3. Daftar Jadwal Harian
        if (daySchedules.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 20),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: _borderColor),
            ),
            alignment: Alignment.center,
            child: Column(
              children: [
                const Icon(Icons.event_busy_rounded,
                    size: 42, color: Color(0xFF9CA3AF)),
                const SizedBox(height: 10),
                Text(
                  'Tidak ada jadwal pada tanggal ini',
                  style: GoogleFonts.poppins(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: _textMuted,
                  ),
                ),
              ],
            ),
          )
        else
          Column(
            children: daySchedules.map((item) {
              final isKegiatan = item.type == ScheduleType.kegiatan;
              return Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: isKegiatan
                        ? const Color(0xFFDDD6FE)
                        : const Color(0xFFE5E7EB),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.02),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        // Badge Pembeda: PELAJARAN vs KEGIATAN (PRD Flow 5)
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: isKegiatan
                                ? const Color(0xFFF3E8FF)
                                : const Color(0xFFECFDF5),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(
                              color: isKegiatan
                                  ? const Color(0xFFD8B4FE)
                                  : const Color(0xFFA7F3D0),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                isKegiatan
                                    ? Icons.campaign_rounded
                                    : Icons.school_rounded,
                                size: 13,
                                color: isKegiatan
                                    ? const Color(0xFF7C3AED)
                                    : const Color(0xFF059669),
                              ),
                              const SizedBox(width: 5),
                              Text(
                                isKegiatan ? 'KEGIATAN' : 'PELAJARAN',
                                style: GoogleFonts.poppins(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w700,
                                  color: isKegiatan
                                      ? const Color(0xFF7C3AED)
                                      : const Color(0xFF059669),
                                  letterSpacing: 0.4,
                                ),
                              ),
                            ],
                          ),
                        ),
                        // Jam Alokasi
                        Row(
                          children: [
                            const Icon(Icons.access_time_rounded,
                                size: 14, color: Color(0xFF4B5563)),
                            const SizedBox(width: 5),
                            Text(
                              '${item.timeRange} WIB',
                              style: GoogleFonts.poppins(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: _textDark,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),

                    // Judul Mapel / Nama Kegiatan
                    Text(
                      item.subjectName,
                      style: GoogleFonts.poppins(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: isKegiatan
                            ? const Color(0xFF6D28D9)
                            : _textDark,
                      ),
                    ),
                    if (item.subjectCodeAndNote.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        item.subjectCodeAndNote,
                        style: GoogleFonts.poppins(
                          fontSize: 11.5,
                          color: _textMuted,
                        ),
                      ),
                    ],
                    const SizedBox(height: 12),
                    const Divider(height: 1, color: Color(0xFFF3F4F6)),
                    const SizedBox(height: 10),

                    // Informasi Ruangan & Guru / Kelas (Tanpa tombol kelola apa pun)
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            const Icon(Icons.meeting_room_outlined,
                                size: 14, color: Color(0xFF6B7280)),
                            const SizedBox(width: 5),
                            Text(
                              '${item.className} • ${item.room}',
                              style: GoogleFonts.poppins(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w500,
                                color: const Color(0xFF4B5563),
                              ),
                            ),
                          ],
                        ),
                        Row(
                          children: [
                            const Icon(Icons.person_outline_rounded,
                                size: 14, color: Color(0xFF6B7280)),
                            const SizedBox(width: 5),
                            Text(
                              item.teacherName,
                              style: GoogleFonts.poppins(
                                fontSize: 11.5,
                                color: _textMuted,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ],
                ),
              );
            }).toList(),
          ),
      ],
    );
  }

  // --- KARTU TABEL DATA JADWAL (PRD: Tanggal | Jam | Kelas | Mapel/Kegiatan | Guru | Aksi) ---
  Widget _buildTableCard(bool isWide) {
    // Waka Kesiswaan: Kolom Aksi KOSONG / TIDAK DIGAMBAR SAMA SEKALI
    final bool showActionColumn = _activeRole != StudentUserRole.wakaKesiswaan;
    final items = _queryResult.items;

    return LayoutBuilder(
      builder: (context, cardConstraints) {
        // Kurangi border container 1px kiri + 1px kanan = 2px
        final availableCardWidth = cardConstraints.maxWidth - 2;

        // Padding horizontal baris tabel: 20px kiri + 20px kanan = 40px
        const double horizontalRowPadding = 20.0;
        const double totalRowPadding = horizontalRowPadding * 2; // 40px

        // Ukuran kolom tetap
        const double colTanggalWidth = 140;
        const double colJamWidth = 120;
        const double colKelasWidth = 130;
        final double colAksiWidth = showActionColumn ? 110 : 0;

        final double fixedColsTotal =
            colTanggalWidth + colJamWidth + colKelasWidth + colAksiWidth;

        final double minTableWidth = showActionColumn ? 960 : 860;
        final double tableWidth = availableCardWidth > minTableWidth
            ? availableCardWidth
            : minTableWidth;

        // Sisa lebar yang dialokasikan untuk Mapel & Guru
        final double availableRowContentWidth = tableWidth - totalRowPadding;
        final double flexibleRemaining =
            availableRowContentWidth - fixedColsTotal;

        final double colMapelWidth = (flexibleRemaining * 0.58).floorToDouble();
        final double colGuruWidth = flexibleRemaining - colMapelWidth;

        return Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: _borderColor),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.02),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Tabel dengan scroll horizontal jika layar sempit
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: SizedBox(
                  width: tableWidth,
                  child: Column(
                    children: [
                      // Header Kolom Tabel
                      _buildTableHeader(
                        colTanggalWidth: colTanggalWidth,
                        colJamWidth: colJamWidth,
                        colKelasWidth: colKelasWidth,
                        colMapelWidth: colMapelWidth,
                        colGuruWidth: colGuruWidth,
                        colAksiWidth: colAksiWidth,
                        showActionColumn: showActionColumn,
                      ),

                      // State Loading: Baris Skeleton
                      if (_isLoading)
                        _buildSkeletonRows(
                          colTanggalWidth: colTanggalWidth,
                          colJamWidth: colJamWidth,
                          colKelasWidth: colKelasWidth,
                          colMapelWidth: colMapelWidth,
                          colGuruWidth: colGuruWidth,
                          colAksiWidth: colAksiWidth,
                          showActionColumn: showActionColumn,
                        )
                      // State Error: "Gagal memuat data jadwal" + Tombol "Coba Lagi"
                      else if (_hasError)
                        _buildErrorState()
                      // State Kosong: "Belum ada jadwal pada rentang tanggal ini"
                      else if (items.isEmpty)
                        _buildEmptyState()
                      // Data List
                      else
                        for (int i = 0; i < items.length; i++)
                          _buildTableRow(
                            items[i],
                            index: i,
                            colTanggalWidth: colTanggalWidth,
                            colJamWidth: colJamWidth,
                            colKelasWidth: colKelasWidth,
                            colMapelWidth: colMapelWidth,
                            colGuruWidth: colGuruWidth,
                            colAksiWidth: colAksiWidth,
                            showActionColumn: showActionColumn,
                          ),
                    ],
                  ),
                ),
              ),

              // Divider sebelum pagination footer
              const Divider(height: 1, color: _borderColor),

              // Footer Pagination
              _buildPaginationFooter(),
            ],
          ),
        );
      },
    );
  }

  Widget _buildTableHeader({
    required double colTanggalWidth,
    required double colJamWidth,
    required double colKelasWidth,
    required double colMapelWidth,
    required double colGuruWidth,
    required double colAksiWidth,
    required bool showActionColumn,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
      decoration: const BoxDecoration(
        color: _tableHeaderBg,
        borderRadius: BorderRadius.only(
          topLeft: Radius.circular(9),
          topRight: Radius.circular(9),
        ),
      ),
      child: Row(
        children: [
          _buildHeaderCol('TANGGAL', width: colTanggalWidth),
          _buildHeaderCol('JAM', width: colJamWidth),
          _buildHeaderCol('KELAS', width: colKelasWidth),
          _buildHeaderCol('MAPEL / KEGIATAN', width: colMapelWidth),
          _buildHeaderCol('GURU', width: colGuruWidth),
          if (showActionColumn)
            _buildHeaderCol('TINDAKAN',
                width: colAksiWidth, alignment: Alignment.center),
        ],
      ),
    );
  }

  Widget _buildHeaderCol(
    String title, {
    required double width,
    Alignment alignment = Alignment.centerLeft,
  }) {
    return SizedBox(
      width: width,
      child: Align(
        alignment: alignment,
        child: Text(
          title,
          style: GoogleFonts.poppins(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: const Color(0xFF4A5568),
            letterSpacing: 0.5,
          ),
        ),
      ),
    );
  }

  Widget _buildTableRow(
    ScheduleItem item, {
    required int index,
    required double colTanggalWidth,
    required double colJamWidth,
    required double colKelasWidth,
    required double colMapelWidth,
    required double colGuruWidth,
    required double colAksiWidth,
    required bool showActionColumn,
  }) {
    final isActive = item.isActiveSession;
    final isKegiatan = item.type == ScheduleType.kegiatan;
    final displayDayAndDate = item.dayAndDate.contains(',')
        ? item.dayAndDate
        : _formatHariTanggal(item.date);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
      decoration: BoxDecoration(
        color: isActive ? _activeRowHighlight : Colors.white,
        border: const Border(
          bottom: BorderSide(color: Color(0xFFF1F3F5), width: 1),
        ),
      ),
      child: Row(
        children: [
          // 1. Kolom Tanggal
          SizedBox(
            width: colTanggalWidth,
            child: Row(
              children: [
                Container(
                  width: 6,
                  height: 6,
                  decoration: BoxDecoration(
                    color: item.dotColor.color,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    displayDayAndDate,
                    style: GoogleFonts.poppins(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w500,
                      color: _textDark,
                    ),
                  ),
                ),
              ],
            ),
          ),

          // 2. Kolom Jam (Merah tebal jika sesi aktif)
          SizedBox(
            width: colJamWidth,
            child: Text(
              item.timeRange,
              style: GoogleFonts.poppins(
                fontSize: 12.5,
                fontWeight: isActive ? FontWeight.w700 : FontWeight.w400,
                color: isActive ? _activeRedColor : _textDark,
              ),
            ),
          ),

          // 3. Kolom Kelas
          SizedBox(
            width: colKelasWidth,
            child: Text(
              item.className,
              style: GoogleFonts.poppins(
                fontSize: 12.5,
                fontWeight: FontWeight.w500,
                color: _textDark,
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ),

          // 4. Kolom Mapel / Kegiatan (dengan badge pembeda tipe sesuai Prinsip 3)
          SizedBox(
            width: colMapelWidth,
            child: Padding(
              padding: const EdgeInsets.only(right: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      // Badge Pembeda Tipe (PELAJARAN / KEGIATAN)
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 7, vertical: 2.5),
                        decoration: BoxDecoration(
                          color: item.type.backgroundColor,
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          item.type.label,
                          style: GoogleFonts.poppins(
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                            color: item.type.textColor,
                            letterSpacing: 0.4,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      // Ruangan Pill
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF3F4F6),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          item.room,
                          style: GoogleFonts.poppins(
                            fontSize: 10,
                            fontWeight: FontWeight.w500,
                            color: const Color(0xFF4B5563),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    item.subjectName,
                    style: GoogleFonts.poppins(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: _textDark,
                    ),
                  ),
                  Text(
                    item.subjectCodeAndNote,
                    style: GoogleFonts.poppins(
                      fontSize: 11,
                      color: _textMuted,
                    ),
                  ),
                ],
              ),
            ),
          ),

          // 5. Kolom Guru
          SizedBox(
            width: colGuruWidth,
            child: Padding(
              padding: const EdgeInsets.only(right: 12),
              child: Text(
                item.teacherName,
                style: GoogleFonts.poppins(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w400,
                  color: _textDark,
                ),
              ),
            ),
          ),

          // 6. Kolom Tindakan (Sesuai PRD Bagian 7: Ubah, Ubah Tipe Kegiatan/Pelajaran Sesuai Isi Baris, Hapus)
          if (showActionColumn)
            SizedBox(
              width: colAksiWidth,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  // Aksi 1: Ubah / Edit (Ikon Pensil) - Hanya tampil jika BUKAN Kegiatan
                  // (Jika status jadwal adalah Kegiatan, tombol Ubah Jadwal dihapus; harus dikembalikan ke pelajaran dulu)
                  if (!isKegiatan) ...[
                    IconButton(
                      icon: const Icon(
                        Icons.edit_outlined,
                        size: 16,
                        color: Color(0xFF4B5563),
                      ),
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(),
                      splashRadius: 16,
                      onPressed: () => _showEditScheduleModal(item),
                      tooltip: 'Ubah Jadwal',
                    ),
                    const SizedBox(width: 8),
                  ],

                  // Aksi 2: Berganti label & ikon otomatis sesuai tipe baris (PRD Bagian 7 Catatan Desain)
                  IconButton(
                    icon: Icon(
                      isKegiatan
                          ? Icons.school_outlined // Ikon kembali ke pelajaran
                          : Icons.campaign_outlined, // Ikon ubah ke kegiatan
                      size: 17,
                      color: isKegiatan
                          ? const Color(0xFF2563EB)
                          : const Color(0xFF7C3AED),
                    ),
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(),
                    splashRadius: 16,
                    onPressed: () {
                      if (isKegiatan) {
                        _showRevertToLessonDialog(item);
                      } else {
                        _showConvertToActivityDialog(item);
                      }
                    },
                    tooltip: isKegiatan
                        ? 'Kembalikan ke Jadwal Pelajaran'
                        : 'Ubah jadi Kegiatan',
                  ),
                  const SizedBox(width: 8),

                  // Aksi 3: Hapus (PRD Flow 4: Admin saja dan HANYA tampil bila belum ada data terkait)
                  if (_activeRole == StudentUserRole.admin && !item.hasRelatedData)
                    InkWell(
                      borderRadius: BorderRadius.circular(4),
                      onTap: () => _showDeleteConfirm(item),
                      child: isActive
                          ? Container(
                              width: 24,
                              height: 24,
                              decoration: BoxDecoration(
                                color: const Color(0xFFDC2626),
                                borderRadius: BorderRadius.circular(4),
                              ),
                              alignment: Alignment.center,
                              child: const Icon(
                                Icons.delete_outline_rounded,
                                size: 15,
                                color: Colors.white,
                              ),
                            )
                          : const Padding(
                              padding: EdgeInsets.all(4),
                              child: Icon(
                                Icons.delete_outline_rounded,
                                size: 17,
                                color: Color(0xFF4B5563),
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

  // --- STATE KOSONG (PRD: "Belum ada jadwal pada rentang tanggal ini") ---
  Widget _buildEmptyState() {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 56, horizontal: 20),
      child: Center(
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: const BoxDecoration(
                color: Color(0xFFF3F4F6),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.calendar_month_outlined,
                size: 40,
                color: Color(0xFF9CA3AF),
              ),
            ),
            const SizedBox(height: 14),
            Text(
              'Belum ada jadwal pada rentang tanggal ini',
              style: GoogleFonts.poppins(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: _textDark,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Silakan pilih rentang tanggal lain atau sesuaikan filter kelas dan guru.',
              style: GoogleFonts.poppins(
                fontSize: 12.5,
                color: _textMuted,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // --- STATE LOADING: SKELETON SHIMMER ---
  Widget _buildSkeletonRows({
    required double colTanggalWidth,
    required double colJamWidth,
    required double colKelasWidth,
    required double colMapelWidth,
    required double colGuruWidth,
    required double colAksiWidth,
    required bool showActionColumn,
  }) {
    return Column(
      children: List.generate(4, (index) {
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          decoration: const BoxDecoration(
            border: Border(bottom: BorderSide(color: Color(0xFFF1F3F5))),
          ),
          child: Row(
            children: [
              SizedBox(
                width: colTanggalWidth,
                child: _buildSkeletonBox(width: 90, height: 14),
              ),
              SizedBox(
                width: colJamWidth,
                child: _buildSkeletonBox(width: 70, height: 14),
              ),
              SizedBox(
                width: colKelasWidth,
                child: _buildSkeletonBox(width: 80, height: 14),
              ),
              SizedBox(
                width: colMapelWidth,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildSkeletonBox(width: 130, height: 14),
                    const SizedBox(height: 6),
                    _buildSkeletonBox(width: 80, height: 11),
                  ],
                ),
              ),
              SizedBox(
                width: colGuruWidth,
                child: _buildSkeletonBox(width: 100, height: 14),
              ),
              if (showActionColumn)
                SizedBox(
                  width: colAksiWidth,
                  child: Center(
                    child: _buildSkeletonBox(width: 60, height: 16),
                  ),
                ),
            ],
          ),
        );
      }),
    );
  }

  Widget _buildSkeletonBox({required double width, required double height}) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: const Color(0xFFE5E7EB),
        borderRadius: BorderRadius.circular(4),
      ),
    );
  }

  // --- STATE ERROR: "Gagal memuat data jadwal" + Tombol "Coba Lagi" ---
  Widget _buildErrorState() {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 48, horizontal: 20),
      child: Center(
        child: Column(
          children: [
            const Icon(
              Icons.error_outline_rounded,
              size: 44,
              color: Color(0xFFDC2626),
            ),
            const SizedBox(height: 12),
            Text(
              'Gagal memuat data jadwal',
              style: GoogleFonts.poppins(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: _textDark,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Terjadi kendala saat menghubungkan ke server.',
              style: GoogleFonts.poppins(
                fontSize: 12.5,
                color: _textMuted,
              ),
            ),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF1E1B2E),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              onPressed: _simulateReload,
              icon: const Icon(Icons.refresh_rounded, size: 16),
              label: Text('Coba Lagi', style: GoogleFonts.poppins()),
            ),
          ],
        ),
      ),
    );
  }

  // --- FOOTER PAGINATION ---
  Widget _buildPaginationFooter() {
    final total = _queryResult.total;
    final totalPages = _queryResult.totalPages;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Text(
              'Menampilkan ${_queryResult.items.length} dari $total alokasi jadwal untuk $_selectedClass',
              style: GoogleFonts.poppins(
                fontSize: 12,
                color: _textMuted,
              ),
            ),
          ),
          Row(
            children: [
              TextButton(
                onPressed: _currentPage > 1
                    ? () {
                        setState(() => _currentPage--);
                        _refreshData();
                      }
                    : null,
                child: Text(
                  'Sebelumnya',
                  style: GoogleFonts.poppins(
                    fontSize: 12,
                    color: _currentPage > 1
                        ? _textDark
                        : _textMuted.withValues(alpha: 0.5),
                  ),
                ),
              ),
              const SizedBox(width: 4),
              for (int p = 1; p <= totalPages; p++) ...[
                InkWell(
                  borderRadius: BorderRadius.circular(6),
                  onTap: () {
                    if (_currentPage != p) {
                      setState(() => _currentPage = p);
                      _refreshData();
                    }
                  },
                  child: Container(
                    width: 30,
                    height: 30,
                    decoration: BoxDecoration(
                      color: _currentPage == p
                          ? const Color(0xFF1E1B2E)
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      '$p',
                      style: GoogleFonts.poppins(
                        fontSize: 12,
                        fontWeight: _currentPage == p
                            ? FontWeight.w600
                            : FontWeight.w400,
                        color: _currentPage == p ? Colors.white : _textDark,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 4),
              ],
              TextButton(
                onPressed: _currentPage < totalPages
                    ? () {
                        setState(() => _currentPage++);
                        _refreshData();
                      }
                    : null,
                child: Text(
                  'Berikutnya',
                  style: GoogleFonts.poppins(
                    fontSize: 12,
                    color: _currentPage < totalPages
                        ? _textDark
                        : _textMuted.withValues(alpha: 0.5),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // --- MODAL UBAH JADWAL PELAJARAN (SESUAI GAMBAR 1, 2, 3, 4, 5) ---
  void _showEditScheduleModal(ScheduleItem item) {
    if (item.type == ScheduleType.kegiatan) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Jadwal kegiatan tidak dapat diubah langsung. Silakan kembalikan ke jadwal pelajaran terlebih dahulu.',
            style: GoogleFonts.poppins(fontSize: 12),
          ),
          backgroundColor: const Color(0xFFDC2626),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    DateTime selectedDate = item.date;
    final initialDateStr = item.dayAndDate.contains(',')
        ? item.dayAndDate
        : _formatHariTanggal(selectedDate);
    final dateController = TextEditingController(text: initialDateStr);

    // Ekstrak jam mulai & selesai
    final parts = item.timeRange.split('-');
    final startTimeStr = parts.isNotEmpty ? parts[0].trim() : '07.00';
    final endTimeStr = parts.length > 1 ? parts[1].trim() : '08.30';

    final startTimeController = TextEditingController(text: startTimeStr);
    final endTimeController = TextEditingController(text: endTimeStr);

    String selectedClass = item.className;
    String selectedSubject = item.subjectName;
    String selectedTeacher = item.teacherName;
    String? submitError;

    // 1. Inisialisasi controller dan data pilihan
    final classOptions = [
      'XTKJ 1',
      'XII TKJ 3',
      ..._service.classOptions.where((c) => c != 'Semua Kelas'),
    ];
    if (!classOptions.contains(selectedClass)) {
      classOptions.insert(0, selectedClass);
    }

    final subjectOptions = [
      'Matematika',
      'PKN',
      'Matematika Wajib',
      'Fisika Dasar',
      'Kimia Terapan',
      'Bahasa Indonesia',
      'Biologi Keanekaragaman Hayati',
      'Bahasa Inggris Lanjutan',
      'Pendidikan Pancasila',
      'Informatika & Pemrograman',
      'Sejarah Indonesia',
      'Pendidikan Jasmani & Olahraga',
      'Seni Budaya & Keterampilan',
    ];
    if (!subjectOptions.contains(selectedSubject)) {
      subjectOptions.insert(0, selectedSubject);
    }

    final teacherOptions = [
      'Pak Tono · tono@eabsensi.sch.id',
      'Guru Tidak Valid',
      ..._service.teacherOptions.where((t) => t != 'Semua Guru'),
    ];
    if (!teacherOptions.contains(selectedTeacher)) {
      teacherOptions.insert(0, selectedTeacher);
    }

    showDialog(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.45),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          // 1. Validasi Jam Terbalik (Jam mulai >= Jam selesai)
          final startMin = DummyScheduleService.parseTimeToMinutes(
              startTimeController.text.trim());
          final endMin = DummyScheduleService.parseTimeToMinutes(
              endTimeController.text.trim());
          final bool isTimeInverted =
              startMin != null && endMin != null && startMin >= endMin;
          final String? timeError = isTimeInverted
              ? 'Jam mulai harus sebelum jam selesai'
              : null;

          // 2. Validasi Bentrok Jadwal (Slot jadwal sudah terisi)
          final conflictSchedule = _service.findSlotConflict(
            currentId: item.id,
            date: selectedDate,
            startTime: startTimeController.text.trim(),
            endTime: endTimeController.text.trim(),
            className: selectedClass,
            teacherName: selectedTeacher,
          );
          final bool hasSlotConflict = conflictSchedule != null;

          // 3. Validasi Field (Kelas tidak aktif, Mapel tidak aktif, Guru tidak valid)
          final bool isClassError = selectedClass == 'XII TKJ 3';
          final String? classError = isClassError
              ? 'Kelas tidak aktif, tidak dapat dipilih'
              : null;

          final bool isSubjectError = selectedSubject == 'PKN';
          final String? subjectError = isSubjectError
              ? 'Mata pelajaran tidak aktif, tidak dapat dipilih'
              : null;

          final bool isTeacherError =
              selectedTeacher.toLowerCase().contains('tidak valid');
          final String? teacherError =
              isTeacherError ? 'Guru tidak valid' : null;

          final bool isAnyFieldError = isTimeInverted || isClassError || isSubjectError || isTeacherError;

          return Dialog(
            backgroundColor: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            insetPadding:
                const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 22, 24, 24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Header Modal (Ikon Pensil Ungu + Badge + Judul + Close 'x')
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 38,
                          height: 38,
                          decoration: const BoxDecoration(
                            color: Color(0xFF4F46E5),
                            shape: BoxShape.circle,
                          ),
                          alignment: Alignment.center,
                          child: const Icon(
                            Icons.edit_rounded,
                            color: Colors.white,
                            size: 19,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 7, vertical: 2.5),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFEFF6FF),
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                    child: Text(
                                      'UBAH JADWAL',
                                      style: GoogleFonts.poppins(
                                        fontSize: 9.5,
                                        fontWeight: FontWeight.w700,
                                        color: const Color(0xFF2563EB),
                                        letterSpacing: 0.4,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    '• Semester Ganjil',
                                    style: GoogleFonts.poppins(
                                      fontSize: 11,
                                      color: _textMuted,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 3),
                              Text(
                                'Ubah jadwal — $selectedClass, ${dateController.text}',
                                style: GoogleFonts.poppins(
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w700,
                                  color: _textDark,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                        InkWell(
                          borderRadius: BorderRadius.circular(6),
                          onTap: () => Navigator.pop(ctx),
                          child: const Padding(
                            padding: EdgeInsets.all(4),
                            child: Icon(
                              Icons.close_rounded,
                              size: 20,
                              color: Color(0xFF9CA3AF),
                            ),
                          ),
                        ),
                      ],
                    ),

                    // BANNER VALIDASI / ERROR KOREKSI JADWAL (PRD Flow 2)
                    if (submitError != null) ...[
                      const SizedBox(height: 14),
                      _buildInlineBanner(
                        title: 'Gagal Menyimpan Koreksi Jadwal',
                        message: submitError!,
                      ),
                    ] else if (hasSlotConflict) ...[
                      const SizedBox(height: 14),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 10),
                        decoration: BoxDecoration(
                          color: isAnyFieldError
                              ? const Color(0xFFFEF2F2)
                              : const Color(0xFFFFFBEB),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: isAnyFieldError
                                ? const Color(0xFFFEE2E2)
                                : const Color(0xFFFEF08A),
                          ),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              isAnyFieldError
                                  ? Icons.error_outline_rounded
                                  : Icons.warning_amber_rounded,
                              size: 16,
                              color: isAnyFieldError
                                  ? const Color(0xFFDC2626)
                                  : const Color(0xFFD97706),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Slot jadwal sudah terisi',
                                style: GoogleFonts.poppins(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w500,
                                  color: isAnyFieldError
                                      ? const Color(0xFFDC2626)
                                      : const Color(0xFF92400E),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],

                    const SizedBox(height: 18),

                    // SECTION 1: WAKTU PELAKSANAAN
                    Row(
                      children: [
                        const Icon(
                          Icons.access_time_rounded,
                          size: 15,
                          color: Color(0xFF4F46E5),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'WAKTU PELAKSANAAN',
                          style: GoogleFonts.poppins(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: _textDark,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),

                    // Field Tanggal
                    Text(
                      'TANGGAL',
                      style: GoogleFonts.poppins(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                        color: _textMuted,
                      ),
                    ),
                    const SizedBox(height: 4),
                    InkWell(
                      borderRadius: BorderRadius.circular(8),
                      onTap: () async {
                        final picked = await showDatePicker(
                          context: context,
                          initialDate: selectedDate,
                          firstDate: DateTime(2026, 1, 1),
                          lastDate: DateTime(2028, 12, 31),
                          builder: (context, child) {
                            return Theme(
                              data: ThemeData.light().copyWith(
                                colorScheme: const ColorScheme.light(
                                  primary: Color(0xFF4F46E5),
                                  onPrimary: Colors.white,
                                  onSurface: Color(0xFF1E1B2E),
                                ),
                              ),
                              child: child!,
                            );
                          },
                        );
                        if (picked != null) {
                          setModalState(() {
                            selectedDate = picked;
                            dateController.text = _formatHariTanggal(picked);
                          });
                        }
                      },
                      child: Container(
                        height: 40,
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: _borderColor),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              dateController.text,
                              style: GoogleFonts.poppins(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w500,
                                color: _textDark,
                              ),
                            ),
                            const Icon(
                              Icons.calendar_today_outlined,
                              size: 16,
                              color: Color(0xFF9CA3AF),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),

                    // Field Jam Mulai & Jam Selesai
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'JAM MULAI',
                                style: GoogleFonts.poppins(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w600,
                                  color: _textMuted,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Container(
                                height: 40,
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 12),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(
                                    color: isTimeInverted
                                        ? const Color(0xFFDC2626)
                                        : _borderColor,
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: TextField(
                                        controller: startTimeController,
                                        style: GoogleFonts.poppins(
                                            fontSize: 12.5),
                                        decoration: const InputDecoration(
                                          border: InputBorder.none,
                                          isDense: true,
                                          contentPadding: EdgeInsets.zero,
                                        ),
                                        onChanged: (_) {
                                          setModalState(() {});
                                        },
                                      ),
                                    ),
                                    const Icon(
                                      Icons.access_time_rounded,
                                      size: 16,
                                      color: Color(0xFF9CA3AF),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'JAM SELESAI',
                                style: GoogleFonts.poppins(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w600,
                                  color: _textMuted,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Container(
                                height: 40,
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 12),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(
                                    color: isTimeInverted
                                        ? const Color(0xFFDC2626)
                                        : _borderColor,
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: TextField(
                                        controller: endTimeController,
                                        style: GoogleFonts.poppins(
                                            fontSize: 12.5),
                                        decoration: const InputDecoration(
                                          border: InputBorder.none,
                                          isDense: true,
                                          contentPadding: EdgeInsets.zero,
                                        ),
                                        onChanged: (_) {
                                          setModalState(() {});
                                        },
                                      ),
                                    ),
                                    const Icon(
                                      Icons.access_time_rounded,
                                      size: 16,
                                      color: Color(0xFF9CA3AF),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),

                    // Pesan Error Jam Terbalik (Gambar 3 & 4)
                    if (timeError != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 5, left: 2),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.error_outline_rounded,
                              size: 13,
                              color: Color(0xFFDC2626),
                            ),
                            const SizedBox(width: 4),
                            Text(
                              timeError,
                              style: GoogleFonts.poppins(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w500,
                                color: const Color(0xFFDC2626),
                              ),
                            ),
                          ],
                        ),
                      ),

                    const SizedBox(height: 18),

                    // SECTION 2: DATA PERKULIAHAN / PELAJARAN
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            const Icon(
                              Icons.school_outlined,
                              size: 16,
                              color: Color(0xFF4F46E5),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              'DATA PERKULIAHAN / PELAJARAN',
                              style: GoogleFonts.poppins(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: _textDark,
                                letterSpacing: 0.5,
                              ),
                            ),
                          ],
                        ),
                        InkWell(
                          borderRadius: BorderRadius.circular(4),
                          onTap: () {
                            setModalState(() {
                              selectedClass = item.className;
                              selectedSubject = item.subjectName;
                              selectedTeacher = item.teacherName;
                              startTimeController.text = startTimeStr;
                              endTimeController.text = endTimeStr;
                            });
                          },
                          child: Text(
                            'Reset Pilihan',
                            style: GoogleFonts.poppins(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: const Color(0xFF2563EB),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),

                    // Baris: Kelas & Mata Pelajaran
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'KELAS',
                                style: GoogleFonts.poppins(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w600,
                                  color: _textMuted,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Container(
                                height: 40,
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 10),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(
                                    color: isClassError
                                        ? const Color(0xFFDC2626)
                                        : _borderColor,
                                  ),
                                ),
                                child: DropdownButtonHideUnderline(
                                  child: DropdownButton<String>(
                                    value: selectedClass,
                                    isExpanded: true,
                                    icon: const Icon(
                                      Icons.keyboard_arrow_down_rounded,
                                      size: 18,
                                      color: Color(0xFF9CA3AF),
                                    ),
                                    style: GoogleFonts.poppins(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w500,
                                      color: _textDark,
                                    ),
                                    items: classOptions
                                        .map((c) => DropdownMenuItem(
                                            value: c,
                                            child: Text(c,
                                                overflow:
                                                    TextOverflow.ellipsis)))
                                        .toList(),
                                    onChanged: (val) {
                                      if (val != null) {
                                        setModalState(() {
                                          selectedClass = val;
                                        });
                                      }
                                    },
                                  ),
                                ),
                              ),
                              if (classError != null)
                                Padding(
                                  padding:
                                      const EdgeInsets.only(top: 4, left: 2),
                                  child: Row(
                                    children: [
                                      const Icon(
                                        Icons.error_outline_rounded,
                                        size: 12,
                                        color: Color(0xFFDC2626),
                                      ),
                                      const SizedBox(width: 4),
                                      Expanded(
                                        child: Text(
                                          classError,
                                          style: GoogleFonts.poppins(
                                            fontSize: 10,
                                            fontWeight: FontWeight.w500,
                                            color: const Color(0xFFDC2626),
                                          ),
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'MATA PELAJARAN',
                                style: GoogleFonts.poppins(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w600,
                                  color: _textMuted,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Container(
                                height: 40,
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 10),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(
                                    color: isSubjectError
                                        ? const Color(0xFFDC2626)
                                        : _borderColor,
                                  ),
                                ),
                                child: DropdownButtonHideUnderline(
                                  child: DropdownButton<String>(
                                    value: selectedSubject,
                                    isExpanded: true,
                                    icon: const Icon(
                                      Icons.keyboard_arrow_down_rounded,
                                      size: 18,
                                      color: Color(0xFF9CA3AF),
                                    ),
                                    style: GoogleFonts.poppins(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w500,
                                      color: _textDark,
                                    ),
                                    items: subjectOptions
                                        .map((s) => DropdownMenuItem(
                                            value: s,
                                            child: Text(s,
                                                overflow:
                                                    TextOverflow.ellipsis)))
                                        .toList(),
                                    onChanged: (val) {
                                      if (val != null) {
                                        setModalState(() {
                                          selectedSubject = val;
                                        });
                                      }
                                    },
                                  ),
                                ),
                              ),
                              if (subjectError != null)
                                Padding(
                                  padding:
                                      const EdgeInsets.only(top: 4, left: 2),
                                  child: Row(
                                    children: [
                                      const Icon(
                                        Icons.error_outline_rounded,
                                        size: 12,
                                        color: Color(0xFFDC2626),
                                      ),
                                      const SizedBox(width: 4),
                                      Expanded(
                                        child: Text(
                                          subjectError,
                                          style: GoogleFonts.poppins(
                                            fontSize: 10,
                                            fontWeight: FontWeight.w500,
                                            color: const Color(0xFFDC2626),
                                          ),
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),

                    // Guru Pengajar Sesuai Desain PRD (Ada label Terverifikasi)
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'GURU PENGAJAR',
                          style: GoogleFonts.poppins(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w600,
                            color: _textMuted,
                          ),
                        ),
                        Text(
                          'Terverifikasi',
                          style: GoogleFonts.poppins(
                            fontSize: 11,
                            fontWeight: FontWeight.w500,
                            color: const Color(0xFF2563EB),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Container(
                      height: 40,
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: isTeacherError
                              ? const Color(0xFFDC2626)
                              : _borderColor,
                        ),
                      ),
                      child: DropdownButtonHideUnderline(
                        child: DropdownButton<String>(
                          value: selectedTeacher,
                          isExpanded: true,
                          icon: const Icon(
                            Icons.keyboard_arrow_down_rounded,
                            size: 18,
                            color: Color(0xFF9CA3AF),
                          ),
                          style: GoogleFonts.poppins(
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                            color: _textDark,
                          ),
                          items: teacherOptions
                              .map((t) => DropdownMenuItem(
                                  value: t,
                                  child: Text(t,
                                      overflow: TextOverflow.ellipsis)))
                              .toList(),
                          onChanged: (val) {
                            if (val != null) {
                              setModalState(() {
                                selectedTeacher = val;
                              });
                            }
                          },
                        ),
                      ),
                    ),
                    if (teacherError != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 4, left: 2),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.error_outline_rounded,
                              size: 12,
                              color: Color(0xFFDC2626),
                            ),
                            const SizedBox(width: 4),
                            Text(
                              teacherError,
                              style: GoogleFonts.poppins(
                                fontSize: 10,
                                fontWeight: FontWeight.w500,
                                color: const Color(0xFFDC2626),
                              ),
                            ),
                          ],
                        ),
                      ),

                    const SizedBox(height: 24),

                    // TOMBOL AKSI (Batal / Muat ulang / Simpan)
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            side: const BorderSide(color: Color(0xFFD1D5DB)),
                            foregroundColor: const Color(0xFF4B5563),
                            padding: const EdgeInsets.symmetric(
                                horizontal: 18, vertical: 10),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                          onPressed: () => Navigator.pop(ctx),
                          child: Text(
                            'Batal',
                            style: GoogleFonts.poppins(
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),

                        // Tombol Utama Sesuai PRD Flow 2: Klik "Simpan"
                        // - Valid & slot tidak bentrok -> Tersimpan, tabel ter-update
                        // - Slot bentrok / data tidak valid -> Pesan error, tetap di modal
                        ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF4F46E5),
                            foregroundColor: Colors.white,
                            elevation: 0,
                            padding: const EdgeInsets.symmetric(
                                horizontal: 20, vertical: 10),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                          onPressed: () {
                            // 1. Validasi Jam Mulai >= Jam Selesai
                            if (isTimeInverted) {
                              setModalState(() {
                                submitError = timeError ?? 'Jam mulai harus sebelum jam selesai';
                              });
                              return;
                            }

                            // 2. Validasi Field Error (Kelas/Mapel tidak aktif, Guru tidak valid)
                            if (isClassError || isSubjectError || isTeacherError) {
                              setModalState(() {
                                submitError = 'Harap perbaiki data yang tidak aktif atau tidak valid sebelum menyimpan.';
                              });
                              return;
                            }

                            // 3. Validasi Slot Bentrok (PRD Flow 2: Slot bentrok -> Pesan error, tetap di modal)
                            if (hasSlotConflict) {
                              setModalState(() {
                                submitError = 'Slot jadwal bentrok! Kelas atau guru pengampu sudah memiliki jadwal pada tanggal dan jam ini.';
                              });
                              return;
                            }

                            // Valid & slot tidak bentrok -> Tersimpan, modal ditutup, tabel ter-update
                            submitError = null;
                            _performSave(
                              ctx: ctx,
                              item: item,
                              selectedDate: selectedDate,
                              startTime: startTimeController.text,
                              endTime: endTimeController.text,
                              selectedClass: selectedClass,
                              selectedSubject: selectedSubject,
                              selectedTeacher: selectedTeacher,
                            );
                          },
                          icon: const Icon(Icons.check_rounded, size: 16),
                          label: Text(
                            'Simpan Perubahan',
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
              ),
            ),
          );
        },
      ),
    );
  }

  void _performSave({
    required BuildContext ctx,
    required ScheduleItem item,
    required DateTime selectedDate,
    required String startTime,
    required String endTime,
    required String selectedClass,
    required String selectedSubject,
    required String selectedTeacher,
  }) {
    final newTime = '${startTime.trim()} - ${endTime.trim()}';
    final dayAndDateFormatted = _formatHariTanggal(selectedDate);
    final updated = item.copyWith(
      date: selectedDate,
      dayAndDate: dayAndDateFormatted,
      dayName: _namaHariLengkap(selectedDate.weekday),
      timeRange: newTime,
      className: selectedClass,
      subjectName: selectedSubject,
      teacherName: selectedTeacher,
    );
    _service.updateScheduleOnBackend(updated);
    Navigator.pop(ctx);
    _refreshData();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Jadwal "${updated.subjectName}" berhasil diperbarui.',
          style: GoogleFonts.poppins(fontSize: 12),
        ),
        backgroundColor: const Color(0xFF4F46E5),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  // --- MODAL UBAH JADI KEGIATAN SEKOLAH (SESUAI PRD FLOW 3: TUNGGAL ATAU BEBERAPA BARIS) ---
  void _showConvertToActivityDialog([ScheduleItem? item, List<ScheduleItem>? items]) {
    final targetList = items ?? (item != null ? [item] : <ScheduleItem>[]);
    if (targetList.isEmpty) return;
    final isBulk = targetList.length > 1;
    final singleItem = targetList.first;

    final activityNameController = TextEditingController();
    String? validationError;
    final latestItem = !isBulk ? _service.findById(singleItem.id) : null;
    final int errorCondition = latestItem == null && !isBulk
        ? 2 // Tidak Ditemukan
        : (latestItem?.type == ScheduleType.kegiatan && !isBulk
            ? 1 // Sudah Kegiatan (Race Condition)
            : 0); // Normal

    showDialog(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.45),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          return Dialog(
            backgroundColor: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            insetPadding:
                const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 500),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 20, 24, 22),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Header Modal
                    Row(
                      children: [
                        Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            color: const Color(0xFFF3E8FF),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          alignment: Alignment.center,
                          child: const Icon(
                            Icons.event_repeat_rounded,
                            color: Color(0xFF7C3AED),
                            size: 20,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                isBulk
                                    ? 'Ubah ${targetList.length} Jadwal jadi Kegiatan'
                                    : 'Ubah Jadwal jadi Kegiatan Sekolah',
                                style: GoogleFonts.poppins(
                                  fontSize: 15.5,
                                  fontWeight: FontWeight.w700,
                                  color: _textDark,
                                ),
                              ),
                              Text(
                                isBulk
                                    ? 'Alihkan ${targetList.length} baris pelajaran terpilih menjadi agenda kegiatan sekolah'
                                    : 'Alihkan slot jam pelajaran menjadi agenda kegiatan sekolah',
                                style: GoogleFonts.poppins(
                                  fontSize: 11.5,
                                  color: _textMuted,
                                ),
                              ),
                            ],
                          ),
                        ),
                        InkWell(
                          borderRadius: BorderRadius.circular(6),
                          onTap: () => Navigator.pop(ctx),
                          child: const Padding(
                            padding: EdgeInsets.all(4),
                            child: Icon(
                              Icons.close_rounded,
                              size: 20,
                              color: Color(0xFF9CA3AF),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),

                    // Baris Ringkasan dengan Ikon Sesuai Isi Jadwal (Sesuai PRD 7.A & Flow 3)
                    if (isBulk)
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF8FAFC),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: const Color(0xFFE2E8F0)),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(6),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFEFF6FF),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: const Icon(
                                    Icons.checklist_rounded,
                                    size: 16,
                                    color: Color(0xFF2563EB),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    '${targetList.length} Jadwal Terpilih yang Akan Diubah',
                                    style: GoogleFonts.poppins(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w700,
                                      color: _textDark,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            ConstrainedBox(
                              constraints: const BoxConstraints(maxHeight: 120),
                              child: SingleChildScrollView(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: targetList.map((target) => Padding(
                                    padding: const EdgeInsets.symmetric(vertical: 3),
                                    child: Row(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        const Text('• ', style: TextStyle(color: Color(0xFF7C3AED), fontWeight: FontWeight.bold)),
                                        Expanded(
                                          child: Text(
                                            '${target.className} — ${target.subjectName} (${target.dayAndDate}, ${target.timeRange})',
                                            style: GoogleFonts.poppins(fontSize: 11.5, color: _textDark),
                                          ),
                                        ),
                                      ],
                                    ),
                                  )).toList(),
                                ),
                              ),
                            ),
                          ],
                        ),
                      )
                    else
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF8FAFC),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: const Color(0xFFE2E8F0)),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Judul Mata Pelajaran Semula dengan Ikon Buku
                            Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(6),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFEFF6FF),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: const Icon(
                                    Icons.menu_book_rounded,
                                    size: 16,
                                    color: Color(0xFF2563EB),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'MATA PELAJARAN YANG AKAN DIUBAH',
                                        style: GoogleFonts.poppins(
                                          fontSize: 9.5,
                                          fontWeight: FontWeight.w600,
                                          color: _textMuted,
                                          letterSpacing: 0.5,
                                        ),
                                      ),
                                      Text(
                                        singleItem.subjectName,
                                        style: GoogleFonts.poppins(
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.w700,
                                          color: _textDark,
                                        ),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            const Divider(height: 1, color: Color(0xFFE2E8F0)),
                            const SizedBox(height: 10),

                            // Rincian Jadwal: Tanggal, Jam, Kelas, Guru Pengampu
                            Wrap(
                              spacing: 14,
                              runSpacing: 8,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                // Ikon Kalender & Tanggal
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(
                                      Icons.calendar_today_outlined,
                                      size: 13,
                                      color: Color(0xFF2563EB),
                                    ),
                                    const SizedBox(width: 5),
                                    Text(
                                      singleItem.dayAndDate.contains(',')
                                          ? singleItem.dayAndDate
                                          : _formatHariTanggal(singleItem.date),
                                      style: GoogleFonts.poppins(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w500,
                                        color: _textDark,
                                      ),
                                    ),
                                  ],
                                ),
                                // Ikon Jam & Waktu Alokasi
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(
                                      Icons.access_time_rounded,
                                      size: 13,
                                      color: Color(0xFF4F46E5),
                                    ),
                                    const SizedBox(width: 5),
                                    Text(
                                      '${singleItem.timeRange} WIB',
                                      style: GoogleFonts.poppins(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w500,
                                        color: _textDark,
                                      ),
                                    ),
                                  ],
                                ),
                                // Ikon Kelas
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(
                                      Icons.meeting_room_outlined,
                                      size: 14,
                                      color: Color(0xFF7C3AED),
                                    ),
                                    const SizedBox(width: 5),
                                    Text(
                                      singleItem.className,
                                      style: GoogleFonts.poppins(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w600,
                                        color: _textDark,
                                      ),
                                    ),
                                  ],
                                ),
                                // Ikon Guru Pengampu
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(
                                      Icons.person_outline_rounded,
                                      size: 14,
                                      color: Color(0xFF0D9488),
                                    ),
                                    const SizedBox(width: 5),
                                    Text(
                                      singleItem.teacherName,
                                      style: GoogleFonts.poppins(
                                        fontSize: 11.5,
                                        color: _textMuted,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    const SizedBox(height: 14),

                    // Input Nama Kegiatan
                    Text(
                      'Nama Kegiatan *',
                      style: GoogleFonts.poppins(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: _textDark,
                      ),
                    ),
                    const SizedBox(height: 6),
                    TextField(
                      controller: activityNameController,
                      decoration: InputDecoration(
                        hintText: 'Contoh: Upacara Bendera',
                        hintStyle: GoogleFonts.poppins(
                          fontSize: 12.5,
                          color: const Color(0xFF9CA3AF),
                        ),
                        contentPadding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 11),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                          borderSide: BorderSide(
                            color: validationError != null
                                ? _activeRedColor
                                : _borderColor,
                          ),
                        ),
                      ),
                      style: GoogleFonts.poppins(fontSize: 12.5),
                      onChanged: (_) {
                        if (validationError != null) {
                          setModalState(() => validationError = null);
                        }
                      },
                    ),
                    // Pesan Error Validasi di bawah input
                    if (validationError != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 4, left: 2),
                        child: Text(
                          validationError!,
                          style: GoogleFonts.poppins(
                            fontSize: 11,
                            fontWeight: FontWeight.w500,
                            color: _activeRedColor,
                          ),
                        ),
                      ),
                    const SizedBox(height: 12),

                    // Catatan Info Biru Muda (Sesuai PRD 7.A)
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 10),
                      decoration: BoxDecoration(
                        color: const Color(0xFFEFF6FF),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: const Color(0xFFDBEAFE)),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(
                            Icons.info_outline_rounded,
                            size: 16,
                            color: Color(0xFF2563EB),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Guru tetap tercatat dan tetap mengisi jurnal pada jadwal ini. Siswa akan menerima notifikasi.',
                              style: GoogleFonts.poppins(
                                fontSize: 11,
                                color: const Color(0xFF1E40AF),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                    // Banner Error Race Condition (Sesuai PRD 7.B)
                    if (errorCondition == 1) ...[
                      const SizedBox(height: 12),
                      _buildInlineBanner(
                        title: 'Perubahan Tidak Dapat Diproses',
                        message: 'Jadwal ini sudah berupa kegiatan sekolah',
                      ),
                    ] else if (errorCondition == 2) ...[
                      const SizedBox(height: 12),
                      _buildInlineBanner(
                        title: 'Jadwal Tidak Ditemukan',
                        message: 'Jadwal tidak ditemukan.',
                      ),
                    ],

                    const SizedBox(height: 20),

                    // Tombol Aksi: Batal / Simpan (atau Tutup jika error)
                    if (errorCondition == 0)
                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          OutlinedButton(
                            style: OutlinedButton.styleFrom(
                              side: const BorderSide(color: Color(0xFFD1D5DB)),
                              foregroundColor: const Color(0xFF4B5563),
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 18, vertical: 10),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                            ),
                            onPressed: () => Navigator.pop(ctx),
                            child: Text('Batal',
                                style: GoogleFonts.poppins(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w500)),
                          ),
                          const SizedBox(width: 12),
                          ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF7C3AED),
                              foregroundColor: Colors.white,
                              elevation: 0,
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 20, vertical: 10),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                            ),
                            onPressed: () {
                              final text = activityNameController.text.trim();
                              if (text.isEmpty) {
                                setModalState(() {
                                  validationError =
                                      'Nama kegiatan wajib diisi';
                                });
                                return;
                              }

                              for (final target in targetList) {
                                _service.convertToActivityOnBackend(target.id, text);
                              }
                              Navigator.pop(ctx);
                              _refreshData();
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    isBulk
                                        ? '${targetList.length} jadwal berhasil diubah menjadi kegiatan "$text". Notifikasi terkirim ke siswa.'
                                        : 'Jadwal berhasil diubah menjadi kegiatan "$text". Notifikasi terkirim ke siswa.',
                                    style: GoogleFonts.poppins(fontSize: 12),
                                  ),
                                  backgroundColor: const Color(0xFF7C3AED),
                                  behavior: SnackBarBehavior.floating,
                                ),
                              );
                            },
                            child: Text('Simpan',
                                style: GoogleFonts.poppins(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600)),
                          ),
                        ],
                      )
                    else
                      SizedBox(
                        width: double.infinity,
                        height: 40,
                        child: ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF3843D0),
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                          onPressed: () => Navigator.pop(ctx),
                          child: Text('Tutup',
                              style: GoogleFonts.poppins(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600)),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  // --- MODAL KEMBALIKAN KE JADWAL PELAJARAN (SESUAI PRD 7.A & 7.B) ---
  void _showRevertToLessonDialog(ScheduleItem item) {
    // Kondisi error PRD 7.B:
    // Cek apakah kegiatan sudah memiliki data peserta/absensi (Epic 8) atau sudah tidak ditemukan
    final latestItem = _service.findById(item.id);
    final int errorCondition = latestItem == null
        ? 2 // Tidak Ditemukan
        : (latestItem.hasRelatedData
            ? 1 // Ada data absensi/peserta -> tidak dapat dikembalikan
            : 0); // Normal

    showDialog(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.45),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          return Dialog(
            backgroundColor: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            insetPadding:
                const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 500),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 20, 24, 22),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Header Modal
                    Row(
                      children: [
                        Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            color: const Color(0xFFFEF3C7),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          alignment: Alignment.center,
                          child: const Icon(
                            Icons.school_outlined,
                            color: Color(0xFFD97706),
                            size: 20,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Kembalikan ke Jadwal Pelajaran?',
                                style: GoogleFonts.poppins(
                                  fontSize: 15.5,
                                  fontWeight: FontWeight.w700,
                                  color: _textDark,
                                ),
                              ),
                              Text(
                                'Pengembalian kegiatan ke slot jadwal mata pelajaran semula',
                                style: GoogleFonts.poppins(
                                  fontSize: 11.5,
                                  color: _textMuted,
                                ),
                              ),
                            ],
                          ),
                        ),
                        InkWell(
                          borderRadius: BorderRadius.circular(6),
                          onTap: () => Navigator.pop(ctx),
                          child: const Padding(
                            padding: EdgeInsets.all(4),
                            child: Icon(
                              Icons.close_rounded,
                              size: 20,
                              color: Color(0xFF9CA3AF),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),

                    // Baris Ringkasan dengan Ikon Sesuai Isi Jadwal (Sesuai PRD 7.A)
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: const Color(0xFFE2E8F0)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Judul Nama Kegiatan Saat Ini dengan Ikon Kegiatan
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(6),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFFEF3C7),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: const Icon(
                                  Icons.campaign_outlined,
                                  size: 16,
                                  color: Color(0xFFD97706),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'NAMA KEGIATAN SAAT INI',
                                      style: GoogleFonts.poppins(
                                        fontSize: 9.5,
                                        fontWeight: FontWeight.w600,
                                        color: _textMuted,
                                        letterSpacing: 0.5,
                                      ),
                                    ),
                                    Text(
                                      item.subjectName,
                                      style: GoogleFonts.poppins(
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w700,
                                        color: _textDark,
                                      ),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          const Divider(height: 1, color: Color(0xFFE2E8F0)),
                          const SizedBox(height: 10),

                          // Rincian Jadwal: Tanggal, Jam, Kelas, Mata Pelajaran Asal
                          Wrap(
                            spacing: 14,
                            runSpacing: 8,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              // Ikon Kalender & Tanggal
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(
                                    Icons.calendar_today_outlined,
                                    size: 13,
                                    color: Color(0xFF2563EB),
                                  ),
                                  const SizedBox(width: 5),
                                  Text(
                                    item.dayAndDate.contains(',')
                                        ? item.dayAndDate
                                        : _formatHariTanggal(item.date),
                                    style: GoogleFonts.poppins(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w500,
                                      color: _textDark,
                                    ),
                                  ),
                                ],
                              ),
                              // Ikon Jam & Waktu Alokasi
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(
                                    Icons.access_time_rounded,
                                    size: 13,
                                    color: Color(0xFF4F46E5),
                                  ),
                                  const SizedBox(width: 5),
                                  Text(
                                    '${item.timeRange} WIB',
                                    style: GoogleFonts.poppins(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w500,
                                      color: _textDark,
                                    ),
                                  ),
                                ],
                              ),
                              // Ikon Kelas
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(
                                    Icons.meeting_room_outlined,
                                    size: 14,
                                    color: Color(0xFF7C3AED),
                                  ),
                                  const SizedBox(width: 5),
                                  Text(
                                    item.className,
                                    style: GoogleFonts.poppins(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w600,
                                      color: _textDark,
                                    ),
                                  ),
                                ],
                              ),
                              // Ikon Mata Pelajaran Asal
                              if (item.originalSubjectName != null)
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(
                                      Icons.menu_book_outlined,
                                      size: 13,
                                      color: Color(0xFFD97706),
                                    ),
                                    const SizedBox(width: 5),
                                    Text(
                                      'Asal: ${item.originalSubjectName}',
                                      style: GoogleFonts.poppins(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w600,
                                        color: const Color(0xFF92400E),
                                      ),
                                    ),
                                  ],
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),

                    // Kotak Peringatan Kuning (PRD 7.A)
                    if (errorCondition == 0)
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 10),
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
                              color: Color(0xFFD97706),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Jadwal akan kembali menampilkan mata pelajaran semula. Nama kegiatan akan dihapus.',
                                style: GoogleFonts.poppins(
                                  fontSize: 11.5,
                                  color: const Color(0xFF92400E),
                                ),
                              ),
                            ),
                          ],
                        ),
                      )
                    // Error Banner 1: Kegiatan sudah memiliki data peserta/absensi (PRD 7.B)
                    else if (errorCondition == 1)
                      _buildInlineBanner(
                        title: 'Tidak Dapat Dikembalikan',
                        message:
                            'Kegiatan sudah memiliki data peserta/absensi, tidak dapat dikembalikan',
                      )
                    // Error Banner 2: Jadwal tidak ditemukan (PRD 7.B)
                    else
                      _buildInlineBanner(
                        title: 'Jadwal Tidak Ditemukan',
                        message: 'Jadwal tidak ditemukan.',
                      ),

                    const SizedBox(height: 20),

                    // Tombol Aksi: Batal / Kembalikan (atau Tutup jika ada error)
                    if (errorCondition == 0)
                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          OutlinedButton(
                            style: OutlinedButton.styleFrom(
                              side: const BorderSide(color: Color(0xFFD1D5DB)),
                              foregroundColor: const Color(0xFF4B5563),
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 18, vertical: 10),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                            ),
                            onPressed: () => Navigator.pop(ctx),
                            child: Text('Batal',
                                style: GoogleFonts.poppins(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w500)),
                          ),
                          const SizedBox(width: 12),
                          ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFFD97706),
                              foregroundColor: Colors.white,
                              elevation: 0,
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 20, vertical: 10),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                            ),
                            onPressed: () {
                              _service.revertToLessonOnBackend(item.id);
                              Navigator.pop(ctx);
                              _refreshData();
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    'Kegiatan berhasil dikembalikan ke Jadwal Pelajaran semula.',
                                    style: GoogleFonts.poppins(fontSize: 12),
                                  ),
                                  backgroundColor: const Color(0xFF2563EB),
                                  behavior: SnackBarBehavior.floating,
                                ),
                              );
                            },
                            child: Text('Kembalikan',
                                style: GoogleFonts.poppins(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600)),
                          ),
                        ],
                      )
                    else
                      SizedBox(
                        width: double.infinity,
                        height: 40,
                        child: ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF3843D0),
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                          onPressed: () => Navigator.pop(ctx),
                          child: Text('Tutup',
                              style: GoogleFonts.poppins(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600)),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildInlineBanner({required String title, required String message}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF1F0),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFFFDE8E8)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.warning_amber_rounded,
            size: 18,
            color: Color(0xFFDC2626),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: GoogleFonts.poppins(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: const Color(0xFFDC2626),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  message,
                  style: GoogleFonts.poppins(
                    fontSize: 11.5,
                    color: const Color(0xFFB91C1C),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // --- MODAL KONFIRMASI HAPUS JADWAL (PRD & DESAIN GAMBAR 1, 2, 3) ---
  void _showDeleteConfirm(ScheduleItem item) {
    // Mode status sesuai data real-time:
    // 0 = Normal (Gambar 1: Penghapusan Permanen -> Batal / Hapus Permanen)
    // 1 = Jadwal sudah punya data terkait (Gambar 2: Tidak Dapat Dihapus -> Tutup)
    // 2 = Jadwal tidak ditemukan (Gambar 3: Jadwal Tidak Ditemukan -> Tutup)
    final latestItem = _service.findById(item.id);
    int modalCondition = latestItem == null
        ? 2
        : (latestItem.hasRelatedData ? 1 : 0);

    showDialog(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.45),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          return Dialog(
            backgroundColor: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 20, 24, 22),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Header Modal (Ikon Tong Sampah Merah + Judul + Tombol Close 'x')
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: const Color(0xFFFDE8E8),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          alignment: Alignment.center,
                          child: const Icon(
                            Icons.delete_outline_rounded,
                            color: Color(0xFFE02424),
                            size: 22,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Hapus Jadwal?',
                                style: GoogleFonts.poppins(
                                  fontSize: 16.5,
                                  fontWeight: FontWeight.w700,
                                  color: _textDark,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'Konfirmasi penghapusan alokasi slot jam pelajaran',
                                style: GoogleFonts.poppins(
                                  fontSize: 12,
                                  color: _textMuted,
                                ),
                              ),
                            ],
                          ),
                        ),
                        InkWell(
                          borderRadius: BorderRadius.circular(6),
                          onTap: () => Navigator.pop(ctx),
                          child: const Padding(
                            padding: EdgeInsets.all(4),
                            child: Icon(
                              Icons.close_rounded,
                              size: 20,
                              color: Color(0xFF9CA3AF),
                            ),
                          ),
                        ),
                      ],
                    ),

                    // Kotak Ringkasan Informasi Jadwal (Background Biru Muda)
                    Container(
                      margin: const EdgeInsets.only(top: 18, bottom: 16),
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF4F6FC),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'MATA PELAJARAN / KEGIATAN',
                            style: GoogleFonts.poppins(
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                              color: _textMuted,
                              letterSpacing: 0.5,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            item.subjectName,
                            style: GoogleFonts.poppins(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: _textDark,
                            ),
                          ),
                          const SizedBox(height: 14),

                          // Baris: Hari & Tanggal | Jam Alokasi
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Hari & Tanggal',
                                      style: GoogleFonts.poppins(
                                        fontSize: 10.5,
                                        color: _textMuted,
                                      ),
                                    ),
                                    const SizedBox(height: 3),
                                    Row(
                                      children: [
                                        const Icon(
                                          Icons.calendar_today_outlined,
                                          size: 13,
                                          color: Color(0xFF2563EB),
                                        ),
                                        const SizedBox(width: 6),
                                        Expanded(
                                          child: Text(
                                            item.dayAndDate.contains(',')
                                                ? item.dayAndDate
                                                : _formatHariTanggal(item.date),
                                            style: GoogleFonts.poppins(
                                              fontSize: 11.5,
                                              fontWeight: FontWeight.w500,
                                              color: _textDark,
                                            ),
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Jam Alokasi',
                                      style: GoogleFonts.poppins(
                                        fontSize: 10.5,
                                        color: _textMuted,
                                      ),
                                    ),
                                    const SizedBox(height: 3),
                                    Row(
                                      children: [
                                        const Icon(
                                          Icons.access_time_rounded,
                                          size: 13,
                                          color: Color(0xFF2563EB),
                                        ),
                                        const SizedBox(width: 6),
                                        Expanded(
                                          child: Text(
                                            '${item.timeRange} WIB',
                                            style: GoogleFonts.poppins(
                                              fontSize: 11.5,
                                              fontWeight: FontWeight.w500,
                                              color: _textDark,
                                            ),
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),

                          // Baris: Ruang / Tempat | Kelas
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Ruang / Tempat',
                                      style: GoogleFonts.poppins(
                                        fontSize: 10.5,
                                        color: _textMuted,
                                      ),
                                    ),
                                    const SizedBox(height: 3),
                                    Row(
                                      children: [
                                        const Icon(
                                          Icons.meeting_room_outlined,
                                          size: 14,
                                          color: Color(0xFF2563EB),
                                        ),
                                        const SizedBox(width: 6),
                                        Expanded(
                                          child: Text(
                                            item.room,
                                            style: GoogleFonts.poppins(
                                              fontSize: 11.5,
                                              fontWeight: FontWeight.w500,
                                              color: _textDark,
                                            ),
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Kelas',
                                      style: GoogleFonts.poppins(
                                        fontSize: 10.5,
                                        color: _textMuted,
                                      ),
                                    ),
                                    const SizedBox(height: 3),
                                    Row(
                                      children: [
                                        const Icon(
                                          Icons.school_outlined,
                                          size: 14,
                                          color: Color(0xFF2563EB),
                                        ),
                                        const SizedBox(width: 6),
                                        Expanded(
                                          child: Text(
                                            item.className,
                                            style: GoogleFonts.poppins(
                                              fontSize: 11.5,
                                              fontWeight: FontWeight.w500,
                                              color: _textDark,
                                            ),
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 14),

                          // Baris: Tenaga Pengajar
                          Row(
                            children: [
                              const Icon(
                                Icons.person_outline_rounded,
                                size: 14,
                                color: Color(0xFF6B7280),
                              ),
                              const SizedBox(width: 6),
                              Text(
                                'Tenaga Pengajar:',
                                style: GoogleFonts.poppins(
                                  fontSize: 11,
                                  color: _textMuted,
                                ),
                              ),
                              const Spacer(),
                              Text(
                                item.teacherName,
                                style: GoogleFonts.poppins(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                  color: _textDark,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),

                    // Kotak Peringatan / Banner Validasi Error Sesuai PRD
                    // Kondisi 0: Normal -> "Penghapusan Permanen" (Gambar 1)
                    if (modalCondition == 0)
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFFF1F0),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: const Color(0xFFFDE8E8)),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Icon(
                              Icons.warning_amber_rounded,
                              size: 18,
                              color: Color(0xFFDC2626),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Penghapusan Permanen',
                                    style: GoogleFonts.poppins(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      color: const Color(0xFFDC2626),
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    'Penghapusan ini permanen dan tidak bisa dibatalkan.',
                                    style: GoogleFonts.poppins(
                                      fontSize: 11.5,
                                      color: const Color(0xFFB91C1C),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      )
                    // Kondisi 1: Error Data Terkait -> "Tidak Dapat Dihapus" (Gambar 2 & PRD B)
                    else if (modalCondition == 1)
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFFF1F0),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: const Color(0xFFFDE8E8)),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Icon(
                              Icons.warning_amber_rounded,
                              size: 18,
                              color: Color(0xFFDC2626),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Tidak Dapat Dihapus',
                                    style: GoogleFonts.poppins(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      color: const Color(0xFFDC2626),
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    'Jadwal sudah memiliki data terkait dan tidak dapat dihapus.',
                                    style: GoogleFonts.poppins(
                                      fontSize: 11.5,
                                      color: const Color(0xFFB91C1C),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      )
                    // Kondisi 2: Error Jadwal Tidak Ditemukan (Gambar 3 & PRD B)
                    else
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFFF1F0),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: const Color(0xFFFDE8E8)),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Icon(
                              Icons.warning_amber_rounded,
                              size: 18,
                              color: Color(0xFFDC2626),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Jadwal Tidak Ditemukan',
                                    style: GoogleFonts.poppins(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      color: const Color(0xFFDC2626),
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    'Jadwal tidak ditemukan.',
                                    style: GoogleFonts.poppins(
                                      fontSize: 11.5,
                                      color: const Color(0xFFB91C1C),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),

                    const SizedBox(height: 20),

                    // Tombol Aksi Sesuai Kondisi
                    if (modalCondition == 0)
                      // Tombol Batal & Hapus Permanen (Sesuai Gambar 1)
                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          OutlinedButton(
                            style: OutlinedButton.styleFrom(
                              side: const BorderSide(color: Color(0xFFD1D5DB)),
                              foregroundColor: const Color(0xFF4B5563),
                              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                            ),
                            onPressed: () => Navigator.pop(ctx),
                            child: Text(
                              'Batal',
                              style: GoogleFonts.poppins(
                                fontSize: 13,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFFDC2626),
                              foregroundColor: Colors.white,
                              elevation: 0,
                              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                            ),
                            onPressed: () {
                              // PRD Flow 4: Cek race condition saat tombol ditekan
                              final freshItem = _service.findById(item.id);
                              if (freshItem == null) {
                                setModalState(() {
                                  modalCondition = 2; // Jadwal tidak ditemukan
                                });
                                return;
                              }
                              if (freshItem.hasRelatedData) {
                                // Ternyata sudah ada data terkait (race condition) -> Pesan error, batal terhapus
                                setModalState(() {
                                  modalCondition = 1; // Tidak dapat dihapus
                                });
                                return;
                              }

                              // Benar belum ada data terkait -> Terhapus permanen, hilang dari tabel
                              _service.deleteScheduleOnBackend(item.id);
                              Navigator.pop(ctx);
                              _refreshData();
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    'Alokasi jadwal "${item.subjectName}" berhasil dihapus permanen.',
                                    style: GoogleFonts.poppins(fontSize: 12),
                                  ),
                                  backgroundColor: const Color(0xFFDC2626),
                                  behavior: SnackBarBehavior.floating,
                                ),
                              );
                            },
                            icon: const Icon(Icons.delete_outline_rounded, size: 16),
                            label: Text(
                              'Hapus Permanen',
                              style: GoogleFonts.poppins(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      )
                    else
                      // Tombol Tunggal "Tutup" Biru/Ungu (Sesuai Gambar 2 & Gambar 3)
                      SizedBox(
                        width: double.infinity,
                        height: 42,
                        child: ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF3843D0),
                            foregroundColor: Colors.white,
                            elevation: 0,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                          onPressed: () => Navigator.pop(ctx),
                          child: Text(
                            'Tutup',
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
          );
        },
      ),
    );
  }
}
