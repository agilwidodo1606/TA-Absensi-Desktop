import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../services/auth_service.dart';
import '../services/user_management_service.dart';
import '../widgets/app_sidebar.dart';
import 'access_denied_page.dart';
import 'edit_account_page.dart';
import 'manage_role_page.dart';

/// Entrypoint standalone: Memungkinkan file ini dijalankan langsung
/// dengan perintah: `flutter run -t lib/pages/account_detail_page.dart`
void main() {
  runApp(const _StandaloneAccountDetailApp());
}

class _StandaloneAccountDetailApp extends StatelessWidget {
  const _StandaloneAccountDetailApp();

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'E-Absensi - Detail Akun',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        textTheme: GoogleFonts.poppinsTextTheme(),
        scaffoldBackgroundColor: const Color(0xFFF5F6FA),
      ),
      home: const AccountDetailPage(),
    );
  }
}

/// Model data akun untuk halaman detail akun
/// Mendukung akun siswa maupun akun staf/pendidik.
class AccountDetailData {
  final int? userId;
  final String? updatedAt;
  final String nama;
  final String? nisn;
  final String email;
  final String status;
  final String kelas;
  final String statusSinkron;
  final String jurusan;
  final String role;
  final List<String> roles;
  final String deskripsiRole;
  final bool isRoleLocked;
  final bool isArchived;
  final String? archivedAtDate;
  final String? alasanNonaktif;
  final String? dinonaktifkanSejak;
  final bool isAdminSelf;
  final List<String>? lockedRoles;
  final bool hasHistory;
  final bool isLastActiveAdmin;
  final bool isAlreadyDeleted;

  const AccountDetailData({
    this.userId,
    this.updatedAt,
    required this.nama,
    this.nisn,
    required this.email,
    required this.status,
    this.kelas = 'XII RPL 1',
    this.statusSinkron = 'Sinkron (Dapodik 2026/2027)',
    this.jurusan = 'XII - Rekayasa Perangkat Lunak 1',
    this.role = 'Siswa',
    this.roles = const [],
    this.deskripsiRole = '',
    this.isRoleLocked = true,
    this.isArchived = false,
    this.archivedAtDate,
    this.alasanNonaktif,
    this.dinonaktifkanSejak,
    this.isAdminSelf = false,
    this.lockedRoles,
    this.hasHistory = false,
    this.isLastActiveAdmin = false,
    this.isAlreadyDeleted = false,
  });

  /// Cek apakah akun ini adalah akun siswa
  bool get isStudent {
    if (roles.isNotEmpty) {
      return roles.any((r) =>
          r.toLowerCase() == 'siswa' || r.toLowerCase() == 'siswa inti');
    }
    return role.toLowerCase().contains('siswa');
  }

  /// Daftar role efektif (jika roles diisi, pakai roles; jika kosong, pakai single role)
  List<String> get effectiveRoles {
    if (roles.isNotEmpty) return roles;
    return [role];
  }

  static const defaultData = AccountDetailData(
    nama: 'Amanda Thea',
    nisn: '0051234504',
    email: 'amanda.thea@gmail.com',
    status: 'AKTIF',
    kelas: 'XII RPL 1',
    statusSinkron: 'Sinkron (Dapodik 2026/2027)',
    jurusan: 'XII - Rekayasa Perangkat Lunak 1',
    role: 'Siswa',
    roles: ['Siswa'],
    deskripsiRole:
        'Hak akses standar siswa untuk melihat kehadiran mandiri, jadwal mata pelajaran, dan riwayat presensi harian.',
    isRoleLocked: true,
    isArchived: false,
    alasanNonaktif: null,
    dinonaktifkanSejak: null,
    archivedAtDate: null,
    isAdminSelf: false,
    hasHistory: false,
    isLastActiveAdmin: false,
    isAlreadyDeleted: false,
  );
}

/// Hasil aksi perubahan atau penghapusan akun dari halaman Detail Akun
class AccountDetailResult {
  final String action; // 'updated' | 'deleted'
  final String email;
  final String nama;
  final String status;
  final List<String> roles;
  final bool isArchived;
  final String? alasanNonaktif;

  const AccountDetailResult({
    required this.action,
    required this.email,
    required this.nama,
    required this.status,
    required this.roles,
    this.isArchived = false,
    this.alasanNonaktif,
  });
}

/// Halaman Detail Akun (Sesuai Spesifikasi Dokumen "2. Halaman Detail Akun")
/// Halaman pusat satu akun — tempat Admin melihat info lengkap dan memicu seluruh aksi:
/// (Ubah, Nonaktifkan/Aktifkan, Kelola Role, Hapus).
class AccountDetailPage extends StatefulWidget {
  final AccountDetailData data;

  const AccountDetailPage({
    super.key,
    this.data = AccountDetailData.defaultData,
  });

  @override
  State<AccountDetailPage> createState() => _AccountDetailPageState();
}

class _AccountDetailPageState extends State<AccountDetailPage> {
  bool _showAlertBanner = false;
  String _alertBannerTitle = 'Akun Berhasil Diaktifkan Kembali';
  String _alertBannerMessage =
      'Akun berhasil diaktifkan kembali. Pengguna sekarang dapat masuk menggunakan email dan kata sandi sebelumnya.';

  String _selectedMenu = 'Manajemen akun';

  // State lokal interaktif untuk aksi status, nama, email, dan role akun
  late String _currentNama;
  late String _currentEmail;
  late String _currentStatus;
  late List<String> _currentRoles;
  late bool _isArchived;
  late String? _archivedDate;
  late String? _alasanNonaktif;
  late String? _dinonaktifkanSejak;
  String? _currentUpdatedAt;

  // Warna-warna tema dashboard E-Absensi
  static const Color sidebarBg = Color(0xFF221C38);
  static const Color sidebarActivePill = Color(0xFF383153);
  static const Color sidebarTextMuted = Color(0xFF9E9AA8);
  static const Color pageBg = Color(0xFFF5F6FA);
  static const Color cardBorderColor = Color(0xFFE5E7EB);
  static const Color textDark = Color(0xFF1E1B2E);
  static const Color textMuted = Color(0xFF6B7280);
  static const Color textSubtle = Color(0xFF9CA3AF);
  static const Color fieldBoxBg = Color(0xFFF9FAFB);
  static const Color successGreen = Color(0xFF16A34A);
  static const Color successBg = Color(0xFFDCFCE7);
  static const Color alertBg = Color(0xFFF0FDF4);
  static const Color alertBorder = Color(0xFFBBF7D0);
  static const Color alertTextDark = Color(0xFF166534);
  static const Color dangerRed = Color(0xFFEF4444);
  static const Color dangerBorder = Color(0xFFFECACA);

  @override
  void initState() {
    super.initState();
    _currentNama = widget.data.nama;
    _currentEmail = widget.data.email;
    _currentStatus = widget.data.status;
    _currentRoles = List<String>.from(widget.data.effectiveRoles);
    _currentUpdatedAt = widget.data.updatedAt;
    _isArchived = widget.data.isArchived || widget.data.archivedAtDate != null;
    _archivedDate = widget.data.archivedAtDate ??
        (_isArchived ? '12 November 2026' : null);
    _alasanNonaktif = widget.data.alasanNonaktif ??
        (_currentStatus.toLowerCase() == 'nonaktif' ? 'Lulus' : null);
    _dinonaktifkanSejak = widget.data.dinonaktifkanSejak ??
        (_currentStatus.toLowerCase() == 'nonaktif' ? '12 Oktober 2026' : null);
  }

