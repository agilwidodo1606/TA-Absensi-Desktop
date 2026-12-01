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
import 'pages/academic_year_data_page.dart';
import 'pages/access_control_page.dart';
import 'pages/class_data_page.dart';
import 'pages/dashboard_page.dart';
import 'pages/student_data_page.dart';
import 'pages/subject_data_page.dart';
import 'pages/teacher_data_page.dart';
import 'services/dummy_student_service.dart';
import 'services/dummy_teacher_service.dart';

class App extends StatelessWidget {
  const App({super.key});

  @override
  Widget build(BuildContext context) {
    final studentService = DummyStudentApiService.shared;
    final teacherService = DummyTeacherApiService.shared;
    final classService = DummyClassApiService.shared;
    final subjectService = DummySubjectApiService.shared;
    final academicYearService = DummyAcademicYearApiService.shared;

    return MaterialApp(
      title: 'E-Absensi',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      home: const RegisterPage(),
      routes: {
        '/beranda': (_) => const DashboardPage(),
        '/dashboard': (_) => const DashboardPage(),
        '/login': (_) => const LoginPage(),
        '/registrasi': (_) => const RegisterPage(),
        '/lupa-sandi': (_) => const ForgotPasswordPage(),
        '/otp': (_) => const OtpPage(),
        '/reset-sandi': (_) => const ResetPasswordPage(),
        '/password-success': (_) => const PasswordSuccessPage(),
        '/detail-akun': (_) => const AccountDetailPage(),
        '/manajemen-akun': (_) => const AccountListPage(),
        '/daftar-akun': (_) => const AccountListPage(),
        '/data-siswa': (_) => StudentDataPage(
              apiService: studentService,
              classOptions: studentService.allClasses,
            ),
        '/data-guru': (_) => TeacherDataPage(
              apiService: teacherService,
              subjectOptions: teacherService.allSubjects,
            ),
        '/data-kelas': (_) => ClassDataPage(
              apiService: classService,
              academicYearOptions: classService.allAcademicYears,
            ),
        '/mata-pelajaran': (_) => SubjectDataPage(
              apiService: subjectService,
            ),
        '/tahun-ajaran': (_) => AcademicYearDataPage(
              apiService: academicYearService,
            ),
        '/hak-akses': (_) => const AccessControlPage(),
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
