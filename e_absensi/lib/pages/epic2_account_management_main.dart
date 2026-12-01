import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../widgets/app_sidebar.dart';
import 'access_control_page.dart';
import 'access_denied_page.dart';
import 'account_detail_page.dart';
import 'account_list_page.dart';
import 'add_staff_account_page.dart';
import 'dashboard_page.dart';
import 'edit_account_page.dart';
import 'login_page.dart';
import 'manage_role_page.dart';

/// Entry Point Terpadu Seluruh Modul Epic 2 (Manajemen Akun & Otorisasi).
///
/// Jalankan 1 perintah saja untuk membuka & klik pindah-pindah semua halaman
/// manajemen akun (Daftar Akun, Tambah Akun Staf, Detail Akun Siswa/Staf,
/// Ubah Data Akun, Kelola Role, Hak Akses, 403 Akses Ditolak) lewat sidebar
/// tanpa mengubah `lib/main.dart`:
/// `flutter run -d windows -t lib/pages/epic2_account_management_main.dart`
/// atau lewat browser Chrome:
/// `flutter run -d chrome -t lib/pages/epic2_account_management_main.dart`
void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const Epic2AccountManagementApp());
}

class Epic2AccountManagementApp extends StatelessWidget {
  final String initialRoute;
  final bool enableRoleSwitcher;

  const Epic2AccountManagementApp({
    super.key,
    this.initialRoute = '/manajemen-akun',
    this.enableRoleSwitcher = true,
  });

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'E-Absensi - Epic 2 Manajemen Akun (Terpadu)',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        textTheme: GoogleFonts.poppinsTextTheme(),
        scaffoldBackgroundColor: const Color(0xFFF5F6FA),
      ),
      home: _Epic2AccountShell(
        initialRoute: initialRoute,
        enableRoleSwitcher: enableRoleSwitcher,
      ),
    );
  }
}

class _Epic2AccountShell extends StatefulWidget {
  final String initialRoute;
  final bool enableRoleSwitcher;

  const _Epic2AccountShell({
    required this.initialRoute,
    required this.enableRoleSwitcher,
  });

  @override
  State<_Epic2AccountShell> createState() => _Epic2AccountShellState();
}

class _Epic2AccountShellState extends State<_Epic2AccountShell> {
  static const _sampleStaffDetailData = AccountDetailData(
    nama: 'Ahmad Fauzi',
    nisn: null,
    email: 'ahmadfauzi@gmail.com',
    status: 'AKTIF',
    kelas: '-',
    statusSinkron: 'Akun Staf Internal',
    jurusan: '-',
    role: 'Guru Mata Pelajaran',
    roles: ['Guru Mata Pelajaran', 'Waka Kurikulum'],
    deskripsiRole:
        'Mengajar mata pelajaran dan membantu pengelolaan kurikulum akademik sekolah.',
    isRoleLocked: false,
    isArchived: false,
    lockedRoles: ['Wali Kelas'],
    hasHistory: false,
    isLastActiveAdmin: false,
    isAlreadyDeleted: false,
  );

  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  final GlobalKey<NavigatorState> _navKey = GlobalKey<NavigatorState>();

  late String _activeRoute;
  bool _sidebarCollapsed = false;
  bool _accountGroupExpanded = true;
  bool _accessGroupExpanded = true;

  @override
  void initState() {
    super.initState();
    _activeRoute = _normalizeRoute(widget.initialRoute);
  }

  String _normalizeRoute(String? routeName) {
    switch (routeName) {
      case '/dashboard':
        return '/beranda';
      case '/daftar-akun':
        return '/manajemen-akun';
      case '/403':
        return '/akses-ditolak';
      case '/beranda':
      case '/manajemen-akun':
      case '/tambah-akun-staf':
      case '/detail-akun':
      case '/detail-akun-staf':
      case '/ubah-akun':
      case '/kelola-role':
      case '/hak-akses':
      case '/akses-ditolak':
      case '/login':
        return routeName!;
      default:
        return _activeRoute;
    }
  }

  void _navigateFromSidebar(String routeName, {bool closeDrawer = false}) {
    if (closeDrawer) {
      _scaffoldKey.currentState?.closeDrawer();
    }

    final normalized = _normalizeRoute(routeName);
    setState(() {
      _activeRoute = normalized;
    });

    _navKey.currentState?.pushNamedAndRemoveUntil(
      normalized,
      (_) => false,
    );
  }

