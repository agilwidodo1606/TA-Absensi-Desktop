import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../pages/academic_year_data_page.dart';
import '../pages/access_control_page.dart';
import '../pages/account_list_page.dart';
import '../pages/attendance_recap_page.dart';
import '../pages/class_attendance_page.dart';
import '../pages/class_data_page.dart';
import '../pages/dashboard_page.dart';
import '../pages/import_schedule_page.dart';
import '../pages/leave_review_page.dart';
import '../pages/login_page.dart';
import '../pages/my_attendance_history_page.dart';
import '../pages/my_leave_status_page.dart';
import '../pages/my_teaching_attendance_page.dart';
import '../pages/schedule_data_page.dart';
import '../pages/student_data_page.dart';
import '../pages/subject_data_page.dart';
import '../pages/teacher_attendance_page.dart';
import '../pages/teacher_data_page.dart';
import '../pages/uploaded_letters_page.dart';
import '../services/attendance_recap_service.dart';
import '../services/auth_service.dart';
import '../services/class_attendance_service.dart';
import '../services/dummy_student_service.dart';
import '../services/dummy_teacher_service.dart';
import '../services/http_epic5_services.dart';
import '../services/http_epic6_services.dart';
import '../services/http_master_data_services.dart';
import '../services/leave_review_service.dart';
import '../services/my_leave_status_service.dart';
import '../services/my_teaching_attendance_service.dart';
import '../services/session.dart';
import '../services/student_attendance_service.dart';
import '../services/teacher_attendance_service.dart';
import '../services/uploaded_letter_service.dart';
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
    final bool useBackend = AuthService.isLoggedIn;

    switch (menu) {
      case AppSidebar.menuBeranda:
        return const DashboardPage();
      case AppSidebar.menuJadwal:
        return const ScheduleListPage();
      case AppSidebar.menuAbsensiKelas:
        return ClassAttendancePage(
          apiService: useBackend
              ? HttpClassAttendanceApiService.shared
              : DummyClassAttendanceApiService.shared,
          currentRole: SessionRoleHelper.classAttendanceRole,
          currentTeacherId: useBackend
              ? (Session.currentUser?['id']?.toString() ?? '')
              : 'teacher_1',
          currentUserName: SessionRoleHelper.currentUserName,
        );
      case AppSidebar.menuRekapAbsensi:
        final role = SessionRoleHelper.studentRole;
        if (role == StudentUserRole.siswa || role == StudentUserRole.siswaInti) {
          return MyAttendanceHistoryPage(
            apiService: useBackend
                ? HttpStudentAttendanceApiService.shared
                : DummyStudentAttendanceApiService.shared,
            currentRole: SessionRoleHelper.myAttendanceRole,
            currentUserName: SessionRoleHelper.currentUserName,
          );
        }
        return AttendanceRecapPage(
          apiService: useBackend
              ? HttpAttendanceRecapApiService.shared
              : DummyAttendanceRecapApiService.shared,
          currentRole: SessionRoleHelper.attendanceRecapRole,
          currentUserName: SessionRoleHelper.currentUserName,
        );
      case AppSidebar.menuSuratDiunggah:
        return UploadedLettersPage(
          apiService: useBackend
              ? HttpUploadedLetterApiService.shared
              : DummyUploadedLetterApiService.shared,
          currentRole: SessionRoleHelper.uploadedLetterViewerRole,
          currentUserName: SessionRoleHelper.currentUserName,
        );
      case AppSidebar.menuTinjauIzinSakit:
        return LeaveReviewPage(
          apiService: useBackend
              ? HttpLeaveReviewApiService.shared
              : DummyLeaveReviewApiService.shared,
          currentRole: SessionRoleHelper.leaveReviewRole,
          currentUserName: SessionRoleHelper.currentUserName,
        );
      case AppSidebar.menuStatusPengajuan:
        return MyLeaveStatusPage(
          apiService: useBackend
              ? HttpMyLeaveStatusApiService.shared
              : DummyMyLeaveStatusApiService.shared,
          currentRole: SessionRoleHelper.myAttendanceRole,
          currentUserName: SessionRoleHelper.currentUserName,
        );
      case AppSidebar.menuKehadiranGuru:
        final myTeachingRole = SessionRoleHelper.myTeachingAttendanceRole;
        if (myTeachingRole == MyTeachingAttendanceUserRole.guruMapel) {
          return MyTeachingAttendancePage(
            apiService: useBackend
                ? HttpMyTeachingAttendanceApiService.shared
                : DummyMyTeachingAttendanceApiService.shared,
            currentRole: myTeachingRole,
            currentUserName: SessionRoleHelper.currentUserName,
          );
        }
        return TeacherAttendancePage(
          apiService: useBackend
              ? HttpTeacherAttendanceApiService.shared
              : DummyTeacherAttendanceApiService.shared,
          currentRole: SessionRoleHelper.teacherAttendanceRole,
          currentUserName: SessionRoleHelper.currentUserName,
        );
      case AppSidebar.menuImportJadwal:
        return const ImportSchedulePage();
      case AppSidebar.menuManajemenAkun:
        return const AccountListPage();
      case AppSidebar.menuDataSiswa:
      case 'Data Siswa':
        final dummyStudent = DummyStudentApiService.shared;
        return StudentDataPage(
          apiService:
              useBackend ? HttpStudentApiService.shared : dummyStudent,
          classOptions: useBackend ? const [] : dummyStudent.allClasses,
          currentRole: SessionRoleHelper.studentRole,
          currentUserName: SessionRoleHelper.currentUserName,
          enableRoleSwitcher: enableRoleSwitcher,
        );
      case AppSidebar.menuDataGuru:
      case 'Data Guru':
        final dummyTeacher = DummyTeacherApiService.shared;
        return TeacherDataPage(
          apiService:
              useBackend ? HttpTeacherApiService.shared : dummyTeacher,
          subjectOptions: useBackend ? const [] : dummyTeacher.allSubjects,
          currentRole: SessionRoleHelper.teacherRole,
          currentUserName: SessionRoleHelper.currentUserName,
          enableRoleSwitcher: enableRoleSwitcher,
        );
      case AppSidebar.menuDataKelas:
      case 'Data Kelas':
        final dummyClass = DummyClassApiService.shared;
        return ClassDataPage(
          apiService: useBackend ? HttpClassApiService.shared : dummyClass,
          academicYearOptions:
              useBackend ? const [] : dummyClass.allAcademicYears,
          currentRole: SessionRoleHelper.classRole,
          currentUserName: SessionRoleHelper.currentUserName,
          enableRoleSwitcher: enableRoleSwitcher,
        );
      case AppSidebar.menuMataPelajaran:
        return SubjectDataPage(
          apiService: useBackend
              ? HttpSubjectApiService.shared
              : DummySubjectApiService.shared,
          currentRole: SessionRoleHelper.subjectRole,
          currentUserName: SessionRoleHelper.currentUserName,
          enableRoleSwitcher: enableRoleSwitcher,
        );
      case AppSidebar.menuTahunAjaran:
        return AcademicYearDataPage(
          apiService: useBackend
              ? HttpAcademicYearApiService.shared
              : DummyAcademicYearApiService.shared,
          currentRole: SessionRoleHelper.academicYearRole,
          currentUserName: SessionRoleHelper.currentUserName,
          enableRoleSwitcher: enableRoleSwitcher,
        );
      case AppSidebar.menuHakAkses:
        return AccessControlPage(
          userName: SessionRoleHelper.currentUserName,
          enableRoleSwitcher: enableRoleSwitcher,
        );
      case AppSidebar.menuKeluar:
      case 'Keluar Sistem':
        AuthService.clearSession();
        return const LoginPage();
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
