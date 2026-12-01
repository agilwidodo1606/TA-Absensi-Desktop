import 'dart:async';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../widgets/app_sidebar.dart';
import '../widgets/master_data_navigator.dart';
import '../widgets/master_data_top_bar.dart';
import 'account_detail_page.dart';
import 'access_denied_page.dart';
import 'add_staff_account_page.dart';

/// Entrypoint standalone: Memungkinkan file ini dijalankan langsung
/// dengan perintah: `flutter run -t lib/pages/account_list_page.dart`
void main() {
  runApp(const _StandaloneAccountListApp());
}

class _StandaloneAccountListApp extends StatelessWidget {
  const _StandaloneAccountListApp();

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'E-Absensi - Daftar Akun',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        textTheme: GoogleFonts.poppinsTextTheme(),
        scaffoldBackgroundColor: const Color(0xFFF5F6FA),
      ),
      home: const AccountListPage(),
    );
  }
}

/// Model data akun dalam tabel daftar akun
class UserAccountItem {
  final String nama;
  final String email;
  final String username;
  final List<String> roles; // Bisa lebih dari 1 role per akun
  final String status; // 'Aktif' | 'Nonaktif'
  final bool isArchived; // Penanda arsip
  final String? nisn;
  final String? kelas;
  final String? jurusan;
  final String? deskripsiRole;
  final bool isRoleLocked;

  const UserAccountItem({
    required this.nama,
    required this.email,
    required this.username,
    required this.roles,
    required this.status,
    this.isArchived = false,
    this.nisn,
    this.kelas,
    this.jurusan,
    this.deskripsiRole,
    this.isRoleLocked = true,
  });
}

/// Halaman Daftar Akun (Manajemen Akun)
/// Sesuai spesifikasi halaman: Daftar Halaman, Komponen & Detail Validasi Error
class AccountListPage extends StatefulWidget {
  const AccountListPage({super.key});

  @override
  State<AccountListPage> createState() => _AccountListPageState();
}

