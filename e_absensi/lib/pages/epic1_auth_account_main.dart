import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../services/session.dart';
import '../widgets/app_sidebar.dart';
import 'complete_profile_page.dart';
import 'dashboard_page.dart';
import 'forgot_password_page.dart';
import 'login_page.dart';
import 'otp_page.dart';
import 'password_success_page.dart';
import 'register_page.dart';
import 'reset_password_page.dart';

/// Entry Point Terpadu Seluruh Modul Epic 1 (Authentication & Account).
///
/// Jalankan 1 perintah saja untuk membuka & klik pindah-pindah semua halaman
/// autentikasi & pemulihan akun lewat sidebar tanpa mengubah `lib/main.dart`:
/// `flutter run -d windows -t lib/pages/epic1_auth_account_main.dart`
/// atau lewat browser Chrome:
/// `flutter run -d chrome -t lib/pages/epic1_auth_account_main.dart`
void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const Epic1AuthAccountApp());
}

class Epic1AuthAccountApp extends StatelessWidget {
  final String initialRoute;

  const Epic1AuthAccountApp({
    super.key,
    this.initialRoute = '/login',
  });

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'E-Absensi - Epic 1 Auth & Account (Terpadu)',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        textTheme: GoogleFonts.poppinsTextTheme(),
        scaffoldBackgroundColor: const Color(0xFFF5F6FA),
      ),
      home: _Epic1AuthShell(initialRoute: initialRoute),
    );
  }
}

class _Epic1AuthShell extends StatefulWidget {
  final String initialRoute;

  const _Epic1AuthShell({required this.initialRoute});

  @override
  State<_Epic1AuthShell> createState() => _Epic1AuthShellState();
}

