import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../widgets/app_sidebar.dart';
import '../widgets/master_data_navigator.dart';
import '../widgets/master_data_top_bar.dart';

/// Standalone entrypoint agar halaman Dashboard Utama (Beranda)
/// dapat dijalankan langsung:
/// `flutter run -d chrome -t lib/pages/dashboard_page.dart`
void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const _StandaloneDashboardApp());
}

class _StandaloneDashboardApp extends StatelessWidget {
  const _StandaloneDashboardApp();

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'E-Absensi - Dashboard Utama',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        textTheme: GoogleFonts.poppinsTextTheme(),
        scaffoldBackgroundColor: const Color(0xFFF5F6FA),
      ),
      home: const DashboardPage(),
    );
  }
}

/// Halaman Dashboard Utama / Beranda E-Absensi
///
/// Mengikuti desain terkini:
/// - Reusable `AppSidebar` (menu 'Beranda' aktif)
/// - Reusable `MasterDataTopBar` (breadcrumbs, role badge, user profile)
/// - 4 Kartu KPI Ringkasan Presensi & Data Master
/// - Pintasan Cepat (Quick Access) ke Modul Data Master
/// - Ringkasan Kehadiran Hari Ini per Tingkat Kelas (X, XI, XII)
/// - Log Aktivitas Presensi Terkini
class DashboardPage extends StatefulWidget {
  final String currentUserName;
  final String userRole;
  final ValueChanged<String>? onSidebarNavigate;

  const DashboardPage({
    super.key,
    this.currentUserName = 'Budi Santoso, S.Kom',
    this.userRole = 'Admin',
    this.onSidebarNavigate,
  });

  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
  static const Color _pageBg = Color(0xFFF5F6FA);
  static const Color _borderColor = Color(0xFFE5E7EB);
  static const Color _textDark = Color(0xFF1E1B2E);
  static const Color _textMuted = Color(0xFF6B7280);
  static const Color _primaryPurple = Color(0xFF2C2547);
  static const Color _primaryBlue = Color(0xFF1D5CE5);
  static const Color _successGreen = Color(0xFF10B981);
  static const Color _warningAmber = Color(0xFFF59E0B);
  static const Color _dangerRed = Color(0xFFEF4444);

  void _handleSidebarMenu(String menu) {
    if (menu == AppSidebar.menuBeranda || menu == AppSidebar.menuDashboard) return;

    if (widget.onSidebarNavigate != null) {
      widget.onSidebarNavigate!(menu);
      return;
    }

    MasterDataNavigator.navigate(
      context,
      menu,
      currentMenu: AppSidebar.menuBeranda,
    );
  }

