import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../widgets/app_sidebar.dart';
import '../widgets/master_data_navigator.dart';
import 'access_denied_page.dart';
import 'class_data_page.dart';

/// Standalone Entry Point khusus Modul Data Master Kelas (Epic 3 - F3.3).
///
/// Jalankan di Windows tanpa mengubah `lib/main.dart`:
/// `flutter run -d windows -t lib/pages/class_module_main.dart`
/// atau via browser Chrome:
/// `flutter run -d chrome -t lib/pages/class_module_main.dart`
void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const StandaloneClassModuleApp());
}

class StandaloneClassModuleApp extends StatelessWidget {
  final DummyClassApiService? service;

  const StandaloneClassModuleApp({super.key, this.service});

  @override
  Widget build(BuildContext context) {
    final activeService = service ?? DummyClassApiService.shared;

    return MaterialApp(
      title: 'E-Absensi - Modul Data Master Kelas (F3.3)',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        textTheme: GoogleFonts.poppinsTextTheme(),
        scaffoldBackgroundColor: const Color(0xFFF5F6FA),
      ),
      home: _StandaloneClassHome(service: activeService),
      routes: {
        '/data-kelas': (_) => _StandaloneClassHome(service: activeService),
        '/akses-ditolak': (_) => const AccessDeniedPage(),
        '/403': (_) => const AccessDeniedPage(),
      },
    );
  }
}

class _StandaloneClassHome extends StatelessWidget {
  final DummyClassApiService service;

  const _StandaloneClassHome({required this.service});

  @override
  Widget build(BuildContext context) {
    return ClassDataPage(
      apiService: service,
      academicYearOptions: service.allAcademicYears,
      currentRole: ClassUserRole.admin,
      currentUserName: 'Budi Santoso, S.Kom',
      assignedClassIdForStudent: 1,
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
          currentMenu: AppSidebar.menuDataKelas,
          enableRoleSwitcher: true,
        );
      },
    );
  }
}
