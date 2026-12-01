import 'package:e_absensi/pages/access_control_page.dart';
import 'package:e_absensi/pages/access_denied_page.dart';
import 'package:e_absensi/pages/account_detail_page.dart';
import 'package:e_absensi/pages/account_list_page.dart';
import 'package:e_absensi/pages/add_staff_account_page.dart';
import 'package:e_absensi/pages/complete_profile_page.dart';
import 'package:e_absensi/pages/dashboard_page.dart';
import 'package:e_absensi/pages/edit_account_page.dart';
import 'package:e_absensi/pages/epic1_auth_account_main.dart';
import 'package:e_absensi/pages/epic2_account_management_main.dart';
import 'package:e_absensi/pages/forgot_password_page.dart';
import 'package:e_absensi/pages/login_page.dart';
import 'package:e_absensi/pages/manage_role_page.dart';
import 'package:e_absensi/pages/otp_page.dart';
import 'package:e_absensi/pages/password_success_page.dart';
import 'package:e_absensi/pages/register_page.dart';
import 'package:e_absensi/pages/reset_password_page.dart';
import 'package:e_absensi/services/session.dart';
import 'package:e_absensi/widgets/app_sidebar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    Session.surelPemulihan = null;
    Session.kodeOtp = null;
    Session.otpTerverifikasi = false;
    Session.sandiDiperbarui = false;
  });

  Future<void> setDesktopSurface(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1440, 960);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  }

  testWidgets(
      'Epic1AuthAccountApp navigates seamlessly across all auth & recovery pages via sidebar',
      (tester) async {
    await setDesktopSurface(tester);

    final originalOnError = FlutterError.onError;
    FlutterError.onError = (details) {
      if (details.exceptionAsString().contains('overflowed by')) return;
      originalOnError?.call(details);
    };
    addTearDown(() => FlutterError.onError = originalOnError);

    Future<void> tapSidebar(String label) async {
      await tester.tap(find.text(label).first);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));
    }

    await tester.pumpWidget(const Epic1AuthAccountApp());
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byType(LoginPage), findsOneWidget);

    await tapSidebar('Registrasi Siswa');
    expect(find.byType(RegisterPage), findsOneWidget);

    await tapSidebar('Lengkapi Profil');
    expect(find.byType(CompleteProfilePage), findsOneWidget);

    await tapSidebar('Lupa Kata Sandi');
    expect(find.byType(ForgotPasswordPage), findsOneWidget);

    await tapSidebar('Verifikasi OTP');
    expect(find.byType(OtpPage), findsOneWidget);

    await tapSidebar('Reset Kata Sandi');
    expect(find.byType(ResetPasswordPage), findsOneWidget);

    await tapSidebar('Sandi Berhasil');
    expect(find.byType(PasswordSuccessPage), findsOneWidget);

    await tapSidebar('Beranda');
    expect(find.byType(DashboardPage), findsOneWidget);
    // Pastikan tidak ada AppSidebar ganda di dalam DashboardPage
    expect(find.byType(AppSidebar), findsNothing);

    await tapSidebar('Masuk (Login)');
    expect(find.byType(LoginPage), findsOneWidget);
  });

  testWidgets(
      'Epic2AccountManagementApp navigates seamlessly across all account management pages via sidebar',
      (tester) async {
    await setDesktopSurface(tester);

    final originalOnError = FlutterError.onError;
    FlutterError.onError = (details) {
      if (details.exceptionAsString().contains('overflowed by')) return;
      originalOnError?.call(details);
    };
    addTearDown(() => FlutterError.onError = originalOnError);

    Future<void> tapSidebar(String label, {int ms = 300}) async {
      await tester.tap(find.text(label).first);
      await tester.pump();
      await tester.pump(Duration(milliseconds: ms));
    }

    await tester.pumpWidget(const Epic2AccountManagementApp());
    await tester.pump(const Duration(milliseconds: 900));
    expect(find.byType(AccountListPage), findsOneWidget);
    // Pastikan sidebar bawaan halaman disembunyikan agar tidak ganda
    expect(find.byType(AppSidebar), findsNothing);

    await tapSidebar('Tambah Akun Staf');
    expect(find.byType(AddStaffAccountPage), findsOneWidget);

    await tapSidebar('Detail Akun (Siswa)');
    expect(find.byType(AccountDetailPage), findsOneWidget);
    expect(find.text('Amanda Thea'), findsAtLeastNWidgets(1));

    await tapSidebar('Detail Akun (Staf)');
    expect(find.byType(AccountDetailPage), findsOneWidget);
    expect(find.text('Ahmad Fauzi'), findsAtLeastNWidgets(1));

    await tapSidebar('Ubah Data Akun');
    expect(find.byType(EditAccountPage), findsOneWidget);

    await tapSidebar('Kelola Role');
    expect(find.byType(ManageRolePage), findsOneWidget);

    await tapSidebar('Hak Akses');
    expect(find.byType(AccessControlPage), findsOneWidget);
    expect(find.byType(AppSidebar), findsNothing);

    await tapSidebar('Akses Ditolak (403)');
    expect(find.byType(AccessDeniedPage), findsOneWidget);

    await tapSidebar('Beranda');
    expect(find.byType(DashboardPage), findsOneWidget);
    expect(find.byType(AppSidebar), findsNothing);

    await tapSidebar('Daftar Akun', ms: 900);
    expect(find.byType(AccountListPage), findsOneWidget);
  });
}
