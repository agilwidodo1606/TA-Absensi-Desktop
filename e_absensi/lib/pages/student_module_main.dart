import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../services/dummy_student_service.dart';
import '../widgets/app_sidebar.dart';
import '../widgets/master_data_navigator.dart';
import 'access_denied_page.dart';
import 'student_data_page.dart';

/// Standalone Entry Point khusus Modul Data Master Siswa (Epic 3 - F3.1).
///
/// Jalankan di Windows tanpa mengubah `lib/main.dart`:
/// `flutter run -d windows -t lib/pages/student_module_main.dart`
/// atau via browser Chrome:
/// `flutter run -d chrome -t lib/pages/student_module_main.dart`
void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const StandaloneStudentModuleApp());
}

class StandaloneStudentModuleApp extends StatelessWidget {
  final DummyStudentApiService? service;

  const StandaloneStudentModuleApp({super.key, this.service});

  @override
  Widget build(BuildContext context) {
    final activeService = service ?? DummyStudentApiService.shared;

    return MaterialApp(
      title: 'E-Absensi - Modul Data Master Siswa (F3.1)',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        textTheme: GoogleFonts.poppinsTextTheme(),
        scaffoldBackgroundColor: const Color(0xFFF5F6FA),
      ),
      home: _StandaloneStudentHome(service: activeService),
      routes: {
        '/data-siswa': (_) => _StandaloneStudentHome(service: activeService),
        '/akses-ditolak': (_) => const AccessDeniedPage(),
        '/403': (_) => const AccessDeniedPage(),
      },
    );
  }
}

class _StandaloneStudentHome extends StatelessWidget {
  final DummyStudentApiService service;

  const _StandaloneStudentHome({required this.service});

  @override
  Widget build(BuildContext context) {
    return StudentDataPage(
      apiService: service,
      classOptions: service.allClasses,
      currentRole: StudentUserRole.admin,
      currentUserName: 'Budi Santoso, S.Kom',
      assignedClassIdForWaliKelas: 1,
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
          currentMenu: AppSidebar.menuDataSiswa,
          enableRoleSwitcher: true,
        );
      },
    );
  }
}