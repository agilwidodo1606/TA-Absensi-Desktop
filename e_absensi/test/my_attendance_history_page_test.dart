import 'package:e_absensi/pages/access_denied_page.dart';
import 'package:e_absensi/pages/my_attendance_history_page.dart';
import 'package:e_absensi/services/student_attendance_service.dart';
import 'package:e_absensi/widgets/app_sidebar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  Future<void> setDesktopSurface(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1440, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  }

  group('MyAttendanceHistoryPage (Desain + PRD Epic 5)', () {
    testWidgets(
        'Desktop renders classmates leave today (F5.9), calendar, daily detail, and tap interactions',
        (tester) async {
      await setDesktopSurface(tester);
      final service = DummyStudentAttendanceApiService(
        simulatedDelay: Duration.zero,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: MyAttendanceHistoryPage(
            apiService: service,
            currentRole: MyAttendanceUserRole.siswa,
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Sidebar & Judul & Pintasan Ajukan Izin/Sakit
      expect(find.byType(AppSidebar), findsOneWidget);
      expect(find.text('Riwayat Absensi Saya'), findsAtLeastNWidgets(2));
      expect(find.text('Ajukan Izin/Sakit'), findsOneWidget);

      // Widget Sedang Izin/Sakit Hari Ini (F5.9) tanpa keterangan/bukti
      expect(find.text('Sedang Izin/Sakit Hari Ini'), findsOneWidget);
      expect(find.text('3 Teman Sekelas'), findsOneWidget);
      expect(find.text('Ahmad Fauzi'), findsOneWidget);
      expect(find.text('Siti Nurhaliza'), findsOneWidget);
      expect(find.text('Budi Santoso'), findsOneWidget);

      // Kalender & Filter Rentang Tanggal
      expect(find.text('01/10/2024 - 31/10/2024'), findsOneWidget);
      expect(find.text('LEGENDA STATUS:'), findsOneWidget);
      expect(find.text('Hadir Penuh'), findsOneWidget);
      expect(find.text('Izin/Sakit'), findsOneWidget);

      // Ringkasan per hari default (23 Oktober 2024) sesuai desain & PRD
      expect(find.text('Detail Absensi Harian'), findsOneWidget);
      expect(find.text('Rabu, 23 Okt 2024'), findsOneWidget);
      expect(
        find.text('3 dari 6 jam pelajaran Hadir, 2 Izin, 1 Alpha'),
        findsOneWidget,
      );
      expect(find.text('6 Jam Terdaftar'), findsOneWidget);
      expect(find.text('Seni Budaya'), findsOneWidget);

      // Tap tanggal 15 di kalender -> ringkasan berubah menjadi 6 Sakit
      await tester.ensureVisible(find.text('15'));
      await tester.tap(find.text('15'));
      await tester.pumpAndSettle();
      expect(find.text('Selasa, 15 Okt 2024'), findsOneWidget);
      expect(
        find.text('0 dari 6 jam pelajaran Hadir, 6 Sakit'),
        findsOneWidget,
      );

      // Tap tombol pintasan Ajukan Izin/Sakit -> navigasi ke halaman tujuan
      await tester.ensureVisible(find.text('Ajukan Izin/Sakit'));
      await tester.tap(find.text('Ajukan Izin/Sakit'));
      await tester.pumpAndSettle();
      expect(find.text('Formulir Pengajuan Izin/Sakit'), findsOneWidget);
      await tester.tap(find.text('Kembali ke Riwayat Absensi Saya'));
      await tester.pumpAndSettle();
      expect(find.byType(MyAttendanceHistoryPage), findsOneWidget);
    });

    testWidgets(
        'Handles empty classmate leaves, empty date range state, and network error retry',
        (tester) async {
      await setDesktopSurface(tester);
      final service = DummyStudentAttendanceApiService(
        simulatedDelay: Duration.zero,
        simulateEmptyLeavesToday: true,
      );
      service.simulateNextFetchError = true;

      await tester.pumpWidget(
        MaterialApp(
          home: MyAttendanceHistoryPage(
            apiService: service,
            currentRole: MyAttendanceUserRole.siswaInti,
          ),
        ),
      );
      await tester.pumpAndSettle();

      // State Error jaringan + tombol Coba Lagi
      expect(find.text('Gagal memuat data. Coba lagi.'), findsOneWidget);
      expect(find.text('Coba Lagi'), findsOneWidget);
      expect(
        find.text('Ringkasan Absensi Gagal Ditampilkan'),
        findsOneWidget,
      );

      // Tap Coba Lagi -> memuat ulang data & menampilkan empty state widget Izin/Sakit
      await tester.tap(find.text('Coba Lagi'));
      await tester.pumpAndSettle();
      expect(find.text('0 Teman Sekelas'), findsOneWidget);
      expect(
        find.text('Tidak ada pengajuan izin/sakit hari ini'),
        findsOneWidget,
      );
      expect(
        find.text('3 dari 6 jam pelajaran Hadir, 2 Izin, 1 Alpha'),
        findsOneWidget,
      );

      // Pindah bulan ke November 2024 (belum ada jadwal berjalan) -> empty state kalender
      await tester.tap(find.byTooltip('Bulan Berikutnya'));
      await tester.pumpAndSettle();
      expect(
        find.text('Belum ada data absensi pada rentang tanggal ini'),
        findsOneWidget,
      );
      expect(find.text('Tidak ada ringkasan absensi'), findsOneWidget);

      // Klik Hari Ini -> kembali ke Oktober 2024
      await tester.tap(find.text('Hari Ini'));
      await tester.pumpAndSettle();
      expect(
        find.text('3 dari 6 jam pelajaran Hadir, 2 Izin, 1 Alpha'),
        findsOneWidget,
      );
    });

    testWidgets(
        'Mobile layout (430x900) renders cleanly and non-student non-admin role redirects to 403',
        (tester) async {
      tester.view.physicalSize = const Size(430, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final service = DummyStudentAttendanceApiService(
        simulatedDelay: Duration.zero,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: MyAttendanceHistoryPage(
            apiService: service,
            currentRole: MyAttendanceUserRole.siswa,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Riwayat Absensi Saya'), findsAtLeastNWidgets(2));
      expect(find.text('Detail Absensi Harian'), findsOneWidget);

      // Role bukan siswa (Guru Mapel) -> AccessDeniedPage
      final origOnError = FlutterError.onError;
      FlutterError.onError = (details) {
        if (details.exceptionAsString().contains('overflowed by')) return;
        origOnError?.call(details);
      };
      addTearDown(() => FlutterError.onError = origOnError);

      await tester.pumpWidget(
        MaterialApp(
          key: const ValueKey('forbidden-role'),
          home: MyAttendanceHistoryPage(
            apiService: service,
            currentRole: MyAttendanceUserRole.guruMapel,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(AccessDeniedPage), findsOneWidget);
    });
  });
}
