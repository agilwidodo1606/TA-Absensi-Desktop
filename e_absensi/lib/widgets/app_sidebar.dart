import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Reusable Sidebar Navigation E-Absensi.
///
/// Mengikuti desain sidebar terbaru:
/// - Background ungu gelap `#2B2446`
/// - Active pill slate-blue `#6D83A2` dengan teks & ikon putih
/// - Logo kotak putih di kiri atas (tanpa teks brand di sampingnya)
/// - Menu: Beranda, Jadwal, Rekap absensi, Kegiatan sekolah, Kehadiran guru,
///   Rekap jurnal, grup expandable `Data master` (Siswa, Guru, Kelas,
///   Mata Pelajaran, Tahun Ajaran), Manajemen akun, Migrasi, Log aktivitas.
class AppSidebar extends StatefulWidget {
  static const Color sidebarBg = Color(0xFF2B2446);
  static const Color sidebarActivePill = Color(0xFF6D83A2);
  static const Color sidebarTextMuted = Color(0xFFA7A2B8);
  static const double sidebarWidth = 230;

  static const String menuBeranda = 'Beranda';
  static const String menuDashboard = menuBeranda;
  static const String menuJadwal = 'Jadwal';
  static const String menuImportJadwal = 'Import Jadwal';
  static const String menuAbsensiKelas = 'Absensi Kelas';
  static const String menuRekapAbsensi = 'Rekap absensi';
  static const String menuTinjauIzinSakit = 'Tinjau Pengajuan';
  static const String menuStatusPengajuan = 'Status Pengajuan';
  static const String menuSuratDiunggah = 'Surat yang Diunggah';
  static const String menuKegiatanSekolah = 'Kegiatan sekolah';
  static const String menuKehadiranGuru = 'Kehadiran guru';
  static const String menuRekapJurnal = 'Rekap jurnal';
  static const String menuManajemenAkun = 'Manajemen akun';
  static const String menuDataSiswa = 'Siswa';
  static const String menuDataGuru = 'Guru';
  static const String menuDataKelas = 'Kelas';
  static const String menuMataPelajaran = 'Mata Pelajaran';
  static const String menuTahunAjaran = 'Tahun Ajaran';
  static const String menuHakAkses = 'Hak akses';
  static const String menuMigrasi = 'Migrasi';
  static const String menuLogAktivitas = 'Log aktivitas';
  static const String menuKeluar = 'Keluar';

  final String selectedMenu;
  final ValueChanged<String> onSelectMenu;
  final VoidCallback? onLogout;
  final ValueListenable<int>? pendingDraftCountListenable;

  const AppSidebar({
    super.key,
    required this.selectedMenu,
    required this.onSelectMenu,
    this.onLogout,
    this.pendingDraftCountListenable,
  });

  @override
  State<AppSidebar> createState() => _AppSidebarState();
}

