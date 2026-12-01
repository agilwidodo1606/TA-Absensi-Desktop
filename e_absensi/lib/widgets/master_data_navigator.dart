import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../pages/academic_year_data_page.dart';
import '../pages/access_control_page.dart';
import '../pages/account_list_page.dart';
import '../pages/class_data_page.dart';
import '../pages/dashboard_page.dart';
import '../pages/import_schedule_page.dart';
import '../pages/schedule_data_page.dart';
import '../pages/student_data_page.dart';
import '../pages/subject_data_page.dart';
import '../pages/teacher_data_page.dart';
import '../services/dummy_student_service.dart';
import '../services/dummy_teacher_service.dart';
import 'app_sidebar.dart';

/// Penghubung navigasi sidebar terpusat untuk seluruh modul Data Master (Epic 3)
/// + Manajemen Akun + Hak Akses.
///
/// Bekerja otomatis baik di aplikasi utama (`lib/app.dart`) maupun di runner
/// terpadu (`lib/pages/epic3_master_data_main.dart`) tanpa animasi berkedip.
class MasterDataNavigator {
  const MasterDataNavigator._();

  static Widget? buildPageForMenu(
    String menu, {
    bool enableRoleSwitcher = false,
  }) {
    switch (menu) {
      case AppSidebar.menuBeranda:
        return const DashboardPage();
      case AppSidebar.menuJadwal:
        return const ScheduleListPage();
      case AppSidebar.menuImportJadwal:
        return const ImportSchedulePage();
      case AppSidebar.menuManajemenAkun:
        return const AccountListPage();
      case AppSidebar.menuDataSiswa:
        final studentService = DummyStudentApiService.shared;
        return StudentDataPage(
          apiService: studentService,
          classOptions: studentService.allClasses,
          enableRoleSwitcher: enableRoleSwitcher,
        );
      case AppSidebar.menuDataGuru:
        final teacherService = DummyTeacherApiService.shared;
        return TeacherDataPage(
          apiService: teacherService,
          subjectOptions: teacherService.allSubjects,
          enableRoleSwitcher: enableRoleSwitcher,
        );
      case AppSidebar.menuDataKelas:
        final classService = DummyClassApiService.shared;
        return ClassDataPage(
          apiService: classService,
          academicYearOptions: classService.allAcademicYears,
          enableRoleSwitcher: enableRoleSwitcher,
        );
      case AppSidebar.menuMataPelajaran:
        return SubjectDataPage(
          apiService: DummySubjectApiService.shared,
          enableRoleSwitcher: enableRoleSwitcher,
        );
      case AppSidebar.menuTahunAjaran:
        return AcademicYearDataPage(
          apiService: DummyAcademicYearApiService.shared,
          enableRoleSwitcher: enableRoleSwitcher,
        );
      case AppSidebar.menuHakAkses:
        return AccessControlPage(
          enableRoleSwitcher: enableRoleSwitcher,
        );
      default:
        return null;
    }
  }

  /// Pindah antar halaman utama Data Master & Hak Akses dari sidebar
  /// dengan membersihkan stack sub-halaman agar tombol kembali tidak menumpuk.
  static bool navigate(
    BuildContext context,
    String menu, {
    required String currentMenu,
    bool enableRoleSwitcher = false,
  }) {
    if (menu == currentMenu) return false;

    final targetPage = buildPageForMenu(
      menu,
      enableRoleSwitcher: enableRoleSwitcher,
    );

    if (targetPage != null) {
      final route = PageRouteBuilder<void>(
        pageBuilder: (_, __, ___) => targetPage,
        transitionDuration: Duration.zero,
        reverseTransitionDuration: Duration.zero,
      );
      Navigator.of(context).pushAndRemoveUntil(route, (_) => false);
      return true;
    }

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Halaman "$menu" belum tersedia pada tahap ini.',
          style: GoogleFonts.poppins(fontSize: 12.5),
        ),
        behavior: SnackBarBehavior.floating,
      ),
    );
    return false;
  }
}
