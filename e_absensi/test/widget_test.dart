// This is a basic Flutter widget test.
//
// To perform an interaction with a widget in your test, use the WidgetTester
// utility in the flutter_test package. For example, you can send tap and scroll
// gestures. You can also use WidgetTester to find child widgets in the widget
// tree, read text, and verify that the values of widget properties are correct.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:e_absensi/pages/access_denied_page.dart';
import 'package:e_absensi/pages/register_page.dart';
import 'package:e_absensi/pages/student_data_page.dart';
import 'package:e_absensi/pages/student_detail_page.dart';
import 'package:e_absensi/pages/student_form_page.dart';
import 'package:e_absensi/services/dummy_student_service.dart';

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  testWidgets('Register page renders correctly', (WidgetTester tester) async {
    // Build our app and trigger a frame.
    await tester.pumpWidget(
      const MaterialApp(
        home: RegisterPage(),
      ),
    );

    // Verify the register form title is displayed.
    expect(find.text('Buat Akun Baru'), findsOneWidget);

    // Verify the register button is displayed.
    expect(find.text('Daftar Sekarang'), findsOneWidget);
  });

  group('Modul Data Master Siswa (Epic 3 - F3.1)', () {
    testWidgets('Route /data-siswa renders StudentDataPage from App',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1440, 1100);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final service = DummyStudentApiService(simulatedDelay: Duration.zero);

      await tester.pumpWidget(
        MaterialApp(
          initialRoute: '/data-siswa',
          routes: {
            '/data-siswa': (_) => StudentDataPage(
                  apiService: service,
                  classOptions: service.allClasses,
                ),
            '/403': (_) => const AccessDeniedPage(),
          },
        ),
      );
      await tester.pumpAndSettle();

      // Sidebar Gema + menu baru Data Siswa tepat di bawah Manajemen akun
      expect(find.text('Manajemen akun'), findsOneWidget);
      expect(find.text('Data Siswa'), findsWidgets);

      // Konten utama sesuai Figma
      expect(find.text('Data Master Siswa'), findsOneWidget);
      expect(find.text('Ahmad Fauzan Ramadhan'), findsOneWidget);
      expect(find.text('Nadia Safira Ananda'), findsOneWidget);
      expect(find.text('Tanpa Kelas'), findsOneWidget);
    });

    testWidgets('Detail Siswa (KS-44) dan Edit Data Siswa berjalan dengan baik',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1440, 1200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final service = DummyStudentApiService(simulatedDelay: Duration.zero);

      await tester.pumpWidget(
        MaterialApp(
          home: StudentDataPage(
            apiService: service,
            classOptions: service.allClasses,
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Buka Detail siswa Tanpa Kelas -> cek banner info KS-44
      await tester.ensureVisible(find.text('Nadia Safira Ananda'));
      await tester.tap(find.text('Nadia Safira Ananda'));
      await tester.pumpAndSettle();

      expect(find.byType(StudentDetailPage), findsOneWidget);
      expect(find.text('Catatan Siswa Tanpa Kelas (KS-44)'), findsOneWidget);

      // Buka halaman Edit Data Siswa & uji validasi NISN
      await tester.tap(find.text('Edit Data Siswa'));
      await tester.pumpAndSettle();
      expect(find.byType(StudentFormPage), findsOneWidget);

      final nisnField = find.byType(TextField).at(1);
      await tester.enterText(nisnField, '12345');
      await tester.pump();
      expect(find.text('NISN harus 10 digit angka'), findsOneWidget);
    });

    testWidgets(
        'Role Read-Only menyembunyikan tombol Edit dan Wali Kelas menyembunyikan filter Kelas',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1440, 1100);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final service = DummyStudentApiService(simulatedDelay: Duration.zero);

      await tester.pumpWidget(
        MaterialApp(
          home: StudentDataPage(
            apiService: service,
            classOptions: service.allClasses,
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Waka Kesiswaan (Read-Only)
      await tester.tap(find.text('Waka Kesiswaan (Read-Only)'));
      await tester.pumpAndSettle();
      expect(find.text('Edit Data Siswa'), findsNothing);

      // Wali Kelas (X IPA 1)
      await tester.tap(find.text('Wali Kelas (X IPA 1)'));
      await tester.pumpAndSettle();
      expect(find.text('Semua Kelas'), findsNothing);
      expect(find.text('Ahmad Fauzan Ramadhan'), findsOneWidget);
      expect(find.text('Bagas Pratama Wijaya'), findsNothing);
    });
  });
}