  void _popWithResult() {
    if (Navigator.canPop(context)) {
      Navigator.pop(
        context,
        AccountDetailResult(
          action: 'updated',
          email: _currentEmail,
          nama: _currentNama,
          status: _currentStatus,
          roles: _currentRoles,
          isArchived: _isArchived,
          alasanNonaktif: _alasanNonaktif,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final hideSidebar = EmbeddedSidebarScope.isEmbedded(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth >= 960;

        return PopScope(
          canPop: false,
          onPopInvokedWithResult: (didPop, result) {
            if (didPop) return;
            _popWithResult();
          },
          child: Scaffold(
          backgroundColor: pageBg,
          drawer: (isWide || hideSidebar) ? null : _buildSidebarDrawer(context),
          body: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Sidebar Navigasi Kiri (Tampil di Desktop / Layar Lebar)
              if (isWide && !hideSidebar)
                SizedBox(
                  width: 250,
                  child: _buildSidebarContent(context),
                ),

              // Area Konten Utama
              Expanded(
                child: Column(
                  children: [
                    // Top Bar Header
                    _buildTopHeader(isWide),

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
                            // Breadcrumb di atas judul: "Daftar Akun / [Nama Akun]" (Daftar Akun bisa diklik)
                            _buildBreadcrumbsRow(context),
                            const SizedBox(height: 20),

                            // Profile Summary Card: Header Nama, Badges, Arsip Info & Baris Tombol Aksi
                            _buildProfileSummaryCard(isWide),
                            const SizedBox(height: 16),

                            // Alert Notification Banner (misal setelah aktifkan kembali)
                            if (_showAlertBanner) ...[
                              _buildAlertBanner(),
                              const SizedBox(height: 16),
                            ],

                            // Kartu "Informasi Nonaktif" (hanya digambar saat statusnya nonaktif, latar kuning muda)
                            if (_currentStatus.toLowerCase() == 'nonaktif') ...[
                              _buildInformasiNonaktifCard(),
                              const SizedBox(height: 16),
                            ],

                            // Grid 2 Kolom: Informasi Akun (label-value) & Role Akun Ini (Badge horizontal + locked notes)
                            _buildDetailedCardsGrid(isWide),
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
          ),
        );
      },
    );
  }

  // ===========================================================================
  // SIDEBAR WIDGETS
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
                  title: 'Beranda',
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

  // ===========================================================================
  // TOP APP BAR
  // ===========================================================================

  Widget _buildTopHeader(bool isWide) {
    return Container(
      height: 68,
      padding: EdgeInsets.symmetric(horizontal: isWide ? 36 : 16),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(
          bottom: BorderSide(color: Color(0xFFF0F1F5), width: 1),
        ),
      ),
      child: Row(
        children: [
          if (EmbeddedSidebarScope.shouldShowMenuButton(context, isWide))
            Builder(
              builder: (context) => IconButton(
                icon: const Icon(Icons.menu_rounded, color: textDark),
                onPressed: () => EmbeddedSidebarScope.openDrawer(context),
              ),
            ),
          Text(
            'Manajemen Akun',
            style: GoogleFonts.poppins(
              fontSize: 18,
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
                    color: dangerRed,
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

          // User Profile Pill (Dedi Admin)
          Row(
            children: [
              CircleAvatar(
                radius: 17,
                backgroundColor: textDark,
                child: Text(
                  'DA',
                  style: GoogleFonts.poppins(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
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
                    'Dedi Admin',
                    style: GoogleFonts.poppins(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: textDark,
                      height: 1.2,
                    ),
                  ),
                  Text(
                    'Admin',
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
  // BREADCRUMBS ROW ("Daftar Akun / [Nama Akun]")
  // Bagian "Daftar Akun" bisa diklik untuk kembali
  // ===========================================================================

  Widget _buildBreadcrumbsRow(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        // Breadcrumb Trail (Daftar Akun / Nama Akun) - Statis tidak bisa diklik
        Flexible(
          child: Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                'Daftar Akun',
                style: GoogleFonts.poppins(
                  fontSize: 13,
                  fontWeight: FontWeight.w400,
                  color: textSubtle,
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Text(
                  '/',
                  style: GoogleFonts.poppins(
                    fontSize: 13,
                    color: const Color(0xFFD1D5DB),
                  ),
                ),
              ),
              Text(
                _currentNama,
                style: GoogleFonts.poppins(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: textDark,
                ),
              ),
            ],
          ),
        ),

        // Tombol Kembali Cepat
        OutlinedButton.icon(
          onPressed: _popWithResult,
          icon: const Icon(
            Icons.arrow_back_rounded,
            size: 15,
            color: Color(0xFF374151),
          ),
          label: Text(
            'Kembali',
            style: GoogleFonts.poppins(
              fontSize: 13,
              fontWeight: FontWeight.w500,
              color: const Color(0xFF374151),
            ),
          ),
          style: OutlinedButton.styleFrom(
            backgroundColor: Colors.white,
            side: const BorderSide(color: cardBorderColor),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8),
            ),
          ),
        ),
      ],
    );
  }

  // ===========================================================================
  // PROFILE SUMMARY CARD
  // Header: Nama Akun font besar, Badge Status, Badge Arsip,
  // 1 baris teks kecil arsip otomatis di bawah header,
  // dan Baris Tombol Aksi (Ubah -> Nonaktifkan/Aktifkan -> Kelola Role -> Hapus)
  // ===========================================================================

  Widget _buildProfileSummaryCard(bool isWide) {
    final parts = _currentNama.trim().split(' ');
    final initials = parts.isNotEmpty && parts[0].isNotEmpty
        ? (parts.length >= 2 && parts[1].isNotEmpty
            ? '${parts[0][0]}${parts[1][0]}'.toUpperCase()
            : parts[0].substring(0, parts[0].length >= 2 ? 2 : 1).toUpperCase())
        : 'AK';

    final bool isAktif = _currentStatus.toLowerCase() == 'aktif';

    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: cardBorderColor),
      ),
      child: isWide
          ? Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                _buildAvatar(initials),
                const SizedBox(width: 18),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Flexible(
                            child: Text(
                              _currentNama,
                              style: GoogleFonts.poppins(
                                fontSize: 22,
                                fontWeight: FontWeight.w700,
                                color: textDark,
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          _buildStatusBadge(isAktif),
                          if (_isArchived) ...[
                            const SizedBox(width: 8),
                            _buildArsipBadge(),
                          ],
                        ],
                      ),
                      if (_isArchived) ...[
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            const Icon(
                              Icons.info_outline_rounded,
                              size: 14,
                              color: textMuted,
                            ),
                            const SizedBox(width: 6),
                            Flexible(
                              child: Text(
                                'Diarsipkan otomatis pada ${_archivedDate ?? "12 November 2026"} karena sudah 1 bulan nonaktif sejak lulus',
                                style: GoogleFonts.poppins(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w400,
                                  color: textMuted,
                                  fontStyle: FontStyle.italic,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 16),
                _buildActionButtons(),
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    _buildAvatar(initials),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Wrap(
                            crossAxisAlignment: WrapCrossAlignment.center,
                            spacing: 8,
                            runSpacing: 4,
                            children: [
                              Text(
                                _currentNama,
                                style: GoogleFonts.poppins(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w700,
                                  color: textDark,
                                ),
                              ),
                              _buildStatusBadge(isAktif),
                              if (_isArchived) _buildArsipBadge(),
                            ],
                          ),
                          if (_isArchived) ...[
                            const SizedBox(height: 4),
                            Text(
                              'Diarsipkan otomatis pada ${_archivedDate ?? "12 November 2026"} karena sudah 1 bulan nonaktif sejak lulus',
                              style: GoogleFonts.poppins(
                                fontSize: 11.5,
                                color: textMuted,
                                fontStyle: FontStyle.italic,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                _buildActionButtons(),
              ],
            ),
    );
  }

  Widget _buildAvatar(String initials) {
    return CircleAvatar(
      radius: 26,
      backgroundColor: const Color(0xFFE5E7EB),
      child: Text(
        initials,
        style: GoogleFonts.poppins(
          fontSize: 18,
          fontWeight: FontWeight.w600,
          color: const Color(0xFF4B5563),
        ),
      ),
    );
  }

  Widget _buildStatusBadge(bool isAktif) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3.5),
      decoration: BoxDecoration(
        color: isAktif ? successBg : const Color(0xFFFEE2E2),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(
          color: isAktif ? alertBorder : dangerBorder,
          width: 0.8,
        ),
      ),
      child: Text(
        isAktif ? 'Aktif' : 'Nonaktif',
        style: GoogleFonts.poppins(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: isAktif ? successGreen : const Color(0xFFB91C1C),
          letterSpacing: 0.4,
        ),
      ),
    );
  }

  Widget _buildArsipBadge() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
      decoration: BoxDecoration(
        color: const Color(0xFF374151), // abu-abu gelap
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.archive_outlined,
            size: 12,
            color: Colors.white,
          ),
          const SizedBox(width: 4),
          Text(
            'Arsip',
            style: GoogleFonts.poppins(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: Colors.white,
            ),
          ),
        ],
      ),
    );
  }

  // ===========================================================================
  // BARIS TOMBOL AKSI (URUTAN TETAP & SESUAI TABEL B)
  // Urutan tetap: "Ubah" (outline) -> "Nonaktifkan"/"Aktifkan" (warna peringatan/normal)
  //              -> "Kelola Role" (outline) -> "Hapus" (outline merah, paling kanan)
  // ===========================================================================

  Widget _buildActionButtons() {
    final bool isSiswa = widget.data.isStudent;
    final bool isAktif = _currentStatus.toLowerCase() == 'aktif';

    return Wrap(
      spacing: 10,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        // 1. Tombol "Ubah" (outline)
        // Jika akun siswa -> Disabled, tooltip "Data siswa dikelola di Data Master Siswa"
        if (isSiswa)
          Tooltip(
            message: 'Data siswa dikelola di Data Master Siswa',
            child: AbsorbPointer(
              child: OutlinedButton.icon(
                onPressed: null,
                icon: const Icon(
                  Icons.edit_outlined,
                  size: 15,
                  color: Color(0xFF9CA3AF),
                ),
                label: Text(
                  'Ubah',
                  style: GoogleFonts.poppins(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w500,
                    color: const Color(0xFF9CA3AF),
                  ),
                ),
                style: OutlinedButton.styleFrom(
                  backgroundColor: const Color(0xFFF3F4F6),
                  side: const BorderSide(color: Color(0xFFE5E7EB)),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
              ),
            ),
          )
        else
          OutlinedButton.icon(
            onPressed: () async {
              final result = await Navigator.push<AccountEditData>(
                context,
                MaterialPageRoute(
                  builder: (_) => EditAccountPage(
                    data: AccountEditData(
                      userId: widget.data.userId,
                      nama: _currentNama,
                      email: _currentEmail,
                      username: _currentEmail.split('@').first,
                      updatedAt: _currentUpdatedAt,
                    ),
                  ),
                ),
              );
              if (result != null) {
                setState(() {
                  _currentNama = result.nama;
                  _currentEmail = result.email;
                  if (result.updatedAt != null) {
                    _currentUpdatedAt = result.updatedAt;
                  }
                  _showAlertBanner = true;
                  _alertBannerTitle = 'Data Akun Berhasil Diperbarui';
                  _alertBannerMessage =
                      'Data akun $_currentNama berhasil disimpan.';
                });
              }
            },
            icon: const Icon(
              Icons.edit_outlined,
              size: 15,
              color: Color(0xFF374151),
            ),
            label: Text(
              'Ubah',
              style: GoogleFonts.poppins(
                fontSize: 12.5,
                fontWeight: FontWeight.w500,
                color: const Color(0xFF374151),
              ),
            ),
            style: OutlinedButton.styleFrom(
              backgroundColor: Colors.white,
              side: const BorderSide(color: Color(0xFFD1D5DB)),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
          ),

        // 2. Tombol "Nonaktifkan" / "Aktifkan" (warna peringatan/normal)
        // Jika akun Admin sedang login sendiri -> Disabled, tooltip "Tidak dapat melakukan aksi ini pada akun sendiri"
        if (widget.data.isAdminSelf)
          Tooltip(
            message: 'Tidak dapat melakukan aksi ini pada akun sendiri',
            child: AbsorbPointer(
              child: OutlinedButton.icon(
                onPressed: null,
                icon: Icon(
                  isAktif
                      ? Icons.block_outlined
                      : Icons.check_circle_outline_rounded,
                  size: 15,
                  color: const Color(0xFF9CA3AF),
                ),
                label: Text(
                  isAktif ? 'Nonaktifkan' : 'Aktifkan',
                  style: GoogleFonts.poppins(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w500,
                    color: const Color(0xFF9CA3AF),
                  ),
                ),
                style: OutlinedButton.styleFrom(
                  backgroundColor: const Color(0xFFF3F4F6),
                  side: const BorderSide(color: Color(0xFFE5E7EB)),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
              ),
            ),
          )
        else if (isAktif)
          OutlinedButton.icon(
            onPressed: () => _showDeactivateDialog(context),
            icon: const Icon(
              Icons.block_outlined,
              size: 15,
              color: Color(0xFFDC2626),
            ),
            label: Text(
              'Nonaktifkan',
              style: GoogleFonts.poppins(
                fontSize: 12.5,
                fontWeight: FontWeight.w500,
                color: const Color(0xFFDC2626),
              ),
            ),
            style: OutlinedButton.styleFrom(
              backgroundColor: Colors.white,
              side: const BorderSide(color: Color(0xFFFECACA)),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
          )
        else
          OutlinedButton.icon(
            onPressed: () => _showActivateDialog(context),
            icon: const Icon(
              Icons.check_circle_outline_rounded,
              size: 15,
              color: successGreen,
            ),
            label: Text(
              'Aktifkan',
              style: GoogleFonts.poppins(
                fontSize: 12.5,
                fontWeight: FontWeight.w500,
                color: successGreen,
              ),
            ),
            style: OutlinedButton.styleFrom(
              backgroundColor: Colors.white,
              side: const BorderSide(color: alertBorder),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
          ),

        // 3. Tombol "Kelola Role" (outline)
        OutlinedButton.icon(
          onPressed: () async {
            final isSiswaRole = widget.data.isStudent;
            final updatedRoles = await Navigator.push<List<String>>(
              context,
              MaterialPageRoute(
                builder: (_) => ManageRolePage(
                  data: ManageRoleData(
                    userId: widget.data.userId,
                    nama: _currentNama,
                    email: _currentEmail,
                    currentRoles: isSiswaRole
                        ? []
                        : _currentRoles
                            .where((r) =>
                                !['Wali Kelas', 'Siswa', 'Siswa Inti']
                                    .contains(r))
                            .toList(),
                    lockedRoles: isSiswaRole
                        ? ['Siswa']
                        : _currentRoles
                            .where((r) =>
                                ['Wali Kelas', 'Siswa', 'Siswa Inti']
                                    .contains(r))
                            .toList(),
                    isSiswa: isSiswaRole,
                    isAdminSelf: widget.data.isAdminSelf,
                    hasActiveTeachingAssignment: true,
                  ),
                ),
              ),
            );
            if (updatedRoles != null) {
              setState(() {
                _currentRoles = updatedRoles;
                _showAlertBanner = true;
                _alertBannerTitle = 'Role Berhasil Diperbarui';
                _alertBannerMessage =
                    'Peran dan hak akses akun $_currentNama telah diperbarui.';
              });
            }
          },
          icon: const Icon(
            Icons.admin_panel_settings_outlined,
            size: 15,
            color: Color(0xFF374151),
          ),
          label: Text(
            'Kelola Role',
            style: GoogleFonts.poppins(
              fontSize: 12.5,
              fontWeight: FontWeight.w500,
              color: const Color(0xFF374151),
            ),
          ),
          style: OutlinedButton.styleFrom(
            backgroundColor: Colors.white,
            side: const BorderSide(color: Color(0xFFD1D5DB)),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8),
            ),
          ),
        ),

        // 4. Tombol "Hapus" (outline merah, paling kanan)
        // Tabel B: Untuk Akun Siswa -> Tombol tidak ditampilkan sama sekali (bukan sekadar disabled)!
        if (!isSiswa) ...[
          if (widget.data.isAdminSelf)
            Tooltip(
              message: 'Tidak dapat melakukan aksi ini pada akun sendiri',
              child: AbsorbPointer(
                child: OutlinedButton.icon(
                  onPressed: null,
                  icon: const Icon(
                    Icons.delete_outline_rounded,
                    size: 15,
                    color: Color(0xFF9CA3AF),
                  ),
                  label: Text(
                    'Hapus',
                    style: GoogleFonts.poppins(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w500,
                      color: const Color(0xFF9CA3AF),
                    ),
                  ),
                  style: OutlinedButton.styleFrom(
                    backgroundColor: const Color(0xFFF3F4F6),
                    side: const BorderSide(color: Color(0xFFE5E7EB)),
                    padding:
                        const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                ),
              ),
            )
          else
            OutlinedButton.icon(
              onPressed: () => _showDeleteDialog(context),
              icon: const Icon(
                Icons.delete_outline_rounded,
                size: 15,
                color: dangerRed,
              ),
              label: Text(
                'Hapus',
                style: GoogleFonts.poppins(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w500,
                  color: dangerRed,
                ),
              ),
              style: OutlinedButton.styleFrom(
                backgroundColor: Colors.white,
                side: const BorderSide(color: dangerBorder),
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
            ),
        ],
      ],
    );
  }

  // ===========================================================================
  // KARTU "INFORMASI NONAKTIF" (Latar kuning muda agar menonjol)
  // Hanya digambar saat statusnya nonaktif
  // ===========================================================================

  Widget _buildInformasiNonaktifCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: const Color(0xFFFEF3C7), // Latar kuning muda
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFFDE68A), width: 1.2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  const Icon(
                    Icons.warning_amber_rounded,
                    color: Color(0xFFB45309),
                    size: 20,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'Informasi Nonaktif',
                    style: GoogleFonts.poppins(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFF92400E),
                    ),
                  ),
                ],
              ),
              // Catatan kecil di pojok kartu: "🔒 Hanya terlihat oleh Admin"
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: const Color(0xFFFDE68A).withValues(alpha: 0.4),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.lock_rounded,
                      size: 12.5,
                      color: Color(0xFFB45309),
                    ),
                    const SizedBox(width: 5),
                    Text(
                      'Hanya terlihat oleh Admin',
                      style: GoogleFonts.poppins(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: const Color(0xFFB45309),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 28,
            runSpacing: 10,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Alasan: ',
                    style: GoogleFonts.poppins(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: const Color(0xFF78350F),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 10, vertical: 3.5),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: const Color(0xFFFDE68A)),
                    ),
                    child: Text(
                      _alasanNonaktif ?? 'Lulus',
                      style: GoogleFonts.poppins(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: const Color(0xFF92400E),
                      ),
                    ),
                  ),
                ],
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Dinonaktifkan sejak: ',
                    style: GoogleFonts.poppins(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: const Color(0xFF78350F),
                    ),
                  ),
                  Text(
                    _dinonaktifkanSejak ?? '12 Oktober 2026',
                    style: GoogleFonts.poppins(
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      color: const Color(0xFF92400E),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ===========================================================================
  // ALERT NOTIFICATION BANNER
  // ===========================================================================

  Widget _buildAlertBanner() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: alertBg,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: alertBorder),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 26,
            height: 26,
            decoration: const BoxDecoration(
              color: successGreen,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.check_rounded,
              color: Colors.white,
              size: 16,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _alertBannerTitle,
                  style: GoogleFonts.poppins(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: alertTextDark,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  _alertBannerMessage,
                  style: GoogleFonts.poppins(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w400,
                    color: alertTextDark.withValues(alpha: 0.85),
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            visualDensity: VisualDensity.compact,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(),
            icon: const Icon(
              Icons.close_rounded,
              size: 18,
              color: successGreen,
            ),
            onPressed: () {
              setState(() {
                _showAlertBanner = false;
              });
            },
          ),
        ],
      ),
    );
  }

  // ===========================================================================
  // DETAILED CARDS GRID (INFORMASI AKUN & ROLE AKUN INI)
  // ===========================================================================

  Widget _buildDetailedCardsGrid(bool isWide) {
    if (isWide) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Kartu Kiri: Informasi Akun (55% width)
          Expanded(
            flex: 55,
            child: _buildInformasiAkunCard(),
          ),
          const SizedBox(width: 20),

          // Kartu Kanan: Role Akun Ini (45% width)
          Expanded(
            flex: 45,
            child: _buildRoleAkunCard(),
          ),
        ],
      );
    } else {
      return Column(
        children: [
          _buildInformasiAkunCard(),
          const SizedBox(height: 20),
          _buildRoleAkunCard(),
        ],
      );
    }
  }

  // ===========================================================================
  // KARTU "INFORMASI AKUN" (Daftar label-value rata kiri)
  // - Email: [isi email]
  // - NISN: [isi NISN] — hanya muncul untuk akun siswa, selalu bergaya read-only
  //   (teks abu-abu) dengan ikon gembok kecil di sampingnya.
  // ===========================================================================

  Widget _buildInformasiAkunCard() {
    final bool isSiswa = widget.data.isStudent;

    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: cardBorderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Informasi Akun',
            style: GoogleFonts.poppins(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: textDark,
            ),
          ),
          const SizedBox(height: 20),

          // 1. Email: [isi email]
          _buildLabelValueRow(
            label: 'Email',
            valueWidget: Text(
              _currentEmail,
              style: GoogleFonts.poppins(
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
                color: textDark,
              ),
            ),
          ),
          const Divider(height: 24, thickness: 1, color: Color(0xFFF3F4F6)),

          // 2. NISN: [isi NISN] — Hanya akun siswa, selalu read-only (teks abu-abu + gembok kecil)
          if (isSiswa) ...[
            _buildLabelValueRow(
              label: 'NISN',
              valueWidget: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    widget.data.nisn ?? '0051234504',
                    style: GoogleFonts.poppins(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w500,
                      color: const Color(0xFF6B7280), // Teks abu-abu read-only
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF3F4F6),
                      borderRadius: BorderRadius.circular(4),
                      border: Border.all(color: const Color(0xFFE5E7EB)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.lock_rounded,
                          size: 11.5,
                          color: Color(0xFF9CA3AF),
                        ),
                        const SizedBox(width: 4),
                        Text(
                          'Read-only',
                          style: GoogleFonts.poppins(
                            fontSize: 11,
                            fontWeight: FontWeight.w500,
                            color: const Color(0xFF9CA3AF),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const Divider(height: 24, thickness: 1, color: Color(0xFFF3F4F6)),
          ],

          // 3. Metadata Tambahan: Tingkat & Jurusan / Kelas / Nama Lengkap
          if (isSiswa) ...[
            _buildLabelValueRow(
              label: 'Tingkat & Jurusan',
              valueWidget: Text(
                widget.data.jurusan,
                style: GoogleFonts.poppins(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  color: textDark,
                ),
              ),
            ),
            const Divider(height: 24, thickness: 1, color: Color(0xFFF3F4F6)),
            _buildLabelValueRow(
              label: 'Kelas',
              valueWidget: Text(
                widget.data.kelas,
                style: GoogleFonts.poppins(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  color: textDark,
                ),
              ),
            ),
            const Divider(height: 24, thickness: 1, color: Color(0xFFF3F4F6)),
          ] else ...[
            _buildLabelValueRow(
              label: 'Nama Lengkap',
              valueWidget: Text(
                _currentNama,
                style: GoogleFonts.poppins(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  color: textDark,
                ),
              ),
            ),
            const Divider(height: 24, thickness: 1, color: Color(0xFFF3F4F6)),
            _buildLabelValueRow(
              label: 'Username',
              valueWidget: Text(
                '@${_currentEmail.split("@").first}',
                style: GoogleFonts.poppins(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w500,
                  color: textDark,
                ),
              ),
            ),
            const Divider(height: 24, thickness: 1, color: Color(0xFFF3F4F6)),
          ],

          // 4. Status Sinkronisasi
          _buildLabelValueRow(
            label: 'Status Sinkronisasi',
            valueWidget: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 8,
                  height: 8,
                  decoration: const BoxDecoration(
                    color: successGreen,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    widget.data.statusSinkron,
                    style: GoogleFonts.poppins(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: successGreen,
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

  Widget _buildLabelValueRow({
    required String label,
    required Widget valueWidget,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 140,
          child: Text(
            label,
            style: GoogleFonts.poppins(
              fontSize: 12.5,
              fontWeight: FontWeight.w500,
              color: textSubtle,
            ),
          ),
        ),
        Expanded(child: valueWidget),
      ],
    );
  }

  // ===========================================================================
  // KARTU "ROLE AKUN INI" (Daftar Badge Role horizontal)
  // Role terkunci (Wali Kelas, Siswa Inti, Siswa) digambar dengan ikon gembok kecil
  // di dalam badge + 1 baris keterangan kecil abu-abu di bawah badge.
  // ===========================================================================

  Widget _buildRoleAkunCard() {
    // Keterangan khusus untuk role yang terkunci sesuai spesifikasi
    final Map<String, String> lockedRoleNotes = {
      'Wali Kelas': 'Diatur di Manajemen Wali Kelas',
      'Siswa Inti': 'Diatur Wali Kelas lewat fitur Kelas',
      'Siswa': 'Otomatis dari registrasi',
    };

    final roles = _currentRoles;

    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: cardBorderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Role Akun Ini',
            style: GoogleFonts.poppins(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: textDark,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Daftar hak akses dan peran aktif pengguna pada sistem.',
            style: GoogleFonts.poppins(
              fontSize: 12,
              fontWeight: FontWeight.w400,
              color: textSubtle,
            ),
          ),
          const SizedBox(height: 20),

          // Daftar Badge Role Horizontal
          Wrap(
            spacing: 12,
            runSpacing: 14,
            children: roles.map((role) {
              final isLocked = lockedRoleNotes.containsKey(role);
              final note = lockedRoleNotes[role];

              return _buildRoleBadgeItem(
                role: role,
                isLocked: isLocked,
                subtext: note,
              );
            }).toList(),
          ),

          // Deskripsi umum role bila ada
          if (widget.data.deskripsiRole.isNotEmpty) ...[
            const SizedBox(height: 24),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: fieldBoxBg,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFFF1F2F6)),
              ),
              child: Text(
                widget.data.deskripsiRole,
                style: GoogleFonts.poppins(
                  fontSize: 12,
                  fontWeight: FontWeight.w400,
                  color: textMuted,
                  height: 1.45,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildRoleBadgeItem({
    required String role,
    required bool isLocked,
    String? subtext,
  }) {
    Color bgColor;
    Color borderColor;
    Color textColor;

    switch (role) {
      case 'Wali Kelas':
        bgColor = const Color(0xFFFEF3C7);
        borderColor = const Color(0xFFFDE68A);
        textColor = const Color(0xFFB45309);
        break;
      case 'Siswa Inti':
        bgColor = const Color(0xFFCFFAFE);
        borderColor = const Color(0xFFA5F3FC);
        textColor = const Color(0xFF0E7490);
        break;
      case 'Siswa':
        bgColor = const Color(0xFFE0F2FE);
        borderColor = const Color(0xFFBAE6FD);
        textColor = const Color(0xFF0284C7);
        break;
      case 'Admin':
      case 'Waka Kurikulum':
      case 'Waka Kesiswaan':
      case 'Guru Mata Pelajaran':
      default:
        bgColor = const Color(0xFFEDE9FE);
        borderColor = const Color(0xFFDDD6FE);
        textColor = const Color(0xFF6D28D9);
        break;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        // Badge Role Horizontal
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            color: bgColor,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: borderColor),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                role,
                style: GoogleFonts.poppins(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: textColor,
                ),
              ),
              if (isLocked) ...[
                const SizedBox(width: 5),
                Icon(
                  Icons.lock_rounded,
                  size: 12.5,
                  color: textColor,
                ),
              ],
            ],
          ),
        ),

        // 1 baris keterangan kecil berwarna abu-abu di bawah badge untuk role terkunci
        if (isLocked && subtext != null) ...[
          const SizedBox(height: 4),
          Text(
            subtext,
            style: GoogleFonts.poppins(
              fontSize: 11,
              fontWeight: FontWeight.w400,
              color: const Color(0xFF6B7280),
            ),
          ),
        ],
      ],
    );
  }

  // ===========================================================================
  // DIALOG KONFIRMASI (NONAKTIFKAN, AKTIFKAN, HAPUS)
  // ===========================================================================

  void _showDeactivateDialog(BuildContext context) {
    String selectedReason = 'Lulus';
    final bool isLastAdmin = widget.data.isLastActiveAdmin;
    String? errorMessage;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          return AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
            title: Row(
              children: [
                const Icon(
                  Icons.warning_amber_rounded,
                  color: dangerRed,
                  size: 22,
                ),
                const SizedBox(width: 10),
                Text(
                  'Nonaktifkan Akun?',
                  style: GoogleFonts.poppins(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: textDark,
                  ),
                ),
              ],
            ),
            content: SizedBox(
              width: 400,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (errorMessage != null || isLastAdmin) ...[
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 10),
                      margin: const EdgeInsets.only(bottom: 14),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFEF2F2),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: const Color(0xFFFECACA)),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.error_outline_rounded,
                              color: dangerRed, size: 18),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              errorMessage ??
                                  'Sistem harus memiliki minimal 1 Admin aktif',
                              style: GoogleFonts.poppins(
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                                color: const Color(0xFF991B1B),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  Text(
                    'Akun $_currentNama akan dinonaktifkan dan pengguna tidak dapat masuk ke aplikasi.',
                    style: GoogleFonts.poppins(fontSize: 13, color: textMuted),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Pilih Alasan Nonaktif:',
                    style: GoogleFonts.poppins(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: textDark,
                    ),
                  ),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String>(
                    initialValue: selectedReason,
                    decoration: InputDecoration(
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: const BorderSide(color: cardBorderColor),
                      ),
                    ),
                    items: const [
                      DropdownMenuItem(value: 'Lulus', child: Text('Lulus')),
                      DropdownMenuItem(
                          value: 'Keluar-Mutasi', child: Text('Keluar-Mutasi')),
                      DropdownMenuItem(
                          value: 'Tanpa Kelas', child: Text('Tanpa Kelas')),
                      DropdownMenuItem(
                          value: 'Lainnya', child: Text('Lainnya')),
                    ],
                    onChanged: (val) {
                      if (val != null) {
                        setDialogState(() => selectedReason = val);
                      }
                    },
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: Text(
                  'Batal',
                  style: GoogleFonts.poppins(
                    color: textMuted,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: dangerRed,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                onPressed: isLastAdmin
                    ? () {
                        setDialogState(() {
                          errorMessage =
                              'Sistem harus memiliki minimal 1 Admin aktif';
                        });
                      }
                    : () async {
                        final canCallBackend = widget.data.userId != null &&
                            AuthService.accessToken != null &&
                            AuthService.accessToken!.isNotEmpty;
                        if (canCallBackend) {
                          try {
                            final updated =
                                await UserManagementService.shared.setUserStatus(
                              id: widget.data.userId!,
                              isActive: false,
                              inactiveReason: selectedReason,
                            );
                            if (!ctx.mounted) return;
                            Navigator.pop(ctx);
                            if (!mounted) return;
                            setState(() {
                              _currentStatus = 'Nonaktif';
                              _currentUpdatedAt = updated.updatedAt;
                              _alasanNonaktif =
                                  UserManagementService.backendReasonToUiReason(
                                        updated.inactiveReason,
                                      ) ??
                                      selectedReason;
                              _dinonaktifkanSejak =
                                  UserManagementService.formatIsoDate(
                                        updated.deactivatedAt,
                                      ) ??
                                      'Hari ini';
                              _showAlertBanner = false;
                            });
                            ScaffoldMessenger.of(this.context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  'Akun $_currentNama berhasil dinonaktifkan.',
                                  style: GoogleFonts.poppins(),
                                ),
                                backgroundColor: textDark,
                              ),
                            );
                            return;
                          } on UserAdminApiException catch (e) {
                            setDialogState(() {
                              errorMessage = e.message;
                            });
                            return;
                          } catch (e) {
                            setDialogState(() {
                              errorMessage = 'Gagal menonaktifkan akun: $e';
                            });
                            return;
                          }
                        }

                        Navigator.pop(ctx);
                        setState(() {
                          _currentStatus = 'Nonaktif';
                          _alasanNonaktif = selectedReason;
                          _dinonaktifkanSejak = '19 November 2026';
                          _showAlertBanner = false;
                        });
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              'Akun $_currentNama berhasil dinonaktifkan.',
                              style: GoogleFonts.poppins(),
                            ),
                            backgroundColor: textDark,
                          ),
                        );
                      },
                child: Text(
                  'Nonaktifkan',
                  style: GoogleFonts.poppins(
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  void _showActivateDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
        ),
        title: Row(
          children: [
            const Icon(
              Icons.check_circle_outline_rounded,
              color: successGreen,
              size: 22,
            ),
            const SizedBox(width: 10),
            Text(
              'Aktifkan Kembali Akun?',
              style: GoogleFonts.poppins(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: textDark,
              ),
            ),
          ],
        ),
        content: Text(
          'Akun $_currentNama akan diaktifkan kembali. Pengguna dapat login dan mengakses sistem seperti semula.',
          style: GoogleFonts.poppins(fontSize: 13, color: textMuted),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(
              'Batal',
              style: GoogleFonts.poppins(
                color: textMuted,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: successGreen,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            onPressed: () async {
              final canCallBackend = widget.data.userId != null &&
                  AuthService.accessToken != null &&
                  AuthService.accessToken!.isNotEmpty;
              if (canCallBackend) {
                try {
                  final updated =
                      await UserManagementService.shared.setUserStatus(
                    id: widget.data.userId!,
                    isActive: true,
                  );
                  if (!ctx.mounted) return;
                  Navigator.pop(ctx);
                  if (!mounted) return;
                  setState(() {
                    _currentStatus = 'Aktif';
                    _currentUpdatedAt = updated.updatedAt;
                    _isArchived = updated.isArchived;
                    _archivedDate = null;
                    _alasanNonaktif = null;
                    _dinonaktifkanSejak = null;
                    _alertBannerTitle = 'Akun Berhasil Diaktifkan Kembali';
                    _alertBannerMessage =
                        'Akun berhasil diaktifkan kembali. Pengguna sekarang dapat masuk menggunakan email dan kata sandi sebelumnya.';
                    _showAlertBanner = true;
                  });
                  ScaffoldMessenger.of(this.context).showSnackBar(
                    SnackBar(
                      content: Text(
                        'Akun $_currentNama berhasil diaktifkan kembali.',
                        style: GoogleFonts.poppins(),
                      ),
                      backgroundColor: successGreen,
                    ),
                  );
                  return;
                } on UserAdminApiException catch (e) {
                  if (!ctx.mounted) return;
                  Navigator.pop(ctx);
                  if (!mounted) return;
                  ScaffoldMessenger.of(this.context).showSnackBar(
                    SnackBar(
                      content: Text(e.message, style: GoogleFonts.poppins()),
                      backgroundColor: dangerRed,
                    ),
                  );
                  return;
                } catch (e) {
                  if (!ctx.mounted) return;
                  Navigator.pop(ctx);
                  if (!mounted) return;
                  ScaffoldMessenger.of(this.context).showSnackBar(
                    SnackBar(
                      content: Text(
                        'Gagal mengaktifkan akun: $e',
                        style: GoogleFonts.poppins(),
                      ),
                      backgroundColor: dangerRed,
                    ),
                  );
                  return;
                }
              }

              Navigator.pop(ctx);
              setState(() {
                _currentStatus = 'Aktif';
                _alasanNonaktif = null;
                _dinonaktifkanSejak = null;
                _alertBannerTitle = 'Akun Berhasil Diaktifkan Kembali';
                _alertBannerMessage =
                    'Akun berhasil diaktifkan kembali. Pengguna sekarang dapat masuk menggunakan email dan kata sandi sebelumnya.';
                _showAlertBanner = true;
              });
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    'Akun $_currentNama berhasil diaktifkan kembali.',
                    style: GoogleFonts.poppins(),
                  ),
                  backgroundColor: successGreen,
                ),
              );
            },
            child: Text(
              'Aktifkan',
              style: GoogleFonts.poppins(
                color: Colors.white,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _showDeleteDialog(BuildContext context) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => DeleteAccountModal(
        userId: widget.data.userId,
        targetName: _currentNama,
        targetEmail: _currentEmail,
        initialHasHistory: widget.data.hasHistory,
        initialIsLastActiveAdmin: widget.data.isLastActiveAdmin,
        initialIsAlreadyDeleted: widget.data.isAlreadyDeleted,
        onDeactivateTriggered: () async {
          final canCallBackend = widget.data.userId != null &&
              AuthService.accessToken != null &&
              AuthService.accessToken!.isNotEmpty;
          if (canCallBackend) {
            try {
              final updated = await UserManagementService.shared.setUserStatus(
                id: widget.data.userId!,
                isActive: false,
                inactiveReason: 'other',
              );
              if (!mounted) return;
              setState(() {
                _currentStatus = 'Nonaktif';
                _currentUpdatedAt = updated.updatedAt;
                _alasanNonaktif =
                    UserManagementService.backendReasonToUiReason(
                          updated.inactiveReason,
                        ) ??
                        'Lainnya';
                _dinonaktifkanSejak =
                    UserManagementService.formatIsoDate(updated.deactivatedAt) ??
                        'Hari ini';
                _showAlertBanner = false;
              });
              ScaffoldMessenger.of(this.context).showSnackBar(
                SnackBar(
                  content: Text(
                    'Akun $_currentNama telah dinonaktifkan sebagai alternatif penghapusan.',
                    style: GoogleFonts.poppins(),
                  ),
                  backgroundColor: textDark,
                ),
              );
              return;
            } catch (e) {
              if (!mounted) return;
              ScaffoldMessenger.of(this.context).showSnackBar(
                SnackBar(
                  content: Text(
                    'Gagal menonaktifkan akun: $e',
                    style: GoogleFonts.poppins(),
                  ),
                  backgroundColor: dangerRed,
                ),
              );
              return;
            }
          }

          setState(() {
            _currentStatus = 'Nonaktif';
            _alasanNonaktif = 'Lainnya';
            _dinonaktifkanSejak = '19 November 2026';
            _showAlertBanner = false;
          });
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Akun $_currentNama telah dinonaktifkan sebagai alternatif penghapusan.',
                style: GoogleFonts.poppins(),
              ),
              backgroundColor: textDark,
            ),
          );
        },
        onDeletedConfirmed: () {
          if (Navigator.canPop(context)) {
            Navigator.pop(
              context,
              AccountDetailResult(
                action: 'deleted',
                email: _currentEmail,
                nama: _currentNama,
                status: _currentStatus,
                roles: _currentRoles,
              ),
            );
          }
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Akun $_currentNama telah berhasil dihapus permanen.',
                style: GoogleFonts.poppins(),
              ),
              backgroundColor: dangerRed,
            ),
          );
        },
        onAlreadyDeletedClosed: () {
          if (Navigator.canPop(context)) {
            Navigator.pop(
              context,
              AccountDetailResult(
                action: 'deleted',
                email: _currentEmail,
                nama: _currentNama,
                status: _currentStatus,
                roles: _currentRoles,
              ),
            );
          }
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Akun $_currentNama sudah dihapus oleh Admin lain.',
                style: GoogleFonts.poppins(),
              ),
              backgroundColor: dangerRed,
            ),
          );
        },
      ),
    );
  }
}

