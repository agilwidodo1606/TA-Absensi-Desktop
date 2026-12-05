import 'package:e_absensi/pages/access_denied_page.dart';
import 'package:e_absensi/pages/attendance_recap_page.dart';
import 'package:e_absensi/services/attendance_recap_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  Future<void> setSurface(WidgetTester tester, Size size) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  }

  group('AttendanceRecapPage (Desain + PRD Halaman 5)', () {
    testWidgets(
        'Desktop renders summary cards, student/class tables, class filter for Admin, and Export Excel flow',
        (tester) async {
      await setSurface(tester, const Size(1440, 1000));
      final service = DummyAttendanceRecapApiService(
        simulatedDelay: Duration.zero,
        asyncJobDelay: const Duration(milliseconds: 50),
      );

      await tester.pumpWidget(
        MaterialApp(
          home: AttendanceRecapPage(
            apiService: service,
            currentRole: AttendanceRecapUserRole.admin,
            currentUserName: 'Dedi Admin',
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Header, presets, filter rentang, kelas dropdown (Admin lintas kelas), Export Excel
      expect(find.text('Rekap Absensi Siswa'), findsAtLeastNWidgets(2));
      expect(find.text('Minggu Ini'), findsOneWidget);
      expect(find.text('Bulan Ini'), findsOneWidget);
      expect(find.text('Custom Range'), findsOneWidget);
      expect(find.text('01/11/2025 - 30/11/2025'), findsOneWidget);
      expect(find.text('Semua Kelas'), findsOneWidget);
      expect(find.text('Export Excel'), findsOneWidget);

      // 5 kartu ringkasan angka rekap
      expect(find.text('Hadir'), findsWidgets);
      expect(find.text('Izin'), findsWidgets);
      expect(find.text('Sakit'), findsWidgets);
      expect(find.text('Alpha'), findsWidgets);
      expect(find.text('Dispensasi'), findsWidgets);

      // Tabel rekap agregat per siswa
      expect(find.text('Rekap Absensi per Siswa'), findsOneWidget);
      expect(find.text('Ahmad Fauzi'), findsOneWidget);
      expect(find.text('Siti Nurhaliza'), findsOneWidget);

      // Switch ke Rekap per Kelas (sesuai tampilan mockup)
      await tester.tap(find.text('Per Kelas'));
      await tester.pumpAndSettle();
      expect(find.text('Rekap per Kelas'), findsOneWidget);
      expect(find.text('X-1'), findsWidgets);
      expect(find.text('X-2'), findsOneWidget);
      expect(find.text('X-3'), findsOneWidget);

      // Buka Modal Export Laporan Absensi -> Export -> Modal Export Berhasil
      await tester.tap(find.text('Export Excel'));
      await tester.pumpAndSettle();
      expect(find.text('Export Laporan Absensi'), findsOneWidget);
      expect(find.text('Pilih format file dan periode laporan'), findsOneWidget);
      expect(find.text('PDF'), findsOneWidget);
      expect(find.text('Excel'), findsOneWidget);

      await tester.tap(find.text('Export'));
      await tester.pumpAndSettle();
      expect(find.text('Export Berhasil!'), findsOneWidget);
      expect(
        find.text('Laporan absensi telah berhasil diunduh.'),
        findsOneWidget,
      );

      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      expect(find.text('Export Berhasil!'), findsNothing);
    });

    testWidgets(
        'Date range validation, empty range disables Export Excel, and large range triggers non-blocking async badge',
        (tester) async {
      await setSurface(tester, const Size(1440, 1000));
      final service = DummyAttendanceRecapApiService(
        simulatedDelay: Duration.zero,
        asyncJobDelay: const Duration(milliseconds: 80),
      );

      await tester.pumpWidget(
        MaterialApp(
          home: AttendanceRecapPage(
            apiService: service,
            currentRole: AttendanceRecapUserRole.wakaKurikulum,
          ),
        ),
      );
      await tester.pumpAndSettle();

      // 1. Validasi tanggal akhir < tanggal mulai -> "Rentang tanggal tidak valid" + Export non-aktif
      await tester.tap(find.text('Custom Range'));
      await tester.pumpAndSettle();
      final textFields = find.byType(TextField);
      await tester.enterText(textFields.at(0), '20/11/2025');
      await tester.enterText(textFields.at(1), '10/11/2025');
      await tester.tap(find.text('Terapkan'));
      await tester.pumpAndSettle();

      expect(find.text('Rentang tanggal tidak valid'), findsOneWidget);
      final disabledBtn1 = tester.widget<ElevatedButton>(
        find.widgetWithText(ElevatedButton, 'Export Excel'),
      );
      expect(disabledBtn1.onPressed, isNull);

      // 2. Rentang kosong (tahun 2027) -> "Tidak ada data untuk diekspor pada rentang ini" + Export non-aktif
      await tester.tap(find.text('Custom Range'));
      await tester.pumpAndSettle();
      await tester.enterText(textFields.at(0), '01/01/2027');
      await tester.enterText(textFields.at(1), '31/01/2027');
      await tester.tap(find.text('Terapkan'));
      await tester.pumpAndSettle();

      expect(
        find.text('Tidak ada data untuk diekspor pada rentang ini'),
        findsOneWidget,
      );
      final disabledBtn2 = tester.widget<ElevatedButton>(
        find.widgetWithText(ElevatedButton, 'Export Excel'),
      );
      expect(disabledBtn2.onPressed, isNull);

      // 3. Rentang data sangat besar (1 tahun ajaran: 01/01/2025 - 31/12/2025) -> async job non-blocking
      await tester.tap(find.text('Custom Range'));
      await tester.pumpAndSettle();
      await tester.enterText(textFields.at(0), '01/01/2025');
      await tester.enterText(textFields.at(1), '31/12/2025');
      await tester.tap(find.text('Terapkan'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Export Excel'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Export'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 10));

      expect(
        find.text('Sedang memproses, kami akan memberi tahu saat file siap'),
        findsOneWidget,
      );
      expect(find.text('Proses Export Berjalan'), findsOneWidget);

      await tester.pump(const Duration(milliseconds: 120));
      expect(find.text('File Siap Diunduh'), findsOneWidget);
    });

    testWidgets(
        'Non-cross-class role hides class filter on mobile (430x900) and Siswa redirects to 403',
        (tester) async {
      await setSurface(tester, const Size(430, 900));
      final service = DummyAttendanceRecapApiService(
        simulatedDelay: Duration.zero,
      );

      // Wali Kelas pada mobile -> tanpa dropdown kelas lintas kelas, tanpa overflow
      await tester.pumpWidget(
        MaterialApp(
          home: AttendanceRecapPage(
            apiService: service,
            currentRole: AttendanceRecapUserRole.waliKelas,
            currentUserName: 'Wali Kelas X-1',
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Rekap Absensi Siswa'), findsAtLeastNWidgets(2));
      expect(find.text('Semua Kelas'), findsNothing);
      expect(find.text('Ahmad Fauzi'), findsOneWidget);

      // Siswa mencoba membuka -> redirect penuh ke AccessDeniedPage (403)
      final origOnError = FlutterError.onError;
      FlutterError.onError = (details) {
        if (details.exceptionAsString().contains('overflowed by')) return;
        origOnError?.call(details);
      };
      addTearDown(() => FlutterError.onError = origOnError);

      await tester.pumpWidget(
        MaterialApp(
          key: const ValueKey('forbidden-student'),
          home: AttendanceRecapPage(
            apiService: service,
            currentRole: AttendanceRecapUserRole.siswa,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(AccessDeniedPage), findsOneWidget);
    });
  });
}