class _AccountListPageState extends State<AccountListPage>
    with SingleTickerProviderStateMixin {
  // Warna tema konsisten dengan desain sebelumnya
  static const Color sidebarBg = Color(0xFF221C38);
  static const Color sidebarActivePill = Color(0xFF383153);
  static const Color sidebarTextMuted = Color(0xFF9E9AA8);
  static const Color pageBg = Color(0xFFF5F6FA);
  static const Color cardBorderColor = Color(0xFFE5E7EB);
  static const Color textDark = Color(0xFF1E1B2E);
  static const Color textMuted = Color(0xFF6B7280);
  static const Color textSubtle = Color(0xFF9CA3AF);
  static const Color primaryPurple = Color(0xFF6C4AB6);
  static const Color tableHeaderBg = Color(0xFFD6DAE0);

  // State menu sidebar aktif
  String _selectedMenu = AppSidebar.menuManajemenAkun;

  void _handleSidebarMenu(String menu) {
    if (menu == AppSidebar.menuManajemenAkun) return;
    MasterDataNavigator.navigate(
      context,
      menu,
      currentMenu: AppSidebar.menuManajemenAkun,
    );
  }

  // State search & filter
  final TextEditingController _searchController = TextEditingController();
  Timer? _debounceTimer;

  // 7 Pilihan role sesuai spesifikasi
  final List<String> _availableRoles = [
    'Admin',
    'Waka Kurikulum',
    'Waka Kesiswaan',
    'Guru Mata Pelajaran',
    'Wali Kelas',
    'Staf',
    'Siswa',
  ];

  // Role multi-select (kosong = Semua Role)
  final Set<String> _selectedRoles = {};

  // Status single-select: 'Semua' / 'Aktif' / 'Nonaktif'
  String _selectedStatus = 'Semua';

  // Toggle "Tampilkan Arsip" (default OFF)
  bool _showArchived = false;

  // State data / loading / error
  bool _isLoading = false;
  bool _hasError = false;

  // Pagination
  int _currentPage = 1;
  final int _totalPages = 82;

  // Animation controller untuk skeleton shimmer loading
  late AnimationController _shimmerController;

  // Data master akun realistis
  final List<UserAccountItem> _allAccounts = [
    const UserAccountItem(
      nama: 'Ahmad Fauzi',
      email: 'ahmadfauzi@gmail.com',
      username: 'ahmadf',
      roles: ['Guru Mata Pelajaran', 'Waka Kurikulum'],
      status: 'Aktif',
      nisn: '198502142010011003',
      kelas: 'Guru Fisika',
      jurusan: 'Pendidik',
    ),
    const UserAccountItem(
      nama: 'Siti Aminah',
      email: 'siti.aminah@sekolah.sch.id',
      username: 'ami',
      roles: ['Guru Mata Pelajaran', 'Wali Kelas'],
      status: 'Aktif',
      nisn: '199008222015022001',
      kelas: 'Guru Bahasa Indonesia',
      jurusan: 'Pendidik',
    ),
    const UserAccountItem(
      nama: 'Yanto Sanso',
      email: 'yanto.sanso@sekolah.sch.id',
      username: 'yanto',
      roles: ['Guru Mata Pelajaran'],
      status: 'Aktif',
      nisn: '198703112012011005',
      kelas: 'Guru Matematika',
      jurusan: 'Pendidik',
    ),
    const UserAccountItem(
      nama: 'Amanda Thea',
      email: 'amanda.thea@gmail.com',
      username: 'amanda.thea',
      roles: ['Siswa'],
      status: 'Aktif',
      nisn: '0051234504',
      kelas: 'XII RPL 1',
      jurusan: 'XII - Rekayasa Perangkat Lunak 1',
    ),
    const UserAccountItem(
      nama: 'Budi Santoso',
      email: 'budi.santoso@sekolah.sch.id',
      username: 'budi_staf',
      roles: ['Staf', 'Admin'],
      status: 'Aktif',
      nisn: '199201012018031002',
      kelas: 'Tata Usaha',
      jurusan: 'Tenaga Kependidikan',
    ),
    const UserAccountItem(
      nama: 'Dina Marlina',
      email: 'dina.marlina@gmail.com',
      username: 'dinam',
      roles: ['Siswa'],
      status: 'Nonaktif',
      nisn: '0051234599',
      kelas: 'XII RPL 2',
      jurusan: 'XII - Rekayasa Perangkat Lunak 2',
    ),
    const UserAccountItem(
      nama: 'Hendra Gunawan',
      email: 'hendra.gunawan@sekolah.sch.id',
      username: 'hendrag',
      roles: ['Waka Kesiswaan', 'Guru Mata Pelajaran'],
      status: 'Aktif',
      nisn: '198105052008011012',
      kelas: 'Guru BK',
      jurusan: 'Pendidik',
    ),
    const UserAccountItem(
      nama: 'Ratna Sari',
      email: 'ratna.sari@gmail.com',
      username: 'ratnas',
      roles: ['Siswa'],
      status: 'Nonaktif',
      isArchived: true,
      nisn: '0041239911',
      kelas: 'Alumni 2025',
      jurusan: 'XII - Rekayasa Perangkat Lunak 1',
    ),
    const UserAccountItem(
      nama: 'Eko Prasetyo',
      email: 'eko.prasetyo@sekolah.sch.id',
      username: 'ekop',
      roles: ['Guru Mata Pelajaran'],
      status: 'Nonaktif',
      isArchived: true,
      nisn: '197904122005011008',
      kelas: 'Pensiun',
      jurusan: 'Pendidik',
    ),
    const UserAccountItem(
      nama: 'Rian Hidayat',
      email: 'rian.hidayat@sekolah.sch.id',
      username: 'rianh',
      roles: ['Staf'],
      status: 'Aktif',
      nisn: '199307182020121004',
      kelas: 'Laboran Komputer',
      jurusan: 'Tenaga Kependidikan',
    ),
  ];

  @override
  void initState() {
    super.initState();
    _shimmerController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _debounceTimer?.cancel();
    _searchController.dispose();
    _shimmerController.dispose();
    super.dispose();
  }

  // Realtime debounce search
  void _onSearchChanged(String _) {
    _debounceTimer?.cancel();
    _debounceTimer = Timer(const Duration(milliseconds: 250), () {
      setState(() {});
    });
  }

  // List akun yang telah difilter
  List<UserAccountItem> get _filteredAccounts {
    if (_isLoading || _hasError) return [];

    final query = _searchController.text.trim().toLowerCase();
    return _allAccounts.where((account) {
      // 1. Toggle Arsip: jika false, akun ber-arsip tidak ditampilkan
      if (!_showArchived && account.isArchived) {
        return false;
      }

      // 2. Filter Search: Nama, Email, Username, atau NISN
      final matchQuery = query.isEmpty ||
          account.nama.toLowerCase().contains(query) ||
          account.username.toLowerCase().contains(query) ||
          account.email.toLowerCase().contains(query) ||
          (account.nisn?.toLowerCase().contains(query) ?? false);

      // 3. Filter Role: multi-select (jika kosong, artinya Semua Role)
      final matchRole = _selectedRoles.isEmpty ||
          account.roles.any((r) => _selectedRoles.contains(r));

      // 4. Filter Status: 'Semua' / 'Aktif' / 'Nonaktif'
      final matchStatus = _selectedStatus == 'Semua' ||
          account.status.toLowerCase() == _selectedStatus.toLowerCase();

      return matchQuery && matchRole && matchStatus;
    }).toList();
  }

  void _retryLoadData() {
    setState(() {
      _isLoading = true;
      _hasError = false;
    });
    Future.delayed(const Duration(milliseconds: 700), () {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _hasError = false;
        });
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final hideSidebar = EmbeddedSidebarScope.isEmbedded(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth >= 960;

        return Scaffold(
          backgroundColor: pageBg,
          drawer: (isWide || hideSidebar)
              ? null
              : AppSidebarDrawer(
                  selectedMenu: AppSidebar.menuManajemenAkun,
                  onSelectMenu: _handleSidebarMenu,
                ),
          body: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Sidebar Navigation Kiri Reusable
              if (isWide && !hideSidebar)
                SizedBox(
                  width: AppSidebar.sidebarWidth,
                  child: AppSidebar(
                    selectedMenu: AppSidebar.menuManajemenAkun,
                    onSelectMenu: _handleSidebarMenu,
                  ),
                ),

              // Area Konten Utama Kanan
              Expanded(
                child: Column(
                  children: [
                    // Navbar Atas Reusable Konsisten dengan Data Siswa
                    MasterDataTopBar(
                      isWide: isWide,
                      breadcrumbs: const ['Master Data', 'Manajemen Akun'],
                      roleBadgeLabel: 'Admin',
                      userName: 'Budi Santoso, S.Kom',
                      userSubtitle: 'Super Administrator',
                    ),

                    // Scrollable Konten Utama
                    Expanded(
                      child: SingleChildScrollView(
                        padding: EdgeInsets.symmetric(
                          horizontal: isWide ? 36.0 : 16.0,
                          vertical: 22.0,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Heading: Judul Halaman & Tombol "+ Tambah Akun Staf"
                            _buildTitleAndAddButton(isWide),
                            const SizedBox(height: 24),

                            // Baris Pencarian, Filter Role, Filter Status & Toggle Arsip
                            _buildSearchAndFilters(isWide),
                            const SizedBox(height: 20),

                            // 4 Kartu KPI Ringkasan
                            _buildKpiSummaryCards(isWide),
                            const SizedBox(height: 24),

                            // Tabel Akun (Header, Rows, Empty, Loading, Error)
                            _buildAccountTable(isWide),
                            const SizedBox(height: 20),

                            // Pagination & Info Menampilkan Akun
                            _buildPaginationSection(isWide),
                            const SizedBox(height: 40),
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

  // ===========================================================================
  // SIDEBAR (KONSISTEN DENGAN TEMA SEBELUMNYA)
  // ===========================================================================

  Widget _buildSidebarDrawer(BuildContext context) {
    return Drawer(
      backgroundColor: sidebarBg,
      child: SafeArea(
        child: _buildSidebarContent(context),
      ),
    );
  }

  Widget _buildSidebarContent(BuildContext context) {
    return Container(
      color: sidebarBg,
      child: Column(
        children: [
          // Logo & Nama Brand
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 28, 24, 24),
            child: Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(9),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.15),
                        blurRadius: 6,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  padding: const EdgeInsets.all(6),
                  child: Image.asset(
                    'assets/images/logo_emblem_transparent.png',
                    fit: BoxFit.contain,
                    errorBuilder: (_, __, ___) => const Icon(
                      Icons.dashboard_customize_rounded,
                      color: sidebarBg,
                      size: 20,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Text(
                  'E- Absensi',
                  style: GoogleFonts.poppins(
                    fontSize: 17,
                    fontWeight: FontWeight.w600,
                    color: Colors.white,
                    letterSpacing: 0.3,
                  ),
                ),
              ],
            ),
          ),

          // Menu Navigasi
          Expanded(
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              children: [
                _buildMenuItem(
                  icon: Icons.grid_view_rounded,
                  title: 'Dashboard',
                ),
                _buildMenuItem(
                  icon: Icons.calendar_today_outlined,
                  title: 'Jadwal',
                ),
                _buildMenuItem(
                  icon: Icons.assignment_outlined,
                  title: 'Rekap absensi',
                ),
                _buildMenuItem(
                  icon: Icons.verified_outlined,
                  title: 'Kegiatan sekolah',
                ),
                _buildMenuItem(
                  icon: Icons.badge_outlined,
                  title: 'Kehadiran guru',
                ),
                _buildMenuItem(
                  icon: Icons.menu_book_outlined,
                  title: 'Rekap jurnal',
                ),
                const SizedBox(height: 8),

                // Grup Menu: Data Master
                _buildExpandableGroup(
                  icon: Icons.dns_outlined,
                  title: 'Data master',
                  isExpanded: true,
                  children: [
                    _buildSubMenuItem(
                      icon: Icons.manage_accounts_outlined,
                      title: 'Manajemen akun',
                      isActive: _selectedMenu == 'Manajemen akun',
                    ),
                  ],
                ),
                const SizedBox(height: 8),

                _buildMenuItem(
                  icon: Icons.shield_outlined,
                  title: 'Hak akses',
                ),
                _buildMenuItem(
                  icon: Icons.swap_horiz_rounded,
                  title: 'Migrasi',
                ),
                _buildMenuItem(
                  icon: Icons.insights_rounded,
                  title: 'Log aktivitas',
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMenuItem({
    required IconData icon,
    required String title,
    bool isActive = false,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: () {
          if (title == 'Hak akses') {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => const AccessDeniedPage(),
              ),
            );
          } else {
            setState(() => _selectedMenu = title);
          }
        },
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
          margin: const EdgeInsets.symmetric(vertical: 2),
          decoration: BoxDecoration(
            color: isActive ? sidebarActivePill : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Row(
            children: [
              Icon(
                icon,
                size: 19,
                color: isActive ? Colors.white : sidebarTextMuted,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  title,
                  style: GoogleFonts.poppins(
                    fontSize: 13.5,
                    fontWeight: isActive ? FontWeight.w600 : FontWeight.w400,
                    color: isActive ? Colors.white : sidebarTextMuted,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildExpandableGroup({
    required IconData icon,
    required String title,
    required bool isExpanded,
    required List<Widget> children,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
          child: Row(
            children: [
              Icon(icon, size: 19, color: sidebarTextMuted),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  title,
                  style: GoogleFonts.poppins(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w400,
                    color: sidebarTextMuted,
                  ),
                ),
              ),
              Icon(
                isExpanded
                    ? Icons.keyboard_arrow_down_rounded
                    : Icons.keyboard_arrow_right_rounded,
                size: 18,
                color: sidebarTextMuted,
              ),
            ],
          ),
        ),
        if (isExpanded)
          Padding(
            padding: const EdgeInsets.only(left: 8),
            child: Column(children: children),
          ),
      ],
    );
  }

  Widget _buildSubMenuItem({
    required IconData icon,
    required String title,
    required bool isActive,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: () {
          if (title == 'Hak akses') {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => const AccessDeniedPage(),
              ),
            );
          } else {
            setState(() => _selectedMenu = title);
          }
        },
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
          margin: const EdgeInsets.symmetric(vertical: 2),
          decoration: BoxDecoration(
            color: isActive ? sidebarActivePill : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Row(
            children: [
              Icon(
                icon,
                size: 19,
                color: isActive ? Colors.white : sidebarTextMuted,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  title,
                  style: GoogleFonts.poppins(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: isActive ? Colors.white : sidebarTextMuted,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ===========================================================================
  // TOP APP BAR (NAVBAR ATAS DENGAN GARIS BORDER)
  // ===========================================================================

  Widget _buildTopHeader(bool isWide) {
    return Container(
      height: 68,
      padding: EdgeInsets.symmetric(horizontal: isWide ? 40 : 16),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(
          bottom: BorderSide(color: Color(0xFFF0F1F5), width: 1),
        ),
      ),
      child: Row(
        children: [
          if (!isWide)
            Builder(
              builder: (ctx) => IconButton(
                icon: const Icon(Icons.menu_rounded, color: textDark),
                onPressed: () => Scaffold.of(ctx).openDrawer(),
              ),
            ),
          Text(
            'Manajemen Akun',
            style: GoogleFonts.poppins(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: textDark,
            ),
          ),
          const Spacer(),

          // Lonceng Notifikasi + Red Badge (3)
          Stack(
            clipBehavior: Clip.none,
            children: [
              IconButton(
                icon: const Icon(
                  Icons.notifications_none_rounded,
                  color: textMuted,
                  size: 22,
                ),
                onPressed: () {},
              ),
              Positioned(
                top: 8,
                right: 8,
                child: Container(
                  padding: const EdgeInsets.all(3.5),
                  decoration: const BoxDecoration(
                    color: Color(0xFFEF4444),
                    shape: BoxShape.circle,
                  ),
                  constraints: const BoxConstraints(
                    minWidth: 16,
                    minHeight: 16,
                  ),
                  child: Center(
                    child: Text(
                      '3',
                      style: GoogleFonts.poppins(
                        fontSize: 9.5,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                        height: 1,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(width: 14),

          // User Profile Pill (Admin)
          Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: primaryPurple,
                  borderRadius: BorderRadius.circular(10),
                ),
                alignment: Alignment.center,
                child: Text(
                  'A',
                  style: GoogleFonts.poppins(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Admin',
                    style: GoogleFonts.poppins(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: textDark,
                      height: 1.2,
                    ),
                  ),
                  Text(
                    'Super Administrator',
                    style: GoogleFonts.poppins(
                      fontSize: 11,
                      fontWeight: FontWeight.w400,
                      color: textSubtle,
                      height: 1.2,
                    ),
                  ),
                ],
              ),
              const SizedBox(width: 6),
              const Icon(
                Icons.keyboard_arrow_down_rounded,
                size: 18,
                color: textSubtle,
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ===========================================================================
  // HEADING: JUDUL HALAMAN & TOMBOL "+ TAMBAH AKUN STAF"
  // ===========================================================================

  Widget _buildTitleAndAddButton(bool isWide) {
    return isWide
        ? Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildTitleSection(),
              _buildAddStaffButton(),
            ],
          )
        : Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildTitleSection(),
              const SizedBox(height: 16),
              _buildAddStaffButton(),
            ],
          );
  }

  Widget _buildTitleSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Sesuai spesifikasi: Judul halaman: "Daftar Akun"
        Text(
          'Daftar Akun',
          style: GoogleFonts.poppins(
            fontSize: 24,
            fontWeight: FontWeight.w700,
            color: textDark,
            letterSpacing: -0.2,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'Halaman utama Admin: melihat, mencari, dan memfilter seluruh akun beserta role dan statusnya.',
          style: GoogleFonts.poppins(
            fontSize: 13,
            fontWeight: FontWeight.w400,
            color: textMuted,
          ),
        ),
      ],
    );
  }

  // Sesuai spesifikasi: Tombol utama "+ Tambah Akun Staf" — warna solid/primary, pojok kanan atas sejajar judul halaman
  Widget _buildAddStaffButton() {
    return ElevatedButton.icon(
      onPressed: () async {
        final result = await Navigator.push<UserAccountItem>(
          context,
          MaterialPageRoute(builder: (_) => const AddStaffAccountPage()),
        );
        if (result != null) {
          setState(() {
            _allAccounts.insert(0, result);
          });
        }
      },
      icon: const Icon(Icons.add_rounded, size: 18, color: Colors.white),
      label: Text(
        'Tambah Akun Staf',
        style: GoogleFonts.poppins(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: Colors.white,
        ),
      ),
      style: ElevatedButton.styleFrom(
        backgroundColor: const Color(0xFF221C38),
        foregroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
        ),
        elevation: 0,
      ),
    );
  }

  // ===========================================================================
  // SEARCH & FILTER ROW (PENCARIAN, FILTER ROLE, FILTER STATUS, TOGGLE ARSIP)
  // ===========================================================================

  Widget _buildSearchAndFilters(bool isWide) {
    if (isWide) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          // 1. Input pencarian realtime/debounce
          Expanded(
            flex: 5,
            child: _buildSearchTextField(),
          ),
          const SizedBox(width: 12),

          // 2. Dropdown Filter "Role" — multi-select (checkbox di dalam dropdown, 7 pilihan)
          _buildRoleMultiSelectDropdown(),
          const SizedBox(width: 12),

          // 3. Dropdown Filter "Status" — single-select: Semua / Aktif / Nonaktif
          _buildStatusDropdown(),
          const SizedBox(width: 16),

          // 4. Toggle "Tampilkan Arsip" di ujung kanan baris filter
          _buildToggleArsip(),
        ],
      );
    } else {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildSearchTextField(),
          const SizedBox(height: 12),
          Wrap(
            spacing: 12,
            runSpacing: 12,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              _buildRoleMultiSelectDropdown(),
              _buildStatusDropdown(),
              _buildToggleArsip(),
            ],
          ),
        ],
      );
    }
  }

  // 1. Input Pencarian
  Widget _buildSearchTextField() {
    return Container(
      height: 44,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: cardBorderColor),
      ),
      alignment: Alignment.center,
      child: TextField(
        controller: _searchController,
        onChanged: _onSearchChanged,
        textAlignVertical: TextAlignVertical.center,
        style: GoogleFonts.poppins(fontSize: 13, color: textDark),
        decoration: InputDecoration(
          isCollapsed: true,
          contentPadding: const EdgeInsets.only(right: 12),
          hintText: 'Cari nama, email, atau NISN...',
          hintStyle: GoogleFonts.poppins(
            fontSize: 12.5,
            color: textSubtle,
          ),
          prefixIcon: const Icon(
            Icons.search_rounded,
            size: 20,
            color: textSubtle,
          ),
          prefixIconConstraints: const BoxConstraints(
            minWidth: 42,
            minHeight: 44,
          ),
          suffixIcon: _searchController.text.isNotEmpty
              ? GestureDetector(
                  onTap: () {
                    _searchController.clear();
                    setState(() {});
                  },
                  child: const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 10),
                    child: Icon(Icons.clear_rounded,
                        size: 16, color: textSubtle),
                  ),
                )
              : null,
          suffixIconConstraints: const BoxConstraints(
            minWidth: 36,
            minHeight: 44,
          ),
          border: InputBorder.none,
        ),
      ),
    );
  }

  // 2. Dropdown Filter "Role" — Multi-Select dengan Badge Counter
  Widget _buildRoleMultiSelectDropdown() {
    final bool hasSelection = _selectedRoles.isNotEmpty;

    return MenuAnchor(
      builder: (context, controller, child) {
        return InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: () {
            if (controller.isOpen) {
              controller.close();
            } else {
              controller.open();
            }
          },
          child: Container(
            height: 44,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: hasSelection ? primaryPurple : cardBorderColor,
                width: hasSelection ? 1.4 : 1,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  hasSelection ? 'Role' : 'Semua Role',
                  style: GoogleFonts.poppins(
                    fontSize: 13,
                    fontWeight:
                        hasSelection ? FontWeight.w600 : FontWeight.w500,
                    color: textDark,
                  ),
                ),
                if (hasSelection) ...[
                  const SizedBox(width: 6),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: primaryPurple,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      '${_selectedRoles.length}',
                      style: GoogleFonts.poppins(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ],
                const SizedBox(width: 6),
                const Icon(
                  Icons.keyboard_arrow_down_rounded,
                  size: 20,
                  color: textDark,
                ),
              ],
            ),
          ),
        );
      },
      menuChildren: [
        Container(
          width: 230,
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Header menu role
              Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Pilih Role',
                      style: GoogleFonts.poppins(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: textDark,
                      ),
                    ),
                    if (_selectedRoles.isNotEmpty)
                      GestureDetector(
                        onTap: () => setState(() => _selectedRoles.clear()),
                        child: Text(
                          'Reset',
                          style: GoogleFonts.poppins(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w500,
                            color: Colors.redAccent,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const Divider(height: 1, color: Color(0xFFE5E7EB)),
              // 7 pilihan role dengan checkbox
              ..._availableRoles.map((role) {
                final isChecked = _selectedRoles.contains(role);
                return InkWell(
                  onTap: () {
                    setState(() {
                      if (isChecked) {
                        _selectedRoles.remove(role);
                      } else {
                        _selectedRoles.add(role);
                      }
                    });
                  },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    child: Row(
                      children: [
                        SizedBox(
                          width: 20,
                          height: 20,
                          child: Checkbox(
                            value: isChecked,
                            activeColor: primaryPurple,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(4),
                            ),
                            onChanged: (val) {
                              setState(() {
                                if (val == true) {
                                  _selectedRoles.add(role);
                                } else {
                                  _selectedRoles.remove(role);
                                }
                              });
                            },
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            role,
                            style: GoogleFonts.poppins(
                              fontSize: 12.5,
                              fontWeight:
                                  isChecked ? FontWeight.w600 : FontWeight.w400,
                              color: textDark,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }),
            ],
          ),
        ),
      ],
    );
  }

  // 3. Dropdown Filter "Status" — Single Select: Semua / Aktif / Nonaktif
  Widget _buildStatusDropdown() {
    return Container(
      height: 44,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: cardBorderColor),
      ),
      alignment: Alignment.center,
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: _selectedStatus,
          icon: const Icon(
            Icons.keyboard_arrow_down_rounded,
            size: 20,
            color: textDark,
          ),
          style: GoogleFonts.poppins(
            fontSize: 13,
            fontWeight: FontWeight.w500,
            color: textDark,
          ),
          items: const [
            DropdownMenuItem(value: 'Semua', child: Text('Semua Status')),
            DropdownMenuItem(value: 'Aktif', child: Text('Aktif')),
            DropdownMenuItem(value: 'Nonaktif', child: Text('Nonaktif')),
          ],
          onChanged: (val) {
            if (val != null) setState(() => _selectedStatus = val);
          },
        ),
      ),
    );
  }

  // 4. Toggle "Tampilkan Arsip" di ujung kanan baris filter
  Widget _buildToggleArsip() {
    return Container(
      height: 44,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: _showArchived ? primaryPurple : cardBorderColor,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.archive_outlined,
            size: 16,
            color: _showArchived ? primaryPurple : textMuted,
          ),
          const SizedBox(width: 8),
          Text(
            'Tampilkan Arsip',
            style: GoogleFonts.poppins(
              fontSize: 12.5,
              fontWeight: _showArchived ? FontWeight.w600 : FontWeight.w400,
              color: _showArchived ? primaryPurple : textDark,
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(
            height: 24,
            width: 38,
            child: Switch(
              value: _showArchived,
              activeColor: primaryPurple,
              materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
              onChanged: (val) {
                setState(() => _showArchived = val);
              },
            ),
          ),
        ],
      ),
    );
  }

  // ===========================================================================
  // 4 KARTU STATISTIK KPI RINGKASAN
  // ===========================================================================

  Widget _buildKpiSummaryCards(bool isWide) {
    final totalAkun = 245;
    final akunAktif = 220;
    final akunNonaktif = 25;
    final totalStaf = 85;

    final cards = [
      _buildKpiCard('Total Akun', '$totalAkun'),
      _buildKpiCard('Akun Aktif', '$akunAktif'),
      _buildKpiCard('Akun Nonaktif', '$akunNonaktif'),
      _buildKpiCard('Total Staf', '$totalStaf'),
    ];

    if (isWide) {
      return Row(
        children: cards.map((card) {
          return Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: card,
            ),
          );
        }).toList(),
      );
    } else {
      return GridView.count(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        crossAxisCount: 2,
        mainAxisSpacing: 12,
        crossAxisSpacing: 12,
        childAspectRatio: 2.2,
        children: cards,
      );
    }
  }

  Widget _buildKpiCard(String label, String value) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: cardBorderColor),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            label,
            style: GoogleFonts.poppins(
              fontSize: 12.5,
              fontWeight: FontWeight.w400,
              color: textDark,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            value,
            style: GoogleFonts.poppins(
              fontSize: 22,
              fontWeight: FontWeight.w700,
              color: textDark,
            ),
          ),
        ],
      ),
    );
  }

  // ===========================================================================
  // TABEL AKUN (KOLOM: NAMA, EMAIL, ROLE, STATUS, AKSI)
  // ===========================================================================

  Widget _buildAccountTable(bool isWide) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: cardBorderColor),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          // Header Bar Abu-abu Tabel: Nama, Email, Role, Status, Aksi
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
            color: tableHeaderBg,
            child: Row(
              children: [
                // a. Nama
                Expanded(
                  flex: 3,
                  child: Text(
                    'Nama',
                    style: GoogleFonts.poppins(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: textDark,
                    ),
                  ),
                ),
                // b. Email
                Expanded(
                  flex: 3,
                  child: Text(
                    'Email',
                    style: GoogleFonts.poppins(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: textDark,
                    ),
                  ),
                ),
                // c. Role
                Expanded(
                  flex: 3,
                  child: Text(
                    'Role',
                    style: GoogleFonts.poppins(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: textDark,
                    ),
                  ),
                ),
                // d. Status
                Expanded(
                  flex: 2,
                  child: Text(
                    'Status',
                    style: GoogleFonts.poppins(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: textDark,
                    ),
                  ),
                ),
                // e. Aksi
                Expanded(
                  flex: 2,
                  child: Text(
                    'Aksi',
                    textAlign: TextAlign.center,
                    style: GoogleFonts.poppins(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: textDark,
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Area Isi Tabel: Loading / Error / Empty / Data List
          if (_isLoading)
            _buildLoadingSkeleton()
          else if (_hasError)
            _buildErrorState()
          else if (_filteredAccounts.isEmpty)
            _buildEmptyState()
          else
            _buildAccountRows(_filteredAccounts),
        ],
      ),
    );
  }

  // Baris-baris data akun
  Widget _buildAccountRows(List<UserAccountItem> accounts) {
    return ListView.separated(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: accounts.length,
      separatorBuilder: (_, __) => const Divider(
        height: 1,
        thickness: 1,
        color: Color(0xFFF3F4F6),
      ),
      itemBuilder: (context, index) {
        final item = accounts[index];
        // Sesuai spesifikasi: Seluruh baris clickable menuju Detail Akun (bukan hanya tombol "Detail")
        return Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: () => _navigateToDetail(item),
            hoverColor: const Color(0xFFF8F9FC),
            child: Container(
              padding: const EdgeInsets.symmetric(
                horizontal: 24,
                vertical: 16,
              ),
              child: Row(
                children: [
                  // a. Nama — teks tebal
                  Expanded(
                    flex: 3,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.nama,
                          style: GoogleFonts.poppins(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                            color: textDark,
                          ),
                        ),
                        if (item.username.isNotEmpty)
                          Text(
                            '@${item.username}',
                            style: GoogleFonts.poppins(
                              fontSize: 11.5,
                              color: textSubtle,
                            ),
                          ),
                      ],
                    ),
                  ),

                  // b. Email — teks abu-abu
                  Expanded(
                    flex: 3,
                    child: Text(
                      item.email,
                      style: GoogleFonts.poppins(
                        fontSize: 13,
                        fontWeight: FontWeight.w400,
                        color: textMuted,
                      ),
                    ),
                  ),

                  // c. Role — bisa lebih dari 1 badge berjejer dalam satu sel,
                  // dengan skema warna beda untuk Staf vs Siswa vs Wali Kelas
                  Expanded(
                    flex: 3,
                    child: Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: item.roles.map((role) {
                        return _buildRoleBadge(role);
                      }).toList(),
                    ),
                  ),

                  // d. Status — Badge Status utama: "Aktif" (hijau) atau "Nonaktif" (abu-merah muda)
                  // + Penanda Arsip jika ber-arsip dan toggle ON
                  Expanded(
                    flex: 2,
                    child: _buildStatusBadges(item),
                  ),

                  // e. Aksi — tombol kecil "Detail" (atau cukup ikon chevron >)
                  Expanded(
                    flex: 2,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        InkWell(
                          borderRadius: BorderRadius.circular(6),
                          onTap: () => _navigateToDetail(item),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 4,
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  'Detail',
                                  style: GoogleFonts.poppins(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w500,
                                    color: textMuted,
                                    decoration: TextDecoration.underline,
                                    decorationColor: textMuted,
                                  ),
                                ),
                                const SizedBox(width: 2),
                                const Icon(
                                  Icons.chevron_right_rounded,
                                  size: 15,
                                  color: textMuted,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  // ===========================================================================
  // BADGE ROLE DENGAN SKEMA WARNA BERDASARKAN KELOMPOK
  // ===========================================================================
  // Skema warna beda untuk kelompok Staf vs Siswa/Siswa Inti vs Wali Kelas
  Widget _buildRoleBadge(String role) {
    Color bg;
    Color text;
    Color border;

    if (role == 'Wali Kelas') {
      // Kelompok Wali Kelas (Amber / Emas)
      bg = const Color(0xFFFEF3C7);
      text = const Color(0xFFB45309);
      border = const Color(0xFFFDE68A);
    } else if (role == 'Siswa') {
      // Kelompok Siswa (Sky Blue)
      bg = const Color(0xFFE0F2FE);
      text = const Color(0xFF0369A1);
      border = const Color(0xFFBAE6FD);
    } else {
      // Kelompok Staf: Admin, Waka Kurikulum, Waka Kesiswaan, Guru Mata Pelajaran, Staf (Purple / Violet)
      bg = const Color(0xFFF3E8FF);
      text = const Color(0xFF6D28D9);
      border = const Color(0xFFDDD6FE);
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: border, width: 0.8),
      ),
      child: Text(
        role,
        style: GoogleFonts.poppins(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: text,
        ),
      ),
    );
  }

  // ===========================================================================
  // BADGE STATUS (UTAMA: AKTIF/NONAKTIF + PENANDA ARSIP)
  // ===========================================================================
  Widget _buildStatusBadges(UserAccountItem item) {
    final bool isAktif = item.status.toLowerCase() == 'aktif';
    final Color mainBg =
        isAktif ? const Color(0xFFDCFCE7) : const Color(0xFFFEE2E2);
    final Color mainText =
        isAktif ? const Color(0xFF15803D) : const Color(0xFFB91C1C);
    final Color mainBorder =
        isAktif ? const Color(0xFFBBF7D0) : const Color(0xFFFECACA);

    return Wrap(
      spacing: 6,
      runSpacing: 4,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        // Badge Status Utama: "Aktif" (hijau) atau "Nonaktif" (abu-merah muda)
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
          decoration: BoxDecoration(
            color: mainBg,
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: mainBorder, width: 0.8),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 6,
                height: 6,
                decoration: BoxDecoration(
                  color: mainText,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 5),
              Text(
                item.status,
                style: GoogleFonts.poppins(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: mainText,
                ),
              ),
            ],
          ),
        ),

        // Penanda Arsip: badge kedua kecil di sampingnya "Arsip" (abu/ungu + ikon kotak arsip)
        // Hanya terlihat saat toggle "Tampilkan Arsip" ON
        if (item.isArchived && _showArchived)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
            decoration: BoxDecoration(
              color: const Color(0xFFF1F5F9),
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: const Color(0xFFCBD5E1), width: 0.8),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.archive_outlined,
                  size: 11,
                  color: Color(0xFF475569),
                ),
                const SizedBox(width: 3.5),
                Text(
                  'Arsip',
                  style: GoogleFonts.poppins(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w500,
                    color: const Color(0xFF475569),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  // ===========================================================================
  // STATE KOSONG, STATE LOADING, STATE ERROR
  // ===========================================================================

  // State Kosong — ilustrasi sederhana + teks "Akun tidak ditemukan" + sub-teks "Coba ubah kata kunci atau filter pencarian"
  Widget _buildEmptyState() {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 48, horizontal: 24),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(
                color: const Color(0xFFF3F4F6),
                borderRadius: BorderRadius.circular(36),
              ),
              child: const Icon(
                Icons.search_off_rounded,
                size: 34,
                color: Color(0xFF9CA3AF),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Akun tidak ditemukan',
              style: GoogleFonts.poppins(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: textDark,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Coba ubah kata kunci atau filter pencarian',
              style: GoogleFonts.poppins(
                fontSize: 13,
                fontWeight: FontWeight.w400,
                color: textMuted,
              ),
            ),
            const SizedBox(height: 16),
            OutlinedButton(
              onPressed: () {
                setState(() {
                  _searchController.clear();
                  _selectedRoles.clear();
                  _selectedStatus = 'Semua';
                });
              },
              style: OutlinedButton.styleFrom(
                side: const BorderSide(color: Color(0xFFD1D5DB)),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              child: Text(
                'Reset Filter',
                style: GoogleFonts.poppins(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w500,
                  color: textDark,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // State Loading — 5-8 baris skeleton abu-abu berkedip menggantikan baris tabel
  Widget _buildLoadingSkeleton() {
    return AnimatedBuilder(
      animation: _shimmerController,
      builder: (context, child) {
        final opacity = 0.4 + (_shimmerController.value * 0.5);
        return Column(
          children: List.generate(6, (index) {
            return Container(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
              decoration: const BoxDecoration(
                border: Border(
                  bottom: BorderSide(color: Color(0xFFF3F4F6)),
                ),
              ),
              child: Opacity(
                opacity: opacity,
                child: Row(
                  children: [
                    // Nama skeleton
                    Expanded(
                      flex: 3,
                      child: Container(
                        height: 16,
                        margin: const EdgeInsets.only(right: 30),
                        decoration: BoxDecoration(
                          color: const Color(0xFFE5E7EB),
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                    ),
                    // Email skeleton
                    Expanded(
                      flex: 3,
                      child: Container(
                        height: 14,
                        margin: const EdgeInsets.only(right: 30),
                        decoration: BoxDecoration(
                          color: const Color(0xFFE5E7EB),
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                    ),
                    // Role skeleton
                    Expanded(
                      flex: 3,
                      child: Container(
                        height: 20,
                        width: 70,
                        margin: const EdgeInsets.only(right: 50),
                        decoration: BoxDecoration(
                          color: const Color(0xFFE5E7EB),
                          borderRadius: BorderRadius.circular(6),
                        ),
                      ),
                    ),
                    // Status skeleton
                    Expanded(
                      flex: 2,
                      child: Container(
                        height: 20,
                        width: 60,
                        margin: const EdgeInsets.only(right: 40),
                        decoration: BoxDecoration(
                          color: const Color(0xFFE5E7EB),
                          borderRadius: BorderRadius.circular(6),
                        ),
                      ),
                    ),
                    // Aksi skeleton
                    Expanded(
                      flex: 2,
                      child: Container(
                        height: 16,
                        margin: const EdgeInsets.symmetric(horizontal: 20),
                        decoration: BoxDecoration(
                          color: const Color(0xFFE5E7EB),
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          }),
        );
      },
    );
  }

  // State Error — ikon peringatan + teks "Gagal memuat data akun" + tombol "Coba Lagi"
  Widget _buildErrorState() {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 48, horizontal: 24),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                color: const Color(0xFFFEE2E2),
                borderRadius: BorderRadius.circular(32),
              ),
              child: const Icon(
                Icons.error_outline_rounded,
                size: 32,
                color: Colors.redAccent,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Gagal memuat data akun. Coba lagi.',
              style: GoogleFonts.poppins(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: textDark,
              ),
            ),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              onPressed: _retryLoadData,
              icon: const Icon(Icons.refresh_rounded,
                  size: 16, color: Colors.white),
              label: Text(
                'Coba Lagi',
                style: GoogleFonts.poppins(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: Colors.white,
                ),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: primaryPurple,
                padding:
                    const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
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

  // ===========================================================================
  // PAGINATION & INFO FOOTER
  // ===========================================================================

  Widget _buildPaginationSection(bool isWide) {
    final visibleCount = _filteredAccounts.length;
    final totalAccounts = _showArchived ? 134 : 120;

    if (isWide) {
      return Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          // Info "Menampilkan 1-20 dari 134 akun" di kiri bawah
          Text(
            'Menampilkan 1-$visibleCount dari $totalAccounts akun',
            style: GoogleFonts.poppins(
              fontSize: 13,
              fontWeight: FontWeight.w400,
              color: textMuted,
            ),
          ),

          // Nomor halaman di tengah/kanan bawah tabel
          _buildPaginationNumbers(),
        ],
      );
    } else {
      return Column(
        children: [
          Text(
            'Menampilkan 1-$visibleCount dari $totalAccounts akun',
            style: GoogleFonts.poppins(
              fontSize: 12.5,
              fontWeight: FontWeight.w400,
              color: textMuted,
            ),
          ),
          const SizedBox(height: 12),
          _buildPaginationNumbers(),
        ],
      );
    }
  }

  Widget _buildPaginationNumbers() {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        // Panah Kiri (<)
        IconButton(
          visualDensity: VisualDensity.compact,
          icon:
              const Icon(Icons.chevron_left_rounded, size: 20, color: textDark),
          onPressed:
              _currentPage > 1 ? () => setState(() => _currentPage--) : null,
        ),
        const SizedBox(width: 4),

        _buildPageNumberItem(1),
        _buildPageNumberItem(2),
        _buildPageNumberItem(3),

        // Ellipsis (....)
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: Text(
            '....',
            style: GoogleFonts.poppins(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: textDark,
            ),
          ),
        ),

        _buildPageNumberItem(_totalPages),

        const SizedBox(width: 4),
        // Panah Kanan (>)
        IconButton(
          visualDensity: VisualDensity.compact,
          icon: const Icon(Icons.chevron_right_rounded,
              size: 20, color: textDark),
          onPressed: _currentPage < _totalPages
              ? () => setState(() => _currentPage++)
              : null,
        ),
      ],
    );
  }

  Widget _buildPageNumberItem(int pageNumber) {
    final isActive = _currentPage == pageNumber;
    return InkWell(
      borderRadius: BorderRadius.circular(6),
      onTap: () => setState(() => _currentPage = pageNumber),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: isActive
              ? Colors.black.withValues(alpha: 0.05)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(6),
        ),
        child: Text(
          '$pageNumber',
          style: GoogleFonts.poppins(
            fontSize: 13.5,
            fontWeight: isActive ? FontWeight.w700 : FontWeight.w500,
            color: textDark,
          ),
        ),
      ),
    );
  }

  // ===========================================================================
  // NAVIGASI KE DETAIL AKUN & ACTION HANDLER
  // ===========================================================================

  void _navigateToDetail(UserAccountItem item) async {
    final result = await Navigator.push<AccountDetailResult>(
      context,
      MaterialPageRoute(
        builder: (_) => AccountDetailPage(
          data: AccountDetailData(
            nama: item.nama,
            nisn: item.nisn ?? '0051234504',
            email: item.email,
            status: item.status.toUpperCase(),
            kelas: item.kelas ?? 'XII RPL 1',
            statusSinkron: 'Sinkron (Dapodik 2026/2027)',
            jurusan: item.jurusan ?? 'XII - Rekayasa Perangkat Lunak 1',
            role: item.roles.isNotEmpty ? item.roles.first : 'Siswa',
            roles: item.roles,
            deskripsiRole: item.deskripsiRole ??
                (item.roles.contains('Guru Mata Pelajaran') ||
                        item.roles.contains('Admin')
                    ? 'Hak akses tenaga pendidik / staf untuk mengelola sistem aplikasi E-Absensi.'
                    : 'Hak akses standar siswa untuk melihat kehadiran mandiri, jadwal mata pelajaran, dan riwayat presensi harian.'),
            isRoleLocked: item.isRoleLocked,
            isArchived: item.isArchived,
            alasanNonaktif: item.status.toLowerCase() == 'nonaktif'
                ? (item.kelas?.contains('Alumni') == true ? 'Lulus' : 'Lainnya')
                : null,
            dinonaktifkanSejak: item.status.toLowerCase() == 'nonaktif'
                ? '12 Oktober 2026'
                : null,
            archivedAtDate: item.isArchived ? '12 November 2026' : null,
            isAdminSelf: item.email == 'admin@sekolah.sch.id' ||
                item.nama == 'Dedi Admin',
          ),
        ),
      ),
    );

    if (result != null) {
      setState(() {
        if (result.action == 'deleted') {
          _allAccounts.removeWhere((acc) =>
              acc.email.trim().toLowerCase() == result.email.trim().toLowerCase() ||
              acc.nama.trim().toLowerCase() == result.nama.trim().toLowerCase());
        } else if (result.action == 'updated') {
          final index = _allAccounts.indexWhere((acc) =>
              acc.email.trim().toLowerCase() == item.email.trim().toLowerCase() ||
              acc.nama.trim().toLowerCase() == item.nama.trim().toLowerCase());
          if (index != -1) {
            final old = _allAccounts[index];
            _allAccounts[index] = UserAccountItem(
              nama: result.nama,
              username: result.email.split('@').first,
              email: result.email,
              roles: result.roles.isNotEmpty ? result.roles : old.roles,
              status: result.status.toLowerCase() == 'aktif' ? 'Aktif' : 'Nonaktif',
              isArchived: result.isArchived,
              nisn: old.nisn,
              kelas: old.kelas,
              jurusan: old.jurusan,
              deskripsiRole: old.deskripsiRole,
              isRoleLocked: old.isRoleLocked,
            );
          }
        }
      });
    }
  }
}
