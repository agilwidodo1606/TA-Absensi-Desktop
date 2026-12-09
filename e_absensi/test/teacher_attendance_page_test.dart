import 'dart:async';

import 'package:e_absensi/pages/teacher_attendance_page.dart';
import 'package:e_absensi/services/teacher_attendance_service.dart';
import 'package:e_absensi/widgets/app_sidebar.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

class _CrossValidationFailingService extends DummyTeacherAttendanceApiService {
  _CrossValidationFailingService() : super(simulatedDelay: Duration.zero);

  @override
  Future<TeacherAttendanceRow> correctAttendanceStatus({
    required int attendanceId,
    required TeacherAttendanceStatus status,
    String? confirmedTeacherId,
    required String correctionReason,
    required DateTime expectedUpdatedAt,
    required TeacherAttendanceUserRole role,
  }) async {
    throw const TeacherAttendanceException(
      'Kombinasi status dan guru terkonfirmasi tidak valid',
      code: TeacherAttendanceErrorCode.invalidConfirmedTeacher,
    );
  }
}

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

  group('TeacherAttendancePage (PRD Epic 6 Kelola Kehadiran Guru)', () {
    testWidgets(
        'Desktop renders updated AppSidebar, table rows, badges, self-confirm filter, and Belum Tercatat "-"',
        (tester) async {
      await setSurface(tester, const Size(1440, 1000));
      final service = DummyTeacherAttendanceApiService(
        simulatedDelay: Duration.zero,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: TeacherAttendancePage(
            apiService: service,
            currentRole: TeacherAttendanceUserRole.admin,
            currentUserName: 'Dedi Admin',
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Sidebar terbaru (tanpa Hak akses, dengan Siswa/Guru/Kelas/Manajemen akun/Keluar)
      expect(find.byType(AppSidebar), findsOneWidget);
      expect(find.text('Kehadiran guru'), findsOneWidget);
      expect(find.text('Siswa'), findsOneWidget);
      expect(find.text('Guru'), findsOneWidget);
      expect(find.text('Kelas'), findsOneWidget);
      expect(find.text('Manajemen akun'), findsOneWidget);
      expect(find.text('Hak akses'), findsNothing);
      expect(find.text('Keluar'), findsOneWidget);

      // Header & table columns sesuai PRD + mockup
      expect(find.text('Kehadiran Guru'), findsOneWidget);
      expect(find.text('Daftar Presensi Jadwal Mengajar'), findsOneWidget);
      expect(find.text('Menampilkan 5 dari 9 jadwal'), findsOneWidget);
      expect(find.text('Dra. Endang Sri M.Pd'), findsNWidgets(2));
      expect(find.text('Budi Santoso, M.Kom'), findsOneWidget);
      expect(find.text('Pengganti'), findsNWidgets(2));
      expect(find.text('Koreksi Status'), findsNWidgets(5));

      // Toggle filter "Hanya Konfirmasi Mandiri" (is_self_confirmed = true)
      await tester.tap(find.byKey(const Key('self_confirmed_filter_toggle')));
      await tester.pumpAndSettle();

      expect(find.text('Agus Salim, S.Kom'), findsNWidgets(2));
      expect(find.text('Konfirmasi Mandiri'), findsNWidgets(2));
      expect(find.byIcon(Icons.warning_amber_rounded), findsNWidgets(2));

      // Reset lalu filter Status = Belum Tercatat -> tampil "-" & tombol "Catat Manual"
      await tester.tap(find.text('Reset'));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('filter_status_dropdown')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Belum Tercatat').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Terapkan Filter'));
      await tester.pumpAndSettle();

      expect(find.text('Catat Manual'), findsNWidgets(2));
      expect(find.text('-'), findsWidgets);
    });

    testWidgets(
        'Access guard redirects Guru, Wali Kelas, Siswa Inti, Waka Kesiswaan, Siswa to Tidak Punya Akses',
        (tester) async {
      await setSurface(tester, const Size(1440, 1000));
      final service = DummyTeacherAttendanceApiService(
        simulatedDelay: Duration.zero,
      );

      for (final forbiddenRole in const [
        TeacherAttendanceUserRole.guruMapel,
        TeacherAttendanceUserRole.waliKelas,
        TeacherAttendanceUserRole.siswaInti,
        TeacherAttendanceUserRole.wakaKesiswaan,
        TeacherAttendanceUserRole.siswa,
      ]) {
        await tester.pumpWidget(
          MaterialApp(
            key: ValueKey('denied_${forbiddenRole.name}'),
            home: TeacherAttendancePage(
              apiService: service,
              currentRole: forbiddenRole,
              currentUserName: 'Dewi Guru',
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('403 • AKSES DITOLAK'), findsOneWidget);
        expect(find.text('Tidak Punya Akses'), findsOneWidget);
        expect(
          find.textContaining('Masuk sebagai: Dewi Guru'),
          findsOneWidget,
        );
        expect(find.text('Non-Admin Access'), findsOneWidget);
        expect(find.text('Hubungi Administrator'), findsOneWidget);
        expect(find.text('Kembali ke Beranda'), findsOneWidget);
      }

      // Waka Kurikulum diizinkan
      await tester.pumpWidget(
        MaterialApp(
          home: TeacherAttendancePage(
            apiService: service,
            currentRole: TeacherAttendanceUserRole.wakaKurikulum,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Tidak Punya Akses'), findsNothing);
      expect(find.text('Kehadiran Guru'), findsOneWidget);
    });

    testWidgets(
        'Renders loading skeleton, error + Coba Lagi, empty state, and Rentang tanggal tidak valid',
        (tester) async {
      await setSurface(tester, const Size(1440, 1000));
      final delayedService = DummyTeacherAttendanceApiService(
        simulatedDelay: const Duration(milliseconds: 250),
      );
      delayedService.simulateNextFetchError = true;

      await tester.pumpWidget(
        MaterialApp(
          home: TeacherAttendancePage(apiService: delayedService),
        ),
      );

      // Loading skeleton state
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.text('Memuat data'), findsOneWidget);
      expect(find.text('Memuat data...'), findsOneWidget);

      // Error state
      await tester.pump(const Duration(milliseconds: 250));
      await tester.pumpAndSettle();
      expect(find.text('Gagal memuat data'), findsNWidgets(2));
      expect(find.text('Coba Lagi'), findsOneWidget);

      // Retry -> loads rows
      await tester.tap(find.text('Coba Lagi'));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();
      expect(find.text('Dra. Endang Sri M.Pd'), findsNWidgets(2));

      // Empty state via search
      await tester.enterText(
        find.byKey(const Key('search_teacher_attendance_input')),
        'tidak-ada-jadwal-ini',
      );
      await tester.pumpAndSettle();
      expect(find.text('Belum Ada Data Kehadiran Guru'), findsOneWidget);
      expect(
        find.text('Belum ada data kehadiran guru pada rentang tanggal ini'),
        findsOneWidget,
      );

      // Reset -> invalid date range validation
      await tester.tap(find.text('Reset'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('date_range_picker_button')));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const Key('dialog_start_date_input')),
        '20/10/2024',
      );
      await tester.enterText(
        find.byKey(const Key('dialog_end_date_input')),
        '15/10/2024',
      );
      await tester.tap(find.byKey(const Key('dialog_apply_date_range_button')));
      await tester.pumpAndSettle();

      expect(find.text('Rentang tanggal tidak valid'), findsOneWidget);
    });

    testWidgets(
        'Inline edit Keterangan supports Simpan enablement, Esc cancel, toast, and 409 STALE_DATA banner',
        (tester) async {
      await setSurface(tester, const Size(1440, 1000));
      final service = DummyTeacherAttendanceApiService(
        simulatedDelay: Duration.zero,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: TeacherAttendancePage(apiService: service),
        ),
      );
      await tester.pumpAndSettle();

      // Buka inline editor pada baris 1 (scheduleId: 101)
      await tester.tap(find.byKey(const Key('inline_edit_btn_101')));
      await tester.pumpAndSettle();

      final saveBtnFinder = find.byKey(const Key('inline_note_save_101'));
      expect(tester.widget<ElevatedButton>(saveBtnFinder).onPressed, isNull);

      // Esc membatalkan inline edit
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('inline_note_input_101')), findsNothing);

      // Buka lagi, ubah teks -> Simpan aktif -> tekan Simpan -> toast muncul
      await tester.tap(find.byKey(const Key('inline_edit_btn_101')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('inline_note_input_101')),
        'Hadir lebih awal',
      );
      await tester.pumpAndSettle();
      expect(tester.widget<ElevatedButton>(saveBtnFinder).onPressed, isNotNull);

      await tester.tap(saveBtnFinder);
      await tester.pumpAndSettle();
      expect(find.text('Keterangan tersimpan'), findsOneWidget);
      expect(find.text('Hadir lebih awal'), findsOneWidget);

      // Simulasi 409 STALE_DATA saat inline edit
      service.simulateConcurrentEditForSchedule(101);
      await tester.tap(find.byKey(const Key('inline_edit_btn_101')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('inline_note_input_101')),
        'Perubahan konflik',
      );
      await tester.pumpAndSettle();
      await tester.tap(saveBtnFinder);
      await tester.pumpAndSettle();

      expect(
        find.text('Data telah diubah pihak lain, muat ulang halaman'),
        findsOneWidget,
      );
      expect(find.text('Muat Ulang'), findsOneWidget);
    });

    testWidgets(
        'Modal Catat Manual & Koreksi Status enforces cross-locking, validation, and concurrency errors',
        (tester) async {
      await setSurface(tester, const Size(1440, 1000));
      final service = DummyTeacherAttendanceApiService(
        simulatedDelay: Duration.zero,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: TeacherAttendancePage(apiService: service),
        ),
      );
      await tester.pumpAndSettle();

      // Filter Belum Tercatat untuk menguji Catat Manual (scheduleId: 107)
      await tester.tap(find.byKey(const Key('filter_status_dropdown')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Belum Tercatat').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Terapkan Filter'));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('action_btn_107')));
      await tester.pumpAndSettle();

      expect(find.text('Catat Manual Kehadiran Guru'), findsOneWidget);
      expect(find.text('INFORMASI JADWAL TERJADWAL'), findsOneWidget);
      expect(find.text('Read-only'), findsOneWidget);
      expect(find.text('Maksimal 150 karakter'), findsOneWidget);
      // Status default = Hadir -> dropdown guru terkonfirmasi terkunci sesuai guru terjadwal
      expect(find.byKey(const Key('modal_locked_teacher_field')), findsOneWidget);
      expect(
        find.text('Terkunci otomatis sesuai guru terjadwal'),
        findsOneWidget,
      );

      // Ubah status -> Tidak Hadir -> tampil info Epic 5
      await tester.tap(find.byKey(const Key('modal_status_dropdown')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Tidak Hadir').last);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('modal_absent_info_note')), findsOneWidget);
      expect(find.byKey(const Key('modal_locked_teacher_field')), findsNothing);

      // Ubah status -> Guru Pengganti -> submit kosong -> warning banner + error field
      await tester.tap(find.byKey(const Key('modal_status_dropdown')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Guru Pengganti').last);
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('modal_submit_button')));
      await tester.pumpAndSettle();
      expect(find.text('Periksa Kembali Formulir Anda'), findsOneWidget);
      expect(
        find.text('Pilih guru pengganti yang berbeda dari guru terjadwal'),
        findsOneWidget,
      );
      expect(find.text('Alasan koreksi wajib diisi'), findsOneWidget);

      // Pilih guru pengganti, kosongkan alasan -> error alasan wajib diisi
      await tester.tap(
        find.byKey(const Key('modal_substitute_teacher_dropdown')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Budi Santoso, M.Kom').last);
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('modal_submit_button')));
      await tester.pumpAndSettle();
      expect(find.text('Alasan koreksi wajib diisi'), findsOneWidget);

      // Simulasi 409 TEACHER_ATTENDANCE_ALREADY_RECORDED
      service.simulateConcurrentManualAlreadyRecorded(107);
      await tester.enterText(
        find.byKey(const Key('modal_reason_input')),
        'Guru berhalangan hadir',
      );
      await tester.pumpAndSettle();
      expect(find.text('22 / 150 karakter'), findsOneWidget);
      await tester.tap(find.byKey(const Key('modal_submit_button')));
      await tester.pumpAndSettle();
      expect(find.text('Perhatian'), findsOneWidget);
      expect(find.text('Muat Ulang Halaman'), findsOneWidget);
      expect(
        find.text(
          'Kehadiran jadwal ini baru saja tercatat. Muat ulang halaman untuk melakukan koreksi.',
        ),
        findsOneWidget,
      );

      // Submit kedua berhasil mencatat manual
      await tester.tap(find.byKey(const Key('modal_submit_button')));
      await tester.pumpAndSettle();
      expect(
        find.text('Pencatatan manual kehadiran guru tersimpan'),
        findsOneWidget,
      );

      // Uji Koreksi Status 409 STALE_DATA & 404 Data tidak ditemukan pada baris 1
      await tester.tap(find.text('Reset'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('action_btn_101')));
      await tester.pumpAndSettle();
      expect(find.text('Koreksi Status Kehadiran Guru'), findsOneWidget);

      service.simulateConcurrentEditForSchedule(101);
      await tester.enterText(
        find.byKey(const Key('modal_reason_input')),
        'Koreksi admin',
      );
      await tester.tap(find.byKey(const Key('modal_submit_button')));
      await tester.pumpAndSettle();
      expect(
        find.text('Data telah diubah pihak lain, muat ulang halaman'),
        findsOneWidget,
      );

      service.simulateDeletedAttendance(1);
      await tester.tap(find.byKey(const Key('modal_submit_button')));
      await tester.pumpAndSettle();
      expect(find.text('Data tidak ditemukan'), findsOneWidget);
      expect(
        find.text(
          'Baris kehadiran guru yang Anda pilih sudah tidak tersedia atau telah dihapus dari sistem.',
        ),
        findsOneWidget,
      );
      expect(find.text('Tutup'), findsOneWidget);
    });

    testWidgets(
        'Modal displays red banner when API rejects cross-validation payload (422 INVALID_CONFIRMED_TEACHER)',
        (tester) async {
      await setSurface(tester, const Size(1440, 1000));
      final failingService = _CrossValidationFailingService();

      await tester.pumpWidget(
        MaterialApp(
          home: TeacherAttendancePage(apiService: failingService),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('action_btn_101')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('modal_reason_input')),
        'Uji validasi silang backend',
      );
      await tester.tap(find.byKey(const Key('modal_submit_button')));
      await tester.pumpAndSettle();

      expect(
        find.text('Kombinasi status dan guru terkonfirmasi tidak valid'),
        findsOneWidget,
      );
    });
  });
}