  @override
  Widget build(BuildContext context) {
    final hideSidebar = EmbeddedSidebarScope.isEmbedded(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth >= 960;

        return Scaffold(
          backgroundColor: _pageBg,
          drawer: (isWide || hideSidebar)
              ? null
              : AppSidebarDrawer(
                  selectedMenu: AppSidebar.menuBeranda,
                  onSelectMenu: _handleSidebarMenu,
                ),
          body: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (isWide && !hideSidebar)
                SizedBox(
                  width: AppSidebar.sidebarWidth,
                  child: AppSidebar(
                    selectedMenu: AppSidebar.menuBeranda,
                    onSelectMenu: _handleSidebarMenu,
                  ),
                ),
              Expanded(
                child: Column(
                  children: [
                    MasterDataTopBar(
                      isWide: isWide,
                      breadcrumbs: const ['Beranda', 'Dashboard Utama'],
                      roleBadgeLabel: widget.userRole,
                      userName: widget.currentUserName,
                      userSubtitle: 'Administrator Sistem',
                    ),
                    Expanded(
                      child: SingleChildScrollView(
                        padding: EdgeInsets.symmetric(
                          horizontal: isWide ? 36.0 : 16.0,
                          vertical: 24.0,
                        ),
                        child: Center(
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 1200),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                _buildWelcomeBanner(isWide),
                                const SizedBox(height: 24),
                                _buildKpiGrid(isWide),
                                const SizedBox(height: 24),
                                _buildQuickAccessSection(isWide),
                                const SizedBox(height: 24),
                                _buildPresenceSummaryAndRecentActivity(isWide),
                                const SizedBox(height: 36),
                              ],
                            ),
                          ),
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

  Widget _buildWelcomeBanner(bool isWide) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(isWide ? 24 : 18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFF2C2547),
            Color(0xFF3F3663),
          ],
        ),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.school_rounded, color: Colors.white, size: 14),
                          const SizedBox(width: 6),
                          Text(
                            'T.A. 2026/2027 · Semester 1',
                            style: GoogleFonts.poppins(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  'Selamat Datang, ${widget.currentUserName} 👋',
                  style: GoogleFonts.poppins(
                    color: Colors.white,
                    fontSize: isWide ? 22 : 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Pantau ringkasan data kehadiran siswa dan guru sekolah hari ini secara terpusat dan real-time.',
                  style: GoogleFonts.poppins(
                    color: Colors.white.withValues(alpha: 0.85),
                    fontSize: 13,
                    fontWeight: FontWeight.w400,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildKpiGrid(bool isWide) {
    final cards = [
      _KpiData(
        title: 'Total Siswa',
        value: '1.240',
        subtitle: '1.232 Aktif · 8 Nonaktif',
        icon: Icons.groups_rounded,
        color: _primaryBlue,
        menuTarget: AppSidebar.menuDataSiswa,
      ),
      _KpiData(
        title: 'Total Guru',
        value: '78',
        subtitle: '76 Hadir Hari Ini',
        icon: Icons.person_pin_rounded,
        color: const Color(0xFF8B5CF6),
        menuTarget: AppSidebar.menuDataGuru,
      ),
      _KpiData(
        title: 'Kehadiran Siswa',
        value: '96.8%',
        subtitle: '1.200 Hadir · 24 Terlambat',
        icon: Icons.fact_check_rounded,
        color: _successGreen,
        menuTarget: AppSidebar.menuDataSiswa,
      ),
      _KpiData(
        title: 'Total Rombel Kelas',
        value: '36',
        subtitle: '12 Rombel per Tingkat',
        icon: Icons.meeting_room_rounded,
        color: _warningAmber,
        menuTarget: AppSidebar.menuDataKelas,
      ),
    ];

    if (isWide) {
      return Row(
        children: cards.map((item) {
          return Expanded(
            child: Padding(
              padding: const EdgeInsets.only(right: 14),
              child: _buildKpiCard(item),
            ),
          );
        }).toList(),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final crossAxisCount = constraints.maxWidth < 600 ? 1 : 2;
        return Wrap(
          spacing: 12,
          runSpacing: 12,
          children: cards.map((item) {
            final cardWidth = (constraints.maxWidth - (crossAxisCount - 1) * 12) / crossAxisCount;
            return SizedBox(width: cardWidth, child: _buildKpiCard(item));
          }).toList(),
        );
      },
    );
  }

  Widget _buildKpiCard(_KpiData item) {
    return InkWell(
      onTap: () => _handleSidebarMenu(item.menuTarget),
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: _borderColor),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.03),
              blurRadius: 10,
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
                Text(
                  item.title,
                  style: GoogleFonts.poppins(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: _textMuted,
                  ),
                ),
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: item.color.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(item.icon, color: item.color, size: 20),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              item.value,
              style: GoogleFonts.poppins(
                fontSize: 24,
                fontWeight: FontWeight.w700,
                color: _textDark,
              ),
            ),
            const SizedBox(height: 4),
            Row(
              children: [
                Expanded(
                  child: Text(
                    item.subtitle,
                    style: GoogleFonts.poppins(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w500,
                      color: _textMuted,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const Icon(Icons.arrow_forward_rounded, size: 14, color: _textMuted),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildQuickAccessSection(bool isWide) {
    final modules = [
      {'title': 'Data Siswa', 'icon': Icons.badge_outlined, 'menu': AppSidebar.menuDataSiswa, 'desc': 'Kelola daftar siswa & NISN'},
      {'title': 'Data Guru', 'icon': Icons.person_search_outlined, 'menu': AppSidebar.menuDataGuru, 'desc': 'NIP, mapel, & jadwal tugas'},
      {'title': 'Data Kelas', 'icon': Icons.door_front_door_outlined, 'menu': AppSidebar.menuDataKelas, 'desc': 'Tingkat, jurusan & wali kelas'},
      {'title': 'Mata Pelajaran', 'icon': Icons.menu_book_rounded, 'menu': AppSidebar.menuMataPelajaran, 'desc': 'Kode & kurikulum mapel'},
      {'title': 'Tahun Ajaran', 'icon': Icons.calendar_month_outlined, 'menu': AppSidebar.menuTahunAjaran, 'desc': 'Semester & periode aktif'},
      {'title': 'Manajemen Akun', 'icon': Icons.manage_accounts_outlined, 'menu': AppSidebar.menuManajemenAkun, 'desc': 'Pengguna, role, & akses'},
    ];

    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Akses Cepat Modul Master Data',
                style: GoogleFonts.poppins(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: _textDark,
                ),
              ),
              Text(
                'Navigasi Langsung',
                style: GoogleFonts.poppins(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: _primaryBlue,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          LayoutBuilder(
            builder: (context, constraints) {
              final crossAxis = constraints.maxWidth < 650
                  ? 2
                  : (constraints.maxWidth < 950 ? 3 : 6);
              final itemWidth = (constraints.maxWidth - (crossAxis - 1) * 12) / crossAxis;

              return Wrap(
                spacing: 12,
                runSpacing: 12,
                children: modules.map((m) {
                  return SizedBox(
                    width: itemWidth,
                    child: InkWell(
                      onTap: () => _handleSidebarMenu(m['menu'] as String),
                      borderRadius: BorderRadius.circular(12),
                      child: Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF9FAFB),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: const Color(0xFFEDF0F5)),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: _primaryPurple.withValues(alpha: 0.08),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Icon(m['icon'] as IconData, size: 20, color: _primaryPurple),
                            ),
                            const SizedBox(height: 10),
                            Text(
                              m['title'] as String,
                              style: GoogleFonts.poppins(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: _textDark,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 2),
                            Text(
                              m['desc'] as String,
                              style: GoogleFonts.poppins(
                                fontSize: 11,
                                color: _textMuted,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                }).toList(),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildPresenceSummaryAndRecentActivity(bool isWide) {
    if (!isWide) {
      return Column(
        children: [
          _buildPresenceByLevelCard(),
          const SizedBox(height: 20),
          _buildRecentActivityCard(),
        ],
      );
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(flex: 5, child: _buildPresenceByLevelCard()),
        const SizedBox(width: 20),
        Expanded(flex: 6, child: _buildRecentActivityCard()),
      ],
    );
  }

  Widget _buildPresenceByLevelCard() {
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Kehadiran Siswa Hari Ini per Tingkat',
            style: GoogleFonts.poppins(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: _textDark,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Persentase kehadiran berdasarkan rombel kelas aktif',
            style: GoogleFonts.poppins(fontSize: 12, color: _textMuted),
          ),
          const SizedBox(height: 20),
          _buildProgressItem('Kelas X (Sepuluh)', '408 / 420 Siswa', 0.971, _primaryBlue),
          const SizedBox(height: 16),
          _buildProgressItem('Kelas XI (Sebelas)', '395 / 410 Siswa', 0.963, const Color(0xFF8B5CF6)),
          const SizedBox(height: 16),
          _buildProgressItem('Kelas XII (Dua Belas)', '397 / 410 Siswa', 0.968, _successGreen),
        ],
      ),
    );
  }

  Widget _buildProgressItem(String title, String countText, double ratio, Color color) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              title,
              style: GoogleFonts.poppins(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: _textDark,
              ),
            ),
            Text(
              '${(ratio * 100).toStringAsFixed(1)}% ($countText)',
              style: GoogleFonts.poppins(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: _textMuted,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: LinearProgressIndicator(
            value: ratio,
            minHeight: 8,
            backgroundColor: const Color(0xFFF3F4F6),
            valueColor: AlwaysStoppedAnimation<Color>(color),
          ),
        ),
      ],
    );
  }

  Widget _buildRecentActivityCard() {
    final logs = [
      {'nama': 'Ahmad Fauzi', 'kelas': 'XII IPA 1', 'jam': '06:45 WIB', 'status': 'Tepat Waktu', 'color': _successGreen},
      {'nama': 'Siti Nurhaliza', 'kelas': 'XI IPS 2', 'jam': '06:52 WIB', 'status': 'Tepat Waktu', 'color': _successGreen},
      {'nama': 'Dra. Endang Purwanti', 'kelas': 'Guru Matematika', 'jam': '06:58 WIB', 'status': 'Tepat Waktu', 'color': _primaryBlue},
      {'nama': 'Bambang Pratama', 'kelas': 'X RPL 1', 'jam': '07:18 WIB', 'status': 'Terlambat', 'color': _warningAmber},
      {'nama': 'Rina Maharani', 'kelas': 'XI MIPA 3', 'jam': '-', 'status': 'Izin Sakit', 'color': _dangerRed},
    ];

    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Aktivitas Presensi Terkini',
                style: GoogleFonts.poppins(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: _textDark,
                ),
              ),
              InkWell(
                onTap: () => _handleSidebarMenu(AppSidebar.menuDataSiswa),
                child: Text(
                  'Lihat Semua',
                  style: GoogleFonts.poppins(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: _primaryBlue,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          for (int i = 0; i < logs.length; i++) ...[
            if (i > 0) const Divider(color: Color(0xFFF3F4F6), height: 16),
            Row(
              children: [
                CircleAvatar(
                  radius: 16,
                  backgroundColor: (logs[i]['color'] as Color).withValues(alpha: 0.12),
                  child: Text(
                    (logs[i]['nama'] as String)[0],
                    style: GoogleFonts.poppins(
                      fontWeight: FontWeight.w700,
                      fontSize: 12,
                      color: logs[i]['color'] as Color,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        logs[i]['nama'] as String,
                        style: GoogleFonts.poppins(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: _textDark,
                        ),
                      ),
                      Text(
                        logs[i]['kelas'] as String,
                        style: GoogleFonts.poppins(fontSize: 11.5, color: _textMuted),
                      ),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: (logs[i]['color'] as Color).withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        logs[i]['status'] as String,
                        style: GoogleFonts.poppins(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: logs[i]['color'] as Color,
                        ),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      logs[i]['jam'] as String,
                      style: GoogleFonts.poppins(fontSize: 10.5, color: _textMuted),
                    ),
                  ],
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _KpiData {
  final String title;
  final String value;
  final String subtitle;
  final IconData icon;
  final Color color;
  final String menuTarget;

  const _KpiData({
    required this.title,
    required this.value,
    required this.subtitle,
    required this.icon,
    required this.color,
    required this.menuTarget,
  });
}
