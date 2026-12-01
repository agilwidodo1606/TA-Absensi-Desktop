import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../services/dummy_student_service.dart';
import '../services/dummy_teacher_service.dart';
import '../widgets/app_sidebar.dart';
import 'academic_year_data_page.dart';
import 'access_control_page.dart';
import 'access_denied_page.dart';
import 'account_list_page.dart';
import 'class_data_page.dart';
import 'dashboard_page.dart';
import 'student_data_page.dart';
import 'subject_data_page.dart';
import 'teacher_data_page.dart';

/// Entry Point Terpadu Seluruh Modul Epic 3 (Data Master + Manajemen Akun + Hak Akses).
///
/// Jalankan 1 perintah saja untuk membuka & klik pindah-pindah semua halaman lewat sidebar
/// tanpa mengubah `lib/main.dart`:
/// `flutter run -d windows -t lib/pages/epic3_master_data_main.dart`
/// atau lewat browser Chrome:
/// `flutter run -d chrome -t lib/pages/epic3_master_data_main.dart`
void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const Epic3MasterDataApp());
}

class Epic3MasterDataApp extends StatelessWidget {
  final String initialMenu;
  final bool enableRoleSwitcher;

  const Epic3MasterDataApp({
    super.key,
    this.initialMenu = AppSidebar.menuDataSiswa,
    this.enableRoleSwitcher = true,
  });

  @override
  Widget build(BuildContext context) {
    final studentService = DummyStudentApiService.shared;
    final teacherService = DummyTeacherApiService.shared;
    final classService = DummyClassApiService.shared;
    final subjectService = DummySubjectApiService.shared;
    final academicYearService = DummyAcademicYearApiService.shared;

    Widget buildInitialPage() {
      switch (initialMenu) {
        case AppSidebar.menuBeranda:
          return const DashboardPage();
        case AppSidebar.menuManajemenAkun:
          return const AccountListPage();
        case AppSidebar.menuDataGuru:
          return TeacherDataPage(
            apiService: teacherService,
            subjectOptions: teacherService.allSubjects,
            enableRoleSwitcher: enableRoleSwitcher,
          );
        case AppSidebar.menuDataKelas:
          return ClassDataPage(
            apiService: classService,
            academicYearOptions: classService.allAcademicYears,
            enableRoleSwitcher: enableRoleSwitcher,
          );
        case AppSidebar.menuMataPelajaran:
          return SubjectDataPage(
            apiService: subjectService,
            enableRoleSwitcher: enableRoleSwitcher,
          );
        case AppSidebar.menuTahunAjaran:
          return AcademicYearDataPage(
            apiService: academicYearService,
            enableRoleSwitcher: enableRoleSwitcher,
          );
        case AppSidebar.menuHakAkses:
          return AccessControlPage(enableRoleSwitcher: enableRoleSwitcher);
        case AppSidebar.menuDataSiswa:
        default:
          return StudentDataPage(
            apiService: studentService,
            classOptions: studentService.allClasses,
            enableRoleSwitcher: enableRoleSwitcher,
          );
      }
    }

    return MaterialApp(
      title: 'E-Absensi - Epic 3 Master Data (Terpadu)',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        textTheme: GoogleFonts.poppinsTextTheme(),
        scaffoldBackgroundColor: const Color(0xFFF5F6FA),
      ),
      home: buildInitialPage(),
      routes: {
        '/beranda': (_) => const DashboardPage(),
        '/dashboard': (_) => const DashboardPage(),
        '/manajemen-akun': (_) => const AccountListPage(),
        '/data-siswa': (_) => StudentDataPage(
              apiService: studentService,
              classOptions: studentService.allClasses,
              enableRoleSwitcher: enableRoleSwitcher,
            ),
        '/data-guru': (_) => TeacherDataPage(
              apiService: teacherService,
              subjectOptions: teacherService.allSubjects,
              enableRoleSwitcher: enableRoleSwitcher,
            ),
        '/data-kelas': (_) => ClassDataPage(
              apiService: classService,
              academicYearOptions: classService.allAcademicYears,
              enableRoleSwitcher: enableRoleSwitcher,
            ),
        '/mata-pelajaran': (_) => SubjectDataPage(
              apiService: subjectService,
              enableRoleSwitcher: enableRoleSwitcher,
            ),
        '/tahun-ajaran': (_) => AcademicYearDataPage(
              apiService: academicYearService,
              enableRoleSwitcher: enableRoleSwitcher,
            ),
        '/hak-akses': (_) =>
            AccessControlPage(enableRoleSwitcher: enableRoleSwitcher),
        '/akses-ditolak': (_) => const AccessDeniedPage(),
        '/403': (_) => const AccessDeniedPage(),
      },
    );
  }
}