/// Modal Konfirmasi Hapus Akun (Sesuai Spesifikasi Dokumen "7. Modal Konfirmasi Hapus Akun")
/// Dipicu dari tombol "Hapus Akun" di Detail Akun (hanya tersedia untuk akun staf).
class DeleteAccountModal extends StatefulWidget {
  final int? userId;
  final String targetName;
  final String targetEmail;
  final bool initialHasHistory;
  final bool initialIsLastActiveAdmin;
  final bool initialIsAlreadyDeleted;
  final VoidCallback onDeactivateTriggered;
  final VoidCallback onDeletedConfirmed;
  final VoidCallback onAlreadyDeletedClosed;

  const DeleteAccountModal({
    super.key,
    this.userId,
    required this.targetName,
    required this.targetEmail,
    this.initialHasHistory = false,
    this.initialIsLastActiveAdmin = false,
    this.initialIsAlreadyDeleted = false,
    required this.onDeactivateTriggered,
    required this.onDeletedConfirmed,
    required this.onAlreadyDeletedClosed,
  });

  @override
  State<DeleteAccountModal> createState() => _DeleteAccountModalState();
}

class _DeleteAccountModalState extends State<DeleteAccountModal> {
  late final TextEditingController _confirmController;
  bool _isMatch = false;

  // State simulasi skenario validasi sesuai Tabel B
  late bool _hasHistory;
  late bool _isLastActiveAdmin;
  late bool _isAlreadyDeleted;