class _Epic1AuthShellState extends State<_Epic1AuthShell> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  final GlobalKey<NavigatorState> _navKey = GlobalKey<NavigatorState>();

  late String _activeRoute;
  bool _sidebarCollapsed = false;
  bool _authGroupExpanded = true;
  bool _recoveryGroupExpanded = true;

  @override
  void initState() {
    super.initState();
    _activeRoute = _normalizeRoute(widget.initialRoute);
    _prepareSessionForRoute(_activeRoute);
  }

  String _normalizeRoute(String? routeName) {
    switch (routeName) {
      case '/otp':
        return '/verifikasi-otp';
      case '/password-success':
        return '/sandi-berhasil';
      case '/dashboard':
        return '/beranda';
      case '/login':
      case '/registrasi':
      case '/lengkapi-profil':
      case '/lupa-sandi':
      case '/verifikasi-otp':
      case '/reset-sandi':
      case '/sandi-berhasil':
      case '/beranda':
        return routeName!;
      default:
        return _activeRoute;
    }
  }

  void _prepareSessionForRoute(String route) {
    if (route == '/verifikasi-otp') {
      Session.surelPemulihan ??= 'siswa@gmail.com';
    } else if (route == '/reset-sandi') {
      Session.surelPemulihan ??= 'siswa@gmail.com';
      Session.otpTerverifikasi = true;
    } else if (route == '/sandi-berhasil') {
      Session.sandiDiperbarui = true;
    }
  }

  void _navigateFromSidebar(String routeName, {bool closeDrawer = false}) {
    if (closeDrawer) {
      _scaffoldKey.currentState?.closeDrawer();
    }

    final normalized = _normalizeRoute(routeName);
    _prepareSessionForRoute(normalized);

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
    final name = settings.name ?? '/login';

    Widget page;
    switch (name) {
      case '/registrasi':
        page = const RegisterPage();
        break;
      case '/lengkapi-profil':
        final args = settings.arguments as Map<String, String>? ?? {};
        page = CompleteProfilePage(
          googleName: args['name'] ?? 'Muhammad Rizky',
          googleEmail: args['email'] ?? 'muhammad.rizky@gmail.com',
        );
        break;
      case '/lupa-sandi':
        page = const ForgotPasswordPage();
        break;
      case '/verifikasi-otp':
      case '/otp':
        Session.surelPemulihan ??= 'siswa@gmail.com';
        page = const OtpPage();
        break;
      case '/reset-sandi':
        page = const ResetPasswordPage();
        break;
      case '/sandi-berhasil':
      case '/password-success':
        page = const PasswordSuccessPage();
        break;
      case '/beranda':
      case '/dashboard':
        page = DashboardPage(
          onSidebarNavigate: (menu) {
            if (menu == AppSidebar.menuKeluar) {
              _navigateFromSidebar('/login');
            }
          },
        );
        break;
      case '/login':
      default:
        page = const LoginPage();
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
        final hasOwnTopBar = _activeRoute == '/beranda';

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
                          _Epic1RouteObserver(onRouteChanged: _syncActiveRoute),
                        ],
                      ),
                      if (!showPersistentSidebar && !hasOwnTopBar)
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
                                        'Menu Epic 1',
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
          // Header Logo + Badge Epic 1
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
                        'Epic 1 · Auth & Account',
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
                _buildExpandableGroup(
                  icon: Icons.verified_user_outlined,
                  title: 'Autentikasi',
                  isExpanded: _authGroupExpanded,
                  onToggle: () =>
                      setState(() => _authGroupExpanded = !_authGroupExpanded),
                  children: [
                    _buildMenuItem(
                      icon: Icons.login_rounded,
                      title: 'Masuk (Login)',
                      routeName: '/login',
                      isDrawer: isDrawer,
                    ),
                    _buildMenuItem(
                      icon: Icons.person_add_alt_1_outlined,
                      title: 'Registrasi Siswa',
                      routeName: '/registrasi',
                      isDrawer: isDrawer,
                    ),
                    _buildMenuItem(
                      icon: Icons.badge_outlined,
                      title: 'Lengkapi Profil',
                      routeName: '/lengkapi-profil',
                      isDrawer: isDrawer,
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                _buildExpandableGroup(
                  icon: Icons.lock_reset_rounded,
                  title: 'Pemulihan Sandi',
                  isExpanded: _recoveryGroupExpanded,
                  onToggle: () => setState(
                    () => _recoveryGroupExpanded = !_recoveryGroupExpanded,
                  ),
                  children: [
                    _buildMenuItem(
                      icon: Icons.mail_lock_outlined,
                      title: 'Lupa Kata Sandi',
                      routeName: '/lupa-sandi',
                      isDrawer: isDrawer,
                    ),
                    _buildMenuItem(
                      icon: Icons.pin_outlined,
                      title: 'Verifikasi OTP',
                      routeName: '/verifikasi-otp',
                      isDrawer: isDrawer,
                    ),
                    _buildMenuItem(
                      icon: Icons.password_rounded,
                      title: 'Reset Kata Sandi',
                      routeName: '/reset-sandi',
                      isDrawer: isDrawer,
                    ),
                    _buildMenuItem(
                      icon: Icons.check_circle_outline_rounded,
                      title: 'Sandi Berhasil',
                      routeName: '/sandi-berhasil',
                      isDrawer: isDrawer,
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                _buildMenuItem(
                  icon: Icons.grid_view_outlined,
                  title: 'Beranda',
                  routeName: '/beranda',
                  isDrawer: isDrawer,
                ),
              ],
            ),
          ),

          // Footer info akun uji coba
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 6, 12, 16),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.06),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.08),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Demo Uji Coba',
                    style: GoogleFonts.poppins(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'siswa@gmail.com / Siswa@123\nKode OTP: 111111',
                    style: GoogleFonts.poppins(
                      fontSize: 10.5,
                      color: AppSidebar.sidebarTextMuted,
                      height: 1.4,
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

class _Epic1RouteObserver extends NavigatorObserver {
  final ValueChanged<String?> onRouteChanged;

  _Epic1RouteObserver({required this.onRouteChanged});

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
