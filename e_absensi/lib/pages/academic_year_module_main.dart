import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../widgets/app_sidebar.dart';
import '../widgets/master_data_navigator.dart';
import 'academic_year_data_page.dart';
import 'access_denied_page.dart';

/// Standalone Entry Point khusus Modul Data Master Tahun Ajaran (Epic 3 - F3.5).
///
/// Jalankan di Windows tanpa mengubah `lib/main.dart`:
/// `flutter run -d windows -t lib/pages/academic_year_module_main.dart`
/// atau via browser Chrome:
/// `flutter run -d chrome -t lib/pages/academic_year_module_main.dart`
void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const StandaloneAcademicYearModuleApp());
}

class StandaloneAcademicYearModuleApp extends StatelessWidget {
  final DummyAcademicYearApiService? service;

  const StandaloneAcademicYearModuleApp({super.key, this.service});

  @override
  Widget build(BuildContext context) {
    final activeService = service ?? DummyAcademicYearApiService.shared;

    return MaterialApp(
      title: 'E-Absensi - Modul Data Master Tahun Ajaran (F3.5)',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        textTheme: GoogleFonts.poppinsTextTheme(),
        scaffoldBackgroundColor: const Color(0xFFF5F6FA),
      ),
      home: _StandaloneAcademicYearHome(service: activeService),
      routes: {
        '/tahun-ajaran': (_) =>
            _StandaloneAcademicYearHome(service: activeService),
        '/akses-ditolak': (_) => const AccessDeniedPage(),
        '/403': (_) => const AccessDeniedPage(),
      },
    );
  }
}

class _StandaloneAcademicYearHome extends StatelessWidget {
  final DummyAcademicYearApiService service;

  const _StandaloneAcademicYearHome({required this.service});

  @override
  Widget build(BuildContext context) {
    return AcademicYearDataPage(
      apiService: service,
      currentRole: AcademicYearUserRole.admin,
      currentUserName: 'Budi Santoso, S.Kom',
      enableRoleSwitcher: true,
      onSidebarNavigate: (menu) {
        if (menu == AppSidebar.menuHakAkses) {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => AccessDeniedPage(
                onBackToDashboard: () => Navigator.of(context).pop(),
              ),
            ),
          );
          return;
        }
        MasterDataNavigator.navigate(
          context,
          menu,
          currentMenu: AppSidebar.menuTahunAjaran,
          enableRoleSwitcher: true,
        );
      },
    );
  }
}