  void _syncActiveRoute(String? routeName) {
    if (routeName == null || routeName.isEmpty) return;
    final normalized = _normalizeRoute(routeName);
    if (normalized == _activeRoute) return;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (_activeRoute != normalized) {
        setState(() => _activeRoute = normalized);
      }
    });
  }

  Route<dynamic> _onGenerateRoute(RouteSettings settings) {
    final name = settings.name ?? '/manajemen-akun';

    Widget page;
    switch (name) {
      case '/beranda':
      case '/dashboard':
        page = DashboardPage(
          onSidebarNavigate: (menu) {
            if (menu == AppSidebar.menuManajemenAkun) {
              _navigateFromSidebar('/manajemen-akun');
            } else if (menu == AppSidebar.menuHakAkses) {
              _navigateFromSidebar('/hak-akses');
            } else if (menu == AppSidebar.menuKeluar) {
              _navigateFromSidebar('/login');
            }
          },
        );
        break;
      case '/tambah-akun-staf':
        page = const AddStaffAccountPage();
        break;
      case '/detail-akun':
        page = const AccountDetailPage(data: AccountDetailData.defaultData);
        break;
      case '/detail-akun-staf':
        page = const AccountDetailPage(data: _sampleStaffDetailData);
        break;
      case '/ubah-akun':
        page = const EditAccountPage();
        break;
      case '/kelola-role':
        page = const ManageRolePage();
        break;
      case '/hak-akses':
        page = AccessControlPage(
          enableRoleSwitcher: widget.enableRoleSwitcher,
          onSidebarNavigate: (menu) {
            if (menu == AppSidebar.menuBeranda) {
              _navigateFromSidebar('/beranda');
            } else if (menu == AppSidebar.menuManajemenAkun) {
              _navigateFromSidebar('/manajemen-akun');
            } else if (menu == AppSidebar.menuKeluar) {
              _navigateFromSidebar('/login');
            }
          },
        );
        break;
      case '/akses-ditolak':
      case '/403':
        page = AccessDeniedPage(
          onBackToDashboard: () => _navigateFromSidebar('/manajemen-akun'),
        );
        break;
      case '/login':
        page = const LoginPage();
        break;
      case '/manajemen-akun':
      case '/daftar-akun':
      default:
        page = const AccountListPage();
        break;
    }

    return PageRouteBuilder<void>(
      settings: RouteSettings(name: name, arguments: settings.arguments),
      pageBuilder: (_, __, ___) => page,
      transitionDuration: Duration.zero,
      reverseTransitionDuration: Duration.zero,
    );
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth >= 960;
        final showPersistentSidebar = isWide && !_sidebarCollapsed;
        final needsFloatingMenuButton =
            _activeRoute == '/akses-ditolak' || _activeRoute == '/login';

        void openNavigation() {
          if (isWide) {
            setState(() => _sidebarCollapsed = false);
          } else {
            _scaffoldKey.currentState?.openDrawer();
          }
        }

        return Scaffold(
          key: _scaffoldKey,
          backgroundColor: const Color(0xFFF5F6FA),
          drawer: isWide
              ? null
              : Drawer(
                  backgroundColor: AppSidebar.sidebarBg,
                  child: SafeArea(
                    child: _buildSidebar(isDrawer: true),
                  ),
                ),
          body: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (showPersistentSidebar)
                SizedBox(
                  width: AppSidebar.sidebarWidth,
                  child: _buildSidebar(isDrawer: false),
                ),
              Expanded(
                child: EmbeddedSidebarScope(
                  hideInnerSidebar: true,
                  outerSidebarVisible: showPersistentSidebar,
                  onOpenDrawer: openNavigation,
                  child: Stack(
                    children: [
                      Navigator(
                        key: _navKey,
                        initialRoute: _activeRoute,
                        onGenerateRoute: _onGenerateRoute,
                        observers: [
                          _Epic2RouteObserver(onRouteChanged: _syncActiveRoute),
                        ],
                      ),
                      if (!showPersistentSidebar && needsFloatingMenuButton)
                        SafeArea(
                          child: Padding(
                            padding: const EdgeInsets.all(12),
                            child: Material(
                              color: AppSidebar.sidebarBg,
                              elevation: 3,
                              borderRadius: BorderRadius.circular(10),
                              child: InkWell(
                                borderRadius: BorderRadius.circular(10),
                                onTap: openNavigation,
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 8,
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Icon(
                                        Icons.menu_rounded,
                                        color: Colors.white,
                                        size: 18,
                                      ),
                                      const SizedBox(width: 6),
                                      Text(
                                        'Menu Epic 2',
                                        style: GoogleFonts.poppins(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w500,
                                          color: Colors.white,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildSidebar({required bool isDrawer}) {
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
          // Header Logo + Badge Epic 2
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 18, 12, 16),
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
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'E- Absensi',
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.poppins(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: Colors.white,
                          letterSpacing: 0.2,
                        ),
                      ),
                      Text(
                        'Epic 2 · Manajemen Akun',
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.poppins(
                          fontSize: 10.5,
                          color: AppSidebar.sidebarTextMuted,
                        ),
                      ),
                    ],
                  ),
                ),
                if (!isDrawer)
                  Tooltip(
                    message: 'Sembunyikan sidebar',
                    child: IconButton(
                      visualDensity: VisualDensity.compact,
                      icon: const Icon(
                        Icons.chevron_left_rounded,
                        color: AppSidebar.sidebarTextMuted,
                        size: 20,
                      ),
                      onPressed: () =>
                          setState(() => _sidebarCollapsed = true),
                    ),
                  ),
              ],
            ),
          ),

          Expanded(
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              children: [
                _buildMenuItem(
                  icon: Icons.grid_view_outlined,
                  title: 'Beranda',
                  routeName: '/beranda',
                  isDrawer: isDrawer,
                ),
                const SizedBox(height: 6),
                _buildExpandableGroup(
                  icon: Icons.manage_accounts_outlined,
                  title: 'Manajemen Akun',
                  isExpanded: _accountGroupExpanded,
                  onToggle: () => setState(
                    () => _accountGroupExpanded = !_accountGroupExpanded,
                  ),
                  children: [
                    _buildMenuItem(
                      icon: Icons.people_outline_rounded,
                      title: 'Daftar Akun',
                      routeName: '/manajemen-akun',
                      isDrawer: isDrawer,
                    ),
                    _buildMenuItem(
                      icon: Icons.person_add_outlined,
                      title: 'Tambah Akun Staf',
                      routeName: '/tambah-akun-staf',
                      isDrawer: isDrawer,
                    ),
                    _buildMenuItem(
                      icon: Icons.school_outlined,
                      title: 'Detail Akun (Siswa)',
                      routeName: '/detail-akun',
                      isDrawer: isDrawer,
                    ),
                    _buildMenuItem(
                      icon: Icons.badge_outlined,
                      title: 'Detail Akun (Staf)',
                      routeName: '/detail-akun-staf',
                      isDrawer: isDrawer,
                    ),
                    _buildMenuItem(
                      icon: Icons.edit_outlined,
                      title: 'Ubah Data Akun',
                      routeName: '/ubah-akun',
                      isDrawer: isDrawer,
                    ),
                    _buildMenuItem(
                      icon: Icons.admin_panel_settings_outlined,
                      title: 'Kelola Role',
                      routeName: '/kelola-role',
                      isDrawer: isDrawer,
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                _buildExpandableGroup(
                  icon: Icons.shield_outlined,
                  title: 'Otorisasi',
                  isExpanded: _accessGroupExpanded,
                  onToggle: () => setState(
                    () => _accessGroupExpanded = !_accessGroupExpanded,
                  ),
                  children: [
                    _buildMenuItem(
                      icon: Icons.verified_user_outlined,
                      title: 'Hak Akses',
                      routeName: '/hak-akses',
                      isDrawer: isDrawer,
                    ),
                    _buildMenuItem(
                      icon: Icons.gpp_bad_outlined,
                      title: 'Akses Ditolak (403)',
                      routeName: '/akses-ditolak',
                      isDrawer: isDrawer,
                    ),
                  ],
                ),
              ],
            ),
          ),

          // Tombol Keluar Sistem
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 16),
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                borderRadius: BorderRadius.circular(8),
                onTap: () =>
                    _navigateFromSidebar('/login', closeDrawer: isDrawer),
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
                          'Keluar Sistem',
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
    required String routeName,
    required bool isDrawer,
  }) {
    final isActive = _activeRoute == routeName;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: () => _navigateFromSidebar(routeName, closeDrawer: isDrawer),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          margin: const EdgeInsets.symmetric(vertical: 2),
          decoration: BoxDecoration(
            color: isActive ? AppSidebar.sidebarActivePill : Colors.transparent,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Row(
            children: [
              Icon(
                icon,
                size: 18,
                color: isActive ? Colors.white : AppSidebar.sidebarTextMuted,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  title,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.poppins(
                    fontSize: 13,
                    fontWeight: isActive ? FontWeight.w600 : FontWeight.w400,
                    color:
                        isActive ? Colors.white : AppSidebar.sidebarTextMuted,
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
    required VoidCallback onToggle,
    required List<Widget> children,
  }) {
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
                  Icon(icon, size: 18, color: AppSidebar.sidebarTextMuted),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      title,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.poppins(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        color: AppSidebar.sidebarTextMuted,
                      ),
                    ),
                  ),
                  Icon(
                    isExpanded
                        ? Icons.keyboard_arrow_down_rounded
                        : Icons.keyboard_arrow_right_rounded,
                    size: 18,
                    color: AppSidebar.sidebarTextMuted,
                  ),
                ],
              ),
            ),
          ),
        ),
        if (isExpanded) Column(children: children),
      ],
    );
  }
}

class _Epic2RouteObserver extends NavigatorObserver {
  final ValueChanged<String?> onRouteChanged;

  _Epic2RouteObserver({required this.onRouteChanged});

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    super.didPush(route, previousRoute);
    onRouteChanged(route.settings.name);
  }

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    super.didReplace(newRoute: newRoute, oldRoute: oldRoute);
    onRouteChanged(newRoute?.settings.name);
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    super.didPop(route, previousRoute);
    onRouteChanged(previousRoute?.settings.name);
  }
}
