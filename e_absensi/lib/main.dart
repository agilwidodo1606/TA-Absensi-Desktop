import "package:flutter/material.dart";
import "package:google_fonts/google_fonts.dart";

import "pages/academic_year_data_page.dart";
import "pages/access_control_page.dart";
import "pages/account_detail_page.dart";
import "pages/account_list_page.dart";
import "pages/access_denied_page.dart";
import "pages/add_staff_account_page.dart";
import "pages/attendance_recap_page.dart";
import "pages/edit_account_page.dart";
import "pages/manage_role_page.dart";
import "pages/complete_profile_page.dart";
import "pages/dashboard_page.dart";
import "pages/forgot_password_page.dart";
import "pages/import_schedule_page.dart";
import "pages/login_page.dart";
import "pages/my_attendance_history_page.dart";
import "pages/otp_page.dart";
import "pages/password_success_page.dart";
import "pages/register_page.dart";
import "pages/reset_password_page.dart";
import "pages/schedule_data_page.dart";
import "services/attendance_recap_service.dart";
import "services/auth_service.dart";
import "services/http_master_data_services.dart";
import "services/student_attendance_service.dart";
import "theme/app_colors.dart";
import "widgets/app_sidebar.dart";
import "widgets/master_data_navigator.dart";

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await AuthService.restoreSession();
  runApp(const EAbsensiApp());
}

class EAbsensiApp extends StatelessWidget {
  const EAbsensiApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: "E-Absensi",
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(seedColor: AppColors.navy),
        textTheme: GoogleFonts.poppinsTextTheme(),
        scaffoldBackgroundColor: const Color(0xFFF5F6FA),
      ),
      initialRoute: AuthService.isLoggedIn ? "/beranda" : "/login",
      routes: {
        "/beranda": (_) => const DashboardPage(),
        "/dashboard": (_) => const DashboardPage(),
        "/jadwal": (_) => const ScheduleListPage(),
        "/rekap-absensi": (_) =>
            MasterDataNavigator.buildPageForMenu(AppSidebar.menuRekapAbsensi)!,
        "/absensi-kelas": (_) =>
            MasterDataNavigator.buildPageForMenu(AppSidebar.menuAbsensiKelas)!,
        "/surat-diunggah": (_) =>
            MasterDataNavigator.buildPageForMenu(AppSidebar.menuSuratDiunggah)!,
        "/tinjau-pengajuan": (_) =>
            MasterDataNavigator.buildPageForMenu(AppSidebar.menuTinjauIzinSakit)!,
        "/status-pengajuan": (_) =>
            MasterDataNavigator.buildPageForMenu(AppSidebar.menuStatusPengajuan)!,
        "/rekap-export-absensi": (_) => AttendanceRecapPage(
              apiService: DummyAttendanceRecapApiService.shared,
              currentRole: SessionRoleHelper.attendanceRecapRole,
              currentUserName: SessionRoleHelper.currentUserName,
            ),
        "/riwayat-absensi": (_) => MyAttendanceHistoryPage(
              apiService: DummyStudentAttendanceApiService.shared,
              currentRole: SessionRoleHelper.myAttendanceRole,
              currentUserName: SessionRoleHelper.currentUserName,
            ),
        "/import-jadwal": (_) => const ImportSchedulePage(),
        "/data-siswa": (_) =>
            MasterDataNavigator.buildPageForMenu(AppSidebar.menuDataSiswa)!,
        "/data-guru": (_) =>
            MasterDataNavigator.buildPageForMenu(AppSidebar.menuDataGuru)!,
        "/data-kelas": (_) =>
            MasterDataNavigator.buildPageForMenu(AppSidebar.menuDataKelas)!,
        "/mata-pelajaran": (_) =>
            MasterDataNavigator.buildPageForMenu(AppSidebar.menuMataPelajaran)!,
        "/tahun-ajaran": (_) =>
            MasterDataNavigator.buildPageForMenu(AppSidebar.menuTahunAjaran)!,
        "/hak-akses": (_) => AccessControlPage(
              userName: SessionRoleHelper.currentUserName,
            ),
        "/login": (_) => const LoginPage(),
        "/registrasi": (_) => const RegisterPage(),
        "/lupa-sandi": (_) => const ForgotPasswordPage(),
        "/verifikasi-otp": (_) => const OtpPage(),
        "/reset-sandi": (_) => const ResetPasswordPage(),
        "/sandi-berhasil": (_) => const PasswordSuccessPage(),
        "/manajemen-akun": (_) => const AccountListPage(),
        "/daftar-akun": (_) => const AccountListPage(),
        "/detail-akun": (_) => const AccountDetailPage(),
        "/tambah-akun-staf": (_) => const AddStaffAccountPage(),
        "/ubah-akun": (_) => const EditAccountPage(),
        "/kelola-role": (_) => const ManageRolePage(),
        "/akses-ditolak": (_) => const AccessDeniedPage(),
        "/403": (_) => const AccessDeniedPage(),
        "/lengkapi-profil": (_) => const CompleteProfilePage(
              googleName: "Muhammad Rizky",
              googleEmail: "muhammad.rizky@gmail.com",
            ),
      },
      onGenerateRoute: (settings) {
        if (settings.name == "/lengkapi-profil") {
          final args = settings.arguments as Map<String, String>? ?? {};
          return MaterialPageRoute(
            builder: (_) => CompleteProfilePage(
              googleName: args["name"] ?? "Muhammad Rizky",
              googleEmail: args["email"] ?? "muhammad.rizky@gmail.com",
            ),
          );
        }
        return null;
      },
    );
  }
}
