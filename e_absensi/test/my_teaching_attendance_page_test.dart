import 'package:e_absensi/pages/my_teaching_attendance_page.dart';
import 'package:e_absensi/services/my_teaching_attendance_service.dart';
import 'package:e_absensi/widgets/app_sidebar.dart';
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

  group('MyTeachingAttendancePage (PRD Section 4 Riwayat Kehadiran Saya)', () {
    testWidgets(
        'Desktop renders read-only table, updated AppSidebar, teaching roles, Konfirmasi Mandiri detail view, and Unduh Rekap F6.5',
        (tester) async {
      await setSurface(tester, const Size(1440, 1000));
      final service = DummyMyTeachingAttendanceApiService(
        simulatedDelay: Duration.zero,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: MyTeachingAttendancePage(
            apiService: service,
            currentRole: MyTeachingAttendanceUserRole.guruMapel,
            currentUserName: 'Rina Kartika, S.Pd.',
          ),
        ),
      );
      await tester.pumpAndSettle();

      // AppSidebar terbaru
      expect(find.byType(AppSidebar), findsOneWidget);
      expect(find.text('Kehadiran guru'), findsOneWidget);
      expect(find.text('Hak akses'), findsNothing);

      // Judul, filter tanpa dropdown guru/kelas lintas sekolah, tombol Unduh Rekap
      expect(find.text('Riwayat Kehadiran Saya'), findsOneWidget);
      expect(find.text('Unduh Rekap'), findsOneWidget);
      expect(find.text('Menampilkan 6 dari 6 sesi'), findsOneWidget);
      expect(find.text('Semua Guru'), findsNothing);
      expect(find.text('Semua Kelas'), findsNothing);

      // Kolom murni lihat-saja (tanpa Aksi & tanpa tombol edit/pengajuan)
      expect(find.text('PERAN MENGAJAR'), findsOneWidget);
      expect(find.text('AKSI'), findsNothing);
      expect(find.text('Koreksi Status'), findsNothing);
      expect(find.text('Catat Manual'), findsNothing);
      expect(find.text('Pengajuan Kehadiran Baru'), findsNothing);

      // Isi baris termasuk Peran Mengajar, Konfirmasi Mandiri, & Keterangan read-only
      expect(find.text('Guru Terjadwal'), findsNWidgets(3));
      expect(
        find.text('Menggantikan Bapak Hendra Wijaya, S.Pd.'),
        findsNWidgets(2),
      );
      expect(
        find.text('Digantikan oleh Ibu Sari Rahmawati, S.Pd.'),
        findsOneWidget,
      );
      expect(find.text('Konfirmasi Mandiri'), findsNWidgets(3));
      expect(find.byIcon(Icons.warning_amber_rounded), findsNWidgets(3));
      expect(find.text('Tercatat oleh sistem presensi kelas'), findsOneWidget);

      // Buka Detail Konfirmasi Mandiri Kehadiran (Hanya-Baca) lewat baris 1
      await tester.tap(find.byKey(const Key('my_history_row_1')));
      await tester.pumpAndSettle();
      expect(find.text('Detail Konfirmasi Mandiri Kehadiran'), findsOneWidget);
      expect(find.text('Informasi Sesi Mengajar'), findsOneWidget);
      expect(find.text('Hanya-Baca'), findsOneWidget);
      expect(find.text('Riwayat Pencatatan Sistem'), findsOneWidget);

      await tester.tap(find.byKey(const Key('back_to_my_history_btn')));
      await tester.pumpAndSettle();
      expect(find.text('Riwayat Kehadiran Saya'), findsOneWidget);

      // Filter Status = Guru Pengganti
      await tester.tap(find.byKey(const Key('my_status_filter_dropdown')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Guru Pengganti').last);
      await tester.pumpAndSettle();
      expect(find.text('Menampilkan 2 dari 6 sesi'), findsOneWidget);

      // Unduh Rekap (F6.5)
      await tester.tap(find.byKey(const Key('download_my_recap_button')));
      await tester.pumpAndSettle();
      expect(find.text('Unduh Rekap Kehadiran Saya'), findsOneWidget);
      await tester.tap(find.byKey(const Key('confirm_export_recap_button')));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Rekap tersimpan:'),
        findsOneWidget,
      );
    });

    testWidgets(
        'Mobile (375px) renders read-only cards with parity and zero overflow',
        (tester) async {
      await setSurface(tester, const Size(375, 812));
      final service = DummyMyTeachingAttendanceApiService(
        simulatedDelay: Duration.zero,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: MyTeachingAttendancePage(
            apiService: service,
            currentRole: MyTeachingAttendanceUserRole.guruMapel,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Riwayat Kehadiran Saya'), findsOneWidget);
      expect(find.text('Unduh Rekap'), findsOneWidget);
      expect(find.byKey(const Key('my_mobile_card_1')), findsOneWidget);
      expect(find.text('Konfirmasi Mandiri'), findsNWidgets(3));
      expect(find.text('Koreksi Status'), findsNothing);
    });

    testWidgets(
        'Role guard blocks non-Guru roles (Admin, Waka, Wali Kelas, Siswa) with Tidak Punya Akses',
        (tester) async {
      await setSurface(tester, const Size(1280, 720));
      final service = DummyMyTeachingAttendanceApiService(
        simulatedDelay: Duration.zero,
      );

      for (final forbiddenRole in const [
        MyTeachingAttendanceUserRole.admin,
        MyTeachingAttendanceUserRole.wakaKurikulum,
        MyTeachingAttendanceUserRole.wakaKesiswaan,
        MyTeachingAttendanceUserRole.waliKelas,
        MyTeachingAttendanceUserRole.siswaInti,
        MyTeachingAttendanceUserRole.siswa,
      ]) {
        await tester.pumpWidget(
          MaterialApp(
            key: ValueKey('my_denied_${forbiddenRole.name}'),
            home: MyTeachingAttendancePage(
              apiService: service,
              currentRole: forbiddenRole,
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('403 • AKSES DITOLAK'), findsOneWidget);
        expect(find.text('Tidak Punya Akses'), findsOneWidget);
      }
    });

    testWidgets(
        'Renders network error + Coba Lagi, empty state, and Rentang tanggal tidak valid',
        (tester) async {
      await setSurface(tester, const Size(1280, 720));
      final service = DummyMyTeachingAttendanceApiService(
        simulatedDelay: Duration.zero,
      );
      service.simulateNextFetchError = true;

      await tester.pumpWidget(
        MaterialApp(
          home: MyTeachingAttendancePage(
            apiService: service,
            currentRole: MyTeachingAttendanceUserRole.guruMapel,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Gagal memuat riwayat. Coba Lagi.'), findsOneWidget);
      expect(find.text('Coba Lagi'), findsOneWidget);

      await tester.tap(find.byKey(const Key('retry_my_history_button')));
      await tester.pumpAndSettle();
      expect(find.text('Menampilkan 6 dari 6 sesi'), findsOneWidget);

      // Rentang tanggal valid namun kosong -> Belum ada data kehadiran pada periode ini
      await tester.tap(find.byKey(const Key('my_date_range_button')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('my_dialog_start_date_input')),
        '01/01/2026',
      );
      await tester.enterText(
        find.byKey(const Key('my_dialog_end_date_input')),
        '05/01/2026',
      );
      await tester.tap(find.byKey(const Key('my_dialog_apply_date_button')));
      await tester.pumpAndSettle();
      expect(
        find.text('Belum ada data kehadiran pada periode ini'),
        findsOneWidget,
      );

      // Rentang tanggal tidak valid (akhir < mulai) -> Rentang tanggal tidak valid
      await tester.tap(find.byKey(const Key('my_date_range_button')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('my_dialog_start_date_input')),
        '10/12/2026',
      );
      await tester.enterText(
        find.byKey(const Key('my_dialog_end_date_input')),
        '05/12/2026',
      );
      await tester.tap(find.byKey(const Key('my_dialog_apply_date_button')));
      await tester.pumpAndSettle();
      expect(find.text('Rentang tanggal tidak valid'), findsOneWidget);
    });
  });
}
