import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../services/dummy_teacher_service.dart';
import '../widgets/app_sidebar.dart';
import '../widgets/master_data_navigator.dart';
import 'access_denied_page.dart';
import 'teacher_data_page.dart';

/// Standalone Entry Point khusus Modul Data Master Guru (Epic 3 - F3.2).
///
/// Jalankan di Windows tanpa mengubah `lib/main.dart`:
/// `flutter run -d windows -t lib/pages/teacher_module_main.dart`
/// atau via browser Chrome:
/// `flutter run -d chrome -t lib/pages/teacher_module_main.dart`
void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const StandaloneTeacherModuleApp());
}

class StandaloneTeacherModuleApp extends StatelessWidget {
  final DummyTeacherApiService? service;

  const StandaloneTeacherModuleApp({super.key, this.service});

  @override
  Widget build(BuildContext context) {
    final activeService = service ?? DummyTeacherApiService.shared;

    return MaterialApp(
      title: 'E-Absensi - Modul Data Master Guru (F3.2)',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        textTheme: GoogleFonts.poppinsTextTheme(),
        scaffoldBackgroundColor: const Color(0xFFF5F6FA),
      ),
      home: _StandaloneTeacherHome(service: activeService),
      routes: {
        '/data-guru': (_) => _StandaloneTeacherHome(service: activeService),
        '/akses-ditolak': (_) => const AccessDeniedPage(),
        '/403': (_) => const AccessDeniedPage(),
      },
    );
  }
}

class _StandaloneTeacherHome extends StatelessWidget {
  final DummyTeacherApiService service;

  const _StandaloneTeacherHome({required this.service});

  @override
  Widget build(BuildContext context) {
    return TeacherDataPage(
      apiService: service,
      subjectOptions: service.allSubjects,
      currentRole: TeacherUserRole.admin,
      currentUserName: 'Budi Santoso, S.Kom',
      // Role switcher diaktifkan KHUSUS pada standalone entry point untuk pengujian 403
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
          currentMenu: AppSidebar.menuDataGuru,
          enableRoleSwitcher: true,
        );
      },
    );
  }
}
