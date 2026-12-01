import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../widgets/app_sidebar.dart';
import '../widgets/master_data_navigator.dart';
import 'access_denied_page.dart';
import 'subject_data_page.dart';

/// Standalone Entry Point khusus Modul Data Master Mata Pelajaran (Epic 3 - F3.4).
///
/// Jalankan di Windows tanpa mengubah `lib/main.dart`:
/// `flutter run -d windows -t lib/pages/subject_module_main.dart`
/// atau via browser Chrome:
/// `flutter run -d chrome -t lib/pages/subject_module_main.dart`
void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const StandaloneSubjectModuleApp());
}

class StandaloneSubjectModuleApp extends StatelessWidget {
  final DummySubjectApiService? service;

  const StandaloneSubjectModuleApp({super.key, this.service});

  @override
  Widget build(BuildContext context) {
    final activeService = service ?? DummySubjectApiService.shared;

    return MaterialApp(
      title: 'E-Absensi - Modul Data Master Mata Pelajaran (F3.4)',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        textTheme: GoogleFonts.poppinsTextTheme(),
        scaffoldBackgroundColor: const Color(0xFFF5F6FA),
      ),
      home: _StandaloneSubjectHome(service: activeService),
      routes: {
        '/mata-pelajaran': (_) =>
            _StandaloneSubjectHome(service: activeService),
        '/akses-ditolak': (_) => const AccessDeniedPage(),
        '/403': (_) => const AccessDeniedPage(),
      },
    );
  }
}

class _StandaloneSubjectHome extends StatelessWidget {
  final DummySubjectApiService service;

  const _StandaloneSubjectHome({required this.service});

  @override
  Widget build(BuildContext context) {
    return SubjectDataPage(
      apiService: service,
      currentRole: SubjectUserRole.admin,
      currentUserName: 'Budi Santoso, S.Kom',
      assignedSubjectIdsForTeacher: const [1, 2],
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
          currentMenu: AppSidebar.menuMataPelajaran,
          enableRoleSwitcher: true,
        );
      },
    );
  }
}
