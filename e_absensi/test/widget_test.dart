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
import 'package:e_absensi/pages/complete_profile_page.dart';
import 'package:e_absensi/pages/register_page.dart';
import 'package:e_absensi/pages/student_data_page.dart';
import 'package:e_absensi/pages/student_detail_page.dart';
import 'package:e_absensi/services/dummy_student_service.dart';
import 'package:e_absensi/theme/app_colors.dart';

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  testWidgets('Register page renders without Google button',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1440, 960);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      const MaterialApp(
        home: RegisterPage(),
      ),
    );

    expect(find.text('Buat Akun Baru'), findsOneWidget);
    expect(find.text('Daftar Sekarang'), findsOneWidget);
    expect(find.text('Daftar dengan Google'), findsNothing);
    expect(find.text('Masuk dengan Google'), findsNothing);
    expect(find.text('atau'), findsNothing);
  });

  testWidgets('CompleteProfilePage matches design and enables button on 10-digit NISN',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1440, 960);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      const MaterialApp(
        home: CompleteProfilePage(
          googleName: 'Muhammad Rizky',
          googleEmail: 'violitta@gmail.com',
        ),
      ),
    );

    expect(find.text('Lengkapi Data'), findsOneWidget);
    expect(find.text('Masuk ke akun Anda untuk melanjutkan'), findsOneWidget);
    expect(find.text('Nama Lengkap'), findsOneWidget);
    expect(find.text('Surel'), findsOneWidget);
    expect(find.text('NISN'), findsOneWidget);
    expect(find.text('Muhammad Rizky'), findsOneWidget);
    expect(find.text('violitta@gmail.com'), findsOneWidget);
    expect(find.byIcon(Icons.lock_rounded), findsOneWidget);
    expect(find.text('Nama dan email diambil dari akun Google Anda.'), findsNothing);
    expect(find.text('Kembali ke halaman masuk'), findsNothing);

    final btnBefore = tester.widget<ElevatedButton>(find.byType(ElevatedButton));
    expect(btnBefore.style?.backgroundColor?.resolve({}), const Color(0xFFBDBBBE));

    await tester.enterText(
      find.widgetWithText(TextField, 'Masukkan nomor induk siswa nasional'),
      '1234567890',
    );
    await tester.pump();

    final btnAfter = tester.widget<ElevatedButton>(find.byType(ElevatedButton));
    expect(btnAfter.style?.backgroundColor?.resolve({}), AppColors.navy);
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

      // Sidebar + menu Siswa
      expect(find.text('Manajemen akun'), findsOneWidget);
      expect(find.text('Siswa'), findsWidgets);

      // Konten utama sesuai spesifikasi Daftar Siswa
      expect(find.text('Daftar Siswa'), findsOneWidget);
      expect(find.text('Ahmad Fauzan Ramadhan'), findsOneWidget);
      expect(find.text('Nadia Safira Ananda'), findsOneWidget);
      expect(find.text('Tanpa Kelas'), findsWidgets);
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

      // Buka Detail & Ubah siswa Tanpa Kelas -> cek kotak info biru muda & validasi NISN langsung
      await tester.ensureVisible(find.text('Nadia Safira Ananda'));
      await tester.tap(find.text('Nadia Safira Ananda'));
      await tester.pumpAndSettle();

      expect(find.byType(StudentDetailPage), findsOneWidget);
      expect(
        find.text(
          'Siswa tanpa kelas akan dinonaktifkan otomatis oleh sistem jika tetap tanpa kelas selama 1 bulan.',
        ),
        findsOneWidget,
      );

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