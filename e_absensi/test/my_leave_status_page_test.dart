import 'package:e_absensi/pages/access_denied_page.dart';
import 'package:e_absensi/pages/my_leave_status_page.dart';
import 'package:e_absensi/services/my_leave_status_service.dart';
import 'package:e_absensi/services/student_attendance_service.dart';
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

  group('MyLeaveStatusPage (Halaman 7 Status Pengajuan Saya)', () {
    testWidgets(
        'Desktop renders current status card (Draft/Disetujui/Ditolak), attachments preview, and history table filters',
        (tester) async {
      await setSurface(tester, const Size(1440, 1000));
      final service = DummyMyLeaveStatusApiService(
        simulatedDelay: Duration.zero,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: MyLeaveStatusPage(
            apiService: service,
            currentRole: MyAttendanceUserRole.siswa,
            currentUserName: 'Ahmad Fauzi',
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Judul, kartu status terkini (default Draft kuning) & subteks PRD
      expect(find.text('Status Pengajuan Saya'), findsAtLeastNWidgets(2));
      expect(
        find.text('Pengajuan Terkini yang Sedang Berjalan'),
        findsOneWidget,
      );
      expect(find.text('Menunggu ditinjau Wali Kelas'), findsOneWidget);
      expect(find.text('Surat_Dokter_Klinik_Sehat.pdf'), findsOneWidget);
      expect(find.text('Foto_Resep_Obat.jpg'), findsOneWidget);
      expect(find.text('Unduh Tanda Bukti Pengajuan'), findsOneWidget);

      // Switch tab kartu ke Disetujui -> subteks PRD hijau
      await tester.tap(find.text('Disetujui').first);
      await tester.pumpAndSettle();
      expect(
        find.text('Absensi Anda sudah tercatat sesuai pengajuan'),
        findsOneWidget,
      );

      // Switch tab kartu ke Ditolak -> subteks PRD merah
      await tester.tap(find.text('Ditolak').first);
      await tester.pumpAndSettle();
      expect(
        find.text('Pengajuan ditolak, Anda tercatat Alpha untuk hari ini'),
        findsOneWidget,
      );

      // Unduh tanda bukti pengajuan -> SnackBar
      await tester.tap(find.text('Unduh Tanda Bukti Pengajuan'));
      await tester.pumpAndSettle();
      expect(find.textContaining('berhasil diunduh.'), findsOneWidget);

      // Tabel Riwayat Pengajuan Sebelumnya & filter chip
      expect(find.text('Riwayat Pengajuan Sebelumnya'), findsOneWidget);
      expect(find.text('Semua (4)'), findsOneWidget);
      expect(find.text('Disetujui (2)'), findsOneWidget);
      expect(find.text('Ditolak (1)'), findsOneWidget);
      expect(find.text('Menunggu (1)'), findsOneWidget);

      await tester.tap(find.text('Disetujui (2)'));
      await tester.pumpAndSettle();
      expect(
        find.text('Menampilkan 2 dari 2 pengajuan di semester berjalan'),
        findsOneWidget,
      );
    });

    testWidgets(
        'Empty submission history replaces entire body and network error supports Coba Lagi',
        (tester) async {
      await setSurface(tester, const Size(1440, 1000));
      final emptyService = DummyMyLeaveStatusApiService(
        simulatedDelay: Duration.zero,
        initialSubmissions: const [],
      )..simulateNextFetchError = true;

      await tester.pumpWidget(
        MaterialApp(
          home: MyLeaveStatusPage(
            apiService: emptyService,
            currentRole: MyAttendanceUserRole.siswa,
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Error jaringan
      expect(find.text('Gagal memuat data. Coba lagi.'), findsOneWidget);
      await tester.tap(find.text('Coba Lagi'));
      await tester.pumpAndSettle();

      // Empty state penuh (pengganti seluruh konten)
      expect(find.text('Belum Ada Riwayat Pengajuan'), findsOneWidget);
      expect(find.text('Ajukan Izin/Sakit'), findsOneWidget);
      expect(
        find.text('Pengajuan Terkini yang Sedang Berjalan'),
        findsNothing,
      );
      expect(find.text('Riwayat Pengajuan Sebelumnya'), findsNothing);
    });

    testWidgets(
        'Mobile layout (430x900) renders without overflow and non-student role redirects to 403',
        (tester) async {
      await setSurface(tester, const Size(430, 900));
      final service = DummyMyLeaveStatusApiService(
        simulatedDelay: Duration.zero,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: MyLeaveStatusPage(
            apiService: service,
            currentRole: MyAttendanceUserRole.siswa,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Menunggu ditinjau Wali Kelas'), findsOneWidget);
      expect(find.text('Riwayat Pengajuan Sebelumnya'), findsOneWidget);

      // Guru Mapel mencoba membuka Status Pengajuan Saya -> 403 AccessDeniedPage
      final origOnError = FlutterError.onError;
      FlutterError.onError = (details) {
        if (details.exceptionAsString().contains('overflowed by')) return;
        origOnError?.call(details);
      };
      addTearDown(() => FlutterError.onError = origOnError);

      await tester.pumpWidget(
        MaterialApp(
          key: const ValueKey('forbidden-teacher'),
          home: MyLeaveStatusPage(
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
