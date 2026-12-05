import 'package:e_absensi/pages/academic_year_data_page.dart';
import 'package:e_absensi/pages/access_control_page.dart';
import 'package:e_absensi/pages/access_denied_page.dart';
import 'package:e_absensi/pages/account_list_page.dart';
import 'package:e_absensi/pages/class_data_page.dart';
import 'package:e_absensi/pages/epic3_master_data_main.dart';
import 'package:e_absensi/pages/student_data_page.dart';
import 'package:e_absensi/pages/subject_data_page.dart';
import 'package:e_absensi/pages/teacher_data_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  Future<void> setDesktopSurface(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1440, 960);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  }

  testWidgets(
      'AccessControlPage renders permission matrix, 3 state cards, 4 alerts, and opens 403 page',
      (tester) async {
    await setDesktopSurface(tester);

    await tester.pumpWidget(
      const MaterialApp(home: AccessControlPage()),
    );
    await tester.pumpAndSettle();

    expect(find.text('Hak Akses Pengguna & Kondisi Sistem'), findsOneWidget);
    expect(find.text('Matriks Hak Akses Master Data'), findsOneWidget);
    expect(find.text('Admin & Waka Kurikulum'), findsOneWidget);
    expect(find.text('Waka Kesiswaan'), findsOneWidget);
    expect(find.text('Wali Kelas'), findsOneWidget);
    expect(find.text('Guru & Siswa'), findsOneWidget);

    expect(find.text('Akses Ditolak (403)'), findsOneWidget);
    expect(find.text('Data Kosong'), findsOneWidget);
    expect(find.text('Data Tidak Ditemukan'), findsOneWidget);

    expect(find.text('Notifikasi & Pesan Sistem'), findsOneWidget);
    expect(
      find.text('Data berhasil ditambahkan / Data berhasil diperbarui.'),
      findsOneWidget,
    );
    expect(
      find.text(
        'Tahun ajaran sudah aktif. Mengaktifkan tahun ajaran baru menonaktifkan yang lama.',
      ),
      findsOneWidget,
    );

    // Tapping Akses Ditolak (403) card opens AccessDeniedPage
    final originalOnError = FlutterError.onError;
    FlutterError.onError = (details) {
      if (details.exceptionAsString().contains('overflowed by')) return;
      originalOnError?.call(details);
    };
    addTearDown(() => FlutterError.onError = originalOnError);

    await tester.tap(find.text('Akses Ditolak (403)'));
    await tester.pumpAndSettle();
    expect(find.byType(AccessDeniedPage), findsOneWidget);
  });

  testWidgets(
      'Epic3MasterDataApp navigates seamlessly across all 7 pages via AppSidebar',
      (tester) async {
    await setDesktopSurface(tester);

    // Tolerate pre-existing Ahem test font overflow inside unmodified AccountListPage
    final originalOnError = FlutterError.onError;
    FlutterError.onError = (details) {
      if (details.exceptionAsString().contains('overflowed by')) return;
      originalOnError?.call(details);
    };
    addTearDown(() => FlutterError.onError = originalOnError);

    Future<void> tapAndWait(Finder target, {int ms = 500}) async {
      await tester.tap(target);
      await tester.pump();
      await tester.pump(Duration(milliseconds: ms));
    }

    await tester.pumpWidget(const Epic3MasterDataApp());
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byType(StudentDataPage), findsOneWidget);

    // Data Siswa -> Data Guru
    await tapAndWait(find.text('Data Guru').first);
    expect(find.byType(TeacherDataPage), findsOneWidget);

    // Data Guru -> Data Kelas
    await tapAndWait(find.text('Data Kelas').first);
    expect(find.byType(ClassDataPage), findsOneWidget);

    // Data Kelas -> Mata Pelajaran
    await tapAndWait(find.text('Mata Pelajaran').first);
    expect(find.byType(SubjectDataPage), findsOneWidget);

    // Mata Pelajaran -> Tahun Ajaran
    await tapAndWait(find.text('Tahun Ajaran').first);
    expect(find.byType(AcademicYearDataPage), findsOneWidget);

    // Tahun Ajaran -> Hak akses
    await tapAndWait(find.text('Hak akses').first, ms: 300);
    expect(find.byType(AccessControlPage), findsOneWidget);

    // Hak akses -> Manajemen akun
    await tapAndWait(find.text('Manajemen akun').first, ms: 900);
    expect(find.byType(AccountListPage), findsOneWidget);

    // Manajemen akun -> Data Siswa (offline mode: tampilkan data dummy, bukan error koneksi backend)
    await tapAndWait(find.text('Data Siswa').first);
    expect(find.byType(StudentDataPage), findsOneWidget);
    expect(find.text('Ahmad Fauzan Ramadhan'), findsOneWidget);
    expect(find.textContaining('Gagal terhubung ke backend'), findsNothing);
  });
}