class _AppSidebarState extends State<AppSidebar> {
  bool _isDataMasterExpanded = true;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color(0xFF2C2547),
            Color(0xFF2A2344),
          ],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Logo Emblem Kotak Putih & Teks E-Absensi
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 18, 16, 24),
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
                        color: Colors.black.withValues(alpha: 0.16),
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
                      Icons.inventory_2_rounded,
                      color: AppSidebar.sidebarBg,
                      size: 20,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Flexible(
                  child: Text(
                    'E- Absensi',
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.poppins(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: Colors.white,
                      letterSpacing: 0.2,
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Daftar Menu Navigasi
          Expanded(
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              children: [
                _buildMenuItem(
                  icon: Icons.grid_view_outlined,
                  title: AppSidebar.menuBeranda,
                  isActive: widget.selectedMenu == AppSidebar.menuBeranda ||
                      widget.selectedMenu == 'Dashboard',
                ),
                _buildMenuItem(
                  icon: Icons.calendar_today_outlined,
                  title: AppSidebar.menuJadwal,
                  isActive: widget.selectedMenu == AppSidebar.menuJadwal ||
                      widget.selectedMenu == 'Jadwal Pelajaran',
                ),
                _buildMenuItem(
                  icon: Icons.description_outlined,
                  title: AppSidebar.menuRekapAbsensi,
                  isActive: widget.selectedMenu == AppSidebar.menuRekapAbsensi,
                ),
                _buildMenuItem(
                  icon: Icons.assignment_turned_in_outlined,
                  title: AppSidebar.menuKegiatanSekolah,
                  isActive:
                      widget.selectedMenu == AppSidebar.menuKegiatanSekolah,
                ),
                _buildMenuItem(
                  icon: Icons.groups_outlined,
                  title: AppSidebar.menuKehadiranGuru,
                  isActive: widget.selectedMenu == AppSidebar.menuKehadiranGuru,
                ),
                _buildMenuItem(
                  icon: Icons.menu_book_outlined,
                  title: AppSidebar.menuRekapJurnal,
                  isActive: widget.selectedMenu == AppSidebar.menuRekapJurnal,
                ),
                const SizedBox(height: 6),

                // Grup Menu Expandable: Data master
                _buildExpandableGroup(
                  icon: Icons.layers_outlined,
                  title: 'Data master',
                  isExpanded: _isDataMasterExpanded,
                  hasActiveChild: const {
                    AppSidebar.menuDataSiswa,
                    AppSidebar.menuDataGuru,
                    AppSidebar.menuDataKelas,
                    AppSidebar.menuMataPelajaran,
                    AppSidebar.menuTahunAjaran,
                  }.contains(widget.selectedMenu),
                  onToggle: () => setState(
                    () => _isDataMasterExpanded = !_isDataMasterExpanded,
                  ),
                  children: [
                    _buildMenuItem(
                      icon: Icons.school_outlined,
                      title: AppSidebar.menuDataSiswa,
                      isActive: widget.selectedMenu == AppSidebar.menuDataSiswa,
                      isSubItem: true,
                    ),
                    _buildMenuItem(
                      icon: Icons.person_outline_rounded,
                      title: AppSidebar.menuDataGuru,
                      isActive: widget.selectedMenu == AppSidebar.menuDataGuru,
                      isSubItem: true,
                    ),
                    _buildMenuItem(
                      icon: Icons.meeting_room_outlined,
                      title: AppSidebar.menuDataKelas,
                      isActive: widget.selectedMenu == AppSidebar.menuDataKelas,
                      isSubItem: true,
                    ),
                    _buildMenuItem(
                      icon: Icons.auto_stories_outlined,
                      title: AppSidebar.menuMataPelajaran,
                      isActive:
                          widget.selectedMenu == AppSidebar.menuMataPelajaran,
                      isSubItem: true,
                    ),
                    _buildMenuItem(
                      icon: Icons.calendar_month_outlined,
                      title: AppSidebar.menuTahunAjaran,
                      isActive:
                          widget.selectedMenu == AppSidebar.menuTahunAjaran,
                      isSubItem: true,
                    ),
                  ],
                ),
                const SizedBox(height: 6),

                _buildMenuItem(
                  icon: Icons.manage_accounts_outlined,
                  title: AppSidebar.menuManajemenAkun,
                  isActive: widget.selectedMenu == AppSidebar.menuManajemenAkun,
                ),
                _buildMenuItem(
                  icon: Icons.swap_horiz_rounded,
                  title: AppSidebar.menuMigrasi,
                  isActive: widget.selectedMenu == AppSidebar.menuMigrasi,
                ),
                _buildMenuItem(
                  icon: Icons.show_chart_rounded,
                  title: AppSidebar.menuLogAktivitas,
                  isActive: widget.selectedMenu == AppSidebar.menuLogAktivitas,
                ),
              ],
            ),
          ),

          // Tombol Keluar Sistem di bagian bawah
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 16),
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                borderRadius: BorderRadius.circular(8),
                onTap: () {
                  if (widget.onLogout != null) {
                    widget.onLogout!();
                  } else {
                    widget.onSelectMenu(AppSidebar.menuKeluar);
                  }
                },
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.logout_rounded,
                        size: 18,
                        color: Color(0xFFD89EB3),
                      ),
                      const SizedBox(width: 12),
                      Flexible(
                        child: Text(
                          AppSidebar.menuKeluar,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.poppins(
                            fontSize: 13,
                            fontWeight: FontWeight.w400,
                            color: const Color(0xFFD89EB3),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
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
    bool isSubItem = false,
    int? badgeCount,
  }) {
    final horizontalPadding = isSubItem ? 10.0 : 12.0;
    final verticalPadding = isSubItem ? 7.5 : 8.5;
    final iconSize = isSubItem ? 16.0 : 18.0;
    final iconGap = isSubItem ? 10.0 : 12.0;
    final fontSize = isSubItem ? 12.5 : 13.0;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: () => widget.onSelectMenu(title),
        child: Container(
          padding: EdgeInsets.symmetric(
            horizontal: horizontalPadding,
            vertical: verticalPadding,
          ),
          margin: const EdgeInsets.symmetric(vertical: 1.5),
          decoration: BoxDecoration(
            color: isActive ? AppSidebar.sidebarActivePill : Colors.transparent,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Row(
            children: [
              Icon(
                icon,
                size: iconSize,
                color: isActive ? Colors.white : AppSidebar.sidebarTextMuted,
              ),
              SizedBox(width: iconGap),
              Expanded(
                child: Text(
                  title,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.poppins(
                    fontSize: fontSize,
                    fontWeight: isActive ? FontWeight.w600 : FontWeight.w400,
                    color:
                        isActive ? Colors.white : AppSidebar.sidebarTextMuted,
                  ),
                ),
              ),
              if (badgeCount != null && badgeCount > 0) ...[
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFF2563EB),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    '$badgeCount',
                    style: GoogleFonts.poppins(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                ),
              ],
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
    bool hasActiveChild = false,
    required VoidCallback onToggle,
    required List<Widget> children,
  }) {
    final parentColor =
        hasActiveChild ? Colors.white : AppSidebar.sidebarTextMuted;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: onToggle,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              margin: const EdgeInsets.symmetric(vertical: 2),
              child: Row(
                children: [
                  Icon(icon, size: 18, color: parentColor),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      title,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.poppins(
                        fontSize: 13,
                        fontWeight:
                            hasActiveChild ? FontWeight.w500 : FontWeight.w400,
                        color: parentColor,
                      ),
                    ),
                  ),
                  Icon(
                    isExpanded
                        ? Icons.keyboard_arrow_down_rounded
                        : Icons.keyboard_arrow_right_rounded,
                    size: 18,
                    color: parentColor,
                  ),
                ],
              ),
            ),
          ),
        ),
        if (isExpanded)
          Container(
            margin: const EdgeInsets.only(left: 20, top: 2, bottom: 4),
            padding: const EdgeInsets.only(left: 10),
            decoration: BoxDecoration(
              border: Border(
                left: BorderSide(
                  color: Colors.white.withValues(alpha: 0.14),
                  width: 1.5,
                ),
              ),
            ),
            child: Column(children: children),
          ),
      ],
    );
  }
}