  static const Color dangerRed = Color(0xFFEF4444);
  static const Color textDark = Color(0xFF1E1B2E);
  static const Color textSubtle = Color(0xFF9CA3AF);
  static const Color successGreen = Color(0xFF16A34A);

  @override
  void initState() {
    super.initState();
    _confirmController = TextEditingController();
    _hasHistory = widget.initialHasHistory;
    _isLastActiveAdmin = widget.initialIsLastActiveAdmin;
    _isAlreadyDeleted = widget.initialIsAlreadyDeleted;
  }

  @override
  void dispose() {
    _confirmController.dispose();
    super.dispose();
  }

  void _onInputChanged(String val) {
    setState(() {
      _isMatch = val.trim().toLowerCase() == widget.targetEmail.trim().toLowerCase();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
      ),
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 500),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Judul: "Hapus Akun — [Nama Akun]" + Tombol Tutup (X)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Text(
                      'Hapus Akun — ${widget.targetName}',
                      style: GoogleFonts.poppins(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: textDark,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  InkWell(
                    borderRadius: BorderRadius.circular(20),
                    onTap: () {
                      Navigator.pop(context);
                      if (_isAlreadyDeleted) {
                        widget.onAlreadyDeletedClosed();
                      }
                    },
                    child: const Padding(
                      padding: EdgeInsets.all(4),
                      child: Icon(
                        Icons.close_rounded,
                        size: 20,
                        color: textSubtle,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),

              // Bar Simulasi Skenario Error (Membantu pengujian kondisi Tabel B)
              _buildScenarioSelector(),
              const SizedBox(height: 14),

              // Banner Kondisi 3: "Akun ini sudah dihapus"
              if (_isAlreadyDeleted) ...[
                _buildDeletedBanner(),
                const SizedBox(height: 14),
              ],

              // Banner Kondisi 2: "Sistem harus memiliki minimal 1 Admin aktif"
              if (_isLastActiveAdmin) ...[
                _buildLastAdminBanner(),
                const SizedBox(height: 14),
              ],

              // Banner Kondisi 1: "Akun ini memiliki riwayat dan tidak dapat dihapus."
              if (_hasHistory) ...[
                _buildHistoryBanner(),
                const SizedBox(height: 14),
              ],

              // Kotak Peringatan Warna Merah, Ikon Segitiga
              // "Penghapusan ini permanen dan tidak bisa dibatalkan. Hanya bisa dilakukan jika akun belum memiliki riwayat apa pun."
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFFFEF2F2),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: const Color(0xFFFECACA), width: 1.0),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      Icons.warning_amber_rounded,
                      color: dangerRed,
                      size: 22,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Penghapusan ini permanen dan tidak bisa dibatalkan. Hanya bisa dilakukan jika akun belum memiliki riwayat apa pun.',
                        style: GoogleFonts.poppins(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w500,
                          color: const Color(0xFF991B1B),
                          height: 1.45,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),

              // Input Konfirmasi
              // Label: "Ketik ulang email akun untuk konfirmasi"
              Text(
                'Ketik ulang email akun untuk konfirmasi',
                style: GoogleFonts.poppins(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: textDark,
                ),
              ),
              const SizedBox(height: 8),

              // TextField dengan Validasi Realtime Setiap Ketikan
              // Border input berubah hijau begitu teksnya cocok persis dengan email akun, tetap abu-abu/merah selama belum cocok
              TextField(
                controller: _confirmController,
                enabled: !_isAlreadyDeleted,
                onChanged: _onInputChanged,
                style: GoogleFonts.poppins(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  color: textDark,
                ),
                decoration: InputDecoration(
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  hintText: 'contoh: ${widget.targetEmail}',
                  hintStyle: GoogleFonts.poppins(
                    fontSize: 12.5,
                    color: textSubtle,
                    fontStyle: FontStyle.italic,
                  ),
                  filled: true,
                  fillColor: const Color(0xFFF9FAFB),
                  suffixIcon: _confirmController.text.isEmpty
                      ? null
                      : (_isMatch
                          ? const Icon(
                              Icons.check_circle_rounded,
                              color: successGreen,
                              size: 20,
                            )
                          : const Icon(
                              Icons.close_rounded,
                              color: dangerRed,
                              size: 18,
                            )),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: BorderSide(
                      color: _confirmController.text.isEmpty
                          ? const Color(0xFFD1D5DB)
                          : (_isMatch ? successGreen : dangerRed),
                      width: _isMatch ? 1.5 : 1.0,
                    ),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: BorderSide(
                      color: _isMatch ? successGreen : dangerRed,
                      width: 1.5,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 6),

              // Status Teks Validasi Realtime
              if (_confirmController.text.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(left: 2),
                  child: Row(
                    children: [
                      Icon(
                        _isMatch
                            ? Icons.check_circle_outline_rounded
                            : Icons.error_outline_rounded,
                        size: 13,
                        color: _isMatch ? successGreen : dangerRed,
                      ),
                      const SizedBox(width: 5),
                      Text(
                        _isMatch
                            ? 'Email cocok persis dengan akun ini'
                            : 'Email belum cocok persis dengan ${widget.targetEmail}',
                        style: GoogleFonts.poppins(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w400,
                          color: _isMatch ? successGreen : dangerRed,
                        ),
                      ),
                    ],
                  ),
                ),

              const SizedBox(height: 24),

              // Baris Tombol Aksi Bawah
              // Tombol "Batal" (outline) di sebelah kiri tombol "Hapus Permanen"
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  OutlinedButton(
                    onPressed: () {
                      Navigator.pop(context);
                      if (_isAlreadyDeleted) {
                        widget.onAlreadyDeletedClosed();
                      }
                    },
                    style: OutlinedButton.styleFrom(
                      backgroundColor: Colors.white,
                      side: const BorderSide(color: Color(0xFFD1D5DB)),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 18, vertical: 11),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    child: Text(
                      'Batal',
                      style: GoogleFonts.poppins(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        color: const Color(0xFF374151),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),

                  // Kondisi 1: Akun memiliki riwayat -> Tombol pintas "Nonaktifkan akun ini" menggantikan "Hapus Permanen"
                  if (_hasHistory)
                    ElevatedButton.icon(
                      onPressed: () {
                        Navigator.pop(context);
                        widget.onDeactivateTriggered();
                      },
                      icon: const Icon(
                        Icons.block_outlined,
                        size: 16,
                        color: Colors.white,
                      ),
                      label: Text(
                        'Nonaktifkan akun ini',
                        style: GoogleFonts.poppins(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: Colors.white,
                        ),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFFD97706),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 18, vertical: 11),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                    )
                  else
                    // Tombol "Hapus Permanen" (warna merah solid, disabled sampai input konfirmasi cocok persis)
                    ElevatedButton(
                      onPressed: (_isMatch &&
                              !_isLastActiveAdmin &&
                              !_isAlreadyDeleted)
                          ? () async {
                              final canCallBackend = widget.userId != null &&
                                  AuthService.accessToken != null &&
                                  AuthService.accessToken!.isNotEmpty;
                              if (canCallBackend) {
                                try {
                                  await UserManagementService.shared
                                      .deleteUser(widget.userId!);
                                  if (!context.mounted) return;
                                  Navigator.pop(context);
                                  widget.onDeletedConfirmed();
                                  return;
                                } on UserAdminApiException catch (e) {
                                  if (!mounted) return;
                                  if (e.isAccountHasHistory) {
                                    setState(() => _hasHistory = true);
                                    return;
                                  }
                                  if (e.isLastAdminProtected) {
                                    setState(() => _isLastActiveAdmin = true);
                                    return;
                                  }
                                  if (e.isNotFound) {
                                    setState(() => _isAlreadyDeleted = true);
                                    return;
                                  }
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text(
                                        e.message,
                                        style: GoogleFonts.poppins(),
                                      ),
                                      backgroundColor: dangerRed,
                                    ),
                                  );
                                  return;
                                } catch (e) {
                                  if (!mounted) return;
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text(
                                        'Gagal menghapus akun: $e',
                                        style: GoogleFonts.poppins(),
                                      ),
                                      backgroundColor: dangerRed,
                                    ),
                                  );
                                  return;
                                }
                              }
                              Navigator.pop(context);
                              widget.onDeletedConfirmed();
                            }
                          : null,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: dangerRed,
                        disabledBackgroundColor: const Color(0xFFF3F4F6),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 18, vertical: 11),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      child: Text(
                        'Hapus Permanen',
                        style: GoogleFonts.poppins(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: (_isMatch &&
                                  !_isLastActiveAdmin &&
                                  !_isAlreadyDeleted)
                              ? Colors.white
                              : textSubtle,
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

  // ===========================================================================
  // WIDGET SIMULASI & BANNER ERROR (TABEL B)
  // ===========================================================================

  Widget _buildScenarioSelector() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Simulasi Skenario (Tabel B):',
            style: GoogleFonts.poppins(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: const Color(0xFF64748B),
            ),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              _buildChip(
                label: 'Normal',
                isActive:
                    !_hasHistory && !_isLastActiveAdmin && !_isAlreadyDeleted,
                onTap: () {
                  setState(() {
                    _hasHistory = false;
                    _isLastActiveAdmin = false;
                    _isAlreadyDeleted = false;
                  });
                },
              ),
              _buildChip(
                label: 'Punya Riwayat',
                isActive: _hasHistory,
                onTap: () {
                  setState(() {
                    _hasHistory = true;
                    _isLastActiveAdmin = false;
                    _isAlreadyDeleted = false;
                  });
                },
              ),
              _buildChip(
                label: 'Admin Terakhir',
                isActive: _isLastActiveAdmin,
                onTap: () {
                  setState(() {
                    _hasHistory = false;
                    _isLastActiveAdmin = true;
                    _isAlreadyDeleted = false;
                  });
                },
              ),
              _buildChip(
                label: 'Sudah Dihapus',
                isActive: _isAlreadyDeleted,
                onTap: () {
                  setState(() {
                    _hasHistory = false;
                    _isLastActiveAdmin = false;
                    _isAlreadyDeleted = true;
                  });
                },
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildChip({
    required String label,
    required bool isActive,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(6),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
        decoration: BoxDecoration(
          color: isActive ? const Color(0xFF383153) : Colors.white,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(
            color:
                isActive ? const Color(0xFF383153) : const Color(0xFFCBD5E1),
          ),
        ),
        child: Text(
          label,
          style: GoogleFonts.poppins(
            fontSize: 10.5,
            fontWeight: isActive ? FontWeight.w600 : FontWeight.w500,
            color: isActive ? Colors.white : const Color(0xFF475569),
          ),
        ),
      ),
    );
  }

  Widget _buildHistoryBanner() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: const Color(0xFFFEF3C7),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFFDE68A)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.history_rounded,
            color: Color(0xFFB45309),
            size: 20,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Akun ini memiliki riwayat dan tidak dapat dihapus.',
                  style: GoogleFonts.poppins(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: const Color(0xFF92400E),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Akun memiliki riwayat jurnal, kehadiran, jadwal, atau penugasan. Gunakan tombol nonaktifkan sebagai pengganti.',
                  style: GoogleFonts.poppins(
                    fontSize: 11,
                    fontWeight: FontWeight.w400,
                    color: const Color(0xFFB45309),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLastAdminBanner() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: const Color(0xFFFEE2E2),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFFECACA)),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.shield_outlined,
            color: dangerRed,
            size: 20,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Sistem harus memiliki minimal 1 Admin aktif',
              style: GoogleFonts.poppins(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: const Color(0xFF991B1B),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDeletedBanner() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: const Color(0xFFFEE2E2),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFFECACA)),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.delete_sweep_rounded,
            color: dangerRed,
            size: 20,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Akun ini sudah dihapus',
              style: GoogleFonts.poppins(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: const Color(0xFF991B1B),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
