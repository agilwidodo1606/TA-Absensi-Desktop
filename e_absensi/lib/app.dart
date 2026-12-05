import 'package:flutter/material.dart';

import 'core/theme/app_theme.dart';
import 'pages/account_detail_page.dart';
import 'pages/account_list_page.dart';
import 'pages/access_denied_page.dart';
import 'pages/add_staff_account_page.dart';
import 'pages/edit_account_page.dart';
import 'pages/manage_role_page.dart';
import 'pages/complete_profile_page.dart';
import 'pages/forgot_password_page.dart';
import 'pages/login_page.dart';
import 'pages/otp_page.dart';
import 'pages/password_success_page.dart';
import 'pages/register_page.dart';
import 'pages/reset_password_page.dart';
import 'pages/access_control_page.dart';
import 'pages/attendance_recap_page.dart';
import 'pages/dashboard_page.dart';
import 'pages/my_attendance_history_page.dart';
import 'services/attendance_recap_service.dart';
import 'services/http_master_data_services.dart';
import 'services/student_attendance_service.dart';
import 'widgets/app_sidebar.dart';
import 'widgets/master_data_navigator.dart';

class App extends StatelessWidget {
  const App({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'E-Absensi',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      home: const RegisterPage(),
      routes: {
        '/beranda': (_) => const DashboardPage(),
        '/dashboard': (_) => const DashboardPage(),
        '/rekap-absensi': (_) =>
            MasterDataNavigator.buildPageForMenu(AppSidebar.menuRekapAbsensi)!,
        '/absensi-kelas': (_) =>
            MasterDataNavigator.buildPageForMenu(AppSidebar.menuAbsensiKelas)!,
        '/surat-diunggah': (_) =>
            MasterDataNavigator.buildPageForMenu(AppSidebar.menuSuratDiunggah)!,
        '/tinjau-pengajuan': (_) =>
            MasterDataNavigator.buildPageForMenu(AppSidebar.menuTinjauIzinSakit)!,
        '/status-pengajuan': (_) =>
            MasterDataNavigator.buildPageForMenu(AppSidebar.menuStatusPengajuan)!,
        '/rekap-export-absensi': (_) => AttendanceRecapPage(
              apiService: DummyAttendanceRecapApiService.shared,
              currentRole: SessionRoleHelper.attendanceRecapRole,
              currentUserName: SessionRoleHelper.currentUserName,
            ),
        '/riwayat-absensi': (_) => MyAttendanceHistoryPage(
              apiService: DummyStudentAttendanceApiService.shared,
              currentRole: SessionRoleHelper.myAttendanceRole,
              currentUserName: SessionRoleHelper.currentUserName,
            ),
        '/login': (_) => const LoginPage(),
        '/registrasi': (_) => const RegisterPage(),
        '/lupa-sandi': (_) => const ForgotPasswordPage(),
        '/otp': (_) => const OtpPage(),
        '/reset-sandi': (_) => const ResetPasswordPage(),
        '/password-success': (_) => const PasswordSuccessPage(),
        '/detail-akun': (_) => const AccountDetailPage(),
        '/manajemen-akun': (_) => const AccountListPage(),
        '/daftar-akun': (_) => const AccountListPage(),
        '/data-siswa': (_) =>
            MasterDataNavigator.buildPageForMenu(AppSidebar.menuDataSiswa)!,
        '/data-guru': (_) =>
            MasterDataNavigator.buildPageForMenu(AppSidebar.menuDataGuru)!,
        '/data-kelas': (_) =>
            MasterDataNavigator.buildPageForMenu(AppSidebar.menuDataKelas)!,
        '/mata-pelajaran': (_) =>
            MasterDataNavigator.buildPageForMenu(AppSidebar.menuMataPelajaran)!,
        '/tahun-ajaran': (_) =>
            MasterDataNavigator.buildPageForMenu(AppSidebar.menuTahunAjaran)!,
        '/hak-akses': (_) => AccessControlPage(
              userName: SessionRoleHelper.currentUserName,
            ),
        '/tambah-akun-staf': (_) => const AddStaffAccountPage(),
        '/ubah-akun': (_) => const EditAccountPage(),
        '/kelola-role': (_) => const ManageRolePage(),
        '/akses-ditolak': (_) => const AccessDeniedPage(),
        '/403': (_) => const AccessDeniedPage(),
      },
      onGenerateRoute: (settings) {
        if (settings.name == '/lengkapi-profil') {
          final args = settings.arguments as Map<String, String>? ?? {};
          return MaterialPageRoute(
            builder: (_) => CompleteProfilePage(
              googleName: args['name'] ?? 'Muhammad Rizky',
              googleEmail: args['email'] ?? 'muhammad.rizky@gmail.com',
            ),
          );
        }
        return null;
      },
    );
  }
}