/// Wrapper Drawer untuk layar sempit (< 960px).
class AppSidebarDrawer extends StatelessWidget {
  final String selectedMenu;
  final ValueChanged<String> onSelectMenu;
  final VoidCallback? onLogout;
  final ValueListenable<int>? pendingDraftCountListenable;

  const AppSidebarDrawer({
    super.key,
    required this.selectedMenu,
    required this.onSelectMenu,
    this.onLogout,
    this.pendingDraftCountListenable,
  });

  @override
  Widget build(BuildContext context) {
    return Drawer(
      backgroundColor: AppSidebar.sidebarBg,
      child: SafeArea(
        child: AppSidebar(
          selectedMenu: selectedMenu,
          pendingDraftCountListenable: pendingDraftCountListenable,
          onSelectMenu: (menu) {
            Navigator.of(context).pop();
            onSelectMenu(menu);
          },
          onLogout: () {
            Navigator.of(context).pop();
            onLogout?.call();
          },
        ),
      ),
    );
  }
}

/// Scope penanda bahwa halaman sedang dibungkus oleh sidebar terpadu
/// (misalnya pada runner Epic 1 / Epic 2) sehingga sidebar bawaan halaman
/// disembunyikan agar tidak tampil ganda.
class EmbeddedSidebarScope extends InheritedWidget {
  final bool hideInnerSidebar;
  final bool outerSidebarVisible;
  final VoidCallback? onOpenDrawer;

  const EmbeddedSidebarScope({
    super.key,
    this.hideInnerSidebar = true,
    this.outerSidebarVisible = false,
    this.onOpenDrawer,
    required super.child,
  });

  static EmbeddedSidebarScope? maybeOf(BuildContext context) {
    return context.dependOnInheritedWidgetOfExactType<EmbeddedSidebarScope>();
  }

  static bool isEmbedded(BuildContext context) =>
      maybeOf(context)?.hideInnerSidebar ?? false;

  static bool shouldShowMenuButton(BuildContext context, bool innerIsWide) {
    final scope = maybeOf(context);
    if (scope == null) return !innerIsWide;
    return !scope.outerSidebarVisible && scope.onOpenDrawer != null;
  }

  static void openDrawer(BuildContext context) {
    final scope = maybeOf(context);
    if (scope?.onOpenDrawer != null) {
      scope!.onOpenDrawer!();
      return;
    }
    Scaffold.of(context).openDrawer();
  }

  @override
  bool updateShouldNotify(EmbeddedSidebarScope oldWidget) =>
      hideInnerSidebar != oldWidget.hideInnerSidebar ||
      outerSidebarVisible != oldWidget.outerSidebarVisible ||
      onOpenDrawer != oldWidget.onOpenDrawer;
}
