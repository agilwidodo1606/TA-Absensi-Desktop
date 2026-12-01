import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'access_denied_page.dart';
import 'schedule_data_page.dart';

/// Standalone Entry Point khusus Modul Jadwal Pelajaran E-Absensi.
///
/// Jalankan via browser Chrome:
/// `flutter run -d chrome -t lib/pages/schedule_module_main.dart`
/// atau di Windows desktop:
/// `flutter run -d windows -t lib/pages/schedule_module_main.dart`
void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const StandaloneScheduleModuleApp());
}

final GlobalKey<ScaffoldMessengerState> _scheduleMessengerKey =
    GlobalKey<ScaffoldMessengerState>();

class StandaloneScheduleModuleApp extends StatelessWidget {
  const StandaloneScheduleModuleApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      scaffoldMessengerKey: _scheduleMessengerKey,
      title: 'E-Absensi - Modul Daftar Jadwal',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        textTheme: GoogleFonts.poppinsTextTheme(),
        scaffoldBackgroundColor: const Color(0xFFF5F6FA),
      ),
      home: ScheduleListPage(
        onSidebarNavigate: (menu) {
          _scheduleMessengerKey.currentState?.showSnackBar(
            SnackBar(
              content: Text(
                'Mode Standalone Jadwal: menu "$menu" tersedia di aplikasi utama.',
                style: GoogleFonts.poppins(fontSize: 12.5),
              ),
              behavior: SnackBarBehavior.floating,
            ),
          );
        },
      ),
      routes: {
        '/jadwal': (_) => const ScheduleListPage(),
        '/akses-ditolak': (_) => const AccessDeniedPage(),
        '/403': (_) => const AccessDeniedPage(),
      },
    );
  }
}
